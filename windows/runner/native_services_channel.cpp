#include "native_services_channel.h"

#include <commdlg.h>
#include <flutter/standard_method_codec.h>

#include <algorithm>
#include <cstdint>
#include <string>
#include <thread>
#include <utility>
#include <vector>

#include "barcode_scanner.h"
#include "winrt_ocr.h"

namespace {

constexpr char kChannelName[] = "control_llegadas/native";

struct OcrCompletionPayload {
  bool success = false;
  std::string text;
  std::string error;
  std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result;
};

struct BarcodeCompletionPayload {
  bool success = false;
  std::string format;
  std::string payload;
  std::string error;
  std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result;
};

std::wstring Utf8ToWide(const std::string& utf8) {
  if (utf8.empty()) {
    return std::wstring();
  }
  const int required = MultiByteToWideChar(
      CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()), nullptr, 0);
  if (required <= 0) {
    return std::wstring();
  }
  std::wstring wide(static_cast<size_t>(required), L'\0');
  MultiByteToWideChar(
      CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()), wide.data(),
      required);
  return wide;
}

std::string WideToUtf8(const std::wstring& wide) {
  if (wide.empty()) {
    return std::string();
  }
  const int required = WideCharToMultiByte(
      CP_UTF8, 0, wide.data(), static_cast<int>(wide.size()), nullptr, 0,
      nullptr, nullptr);
  if (required <= 0) {
    return std::string();
  }
  std::string utf8(static_cast<size_t>(required), '\0');
  WideCharToMultiByte(
      CP_UTF8, 0, wide.data(), static_cast<int>(wide.size()), utf8.data(),
      required, nullptr, nullptr);
  return utf8;
}

bool ExtractImagePayloadAndBrightness(const flutter::EncodableValue* args,
                                      std::vector<uint8_t>* out_bytes,
                                      double* out_brightness) {
  if (!args || !out_bytes || !out_brightness) {
    return false;
  }
  *out_brightness = 0.0;

  if (const auto* raw_bytes = std::get_if<std::vector<uint8_t>>(args)) {
    if (raw_bytes->empty()) {
      return false;
    }
    *out_bytes = *raw_bytes;
    return true;
  }

  const auto* map = std::get_if<flutter::EncodableMap>(args);
  if (!map) {
    return false;
  }

  const auto bytes_it = map->find(flutter::EncodableValue("bytes"));
  if (bytes_it == map->end()) {
    return false;
  }
  const auto* map_bytes = std::get_if<std::vector<uint8_t>>(&bytes_it->second);
  if (!map_bytes || map_bytes->empty()) {
    return false;
  }
  *out_bytes = *map_bytes;

  const auto bright_it = map->find(flutter::EncodableValue("brightness"));
  if (bright_it != map->end()) {
    double val = 0.0;
    if (const auto* d = std::get_if<double>(&bright_it->second)) {
      val = *d;
    } else if (const auto* i32 = std::get_if<int32_t>(&bright_it->second)) {
      val = static_cast<double>(*i32);
    } else if (const auto* i64 = std::get_if<int64_t>(&bright_it->second)) {
      val = static_cast<double>(*i64);
    }
    *out_brightness = std::max(-0.5, std::min(1.0, val));
  }
  return true;
}

}  // namespace

NativeServicesChannel::NativeServicesChannel(
    HWND window_handle,
    flutter::BinaryMessenger* messenger)
    : window_handle_(window_handle),
      channel_(std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          messenger,
          kChannelName,
          &flutter::StandardMethodCodec::GetInstance())) {
  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        HandleMethodCall(call, std::move(result));
      });
}

NativeServicesChannel::~NativeServicesChannel() {
  if (channel_) {
    channel_->SetMethodCallHandler(nullptr);
  }
}

bool NativeServicesChannel::HandleWindowMessage(UINT message, LPARAM lparam) {
  if (lparam == 0) {
    return false;
  }

  if (message == kOcrCompletedMessage) {
    std::unique_ptr<OcrCompletionPayload> payload(
        reinterpret_cast<OcrCompletionPayload*>(lparam));
    if (!payload->result) {
      return true;
    }
    if (payload->success) {
      payload->result->Success(flutter::EncodableValue(payload->text));
    } else {
      payload->result->Error("OCR_ERROR", payload->error);
    }
    return true;
  }

  if (message == kBarcodeCompletedMessage) {
    std::unique_ptr<BarcodeCompletionPayload> payload(
        reinterpret_cast<BarcodeCompletionPayload*>(lparam));
    if (!payload->result) {
      return true;
    }
    if (!payload->success) {
      payload->result->Error("BARCODE_ERROR", payload->error);
      return true;
    }
    if (payload->payload.empty()) {
      payload->result->Success(flutter::EncodableValue());
      return true;
    }
    flutter::EncodableMap map;
    map[flutter::EncodableValue("format")] =
        flutter::EncodableValue(payload->format);
    map[flutter::EncodableValue("payload")] =
        flutter::EncodableValue(payload->payload);
    payload->result->Success(flutter::EncodableValue(map));
    return true;
  }

  return false;
}

