#include "winrt_ocr.h"

#include <MemoryBuffer.h>
#include <windows.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Globalization.h>
#include <winrt/Windows.Graphics.Imaging.h>
#include <winrt/Windows.Media.Ocr.h>
#include <winrt/Windows.Storage.Streams.h>

#include <algorithm>
#include <cmath>
#include <cwctype>
#include <exception>
#include <string>
#include <vector>

namespace {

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

winrt::Windows::Media::Ocr::OcrEngine CreateBestOcrEngine() {
  using winrt::Windows::Media::Ocr::OcrEngine;

  auto engine = OcrEngine::TryCreateFromUserProfileLanguages();
  if (engine) {
    return engine;
  }

  auto languages = OcrEngine::AvailableRecognizerLanguages();
  for (const auto& lang : languages) {
    const std::wstring tag = lang.LanguageTag().c_str();
    if (tag.rfind(L"es", 0) == 0) {
      engine = OcrEngine::TryCreateFromLanguage(lang);
      if (engine) {
        return engine;
      }
    }
  }

  for (const auto& lang : languages) {
    engine = OcrEngine::TryCreateFromLanguage(lang);
    if (engine) {
      return engine;
    }
  }

  return nullptr;
}

void EnhanceContrastGrayscale(
    winrt::Windows::Graphics::Imaging::SoftwareBitmap const& bitmap,
    double brightness_boost = 0.0) {
  using winrt::Windows::Graphics::Imaging::BitmapBufferAccessMode;

  auto buffer = bitmap.LockBuffer(BitmapBufferAccessMode::ReadWrite);
  auto reference = buffer.CreateReference();
  auto byte_access = reference.as<Windows::Foundation::IMemoryBufferByteAccess>();

  uint8_t* data = nullptr;
  uint32_t capacity = 0;
  winrt::check_hresult(byte_access->GetBuffer(&data, &capacity));

  const auto plane = buffer.GetPlaneDescription(0);
  const int32_t width = plane.Width;
  const int32_t height = plane.Height;
  const int32_t stride = plane.Stride;
  const int32_t start = plane.StartIndex;

  if (!data || width <= 0 || height <= 0 || stride <= 0) {
    return;
  }

  const double clamped_boost = std::max(-0.5, std::min(1.0, brightness_boost));
  const bool apply_boost = std::abs(clamped_boost) > 0.02;
  uint8_t lut[256] = {};
  if (apply_boost) {
    const double gamma = clamped_boost > 0.0
                             ? (1.0 - 0.55 * clamped_boost)
                             : (1.0 + 0.9 * (-clamped_boost));
    const double gain = clamped_boost > 0.0 ? (1.0 + 0.35 * clamped_boost) : 1.0;
    for (int i = 0; i < 256; ++i) {
      const double mapped =
          std::pow(static_cast<double>(i) / 255.0, gamma) * 255.0 * gain;
      const int rounded =
          std::max(0, std::min(255, static_cast<int>(std::lround(mapped))));
      lut[i] = static_cast<uint8_t>(rounded);
    }
  }

  uint8_t min_luma = 255;
  uint8_t max_luma = 0;

  for (int32_t y = 0; y < height; ++y) {
    const int32_t row_offset = start + y * stride;
    for (int32_t x = 0; x < width; ++x) {
      const uint32_t idx = static_cast<uint32_t>(row_offset + x * 4);
      if (idx + 3 >= capacity) {
        continue;
      }
      const uint8_t b = data[idx];
      const uint8_t g = data[idx + 1];
      const uint8_t r = data[idx + 2];
      const uint8_t raw_luma =
          static_cast<uint8_t>((77u * r + 150u * g + 29u * b) >> 8);
      const uint8_t luma = apply_boost ? lut[raw_luma] : raw_luma;
      if (luma < min_luma) min_luma = luma;
      if (luma > max_luma) max_luma = luma;
    }
  }

  const uint32_t range = static_cast<uint32_t>(max_luma) - min_luma;
  if (range <= 10 && !apply_boost) {
    return;
  }

  for (int32_t y = 0; y < height; ++y) {
    const int32_t row_offset = start + y * stride;
    for (int32_t x = 0; x < width; ++x) {
      const uint32_t idx = static_cast<uint32_t>(row_offset + x * 4);
      if (idx + 3 >= capacity) {
        continue;
      }
      const uint8_t b = data[idx];
      const uint8_t g = data[idx + 1];
      const uint8_t r = data[idx + 2];
      const uint8_t raw_luma =
          static_cast<uint8_t>((77u * r + 150u * g + 29u * b) >> 8);
      const uint32_t luma = apply_boost ? lut[raw_luma] : raw_luma;
      const uint8_t stretched =
          range > 10
              ? static_cast<uint8_t>(
                    std::min<uint32_t>(255u, ((luma - min_luma) * 255u) / range))
              : static_cast<uint8_t>(luma);
      data[idx] = stretched;
      data[idx + 1] = stretched;
      data[idx + 2] = stretched;
      data[idx + 3] = 255;
    }
  }
}

std::wstring RecognizeText(
    winrt::Windows::Media::Ocr::OcrEngine const& engine,
    winrt::Windows::Graphics::Imaging::SoftwareBitmap const& bitmap) {
  auto ocr_result = engine.RecognizeAsync(bitmap).get();
  std::wstring combined;
  for (const auto& line : ocr_result.Lines()) {
    if (!combined.empty()) {
      combined.push_back(L'\n');
    }
    combined.append(line.Text().c_str());
  }
  return combined;
}

bool HasPlausibleDigits(const std::wstring& text) {
  int run_digits = 0;
  for (const wchar_t ch : text) {
    if (std::iswdigit(ch)) {
      run_digits++;
      if (run_digits >= 6) {
        return true;
      }
    } else if (ch != L'.' && ch != L' ') {
      run_digits = 0;
    }
  }
  return false;
}

struct ApartmentGuard {
  bool initialized = false;
  ApartmentGuard() {
    try {
      winrt::init_apartment(winrt::apartment_type::multi_threaded);
      initialized = true;
    } catch (const winrt::hresult_error&) {
      // Apartment already initialized on this thread with a compatible mode.
      initialized = false;
    }
  }
  ~ApartmentGuard() {
    if (initialized) {
      winrt::uninit_apartment();
    }
  }
};

}  // namespace

