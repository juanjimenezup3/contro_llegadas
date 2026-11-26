#include "barcode_scanner.h"

#include <MemoryBuffer.h>
#include <windows.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Graphics.Imaging.h>
#include <winrt/Windows.Storage.Streams.h>

#include <algorithm>
#include <cctype>
#include <cmath>
#include <cstring>
#include <exception>
#include <string>
#include <vector>

#include "ReadBarcode.h"

namespace {

struct ApartmentGuard {
  bool initialized = false;
  ApartmentGuard() {
    try {
      winrt::init_apartment(winrt::apartment_type::multi_threaded);
      initialized = true;
    } catch (const winrt::hresult_error&) {
      initialized = false;
    }
  }
  ~ApartmentGuard() {
    if (initialized) {
      winrt::uninit_apartment();
    }
  }
};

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

bool ExtractLuminance(
    winrt::Windows::Graphics::Imaging::SoftwareBitmap const& bitmap,
    std::vector<uint8_t>* out_lum,
    int* out_width,
    int* out_height) {
  using winrt::Windows::Graphics::Imaging::BitmapBufferAccessMode;

  auto buffer = bitmap.LockBuffer(BitmapBufferAccessMode::Read);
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
    return false;
  }

  out_lum->resize(static_cast<size_t>(width) * static_cast<size_t>(height));
  for (int32_t y = 0; y < height; ++y) {
    const int32_t row_offset = start + y * stride;
    uint8_t* dst_row = out_lum->data() + static_cast<size_t>(y) * width;
    for (int32_t x = 0; x < width; ++x) {
      const uint32_t idx = static_cast<uint32_t>(row_offset + x * 4);
      if (idx + 2 >= capacity) {
        dst_row[x] = 0;
        continue;
      }
      const uint8_t b = data[idx];
      const uint8_t g = data[idx + 1];
      const uint8_t r = data[idx + 2];
      dst_row[x] = static_cast<uint8_t>((77u * r + 150u * g + 29u * b) >> 8);
    }
  }

  *out_width = width;
  *out_height = height;
  return true;
}

std::vector<uint8_t> StretchContrast(const std::vector<uint8_t>& lum) {
  if (lum.empty()) {
    return lum;
  }

  uint8_t min_val = 255;
  uint8_t max_val = 0;
  for (const uint8_t v : lum) {
    if (v < min_val) min_val = v;
    if (v > max_val) max_val = v;
  }

  const uint32_t range = static_cast<uint32_t>(max_val) - min_val;
  if (range <= 12) {
    return lum;
  }

  std::vector<uint8_t> out(lum.size());
  for (size_t i = 0; i < lum.size(); ++i) {
    out[i] = static_cast<uint8_t>(
        std::min<uint32_t>(255u, ((lum[i] - min_val) * 255u) / range));
  }
  return out;
}

std::vector<uint8_t> ApplyLightBoost(const std::vector<uint8_t>& lum,
                                     double boost) {
  const double clamped = std::max(-0.5, std::min(1.0, boost));
  if (lum.empty() || std::abs(clamped) <= 0.02) {
    return lum;
  }

  uint8_t lut[256] = {};
  const double gamma =
      clamped > 0.0 ? (1.0 - 0.55 * clamped) : (1.0 + 0.9 * (-clamped));
  const double gain = clamped > 0.0 ? (1.0 + 0.35 * clamped) : 1.0;
  for (int i = 0; i < 256; ++i) {
    const double mapped =
        std::pow(static_cast<double>(i) / 255.0, gamma) * 255.0 * gain;
    const int val =
        std::max(0, std::min(255, static_cast<int>(std::lround(mapped))));
    lut[i] = static_cast<uint8_t>(val);
  }

  std::vector<uint8_t> out(lum.size());
  for (size_t i = 0; i < lum.size(); ++i) {
    out[i] = lut[lum[i]];
  }
  return out;
}

double AverageLuminance(const std::vector<uint8_t>& lum) {
  if (lum.empty()) {
    return 0.0;
  }
  uint64_t sum = 0;
  for (const uint8_t v : lum) {
    sum += v;
  }
  return static_cast<double>(sum) / static_cast<double>(lum.size());
}

