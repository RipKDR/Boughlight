#ifndef RUNNER_WALLPAPER_H_
#define RUNNER_WALLPAPER_H_

#include <windows.h>

#include <cstdint>
#include <memory>
#include <string>
#include <vector>

namespace wallpaper {

struct CloseHandleDeleter {
  void operator()(HANDLE handle) const { CloseHandle(handle); }
};
using Handle = std::unique_ptr<void, CloseHandleDeleter>;

struct Reply {
  std::string error;
  std::string path;
};

// Editor operations. Empty snapshot means stop. Never call Change on the UI
// thread: it waits for the outgoing child and the incoming child's first frame.
Reply Change(const std::string& snapshot);
Reply SavePng(const std::vector<uint8_t>& bytes);
bool IsRunning(bool* running);
constexpr size_t kMaxSnapshot = 3 * 1024 * 1024;

// One per --wallpaper process. The native window is a child from birth.
class Host {
 public:
  bool Prepare(const std::string& ticket);
  HWND parent() const { return parent_; }
  bool raised() const { return icons_ != nullptr; }
  const std::string& snapshot() const { return snapshot_; }
  bool Present(HWND window);
  bool Refresh(HWND window);

 private:
  Handle ready_;
  Handle stop_;
  std::string snapshot_;
  HWND parent_ = nullptr;
  HWND icons_ = nullptr;
  HWND worker_ = nullptr;
};

}  // namespace wallpaper
#endif  // RUNNER_WALLPAPER_H_
