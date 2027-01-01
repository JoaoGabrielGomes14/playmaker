#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

// Playmaker: laptops with two GPUs draw with the powerful one. The NVIDIA and
// AMD drivers read these exports from the program itself, so this holds after
// a normal installation, with no Windows setting.
extern "C" {
__declspec(dllexport) DWORD NvOptimusEnablement = 1;
__declspec(dllexport) int AmdPowerXpressRequestHighPerformance = 1;
}

#ifdef PLAYMAKER_BETA
constexpr wchar_t kName[] = L"Playmaker Beta";
constexpr wchar_t kMutex[] = L"org.playmaker.beta.app";
#else
constexpr wchar_t kName[] = L"Playmaker";
constexpr wchar_t kMutex[] = L"org.playmaker.app";
#endif

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Playmaker: tells the uninstaller that Playmaker is open (native/windows.iss).
  // Several windows may share it; Windows frees it when the last one closes.
  ::CreateMutexW(nullptr, FALSE, kMutex);

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");
  // For the 3D animation.
  project.set_enable_flutter_gpu(true);
  // Flutter picks its GPU through DXGI; ask for the high-performance one.
  project.set_gpu_preference(flutter::GpuPreference::HighPerformancePreference);

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(kName, origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