std::vector<uint8_t> SharpenLuminance(const std::vector<uint8_t>& lum,
                                      int width, int height) {
  if (width < 3 || height < 3 ||
      lum.size() != static_cast<size_t>(width) * static_cast<size_t>(height)) {
    return lum;
  }
  std::vector<uint8_t> out(lum);
  const size_t stride = static_cast<size_t>(width);
  for (int y = 1; y < height - 1; ++y) {
    const size_t row = static_cast<size_t>(y) * stride;
    for (int x = 1; x < width - 1; ++x) {
      const size_t idx = row + static_cast<size_t>(x);
      const int val = 5 * static_cast<int>(lum[idx]) -
                      static_cast<int>(lum[idx - stride]) -
                      static_cast<int>(lum[idx + stride]) -
                      static_cast<int>(lum[idx - 1]) -
                      static_cast<int>(lum[idx + 1]);
      out[idx] = static_cast<uint8_t>(std::max(0, std::min(255, val)));
    }
  }
  return out;
}

struct ActiveRect {
  int left = 0;
  int top = 0;
  int width = 0;
  int height = 0;
};

ActiveRect FindActiveContentBounds(const std::vector<uint8_t>& lum,
                                   int width,
                                   int height) {
  ActiveRect rect{0, 0, width, height};
  if (lum.empty() || width < 40 || height < 40) {
    return rect;
  }

  constexpr int kStep = 4;
  constexpr uint32_t kDarkThreshold = 16;

  auto col_is_active = [&](int x) -> bool {
    uint32_t sum = 0;
    int count = 0;
    for (int y = 0; y < height; y += kStep) {
      sum += lum[static_cast<size_t>(y) * width + x];
      count++;
    }
    return count > 0 && (sum / static_cast<uint32_t>(count)) > kDarkThreshold;
  };

  auto row_is_active = [&](int y) -> bool {
    uint32_t sum = 0;
    int count = 0;
    const size_t row_base = static_cast<size_t>(y) * width;
    for (int x = 0; x < width; x += kStep) {
      sum += lum[row_base + x];
      count++;
    }
    return count > 0 && (sum / static_cast<uint32_t>(count)) > kDarkThreshold;
  };

  int left = 0;
  while (left < width && !col_is_active(left)) {
    left++;
  }
  int right = width - 1;
  while (right > left && !col_is_active(right)) {
    right--;
  }

  int top = 0;
  while (top < height && !row_is_active(top)) {
    top++;
  }
  int bottom = height - 1;
  while (bottom > top && !row_is_active(bottom)) {
    bottom--;
  }

  const int active_w = right - left + 1;
  const int active_h = bottom - top + 1;
  if (active_w >= width / 4 && active_h >= height / 4) {
    rect.left = left;
    rect.top = top;
    rect.width = active_w;
    rect.height = active_h;
  }
  return rect;
}

std::string SanitizeBarcodeBytes(const ZXing::ByteArray& raw_bytes,
                                 const std::string& fallback_text) {
  if (raw_bytes.empty()) {
    return fallback_text;
  }

  std::string out;
  if (raw_bytes.size() >= 58) {
    const size_t search_limit = std::min<size_t>(32, raw_bytes.size() - 6);
    bool has_pubdsk = false;
    for (size_t i = 0; i <= search_limit; ++i) {
      if (std::memcmp(raw_bytes.data() + i, "PubDSK", 6) == 0) {
        has_pubdsk = true;
        break;
      }
    }
    if (has_pubdsk) {
      bool ten_digits = true;
      std::string cedula_field;
      cedula_field.reserve(10);
      for (size_t i = 48; i < 58; ++i) {
        const uint8_t ch = raw_bytes[i];
        if (ch < '0' || ch > '9') {
          ten_digits = false;
          break;
        }
        cedula_field.push_back(static_cast<char>(ch));
      }
      if (ten_digits) {
        out.append("CC_PDF417:");
        out.append(cedula_field);
        out.push_back('\n');
      }
    }
  }

  for (const uint8_t b : raw_bytes) {
    if (b >= 0x20 && b <= 0x7E) {
      out.push_back(static_cast<char>(b));
    } else if (b == '\n' || b == '\r' || b == '\t') {
      out.push_back(' ');
    } else if (b >= 0xC0) {
      out.push_back(static_cast<char>(0xC0 | (b >> 6)));
      out.push_back(static_cast<char>(0x80 | (b & 0x3F)));
    } else {
      out.push_back(' ');
    }
  }

  return out;
}

std::vector<uint8_t> FlipHorizontal(const std::vector<uint8_t>& lum,
                                  int width,
                                  int height) {
  if (lum.empty() || width <= 0 || height <= 0) {
    return lum;
  }
  std::vector<uint8_t> flipped(lum.size());
  for (int y = 0; y < height; ++y) {
    const size_t row_base = static_cast<size_t>(y) * width;
    for (int x = 0; x < width; ++x) {
      flipped[row_base + x] = lum[row_base + (width - 1 - x)];
    }
  }
  return flipped;
}

