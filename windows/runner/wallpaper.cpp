#include "wallpaper.h"

#include <shlobj.h>

#include <algorithm>
#include <iterator>

#include "utils.h"

namespace wallpaper {
namespace {

// Local kernel objects use the caller's default DACL and logon session. No
// listening port, persisted PID, arbitrary command or cross-process HWND data.
constexpr wchar_t kCommand[] = L"Local\\studio.boughlight.wallpaper.command";
constexpr wchar_t kStop[] = L"Local\\studio.boughlight.wallpaper.stop";
constexpr wchar_t kReady[] = L"Local\\studio.boughlight.wallpaper.ready.";

std::wstring Folder(REFKNOWNFOLDERID id) {
  PWSTR base = nullptr;
  const HRESULT hr = SHGetKnownFolderPath(id, KF_FLAG_CREATE, nullptr, &base);
  std::wstring path;
  if (SUCCEEDED(hr)) path = std::wstring(base) + L"\\Boughlight";
  CoTaskMemFree(base);
  if (path.empty() || (!CreateDirectoryW(path.c_str(), nullptr) &&
                       GetLastError() != ERROR_ALREADY_EXISTS)) {
    return {};
  }
  const DWORD attrs = GetFileAttributesW(path.c_str());
  // Pictures may legitimately be redirected to OneDrive. The private scene
  // directory, by contrast, must not be a link to another location.
  if (attrs == INVALID_FILE_ATTRIBUTES || !(attrs & FILE_ATTRIBUTE_DIRECTORY) ||
      (id == FOLDERID_LocalAppData && (attrs & FILE_ATTRIBUTE_REPARSE_POINT))) {
    return {};
  }
  return path + L"\\";
}

std::wstring Ticket() {
  GUID guid{};
  wchar_t text[39];
  if (FAILED(CoCreateGuid(&guid)) || !StringFromGUID2(guid, text, 39)) return {};
  return text;
}

Handle OpenFileHandle(const std::wstring& path, DWORD access, DWORD share,
                      DWORD creation, DWORD flags) {
  HANDLE file = CreateFileW(path.c_str(), access, share, nullptr, creation,
                            flags, nullptr);
  return Handle(file == INVALID_HANDLE_VALUE ? nullptr : file);
}

bool WriteBytes(HANDLE file, const void* bytes, size_t size) {
  DWORD written = 0;
  return size <= MAXDWORD &&
         WriteFile(file, bytes, static_cast<DWORD>(size), &written, nullptr) &&
         written == size;
}

bool RequestStop() {
  Handle stop(OpenEventW(EVENT_MODIFY_STATE, FALSE, kStop));
  if (!stop) return GetLastError() == ERROR_FILE_NOT_FOUND;
  return SetEvent(stop.get()) != FALSE;
}

// Never close another process by name or PID. Once the last stop handle goes
// away the old window has been destroyed, even if the child exited abnormally.
bool StopAndWait() {
  if (!RequestStop()) return false;
  const auto until = GetTickCount64() + 4000;
  do {
    Handle stop(OpenEventW(SYNCHRONIZE, FALSE, kStop));
    if (!stop) return GetLastError() == ERROR_FILE_NOT_FOUND;
    stop.reset();
    Sleep(40);
  } while (GetTickCount64() < until);
  return false;
}

bool ShellWindow(HWND window, DWORD shell_pid, const wchar_t* expected) {
  DWORD pid = 0;
  wchar_t name[64];
  return window && GetWindowThreadProcessId(window, &pid) && pid == shell_pid &&
         GetClassNameW(window, name, 64) && wcscmp(name, expected) == 0;
}

// Windows 11's raised desktop has two Progman children: layered icons and
// the underlying WorkerW. Traditional Explorer uses two top-level siblings.
HWND FindWorker(HWND shell, DWORD pid, HWND* icons) {
  HWND view = FindWindowExW(shell, nullptr, L"SHELLDLL_DefView", nullptr);
  if (GetWindowLongPtrW(shell, GWL_EXSTYLE) & WS_EX_NOREDIRECTIONBITMAP) {
    if (!ShellWindow(view, pid, L"SHELLDLL_DefView") ||
        !(GetWindowLongPtrW(view, GWL_EXSTYLE) & WS_EX_LAYERED)) {
      return nullptr;
    }
    HWND worker = FindWindowExW(shell, view, L"WorkerW", nullptr);
    if (!ShellWindow(worker, pid, L"WorkerW") || !IsWindowVisible(worker)) {
      return nullptr;
    }
    *icons = view;
    return worker;
  }

  HWND layer = shell;
  if (!view) {
    layer = nullptr;
    while ((layer = FindWindowExW(nullptr, layer, L"WorkerW", nullptr))) {
      if (!ShellWindow(layer, pid, L"WorkerW")) continue;
      view = FindWindowExW(layer, nullptr, L"SHELLDLL_DefView", nullptr);
      if (view) break;
    }
  }
  if (!ShellWindow(view, pid, L"SHELLDLL_DefView")) return nullptr;
  HWND worker = FindWindowExW(nullptr, layer, L"WorkerW", nullptr);
  if (!ShellWindow(worker, pid, L"WorkerW") || !IsWindowVisible(worker) ||
      FindWindowExW(worker, nullptr, L"SHELLDLL_DefView", nullptr)) {
    return nullptr;
  }
  return worker;
}

}  // namespace

Reply SavePng(const std::vector<uint8_t>& bytes) {
  constexpr uint8_t signature[] = {137, 80, 78, 71, 13, 10, 26, 10};
  if (bytes.size() < 45 || bytes.size() > MAXDWORD ||
      !std::equal(std::begin(signature), std::end(signature), bytes.begin())) {
    return {"Render the picture again. Expected PNG bytes.", {}};
  }
  const auto folder = Folder(FOLDERID_Pictures);
  const auto ticket = Ticket();
  if (folder.empty() || ticket.empty()) {
    return {"Can't open Pictures\\Boughlight. Check folder permissions.", {}};
  }
  const auto path = folder + L"Boughlight-" + ticket.substr(1, 36) + L".png";
  const auto destination = Utf8FromUtf16(path.c_str());
  if (destination.empty()) return {"Can't encode the Pictures folder path.", {}};
  auto file = OpenFileHandle(path, GENERIC_WRITE, 0, CREATE_NEW,
                             FILE_ATTRIBUTE_NORMAL);
  if (!file) return {"Can't create the PNG. Allow access to Pictures.", {}};
  const bool saved = WriteBytes(file.get(), bytes.data(), bytes.size()) &&
                     FlushFileBuffers(file.get());
  file.reset();
  if (!saved) {
    DeleteFileW(path.c_str());
    return {"Can't finish writing the PNG. Check free space in Pictures.", {}};
  }
  return {{}, destination};
}

bool IsRunning(bool* running) {
  Handle stop(OpenEventW(SYNCHRONIZE, FALSE, kStop));
  *running = false;
  if (!stop) return GetLastError() == ERROR_FILE_NOT_FOUND;
  const auto state = WaitForSingleObject(stop.get(), 0);
  *running = state == WAIT_TIMEOUT;
  return state != WAIT_FAILED;
}

Reply Change(const std::string& snapshot) {
  Handle command(CreateEventW(nullptr, TRUE, FALSE, kCommand));
  if (!command || GetLastError() == ERROR_ALREADY_EXISTS) {
    return {"Another Boughlight operation is active. Try again shortly.", {}};
  }
  if (snapshot.empty()) {
    if (!StopAndWait()) {
      return {"Can't stop the wallpaper. Close the Boughlight wallpaper "
              "process and retry.", {}};
    }
    return {};
  }
  const auto folder = Folder(FOLDERID_LocalAppData);
  const auto ticket = Ticket();
  if (folder.empty() || ticket.empty() || snapshot.size() > kMaxSnapshot) {
    return {"Can't stage the scene. Check Local AppData and the 3 MiB limit.", {}};
  }
  // The scene never appears on the command line. Delete automatically on
  // close, including an editor crash or a failed child launch.
  auto file = OpenFileHandle(folder + ticket + L".json", GENERIC_WRITE,
                             FILE_SHARE_READ | FILE_SHARE_DELETE, CREATE_NEW,
                             FILE_ATTRIBUTE_TEMPORARY | FILE_FLAG_DELETE_ON_CLOSE);
  if (!file || !WriteBytes(file.get(), snapshot.data(), snapshot.size())) {
    return {"Can't write the scene. Check free space and Local AppData access.", {}};
  }
  Handle ready(CreateEventW(nullptr, TRUE, FALSE, (kReady + ticket).c_str()));
  if (!ready || GetLastError() == ERROR_ALREADY_EXISTS) {
    return {"Can't create a private launch event. Retry Apply.", {}};
  }
  std::wstring exe(32768, L'\0');
  const auto length = GetModuleFileNameW(nullptr, exe.data(),
                                         static_cast<DWORD>(exe.size()));
  if (!length || length >= exe.size()) {
    return {"Can't locate Boughlight. Reopen it.", {}};
  }
  exe.resize(length);
  std::wstring args = L"\"" + exe + L"\" --wallpaper " + ticket;
  STARTUPINFOW startup{};
  startup.cb = sizeof(startup);
  PROCESS_INFORMATION child{};
  if (!StopAndWait()) return {"Can't stop the previous wallpaper. Retry Stop first.", {}};
  if (!CreateProcessW(exe.c_str(), args.data(), nullptr, nullptr, FALSE, 0,
                      nullptr, nullptr, &startup, &child)) {
    return {"Can't start Boughlight. Check app permissions and reopen it.", {}};
  }
  CloseHandle(child.hThread);
  Handle process(child.hProcess);
  const HANDLE wait[] = {process.get(), ready.get()};
  switch (WaitForMultipleObjects(2, wait, FALSE, 12000)) {
    case WAIT_OBJECT_0 + 1:
      return {};
    case WAIT_OBJECT_0:
      return {"Wallpaper couldn't attach or render. Check that Windows "
              "Explorer is running and desktop icons are available, then retry.", {}};
    default:
      file.reset();
      RequestStop();
      return {"Wallpaper didn't start in time. Check Windows Explorer and retry.", {}};
  }
}

bool Host::Prepare(const std::string& ticket) {
  // A direct --wallpaper launch or path-like argument must do nothing.
  if (ticket.size() != 38 ||
      ticket.find_first_not_of("{}-0123456789ABCDEFabcdef") != std::string::npos) {
    return false;
  }
  const std::wstring key(ticket.begin(), ticket.end());
  ready_.reset(OpenEventW(EVENT_MODIFY_STATE, FALSE, (kReady + key).c_str()));
  if (!ready_) return false;
  stop_.reset(CreateEventW(nullptr, TRUE, FALSE, kStop));
  if (!stop_ || GetLastError() == ERROR_ALREADY_EXISTS) return false;
  const auto folder = Folder(FOLDERID_LocalAppData);
  if (folder.empty()) return false;
  auto file = OpenFileHandle(folder + key + L".json", GENERIC_READ,
                             FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
                             OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT);
  LARGE_INTEGER size{};
  if (!file || !GetFileSizeEx(file.get(), &size) || size.QuadPart <= 0 ||
      size.QuadPart > static_cast<LONGLONG>(kMaxSnapshot)) return false;
  snapshot_.resize(static_cast<size_t>(size.QuadPart));
  DWORD bytes = 0;
  if (!ReadFile(file.get(), snapshot_.data(), static_cast<DWORD>(snapshot_.size()),
                &bytes, nullptr) || bytes != snapshot_.size()) return false;

  HWND shell = GetShellWindow();
  DWORD pid = 0;
  if (!shell || !GetWindowThreadProcessId(shell, &pid) ||
      !ShellWindow(shell, pid, L"Progman")) {
    return false;
  }
  worker_ = FindWorker(shell, pid, &icons_);
  if (!worker_) {
    // Only ask Explorer to create its backing layer on explicit Apply. Never
    // hide shell windows, move the system wallpaper, or use a top-level fallback.
    SendMessageTimeoutW(shell, 0x052C, 0xD, 1, SMTO_ABORTIFHUNG, 1000, nullptr);
    worker_ = FindWorker(shell, pid, &icons_);
  }
  parent_ = raised() ? shell : worker_;
  return worker_ && IsWindowVisible(parent_) &&
         WaitForSingleObject(stop_.get(), 0) == WAIT_TIMEOUT;
}

bool Host::Refresh(HWND window) {
  if (WaitForSingleObject(stop_.get(), 0) != WAIT_TIMEOUT ||
      !window || GetParent(window) != parent_ || !IsWindow(parent_)) {
    return false;
  }
  if (raised()) {
    if (GetParent(icons_) != parent_ || GetShellWindow() != parent_) return false;
    // Display changes can replace just the background WorkerW, not Progman.
    if (GetParent(worker_) != parent_) {
      DWORD pid = 0;
      GetWindowThreadProcessId(parent_, &pid);
      HWND replacement = FindWindowExW(parent_, icons_, L"WorkerW", nullptr);
      if (!ShellWindow(replacement, pid, L"WorkerW")) return false;
      worker_ = replacement;
    }
  }
  RECT target{}, current{};
  if (!GetClientRect(parent_, &target) || !GetClientRect(window, &current) ||
      target.right <= 0 || target.bottom <= 0) return false;
  if (!EqualRect(&target, &current) ||
      (raised() && GetWindow(window, GW_HWNDPREV) != icons_)) {
    return SetWindowPos(window, icons_, 0, 0, target.right, target.bottom,
                        SWP_NOACTIVATE | (raised() ? 0 : SWP_NOZORDER)) != FALSE;
  }
  return true;
}

bool Host::Present(HWND window) {
  if (!Refresh(window)) return false;
  if (raised() && !SetLayeredWindowAttributes(window, 0, 255, LWA_ALPHA)) return false;
  if (!SetWindowPos(window, icons_, 0, 0, 0, 0,
                    SWP_SHOWWINDOW | SWP_NOACTIVATE | SWP_NOSIZE | SWP_NOMOVE) ||
      !IsWindowVisible(window) || !Refresh(window)) return false;
  return SetEvent(ready_.get()) != FALSE;
}

}  // namespace wallpaper
