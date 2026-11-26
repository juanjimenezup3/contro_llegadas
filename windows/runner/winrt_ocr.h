#ifndef RUNNER_WINRT_OCR_H_
#define RUNNER_WINRT_OCR_H_

#include <cstddef>
#include <cstdint>
#include <string>

// Executes Windows.Media.Ocr locally on encoded image bytes (JPEG/PNG/BMP).
// Returns true on success with UTF-8 recognized text in |out_text|.
bool RunWinRtOcrFromBytes(const uint8_t* data,
                          size_t size,
                          double brightness_boost,
                          std::string* out_text,
                          std::string* out_error);

#endif  // RUNNER_WINRT_OCR_H_