ZXing::Result TryReadFromLum(const std::vector<uint8_t>& lum,
                             int width,
                             int height,
                             const ZXing::ReaderOptions& options) {
  if (lum.empty() || width <= 0 || height <= 0) {
    return ZXing::Result();
  }
  ZXing::ImageView view(lum.data(), width, height, ZXing::ImageFormat::Lum);
  auto results = ZXing::ReadBarcodes(view, options);
  for (const auto& res : results) {
    if (res.isValid()) {
      return res;
    }
  }
  return ZXing::Result();
}

ZXing::Result TryReadNormalAndMirrored(const std::vector<uint8_t>& lum,
                                       int width,
                                       int height,
                                       const ZXing::ReaderOptions& options) {
  auto normal = TryReadFromLum(lum, width, height, options);
  if (normal.isValid()) {
    return normal;
  }
  const auto mirrored = FlipHorizontal(lum, width, height);
  return TryReadFromLum(mirrored, width, height, options);
}

}  // namespace

bool DecodeBarcodeFromImageBytes(const uint8_t* data,
                                 size_t size,
                                 double brightness_boost,
                                 std::string* out_format,
                                 std::string* out_payload,
                                 std::string* out_error) {
  if (!out_format || !out_payload || !out_error) {
    return false;
  }
  out_format->clear();
  out_payload->clear();
  out_error->clear();

  if (!data || size == 0) {
    *out_error = "Imagen vacía recibida para decodificar código de barras.";
    return false;
  }

  ApartmentGuard apartment;

  try {
    using winrt::Windows::Graphics::Imaging::BitmapAlphaMode;
    using winrt::Windows::Graphics::Imaging::BitmapBounds;
    using winrt::Windows::Graphics::Imaging::BitmapDecoder;
    using winrt::Windows::Graphics::Imaging::BitmapInterpolationMode;
    using winrt::Windows::Graphics::Imaging::BitmapPixelFormat;
    using winrt::Windows::Graphics::Imaging::BitmapTransform;
    using winrt::Windows::Graphics::Imaging::ColorManagementMode;
    using winrt::Windows::Graphics::Imaging::ExifOrientationMode;
    using winrt::Windows::Storage::Streams::DataWriter;
    using winrt::Windows::Storage::Streams::InMemoryRandomAccessStream;

    InMemoryRandomAccessStream stream;
    DataWriter writer(stream.GetOutputStreamAt(0));
    writer.WriteBytes(winrt::array_view<const uint8_t>(data, data + size));
    writer.StoreAsync().get();
    writer.FlushAsync().get();
    writer.DetachStream();
    stream.Seek(0);

    auto decoder = BitmapDecoder::CreateAsync(stream).get();

    ZXing::ReaderOptions options;
    options.setFormats(ZXing::BarcodeFormat::PDF417 |
                       ZXing::BarcodeFormat::QRCode |
                       ZXing::BarcodeFormat::Code128);
    options.setTryHarder(true);
    options.setTryRotate(true);
    options.setTryInvert(true);
    options.setTryDownscale(true);
    options.setBinarizer(ZXing::Binarizer::LocalAverage);
    options.setMaxNumberOfSymbols(2);

    // Pasada 1: cuadro completo en luminancia original.
    auto full_bitmap = decoder
                           .GetSoftwareBitmapAsync(
                               BitmapPixelFormat::Bgra8,
                               BitmapAlphaMode::Premultiplied)
                           .get();
    std::vector<uint8_t> full_lum;
    int full_w = 0;
    int full_h = 0;
    if (ExtractLuminance(full_bitmap, &full_lum, &full_w, &full_h)) {
      const bool has_boost = std::abs(brightness_boost) > 0.02;
      const auto effective_full_lum =
          has_boost ? ApplyLightBoost(full_lum, brightness_boost) : full_lum;

      auto res1 =
          TryReadNormalAndMirrored(effective_full_lum, full_w, full_h, options);
      if (res1.isValid()) {
        *out_format = ZXing::ToString(res1.format());
        *out_payload = SanitizeBarcodeBytes(res1.bytes(), res1.text());
        return true;
      }

      // Pasada 2: cuadro completo con contraste estirado (normal y espejo).
      const auto stretched = StretchContrast(effective_full_lum);
      auto res2 = TryReadNormalAndMirrored(stretched, full_w, full_h, options);
      if (res2.isValid()) {
        *out_format = ZXing::ToString(res2.format());
        *out_payload = SanitizeBarcodeBytes(res2.bytes(), res2.text());
        return true;
      }

      // Pasada 3: descartar bandas negras (pillarbox/letterbox), escalar hasta 3x y aplicar nitidez.
      const ActiveRect active = FindActiveContentBounds(full_lum, full_w, full_h);
      const int max_side = std::max(full_w, full_h);
      double scale = 1500.0 / static_cast<double>(std::max(1, active.width));
      scale = std::max(1.5, std::min(3.0, scale));
      if (max_side * scale > 3200.0) {
        scale = std::max(1.0, 3200.0 / static_cast<double>(max_side));
      }

      const uint32_t scaled_w = std::max<uint32_t>(
          1u, static_cast<uint32_t>(full_w * scale));
      const uint32_t scaled_h = std::max<uint32_t>(
          1u, static_cast<uint32_t>(full_h * scale));

      const uint32_t bound_x = std::min<uint32_t>(
          scaled_w - 1u, static_cast<uint32_t>(active.left * scale));
      const uint32_t bound_y = std::min<uint32_t>(
          scaled_h - 1u, static_cast<uint32_t>(active.top * scale));
      const uint32_t bound_w = std::min<uint32_t>(
          scaled_w - bound_x,
          std::max<uint32_t>(1u, static_cast<uint32_t>(active.width * scale)));
      const uint32_t bound_h = std::min<uint32_t>(
          scaled_h - bound_y,
          std::max<uint32_t>(1u, static_cast<uint32_t>(active.height * scale)));

      BitmapTransform transform;
      transform.ScaledWidth(scaled_w);
      transform.ScaledHeight(scaled_h);
      transform.InterpolationMode(BitmapInterpolationMode::Cubic);
      transform.Bounds(BitmapBounds{bound_x, bound_y, bound_w, bound_h});

      auto crop_bitmap =
          decoder
              .GetSoftwareBitmapAsync(
                  BitmapPixelFormat::Bgra8, BitmapAlphaMode::Premultiplied,
                  transform, ExifOrientationMode::RespectExifOrientation,
                  ColorManagementMode::DoNotColorManage)
              .get();

      std::vector<uint8_t> crop_lum;
      int crop_w = 0;
      int crop_h = 0;
      if (ExtractLuminance(crop_bitmap, &crop_lum, &crop_w, &crop_h)) {
        const auto crop_base =
            has_boost ? ApplyLightBoost(crop_lum, brightness_boost) : crop_lum;
        const auto crop_stretched = StretchContrast(crop_base);
        auto res3 =
            TryReadNormalAndMirrored(crop_stretched, crop_w, crop_h, options);
        if (res3.isValid()) {
          *out_format = ZXing::ToString(res3.format());
          *out_payload = SanitizeBarcodeBytes(res3.bytes(), res3.text());
          return true;
        }

        auto global_options = options;
        global_options.setBinarizer(ZXing::Binarizer::GlobalHistogram);
        auto res4 = TryReadNormalAndMirrored(
            crop_stretched, crop_w, crop_h, global_options);
        if (res4.isValid()) {
          *out_format = ZXing::ToString(res4.format());
          *out_payload = SanitizeBarcodeBytes(res4.bytes(), res4.text());
          return true;
        }

        const auto crop_sharpened =
            SharpenLuminance(crop_stretched, crop_w, crop_h);
        auto res5 =
            TryReadNormalAndMirrored(crop_sharpened, crop_w, crop_h, options);
        if (res5.isValid()) {
          *out_format = ZXing::ToString(res5.format());
          *out_payload = SanitizeBarcodeBytes(res5.bytes(), res5.text());
          return true;
        }

        auto res6 = TryReadNormalAndMirrored(
            crop_sharpened, crop_w, crop_h, global_options);
        if (res6.isValid()) {
          *out_format = ZXing::ToString(res6.format());
          *out_payload = SanitizeBarcodeBytes(res6.bytes(), res6.text());
          return true;
        }

        if (!has_boost && AverageLuminance(crop_lum) < 85.0) {
          const auto low_light_rescued =
              StretchContrast(ApplyLightBoost(crop_lum, 0.45));
          auto res7 = TryReadNormalAndMirrored(
              low_light_rescued, crop_w, crop_h, options);
          if (res7.isValid()) {
            *out_format = ZXing::ToString(res7.format());
            *out_payload = SanitizeBarcodeBytes(res7.bytes(), res7.text());
            return true;
          }
        }
      }
    }

    return true;
  } catch (const winrt::hresult_error& ex) {
    *out_error = WideToUtf8(std::wstring(ex.message().c_str()));
    if (out_error->empty()) {
      *out_error = "Error interno de imagen al leer código de barras.";
    }
    return false;
  } catch (const std::exception& ex) {
    *out_error = ex.what();
    return false;
  } catch (...) {
    *out_error = "Error inesperado leyendo código de barras.";
    return false;
  }
}
