#include <flutter/dart_project.h>
#include <windows.h>

#include <algorithm>

#include "flutter_window.h"
#include "utils.h"
#include "wallpaper.h"

namespace {
int Run(std::vector<std::string> args) {
  wallpaper::Host host;
  const bool wallpaper_mode =
      std::find(args.begin(), args.end(), "--wallpaper") != args.end();
  if (wallpaper_mode) {
    if (args.size() != 2 || args[0] != "--wallpaper" || !host.Prepare(args[1])) {
      return EXIT_FAILURE;
    }
    args.resize(1);  // The native launch ticket is not part of the Dart API.
  } else if (!AttachConsole(ATTACH_PARENT_PROCESS) && IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  flutter::DartProject project(L"data");
  // Flutter's Windows Impeller path can retain gigabytes on integrated Intel GPUs.
  // Skia keeps live previews bounded; see flutter/flutter#191050.
  project.set_impeller_switch(flutter::ImpellerSwitch::Disabled);
  project.set_dart_entrypoint_arguments(std::move(args));
  FlutterWindow window(project, wallpaper_mode ? &host : nullptr);
  if (!window.Create(wallpaper_mode ? L"Boughlight Wallpaper" : L"Boughlight",
                     {10, 10}, {1280, 720}, host.parent(), host.raised())) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  MSG msg{};
  int status;
  while ((status = GetMessage(&msg, nullptr, 0, 0)) > 0) {
    TranslateMessage(&msg);
    DispatchMessage(&msg);
  }
  return status == -1 ? EXIT_FAILURE : static_cast<int>(msg.wParam);
}
}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t* command_line, _In_ int show_command) {
  if (FAILED(CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED))) return EXIT_FAILURE;
  const int result = Run(GetCommandLineArguments());
  CoUninitialize();
  return result;
}