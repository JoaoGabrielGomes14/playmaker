// Writes RGBA frames to an H.264 MP4. Each platform uses its own encoder.
#pragma once
#include <stddef.h>
#include <stdint.h>
#if defined(_WIN32)
#define PLAYMAKER_API extern "C" __declspec(dllexport)
#else
#define PLAYMAKER_API extern "C" __attribute__((visibility("default")))
#endif
// All text is UTF-8. A null result or a zero return means the call failed and
// playmaker_video_error() says why.
PLAYMAKER_API void* playmaker_video_open(const char* path, int width, int height, int fps);
PLAYMAKER_API int playmaker_video_add(void* film, const uint8_t* rgba);
// Finishes the file, or drops it when keep is 0. Always frees the film.
PLAYMAKER_API int playmaker_video_close(void* film, int keep);
PLAYMAKER_API const char* playmaker_video_error();

// BT.709, limited range. Chroma goes out interleaved (step 2) or planar (step 1).
inline void playmaker_yuv(const uint8_t* rgba, int w, int h, uint8_t* luma, int stride,
                          uint8_t* u, uint8_t* v, int chroma, int step) {
  for (int y = 0; y < h; y++) {
    const uint8_t* p = rgba + size_t(y) * w * 4;
    uint8_t* out = luma + size_t(y) * stride;
    for (int x = 0; x < w; x++, p += 4)
      out[x] = uint8_t((47 * p[0] + 157 * p[1] + 16 * p[2] + 4224) >> 8);
  }
  for (int y = 0; y < h / 2; y++) {
    const uint8_t* p = rgba + size_t(y) * 2 * w * 4;
    const uint8_t* q = p + size_t(w) * 4;
    uint8_t* a = u + size_t(y) * chroma;
    uint8_t* b = v + size_t(y) * chroma;
    for (int x = 0; x < w / 2; x++, p += 8, q += 8) {
      const int r = p[0] + p[4] + q[0] + q[4], g = p[1] + p[5] + q[1] + q[5],
                l = p[2] + p[6] + q[2] + q[6];
      a[x * step] = uint8_t((-26 * r - 86 * g + 112 * l + 131584) >> 10);
      b[x * step] = uint8_t((112 * r - 102 * g - 10 * l + 131584) >> 10);
    }
  }
}
