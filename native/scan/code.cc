#include <algorithm>
#include <vector>

#include "qrcodegen/qrcodegen.h"
#include "scan.h"
#include "zxing/ReadBarcode.h"

int playmaker_code_make(const uint8_t* data, int size, int level, int version, uint8_t* out) {
  if (size < 1 || size > 2953 || level < 0 || level > 3 || version < 1 || version > 40) return 0;
  std::vector<uint8_t> work(qrcodegen_BUFFER_LEN_MAX), code(qrcodegen_BUFFER_LEN_MAX);
  // The level stays as asked, so every code of a transfer has the same size.
  std::vector<uint8_t> bits(qrcodegen_calcSegmentBufferSize(qrcodegen_Mode_BYTE, size_t(size)) + 1);
  const auto part = qrcodegen_makeBytes(data, size_t(size), bits.data());
  if (!qrcodegen_encodeSegmentsAdvanced(&part, 1, static_cast<qrcodegen_Ecc>(level), version, 40,
                                        qrcodegen_Mask_AUTO, false, work.data(), code.data()))
    return 0;
  const int side = qrcodegen_getSize(code.data());
  for (int y = 0; y < side; y++)
    for (int x = 0; x < side; x++) *out++ = qrcodegen_getModule(code.data(), x, y) ? 1 : 0;
  return side;
}

int playmaker_code_read(const uint8_t* grey, int width, int height, int stride, uint8_t* out,
                        int room) {
  if (width < 21 || height < 21 || stride < width) return 0;
  try {
    static const auto options = ZXing::ReaderOptions()
                                    .formats(ZXing::BarcodeFormat::QRCodeModel2)
                                    .tryHarder(true)
                                    .tryInvert(false)
                                    .tryDownscale(true)
                                    .maxNumberOfSymbols(1);
    const ZXing::ImageView view(grey, width, height, ZXing::ImageFormat::Lum, stride);
    for (const auto& code : ZXing::ReadBarcodes(view, options)) {
      const auto& bytes = code.bytes();
      if (!code.isValid() || bytes.empty() || int(bytes.size()) > room) continue;
      std::copy(bytes.begin(), bytes.end(), out);
      return int(bytes.size());
    }
  } catch (...) {
    // A picture that cannot be read is no code.
  }
  return 0;
}
