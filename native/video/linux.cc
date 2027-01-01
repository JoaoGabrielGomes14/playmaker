// Fedora's OpenH264 is Cisco's own binary, which Cisco licenses for everyone. It is
// loaded from the system, never shipped with the app. The MP4 container is written here.
#include "read.h"

#include <dlfcn.h>
#include <unistd.h>

#include <cstdio>
#include <cstring>
#include <memory>
#include <string>
#include <vector>

#include "wels/codec_api.h"

namespace {
std::string error;
using Create = int (*)(ISVCEncoder**);
using Destroy = void (*)(ISVCEncoder*);

struct Sample {
  uint32_t size;
  bool key;
};

struct Film {
  void* library = nullptr;
  Destroy destroy = nullptr;
  ISVCEncoder* encoder = nullptr;
  std::string path;
  int w = 0, h = 0, fps = 30;
  std::vector<uint8_t> yuv, data, sps, pps;
  std::vector<Sample> samples;
  ~Film() {
    if (encoder) {
      encoder->Uninitialize();
      destroy(encoder);
    }
    if (library) dlclose(library);
  }
};

// Nested MP4 boxes, big endian, with sizes filled in when a box closes.
struct Boxes {
  std::vector<uint8_t> out;
  std::vector<size_t> open;
  Boxes& u8(uint32_t v) {
    out.push_back(uint8_t(v));
    return *this;
  }
  Boxes& u16(uint32_t v) { return u8(v >> 8).u8(v); }
  Boxes& u32(uint32_t v) { return u16(v >> 16).u16(v); }
  Boxes& zero(int n) {
    out.insert(out.end(), n, 0);
    return *this;
  }
  Boxes& text(const char* s) {
    while (*s) u8(uint8_t(*s++));
    return *this;
  }
  Boxes& raw(const std::vector<uint8_t>& v) {
    out.insert(out.end(), v.begin(), v.end());
    return *this;
  }
  Boxes& begin(const char* kind) {
    open.push_back(out.size());
    return u32(0).text(kind);
  }
  Boxes& end() {
    const size_t at = open.back(), n = out.size() - at;
    open.pop_back();
    for (int i = 0; i < 4; i++) out[at + i] = uint8_t(n >> (24 - 8 * i));
    return *this;
  }
  Boxes& matrix() {
    return u32(0x10000).zero(12).u32(0x10000).zero(12).u32(0x40000000);
  }
};

bool finish(const Film& f) {
  // 90000 ticks a second divide evenly by the usual frame rates.
  const uint32_t step = 90000 / f.fps, count = uint32_t(f.samples.size()), length = step * count;
  Boxes b;
  b.begin("ftyp").text("isom").u32(512).text("isomiso2avc1mp41").end();
  b.begin("moov");
  b.begin("mvhd").zero(12).u32(90000).u32(length).u32(0x10000).u16(0x100).zero(10).matrix();
  b.zero(24).u32(2).end();
  b.begin("trak");
  b.begin("tkhd").u32(3).zero(8).u32(1).zero(4).u32(length).zero(16).matrix();
  b.u32(uint32_t(f.w) << 16).u32(uint32_t(f.h) << 16).end();
  b.begin("mdia");
  b.begin("mdhd").zero(12).u32(90000).u32(length).u16(0x55c4).u16(0).end();
  b.begin("hdlr").zero(8).text("vide").zero(12).text("Video").u8(0).end();
  b.begin("minf");
  b.begin("vmhd").u32(1).zero(8).end();
  b.begin("dinf").begin("dref").u32(0).u32(1).begin("url ").u32(1).end().end().end();
  b.begin("stbl");
  b.begin("stsd").u32(0).u32(1);
  b.begin("avc1").zero(6).u16(1).zero(16).u16(f.w).u16(f.h).u32(0x480000).u32(0x480000);
  b.u32(0).u16(1).zero(32).u16(24).u16(0xffff);
  b.begin("avcC").u8(1).u8(f.sps[1]).u8(f.sps[2]).u8(f.sps[3]).u8(0xff).u8(0xe1);
  b.u16(uint32_t(f.sps.size())).raw(f.sps).u8(1).u16(uint32_t(f.pps.size())).raw(f.pps);
  if (f.sps[1] == 100) b.u8(0xfd).u8(0xf8).u8(0xf8).u8(0);
  b.end();
  b.begin("colr").text("nclx").u16(1).u16(1).u16(1).u8(0).end();
  b.end().end();
  b.begin("stts").u32(0).u32(1).u32(count).u32(step).end();
  b.begin("stss").u32(0);
  const size_t keys = b.out.size();
  b.u32(0);
  uint32_t n = 0;
  for (uint32_t i = 0; i < count; i++)
    if (f.samples[i].key) b.u32(i + 1), n++;
  for (int i = 0; i < 4; i++) b.out[keys + i] = uint8_t(n >> (24 - 8 * i));
  b.end();
  b.begin("stsc").u32(0).u32(1).u32(1).u32(count).u32(1).end();
  b.begin("stsz").u32(0).u32(0).u32(count);
  for (const auto& s : f.samples) b.u32(s.size);
  b.end();
  b.begin("stco").u32(0).u32(1);
  const size_t offset = b.out.size();
  b.u32(0).end();
  b.end().end().end().end().end();
  // The index comes first, so a chat app can start playing before the end arrives.
  const uint32_t start = uint32_t(b.out.size()) + 8;
  for (int i = 0; i < 4; i++) b.out[offset + i] = uint8_t(start >> (24 - 8 * i));
  b.u32(uint32_t(f.data.size()) + 8).text("mdat");

  FILE* file = fopen(f.path.c_str(), "wb");
  if (!file) {
    error = std::string("Could not write the video: ") + strerror(errno);
    return false;
  }
  bool ok = fwrite(b.out.data(), 1, b.out.size(), file) == b.out.size() &&
            fwrite(f.data.data(), 1, f.data.size(), file) == f.data.size();
  ok = fflush(file) == 0 && ok;
  ok = fclose(file) == 0 && ok;
  if (!ok) {
    error = "The disk is full.";
    unlink(f.path.c_str());
  }
  return ok;
}
}  // namespace

