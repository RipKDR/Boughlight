#include "flutter_window.h"

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <optional>

#include "flutter/generated_plugin_registrant.h"

namespace {
using Value = flutter::EncodableValue;
using Bytes = std::vector<uint8_t>;
constexpr UINT kFinished = WM_APP + 1;
constexpr UINT kPresent = WM_APP + 2;
constexpr UINT_PTR kHostTimer = 1;
}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project,
                             wallpaper::Host* host)
    : host_(host), project_(project) {}

FlutterWindow::~FlutterWindow() {
  Destroy();
}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) return false;
  RECT frame = GetClientArea();
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  if (!flutter_controller_->engine() || !flutter_controller_->view()) return false;

  RegisterWallpaperChannel();
  RegisterPlugins(flutter_controller_->engine());
  HWND view = flutter_controller_->view()->GetNativeWindow();
  SetChildContent(view);
  if (GetParent(view) != GetHandle()) return false;
  if (host_) {
    return SetTimer(GetHandle(), kHostTimer, 250, nullptr) != 0;
  }
  flutter_controller_->engine()->SetNextFrameCallback([this]() { Show(); });
  flutter_controller_->ForceRedraw();
  return true;
}

void FlutterWindow::RegisterWallpaperChannel() {
  // The engine's messenger owns the handler for the lifetime of this window.
  flutter::MethodChannel<Value> channel(flutter_controller_->engine()->messenger(),
      "studio.boughlight/wallpaper", &flutter::StandardMethodCodec::GetInstance());
  channel.SetMethodCallHandler([this](const flutter::MethodCall<Value>& call,
                                     std::unique_ptr<flutter::MethodResult<Value>> result) {
    const auto& method = call.method_name();
    if (host_) {
      if (method != "current") return result->NotImplemented();
      if (!requested_scene_) {
        requested_scene_ = true;
        // Only announce readiness after Dart has requested this scene and
        // actually produced a frame. Don't destroy an engine in its callback.
        flutter_controller_->engine()->SetNextFrameCallback([hwnd = GetHandle()]() {
          PostMessageW(hwnd, kPresent, 0, 0);
        });
      }
      return result->Success(Value(host_->snapshot()));
    }
    if (method == "isRunning") {
      bool running;
      if (!wallpaper::IsRunning(&running)) {
        return result->Error("status", "Can't check the wallpaper. Reopen "
                                       "Boughlight as the same Windows user.");
      }
      return result->Success(Value(running));
    }
    if (method != "apply" && method != "stop" && method != "savePng") {
      return result->NotImplemented();
    }
    if (pending_) {
      return result->Error("busy", "Wait for the current operation to finish.");
    }
    if (method == "stop" && call.arguments() && !call.arguments()->IsNull()) {
      return result->Error("arguments", "Stop takes no arguments.");
    }
    const auto* snapshot = std::get_if<std::string>(call.arguments());
    const auto* png = std::get_if<Bytes>(call.arguments());
    if (method == "apply" && (!snapshot || snapshot->empty() ||
                              snapshot->size() > wallpaper::kMaxSnapshot)) {
      return result->Error("scene", "Provide a nonempty scene of at most 3 MiB.");
    }
    if (method == "savePng" && !png) {
      return result->Error("png", "Render the picture again. Expected PNG bytes.");
    }
    pending_ = std::move(result);
    // File I/O and bounded process waits stay off the UI thread. Only the
    // platform thread touches Flutter objects; joining publishes the reply.
    operation_ = std::thread([this, hwnd = GetHandle(), save = method == "savePng",
                              bytes = method == "savePng" ? *png : Bytes{},
                              scene = method == "apply" ? *snapshot : std::string{}] {
      if (FAILED(CoInitializeEx(nullptr, COINIT_MULTITHREADED))) {
        reply_ = {"Can't initialize Windows storage. Reopen Boughlight.", {}};
      } else {
        reply_ = save ? wallpaper::SavePng(bytes) : wallpaper::Change(scene);
        CoUninitialize();
      }
      PostMessageW(hwnd, kFinished, 0, 0);
    });
  });
}

void FlutterWindow::FinishOperation() {
  if (!operation_.joinable()) return;
  operation_.join();
  auto result = std::move(pending_);
  if (!reply_.error.empty()) return result->Error("windows", reply_.error);
  if (!reply_.path.empty()) return result->Success(Value(reply_.path));
  result->Success();
}

void FlutterWindow::OnDestroy() {
  FinishOperation();
  flutter_controller_.reset();
  Win32Window::OnDestroy();
}

LRESULT FlutterWindow::MessageHandler(HWND hwnd, UINT message,
                                     WPARAM wparam, LPARAM lparam) noexcept {
  if (message == kFinished) {
    FinishOperation();
    return 0;
  }
  if (host_) {
    if (message == WM_NCHITTEST) return HTTRANSPARENT;
    if (message == WM_MOUSEACTIVATE) return MA_NOACTIVATE;
    if (message == WM_DPICHANGED) return 0;  // Fit the shell, not a suggested popup rect.
    if (message == kPresent && requested_scene_) {
      if (!host_->Present(hwnd)) DestroyWindow(hwnd);
      return 0;
    }
    if (message == WM_TIMER && wparam == kHostTimer) {
      if (!host_->Refresh(hwnd)) DestroyWindow(hwnd);
      return 0;
    }
  }
  if (flutter_controller_) {
    std::optional<LRESULT> result = flutter_controller_->HandleTopLevelWindowProc(
        hwnd, message, wparam, lparam);
    if (result) return *result;
    if (message == WM_FONTCHANGE) flutter_controller_->engine()->ReloadSystemFonts();
  }
  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
