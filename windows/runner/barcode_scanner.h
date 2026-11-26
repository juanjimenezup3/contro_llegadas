#ifndef RUNNER_BARCODE_SCANNER_H_
#define RUNNER_BARCODE_SCANNER_H_

#include <cstddef>
#include <cstdint>
#include <string>

// Decodes PDF417 / QR / Code128 barcodes from encoded image bytes (JPEG/PNG).
// Returns true on valid execution; if a barcode is found, |out_format| and
// |out_payload| are populated, otherwise |out_payload| is left empty.
bool DecodeBarcodeFromImageBytes(const uint8_t* data,
                                 size_t size,
                                 double brightness_boost,
                                 std::string* out_format,
                                 std::string* out_payload,
                                 std::string* out_error);

#endif  // RUNNER_BARCODE_SCANNER_H_