const char* playmaker_video_error() { return error.c_str(); }

void playmaker_video_fail(const char* why) { error = why; }

void* playmaker_video_open(const char* path, int width, int height, int fps) {
  auto f = std::make_unique<Film>();
  f->path = path;
  f->w = width;
  f->h = height;
  f->fps = fps;
  f->library = dlopen("libopenh264.so.8", RTLD_NOW | RTLD_LOCAL);
  if (!f->library) {
    error = "The openh264 package is missing.";
    return nullptr;
  }
  const auto create = reinterpret_cast<Create>(dlsym(f->library, "WelsCreateSVCEncoder"));
  f->destroy = reinterpret_cast<Destroy>(dlsym(f->library, "WelsDestroySVCEncoder"));
  // Fedora's empty stand-in, noopenh264, has the functions but makes nothing.
  if (!create || !f->destroy || create(&f->encoder) != 0 || !f->encoder) {
    f->encoder = nullptr;
    error = "The openh264 package is only a placeholder. Install the real one.";
    return nullptr;
  }
  int quiet = WELS_LOG_QUIET;
  f->encoder->SetOption(ENCODER_OPTION_TRACE_LEVEL, &quiet);
  SEncParamExt p;
  memset(&p, 0, sizeof p);
  f->encoder->GetDefaultParams(&p);
  p.iUsageType = CAMERA_VIDEO_REAL_TIME;
  p.iPicWidth = width;
  p.iPicHeight = height;
  p.fMaxFrameRate = float(fps);
  // A constant, high quality. Court lines must not blur when much is moving.
  p.iRCMode = RC_OFF_MODE;
  p.iTargetBitrate = 12000000;
  p.iMaxBitrate = UNSPECIFIED_BIT_RATE;
  p.iTemporalLayerNum = 1;
  p.iSpatialLayerNum = 1;
  p.iComplexityMode = MEDIUM_COMPLEXITY;
  p.uiIntraPeriod = unsigned(fps * 2);
  p.eSpsPpsIdStrategy = CONSTANT_ID;
  p.iEntropyCodingModeFlag = 1;
  p.bEnableFrameSkip = false;
  p.bEnableDenoise = false;
  p.bEnableBackgroundDetection = false;
  p.bEnableAdaptiveQuant = false;
  p.bEnableSceneChangeDetect = false;
  p.iMultipleThreadIdc = 4;
  auto& layer = p.sSpatialLayers[0];
  layer.iVideoWidth = width;
  layer.iVideoHeight = height;
  layer.fFrameRate = float(fps);
  layer.iSpatialBitrate = p.iTargetBitrate;
  layer.iMaxSpatialBitrate = UNSPECIFIED_BIT_RATE;
  layer.uiProfileIdc = PRO_HIGH;
  layer.iDLayerQp = 21;
  layer.sSliceArgument.uiSliceMode = SM_FIXEDSLCNUM_SLICE;
  layer.sSliceArgument.uiSliceNum = 4;
  layer.bVideoSignalTypePresent = true;
  layer.uiVideoFormat = 5;
  layer.bFullRange = false;
  layer.bColorDescriptionPresent = true;
  layer.uiColorPrimaries = layer.uiTransferCharacteristics = layer.uiColorMatrix = 1;
  if (f->encoder->InitializeExt(&p) != cmResultSuccess) {
    error = "The video encoder refused this size.";
    return nullptr;
  }
  int format = videoFormatI420;
  f->encoder->SetOption(ENCODER_OPTION_DATAFORMAT, &format);
  f->yuv.resize(size_t(width) * height * 3 / 2);
  return f.release();
}

