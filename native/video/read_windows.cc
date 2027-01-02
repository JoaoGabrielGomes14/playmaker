// Media Foundation reads whatever Windows can play. Windows Imaging makes the JPEGs.
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>

#include <mfapi.h>
#include <mferror.h>
#include <mfidl.h>
#include <mfreadwrite.h>
#include <wincodec.h>

#include <algorithm>
#include <cstdio>
#include <string>
#include <vector>

#include "read.h"

namespace {
template <class T>
void drop(T*& p) {
  if (p) p->Release();
  p = nullptr;
}

struct Clip {
  IMFSourceReader* reader = nullptr;
  IWICImagingFactory* images = nullptr;
  double from = 0, seconds = 0, length = 0, last = -1;
  int side = 0, w = 0, h = 0, stride = 0, turn = 0;
  // All the rows in memory, and where the picture begins in them.
  int rows = 0, left = 0, top = 0;
  std::vector<uint8_t> pixels, picture;
};

constexpr DWORD kVideo = DWORD(MF_SOURCE_READER_FIRST_VIDEO_STREAM);

bool failed(HRESULT hr, const char* what) {
  if (SUCCEEDED(hr)) return false;
  char text[200];
  snprintf(text, sizeof text, "%s (0x%08lx)", what, static_cast<unsigned long>(hr));
  playmaker_video_fail(text);
  return true;
}

// The size and layout of the pictures, which may change on the way.
HRESULT measure(Clip* c) {
  IMFMediaType* t = nullptr;
  HRESULT hr = c->reader->GetCurrentMediaType(kVideo, &t);
  UINT32 w = 0, h = 0;
  if (SUCCEEDED(hr)) hr = MFGetAttributeSize(t, MF_MT_FRAME_SIZE, &w, &h);
  if (SUCCEEDED(hr)) {
    c->w = int(w);
    c->h = int(h);
    UINT32 stride = 0;
    c->stride = SUCCEEDED(t->GetUINT32(MF_MT_DEFAULT_STRIDE, &stride)) ? int(INT32(stride))
                                                                       : int(w) * 4;
    c->rows = int(h);
    c->left = c->top = 0;
    // Full HD is stored in 1088 rows. The last eight are not part of the
    // picture, and would be a green line below it.
    MFVideoArea area = {};
    if (SUCCEEDED(t->GetBlob(MF_MT_MINIMUM_DISPLAY_APERTURE, reinterpret_cast<UINT8*>(&area),
                             sizeof area, nullptr)) &&
        area.Area.cx > 0 && area.Area.cy > 0 && area.OffsetX.value >= 0 &&
        area.OffsetY.value >= 0 && area.OffsetX.value + area.Area.cx <= LONG(w) &&
        area.OffsetY.value + area.Area.cy <= LONG(h)) {
      c->left = area.OffsetX.value;
      c->top = area.OffsetY.value;
      c->w = int(area.Area.cx);
      c->h = int(area.Area.cy);
    }
  }
  drop(t);
  return hr;
}

// Halves until it fits, by averaging, and turns it upright.
void shape(Clip* c, const uint8_t* data, int stride, int& w, int& h) {
  const int most = std::max(c->w, c->h), step = std::max(1, (most + c->side - 1) / c->side);
  const int a = c->w / step, b = c->h / step;
  const bool side = c->turn == 90 || c->turn == 270;
  w = side ? b : a;
  h = side ? a : b;
  c->pixels.resize(size_t(w) * h * 3);
  for (int y = 0; y < b; y++) {
    for (int x = 0; x < a; x++) {
      int sum[3] = {0, 0, 0};
      for (int j = 0; j < step; j++) {
        const uint8_t* p = data + ptrdiff_t(y * step + j) * stride + size_t(x) * step * 4;
        for (int i = 0; i < step; i++, p += 4)
          for (int k = 0; k < 3; k++) sum[k] += p[k];
      }
      int u = x, v = y;
      if (c->turn == 90) u = b - 1 - y, v = x;
      if (c->turn == 180) u = a - 1 - x, v = b - 1 - y;
      if (c->turn == 270) u = y, v = a - 1 - x;
      uint8_t* out = &c->pixels[(size_t(v) * w + u) * 3];
      for (int k = 0; k < 3; k++) out[k] = uint8_t(sum[k] / (step * step));
    }
  }
}

HRESULT encode(Clip* c, int w, int h) {
  IStream* stream = nullptr;
  IWICBitmapEncoder* encoder = nullptr;
  IWICBitmapFrameEncode* frame = nullptr;
  IPropertyBag2* options = nullptr;
  HRESULT hr = CreateStreamOnHGlobal(nullptr, TRUE, &stream);
  if (SUCCEEDED(hr)) hr = c->images->CreateEncoder(GUID_ContainerFormatJpeg, nullptr, &encoder);
  if (SUCCEEDED(hr)) hr = encoder->Initialize(stream, WICBitmapEncoderNoCache);
  if (SUCCEEDED(hr)) hr = encoder->CreateNewFrame(&frame, &options);
  if (SUCCEEDED(hr)) {
    PROPBAG2 name = {};
    wchar_t key[] = L"ImageQuality";
    name.pstrName = key;
    VARIANT value;
    VariantInit(&value);
    value.vt = VT_R4;
    value.fltVal = 0.82f;
    options->Write(1, &name, &value);
    hr = frame->Initialize(options);
  }
  WICPixelFormatGUID format = GUID_WICPixelFormat24bppBGR;
  if (SUCCEEDED(hr)) hr = frame->SetSize(UINT(w), UINT(h));
  if (SUCCEEDED(hr)) hr = frame->SetPixelFormat(&format);
  if (SUCCEEDED(hr))
    hr = frame->WritePixels(UINT(h), UINT(w) * 3, UINT(c->pixels.size()), c->pixels.data());
  if (SUCCEEDED(hr)) hr = frame->Commit();
  if (SUCCEEDED(hr)) hr = encoder->Commit();
  STATSTG info = {};
  if (SUCCEEDED(hr)) hr = stream->Stat(&info, STATFLAG_NONAME);
  if (SUCCEEDED(hr)) {
    c->picture.resize(size_t(info.cbSize.QuadPart));
    LARGE_INTEGER start = {};
    ULONG got = 0;
    stream->Seek(start, STREAM_SEEK_SET, nullptr);
    hr = stream->Read(c->picture.data(), ULONG(c->picture.size()), &got);
  }
  drop(options);
  drop(frame);
  drop(encoder);
  drop(stream);
  return hr;
}
}  // namespace