void NativeServicesChannel::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  if (call.method_name() == "recognizeOcrBytes") {
    HandleRecognizeOcrBytes(call, std::move(result));
    return;
  }
  if (call.method_name() == "decodeBarcodeBytes") {
    HandleDecodeBarcodeBytes(call, std::move(result));
    return;
  }
  if (call.method_name() == "pickSaveExcelPath") {
    HandlePickSaveFilePath(
        call, std::move(result), L"Excel (*.xlsx)\0*.xlsx\0", L"xlsx",
        L"Guardar reporte de llegadas en Excel", L"reporte_llegadas.xlsx");
    return;
  }
  if (call.method_name() == "pickSaveBackupPath") {
    HandlePickSaveFilePath(
        call, std::move(result), L"Base de datos SQLite (*.db)\0*.db\0", L"db",
        L"Guardar copia de seguridad de Control de Llegadas",
        L"control_llegadas_backup.db");
    return;
  }
  result->NotImplemented();
}

void NativeServicesChannel::HandleRecognizeOcrBytes(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  std::vector<uint8_t> bytes_copy;
  double brightness = 0.0;
  if (!ExtractImagePayloadAndBrightness(call.arguments(), &bytes_copy,
                                        &brightness)) {
    result->Error("INVALID_ARGUMENT", "Se esperaban los bytes de la imagen.");
    return;
  }

  HWND target_hwnd = window_handle_;
  std::thread([bytes = std::move(bytes_copy),
               brightness,
               target_hwnd,
               res = std::move(result)]() mutable {
    auto payload = std::make_unique<OcrCompletionPayload>();
    payload->success = RunWinRtOcrFromBytes(
        bytes.data(), bytes.size(), brightness, &payload->text,
        &payload->error);
    payload->result = std::move(res);

    OcrCompletionPayload* raw_payload = payload.release();
    if (!PostMessageW(target_hwnd, kOcrCompletedMessage, 0,
                      reinterpret_cast<LPARAM>(raw_payload))) {
      delete raw_payload;
    }
  }).detach();
}

void NativeServicesChannel::HandleDecodeBarcodeBytes(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  std::vector<uint8_t> bytes_copy;
  double brightness = 0.0;
  if (!ExtractImagePayloadAndBrightness(call.arguments(), &bytes_copy,
                                        &brightness)) {
    result->Error("INVALID_ARGUMENT", "Se esperaban los bytes de la imagen.");
    return;
  }

  HWND target_hwnd = window_handle_;
  std::thread([bytes = std::move(bytes_copy),
               brightness,
               target_hwnd,
               res = std::move(result)]() mutable {
    auto payload = std::make_unique<BarcodeCompletionPayload>();
    payload->success = DecodeBarcodeFromImageBytes(
        bytes.data(), bytes.size(), brightness, &payload->format,
        &payload->payload, &payload->error);
    payload->result = std::move(res);

    BarcodeCompletionPayload* raw_payload = payload.release();
    if (!PostMessageW(target_hwnd, kBarcodeCompletedMessage, 0,
                      reinterpret_cast<LPARAM>(raw_payload))) {
      delete raw_payload;
    }
  }).detach();
}

void NativeServicesChannel::HandlePickSaveFilePath(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result,
    const wchar_t* filter,
    const wchar_t* default_ext,
    const wchar_t* dialog_title,
    const std::wstring& fallback_name) {
  std::wstring default_name = fallback_name;
  std::wstring initial_dir;

  if (const auto* args =
          std::get_if<flutter::EncodableMap>(call.arguments())) {
    const auto name_it =
        args->find(flutter::EncodableValue("defaultFileName"));
    if (name_it != args->end()) {
      if (const auto* name_str =
              std::get_if<std::string>(&name_it->second)) {
        const std::wstring converted = Utf8ToWide(*name_str);
        if (!converted.empty()) {
          default_name = converted;
        }
      }
    }

    const auto dir_it =
        args->find(flutter::EncodableValue("initialDirectory"));
    if (dir_it != args->end()) {
      if (const auto* dir_str = std::get_if<std::string>(&dir_it->second)) {
        initial_dir = Utf8ToWide(*dir_str);
      }
    }
  }

  wchar_t file_buffer[MAX_PATH] = {};
  wcsncpy_s(file_buffer, default_name.c_str(), _TRUNCATE);

  OPENFILENAMEW ofn = {};
  ofn.lStructSize = sizeof(ofn);
  ofn.hwndOwner = window_handle_;
  ofn.lpstrFilter = filter;
  ofn.lpstrFile = file_buffer;
  ofn.nMaxFile = MAX_PATH;
  ofn.lpstrDefExt = default_ext;
  ofn.lpstrInitialDir = initial_dir.empty() ? nullptr : initial_dir.c_str();
  ofn.lpstrTitle = dialog_title;
  ofn.Flags = OFN_OVERWRITEPROMPT | OFN_PATHMUSTEXIST | OFN_NOCHANGEDIR;

  if (GetSaveFileNameW(&ofn)) {
    result->Success(
        flutter::EncodableValue(WideToUtf8(std::wstring(file_buffer))));
  } else {
    result->Success(flutter::EncodableValue());
  }
}
