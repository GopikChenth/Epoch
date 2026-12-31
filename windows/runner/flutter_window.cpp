#include "flutter_window.h"

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <optional>
#include <string>

#include "flutter/generated_plugin_registrant.h"

namespace {
constexpr wchar_t kRunKey[] =
    L"Software\\Microsoft\\Windows\\CurrentVersion\\Run";
constexpr wchar_t kStartupName[] = L"Epoch";

void HandleStartup(const flutter::MethodCall<flutter::EncodableValue>& call,
                   std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const auto& method = call.method_name();
  if (method != "get" && method != "enable" && method != "disable") {
    result->NotImplemented();
    return;
  }

  // Quote the executable so Windows handles install paths containing spaces.
  wchar_t path[MAX_PATH] = {};
  const DWORD length = GetModuleFileNameW(nullptr, path, MAX_PATH);
  if (!length || length > MAX_PATH - 2) {
    result->Error("path", "Cannot register this executable path.");
    return;
  }
  const std::wstring command = std::wstring(L"\"") + path + L"\"";
  LSTATUS status = ERROR_SUCCESS;
  if (method == "enable") {
    status = RegSetKeyValueW(HKEY_CURRENT_USER, kRunKey, kStartupName, REG_SZ,
                             command.c_str(), static_cast<DWORD>(
                                 (command.size() + 1) * sizeof(wchar_t)));
  } else if (method == "disable") {
    status = RegDeleteKeyValueW(HKEY_CURRENT_USER, kRunKey, kStartupName);
  }
  if (status != ERROR_SUCCESS &&
      !(method == "disable" && status == ERROR_FILE_NOT_FOUND)) {
    result->Error("write", "Windows could not update startup.");
    return;
  }

  wchar_t value[MAX_PATH + 1] = {};
  DWORD size = sizeof(value);
  status = RegGetValueW(HKEY_CURRENT_USER, kRunKey, kStartupName, RRF_RT_REG_SZ,
                        nullptr, value, &size);
  if (status != ERROR_SUCCESS && status != ERROR_FILE_NOT_FOUND) {
    result->Error("read", "Windows could not read startup.");
    return;
  }
  result->Success(flutter::EncodableValue(
      status == ERROR_SUCCESS && _wcsicmp(value, command.c_str()) == 0));
}
}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  flutter::MethodChannel<flutter::EncodableValue> startup(
      flutter_controller_->engine()->messenger(), "epoch/windows_startup",
      &flutter::StandardMethodCodec::GetInstance());
  startup.SetMethodCallHandler(HandleStartup);
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
