#ifndef RUNNER_NATIVE_SERVICES_CHANNEL_H_
#define RUNNER_NATIVE_SERVICES_CHANNEL_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <memory>
#include <string>

// Bridges local Windows native features (Barcode decoder, WinRT OCR, Save File dialogs) to Dart.
class NativeServicesChannel {
 public:
  static constexpr UINT kOcrCompletedMessage = WM_APP + 101;
  static constexpr UINT kBarcodeCompletedMessage = WM_APP + 102;

  NativeServicesChannel(HWND window_handle, flutter::BinaryMessenger* messenger);
  ~NativeServicesChannel();

  bool HandleWindowMessage(UINT message, LPARAM lparam);

 private:
  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  void HandleRecognizeOcrBytes(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  void HandleDecodeBarcodeBytes(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  void HandlePickSaveFilePath(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result,
      const wchar_t* filter,
      const wchar_t* default_ext,
      const wchar_t* dialog_title,
      const std::wstring& fallback_name);

  HWND window_handle_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_NATIVE_SERVICES_CHANNEL_H_
