// Standalone console test. From an empty scratch directory in x64 Native Tools
// Command Prompt, point R at windows\runner, F at Flutter's cached windows-x64:
// cl /std:c++17 /EHsc /O1 /Gy /DNOMINMAX /DUNICODE /I"%F%" ^
//    "%R%\wallpaper_test.cpp" "%R%\utils.cpp" /Fe:BoughlightCheck.exe ^
//    /link /opt:ref ole32.lib user32.lib uuid.lib shell32.lib "%F%\flutter_windows.dll.lib"
// BoughlightCheck.exe
#include <windows.h>
#include <shlobj.h>

#include <cassert>
#include <cstdio>
#include <filesystem>
#include <fstream>
#include <string>

#ifdef NDEBUG
#error Build this check with assertions enabled.
#endif

// Redirect only these OS boundaries for this translation unit. Commands and
// snapshots still cross a real process boundary using Win32 events and files.
namespace wallpaper {
HWND GetShellWindow() { return nullptr; }
HRESULT SHGetKnownFolderPath(REFKNOWNFOLDERID, KNOWN_FOLDER_FLAG, HANDLE, PWSTR* path) {
  DWORD size = GetCurrentDirectoryW(0, nullptr);
  *path = static_cast<PWSTR>(CoTaskMemAlloc(size * sizeof(wchar_t)));
  return *path && GetCurrentDirectoryW(size, *path) ? S_OK : E_FAIL;
}
std::wstring TestEvent(LPCWSTR name) {
  return L"Local\\Boughlight.Test." + std::wstring(name).substr(6);
}
HANDLE CreateEventW(LPSECURITY_ATTRIBUTES a, BOOL manual, BOOL set, LPCWSTR name) {
  return ::CreateEventW(a, manual, set, TestEvent(name).c_str());
}
HANDLE OpenEventW(DWORD access, BOOL inherit, LPCWSTR name) {
  return ::OpenEventW(access, inherit, TestEvent(name).c_str());
}
}  // namespace wallpaper
#include "wallpaper.cpp"

namespace fs = std::filesystem;

int main(int argc, char** argv) {
  namespace wp = wallpaper;
  const std::string large = "\"" + std::string(wp::kMaxSnapshot - 2, 'x') + "\"";
  if (argc == 3 && std::string(argv[1]) == "--wallpaper") {
    wp::Host child;
    // Read the editor's snapshot, then fail closed on the missing desktop.
    if (child.Prepare(argv[2])) return 1;
    if (child.snapshot() == "{}") return 2;
    if (child.snapshot() != large && child.snapshot() != "[]") return 3;
    const std::string ticket(argv[2]);
    const std::wstring key(ticket.begin(), ticket.end());
    wp::Handle ready(wp::OpenEventW(EVENT_MODIFY_STATE, FALSE, (wp::kReady + key).c_str()));
    wp::Handle stop(wp::OpenEventW(SYNCHRONIZE, FALSE, wp::kStop));
    if (!ready || !stop || !SetEvent(ready.get())) return 4;
    return WaitForSingleObject(stop.get(), 15000) == WAIT_OBJECT_0 ? 0 : 5;
  }
  assert(argc == 1 && !fs::exists("Boughlight"));
  // Optional read-only detection on the real desktop. Never ask Explorer to
  // create a layer or make any window. A headless test machine is also valid.
  HWND shell = ::GetShellWindow(), icons = nullptr;
  DWORD pid = 0;
  if (shell && GetWindowThreadProcessId(shell, &pid) &&
      wp::ShellWindow(shell, pid, L"Progman") && wp::FindWorker(shell, pid, &icons)) {
    puts(icons ? "Probe: raised desktop" : "Probe: classic desktop");
  } else {
    puts("Probe: no compatible layer currently visible");
  }
  wp::Host manual;
  assert(!manual.Prepare("") && !manual.Prepare(std::string(38, '/')));
  bool running;
  assert(wp::IsRunning(&running) && !running);
  assert(!wp::Change(large + " ").error.empty());
  assert(!wp::Change("{}").error.empty());
  assert(wp::Change(large).error.empty());
  assert(wp::IsRunning(&running) && running);
  assert(wp::Change("[]").error.empty());
  assert(wp::Change("").error.empty() && wp::Change("").error.empty());
  assert(wp::IsRunning(&running) && !running && fs::is_empty("Boughlight"));

  const std::vector<uint8_t> png = {
      137,80,78,71,13,10,26,10,0,0,0,13,73,72,68,82,0,0,0,1,0,0,0,1,8,2,0,0,
      0,144,119,83,222,0,0,0,12,73,68,65,84,120,156,99,96,100,98,6,0,0,14,0,7,
      215,111,228,120,0,0,0,0,73,69,78,68,174,66,96,130};
  assert(!wp::SavePng({}).error.empty());
  const auto first = wp::SavePng(png), second = wp::SavePng(png);
  assert(first.error.empty() && second.error.empty() && first.path != second.path);
  for (auto& name : {first.path, second.path}) {
    const auto file = fs::u8path(name);
    assert(file.parent_path() == fs::absolute("Boughlight") && file.extension() == ".png");
    std::ifstream stream(file, std::ios::binary);
    const std::vector<uint8_t> data(std::istreambuf_iterator<char>(stream), {});
    assert(png == data);
    stream.close();
    assert(fs::remove(file));
  }
  assert(fs::remove("Boughlight"));
  puts("PASS: missing desktop, size limits, IPC, reapply, stop, cleanup, PNG bytes and paths");
}