int playmaker_video_add(void* film, const uint8_t* rgba) {
  auto* f = static_cast<Film*>(film);
  const int w = f->w, h = f->h;
  uint8_t* y = f->yuv.data();
  uint8_t* u = y + size_t(w) * h;
  uint8_t* v = u + size_t(w) * h / 4;
  playmaker_yuv(rgba, w, h, y, w, u, v, w / 2, 1);
  SSourcePicture in;
  memset(&in, 0, sizeof in);
  in.iColorFormat = videoFormatI420;
  in.iPicWidth = w;
  in.iPicHeight = h;
  in.iStride[0] = w;
  in.iStride[1] = in.iStride[2] = w / 2;
  in.pData[0] = y;
  in.pData[1] = u;
  in.pData[2] = v;
  in.uiTimeStamp = (long long)(f->samples.size()) * 1000 / f->fps;
  SFrameBSInfo out;
  memset(&out, 0, sizeof out);
  if (f->encoder->EncodeFrame(&in, &out) != cmResultSuccess ||
      out.eFrameType == videoFrameTypeInvalid || out.eFrameType == videoFrameTypeSkip) {
    error = "The video encoder stopped.";
    return 0;
  }
  const size_t before = f->data.size();
  for (int i = 0; i < out.iLayerNum; i++) {
    const uint8_t* nal = out.sLayerInfo[i].pBsBuf;
    for (int k = 0; k < out.sLayerInfo[i].iNalCount; k++) {
      const int size = out.sLayerInfo[i].pNalLengthInByte[k];
      const int skip = nal[2] == 1 ? 3 : 4;
      const uint8_t *from = nal + skip, *to = nal + size;
      nal += size;
      const int kind = from[0] & 31;
      if (kind == 7) {
        f->sps.assign(from, to);
      } else if (kind == 8) {
        f->pps.assign(from, to);
      } else {
        const uint32_t n = uint32_t(to - from);
        for (int s = 24; s >= 0; s -= 8) f->data.push_back(uint8_t(n >> s));
        f->data.insert(f->data.end(), from, to);
      }
    }
  }
  f->samples.push_back({uint32_t(f->data.size() - before), out.eFrameType == videoFrameTypeIDR});
  return 1;
}

int playmaker_video_close(void* film, int keep) {
  const std::unique_ptr<Film> f(static_cast<Film*>(film));
  if (!keep) return 1;
  if (f->samples.empty() || f->sps.size() < 4 || f->pps.empty()) {
    error = "The video is empty.";
    return 0;
  }
  return finish(*f) ? 1 : 0;
}