void* playmaker_read_open(const char* path, int side, double from, double seconds) {
  CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  if (!LoadLibraryExW(L"mfplat.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32) ||
      !LoadLibraryExW(L"mfreadwrite.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32)) {
    playmaker_video_fail("Windows has no video features. Add the Media Feature Pack in Settings, Optional features");
    return nullptr;
  }
  if (failed(MFStartup(MF_VERSION, MFSTARTUP_LITE), "Windows has no media features installed"))
    return nullptr;
  auto* c = new Clip;
  c->from = from;
  c->seconds = seconds;
  c->side = side;
  const int n = MultiByteToWideChar(CP_UTF8, 0, path, -1, nullptr, 0);
  std::wstring name(size_t(std::max(n, 1)), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, path, -1, &name[0], n);

  IMFAttributes* options = nullptr;
  IMFMediaType *native = nullptr, *wanted = nullptr;
  HRESULT hr = CoCreateInstance(CLSID_WICImagingFactory, nullptr, CLSCTX_INPROC_SERVER,
                                IID_PPV_ARGS(&c->images));
  if (SUCCEEDED(hr)) hr = MFCreateAttributes(&options, 1);
  if (SUCCEEDED(hr)) {
    // Any format of the decoder becomes plain pixels.
    options->SetUINT32(MF_SOURCE_READER_ENABLE_VIDEO_PROCESSING, TRUE);
    hr = MFCreateSourceReaderFromURL(name.c_str(), options, &c->reader);
  }
  if (SUCCEEDED(hr)) {
    c->reader->SetStreamSelection(DWORD(MF_SOURCE_READER_ALL_STREAMS), FALSE);
    hr = c->reader->SetStreamSelection(kVideo, TRUE);
  }
  if (SUCCEEDED(hr)) hr = c->reader->GetNativeMediaType(kVideo, 0, &native);
  if (SUCCEEDED(hr)) {
    // How far it has to be turned counter-clockwise, as phones write it.
    UINT32 turn = 0;
    if (SUCCEEDED(native->GetUINT32(MF_MT_VIDEO_ROTATION, &turn))) c->turn = int(360 - turn) % 360;
    hr = MFCreateMediaType(&wanted);
  }
  if (SUCCEEDED(hr)) {
    wanted->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Video);
    wanted->SetGUID(MF_MT_SUBTYPE, MFVideoFormat_RGB32);
    hr = c->reader->SetCurrentMediaType(kVideo, nullptr, wanted);
  }
  if (SUCCEEDED(hr)) hr = measure(c);
  if (SUCCEEDED(hr)) {
    PROPVARIANT all;
    PropVariantInit(&all);
    if (SUCCEEDED(c->reader->GetPresentationAttribute(DWORD(MF_SOURCE_READER_MEDIASOURCE),
                                                      MF_PD_DURATION, &all)) &&
        all.vt == VT_UI8)
      c->length = double(all.uhVal.QuadPart) / 1e7;
    PropVariantClear(&all);
    if (from > 0) {
      PROPVARIANT to;
      PropVariantInit(&to);
      to.vt = VT_I8;
      to.hVal.QuadPart = LONGLONG(from * 1e7);
      hr = c->reader->SetCurrentPosition(GUID_NULL, to);
    }
  }
  drop(wanted);
  drop(native);
  drop(options);
  if (failed(hr, "Windows cannot read this video")) {
    playmaker_read_close(c);
    return nullptr;
  }
  return c;
}

double playmaker_read_length(void* clip) { return static_cast<Clip*>(clip)->length; }

int playmaker_read_next(void* clip, const uint8_t** jpeg, int* size, double* time) {
  CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  auto* c = static_cast<Clip*>(clip);
  while (true) {
    DWORD flags = 0;
    LONGLONG at = 0;
    IMFSample* sample = nullptr;
    HRESULT hr = c->reader->ReadSample(kVideo, 0, nullptr, &flags, &at, &sample);
    if (failed(hr, "The video stopped")) return -1;
    if (flags & MF_SOURCE_READERF_ENDOFSTREAM) {
      drop(sample);
      return 0;
    }
    if (flags & MF_SOURCE_READERF_CURRENTMEDIATYPECHANGED) measure(c);
    if (!sample) continue;
    const double t = double(at) / 1e7 - c->from;
    if (t > c->seconds) {
      drop(sample);
      return 0;
    }
    // Seeking lands on the key picture before. More than 60 a second are not needed.
    if (t < -0.001 || (c->last >= 0 && t - c->last < 1 / 61.0)) {
      drop(sample);
      continue;
    }
    IMFMediaBuffer* buffer = nullptr;
    BYTE* data = nullptr;
    DWORD length = 0;
    int w = 0, h = 0;
    hr = sample->ConvertToContiguousBuffer(&buffer);
    if (SUCCEEDED(hr)) hr = buffer->Lock(&data, nullptr, &length);
    if (SUCCEEDED(hr)) {
      if (length < DWORD(abs(c->stride)) * DWORD(c->rows)) {
        hr = E_UNEXPECTED;
      } else {
        // A negative stride begins with the last line.
        const uint8_t* first = c->stride < 0 ? data + size_t(-c->stride) * (c->rows - 1) : data;
        first += ptrdiff_t(c->top) * c->stride + ptrdiff_t(c->left) * 4;
        shape(c, first, c->stride, w, h);
      }
      buffer->Unlock();
    }
    drop(buffer);
    drop(sample);
    if (SUCCEEDED(hr)) hr = encode(c, w, h);
    if (failed(hr, "A picture of the video could not be kept")) return -1;
    c->last = t;
    *jpeg = c->picture.data();
    *size = int(c->picture.size());
    *time = t;
    return 1;
  }
}

void playmaker_read_close(void* clip) {
  auto* c = static_cast<Clip*>(clip);
  drop(c->reader);
  drop(c->images);
  delete c;
  MFShutdown();
}