bool RunWinRtOcrFromBytes(const uint8_t* data,
                          size_t size,
                          double brightness_boost,
                          std::string* out_text,
                          std::string* out_error) {
  if (!out_text || !out_error) {
    return false;
  }
  out_text->clear();
  out_error->clear();

  if (!data || size == 0) {
    *out_error = "Imagen vacía recibida para OCR.";
    return false;
  }

  ApartmentGuard apartment;

  try {
    using winrt::Windows::Graphics::Imaging::BitmapAlphaMode;
    using winrt::Windows::Graphics::Imaging::BitmapBounds;
    using winrt::Windows::Graphics::Imaging::BitmapDecoder;
    using winrt::Windows::Graphics::Imaging::BitmapFlip;
    using winrt::Windows::Graphics::Imaging::BitmapInterpolationMode;
    using winrt::Windows::Graphics::Imaging::BitmapPixelFormat;
    using winrt::Windows::Graphics::Imaging::BitmapRotation;
    using winrt::Windows::Graphics::Imaging::BitmapTransform;
    using winrt::Windows::Graphics::Imaging::ExifOrientationMode;
    using winrt::Windows::Graphics::Imaging::ColorManagementMode;
    using winrt::Windows::Storage::Streams::DataWriter;
    using winrt::Windows::Storage::Streams::InMemoryRandomAccessStream;

    InMemoryRandomAccessStream stream;
    DataWriter writer(stream.GetOutputStreamAt(0));
    writer.WriteBytes(
        winrt::array_view<const uint8_t>(data, data + size));
    writer.StoreAsync().get();
    writer.FlushAsync().get();
    writer.DetachStream();
    stream.Seek(0);

    auto decoder = BitmapDecoder::CreateAsync(stream).get();
    auto engine = CreateBestOcrEngine();
    if (!engine) {
      *out_error =
          "No hay un motor OCR de Windows disponible para los idiomas instalados.";
      return false;
    }

    const uint32_t orig_w = decoder.PixelWidth();
    const uint32_t orig_h = decoder.PixelHeight();
    std::wstring best_fallback;

    // Pasada 1: recorte central adaptado a orientación de cámara + contraste.
    if (orig_w >= 200 && orig_h >= 200) {
      const bool is_portrait = orig_h > orig_w;
      const uint32_t crop_pct_w = is_portrait ? 82u : 74u;
      const uint32_t crop_pct_h = is_portrait ? 74u : 68u;
      const uint32_t crop_w_raw = (orig_w * crop_pct_w) / 100u;

      double scale = 1.0;
      if (crop_w_raw > 0 && crop_w_raw < 1400u) {
        scale = std::min(2.0, 1400.0 / static_cast<double>(crop_w_raw));
      }

      const uint32_t scaled_w = std::max<uint32_t>(
          1u, static_cast<uint32_t>(orig_w * scale));
      const uint32_t scaled_h = std::max<uint32_t>(
          1u, static_cast<uint32_t>(orig_h * scale));

      const uint32_t bound_w = std::max<uint32_t>(
          1u, (scaled_w * crop_pct_w) / 100u);
      const uint32_t bound_h = std::max<uint32_t>(
          1u, (scaled_h * crop_pct_h) / 100u);
      const uint32_t bound_x = (scaled_w - bound_w) / 2u;
      const uint32_t bound_y = (scaled_h - bound_h) / 2u;

      BitmapTransform transform;
      transform.ScaledWidth(scaled_w);
      transform.ScaledHeight(scaled_h);
      transform.InterpolationMode(BitmapInterpolationMode::Cubic);
      transform.Bounds(BitmapBounds{bound_x, bound_y, bound_w, bound_h});

      auto cropped_bitmap =
          decoder
              .GetSoftwareBitmapAsync(
                  BitmapPixelFormat::Bgra8, BitmapAlphaMode::Premultiplied,
                  transform, ExifOrientationMode::RespectExifOrientation,
                  ColorManagementMode::DoNotColorManage)
              .get();

      EnhanceContrastGrayscale(cropped_bitmap, brightness_boost);
      const std::wstring pass1_text = RecognizeText(engine, cropped_bitmap);

      if (HasPlausibleDigits(pass1_text)) {
        *out_text = WideToUtf8(pass1_text);
        return true;
      }
      if (!pass1_text.empty()) {
        best_fallback = pass1_text;
      }
    }

    // Pasada 2: cuadro completo a 0 grados.
    {
      auto full_bitmap = decoder
                             .GetSoftwareBitmapAsync(
                                 BitmapPixelFormat::Bgra8,
                                 BitmapAlphaMode::Premultiplied)
                             .get();
      if (std::abs(brightness_boost) > 0.02) {
        EnhanceContrastGrayscale(full_bitmap, brightness_boost);
      }
      const std::wstring pass2_text = RecognizeText(engine, full_bitmap);
      if (HasPlausibleDigits(pass2_text)) {
        *out_text = WideToUtf8(pass2_text);
        return true;
      }
      if (best_fallback.empty() && !pass2_text.empty()) {
        best_fallback = pass2_text;
      }
    }

    // Respaldo espejo horizontal (cámara frontal / selfie).
    {
      BitmapTransform flip_transform;
      flip_transform.Flip(BitmapFlip::Horizontal);
      if (orig_w > 0u && orig_h > 0u && orig_w <= 1280u) {
        flip_transform.ScaledWidth(static_cast<uint32_t>(orig_w * 1.5));
        flip_transform.ScaledHeight(static_cast<uint32_t>(orig_h * 1.5));
        flip_transform.InterpolationMode(BitmapInterpolationMode::Cubic);
      }
      auto flipped_bitmap =
          decoder
              .GetSoftwareBitmapAsync(
                  BitmapPixelFormat::Bgra8, BitmapAlphaMode::Premultiplied,
                  flip_transform, ExifOrientationMode::RespectExifOrientation,
                  ColorManagementMode::DoNotColorManage)
              .get();
      EnhanceContrastGrayscale(flipped_bitmap, brightness_boost);
      const std::wstring flip_text = RecognizeText(engine, flipped_bitmap);
      if (HasPlausibleDigits(flip_text)) {
        *out_text = WideToUtf8(flip_text);
        return true;
      }
      if (best_fallback.empty() && !flip_text.empty()) {
        best_fallback = flip_text;
      }
    }

    // Pasadas 3 y 4: respaldo con rotación de 90 y 270 grados.
    const BitmapRotation rotations[] = {
        BitmapRotation::Clockwise90Degrees,
        BitmapRotation::Clockwise270Degrees,
    };
    for (const auto rotation : rotations) {
      BitmapTransform rot_transform;
      rot_transform.Rotation(rotation);
      auto rot_bitmap =
          decoder
              .GetSoftwareBitmapAsync(
                  BitmapPixelFormat::Bgra8, BitmapAlphaMode::Premultiplied,
                  rot_transform, ExifOrientationMode::RespectExifOrientation,
                  ColorManagementMode::DoNotColorManage)
              .get();
      EnhanceContrastGrayscale(rot_bitmap, brightness_boost);
      const std::wstring rot_text = RecognizeText(engine, rot_bitmap);
      if (HasPlausibleDigits(rot_text)) {
        *out_text = WideToUtf8(rot_text);
        return true;
      }
      if (best_fallback.empty() && !rot_text.empty()) {
        best_fallback = rot_text;
      }
    }

    *out_text = WideToUtf8(best_fallback);
    return true;
  } catch (const winrt::hresult_error& ex) {
    *out_error = WideToUtf8(std::wstring(ex.message().c_str()));
    if (out_error->empty()) {
      *out_error = "Error interno de Windows OCR.";
    }
    return false;
  } catch (const std::exception& ex) {
    *out_error = ex.what();
    return false;
  } catch (...) {
    *out_error = "Error inesperado ejecutando Windows OCR.";
    return false;
  }
}
