// Webcams through Windows' own Media Foundation. It is loaded late, so the
// app also starts on editions without it.
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>

#include <mfapi.h>
#include <mferror.h>
#include <mfidl.h>
#include <mfreadwrite.h>

#include <algorithm>

#include "camera.h"

namespace {
template <class T>
void drop(T*& p) {
  if (p) p->Release();
  p = nullptr;
}

constexpr DWORD kVideo = DWORD(MF_SOURCE_READER_FIRST_VIDEO_STREAM);

struct Api {
  decltype(&MFStartup) startup = nullptr;
  decltype(&MFShutdown) shutdown = nullptr;
  decltype(&MFCreateAttributes) attributes = nullptr;
  decltype(&MFCreateMediaType) type = nullptr;
  decltype(&MFEnumDeviceSources) devices = nullptr;
  decltype(&MFCreateSourceReaderFromMediaSource) reader = nullptr;
};
Api api;

template <class T>
bool find(const wchar_t* library, const char* name, T& into) {
  const HMODULE from = LoadLibraryExW(library, nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32);
  if (from) into = reinterpret_cast<T>(reinterpret_cast<void*>(GetProcAddress(from, name)));
  return into != nullptr;
}

bool start() {
  CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  static const bool ready =
      find(L"mfplat.dll", "MFStartup", api.startup) &&
      find(L"mfplat.dll", "MFShutdown", api.shutdown) &&
      find(L"mfplat.dll", "MFCreateAttributes", api.attributes) &&
      find(L"mfplat.dll", "MFCreateMediaType", api.type) &&
      find(L"mf.dll", "MFEnumDeviceSources", api.devices) &&
      find(L"mfreadwrite.dll", "MFCreateSourceReaderFromMediaSource", api.reader);
  return ready && SUCCEEDED(api.startup(MF_VERSION, MFSTARTUP_LITE));
}

// Every webcam. [pick] gives back one of them.
UINT32 list(int which, IMFActivate** pick) {
  IMFAttributes* kind = nullptr;
  IMFActivate** all = nullptr;
  UINT32 count = 0;
  HRESULT hr = api.attributes(&kind, 1);
  if (SUCCEEDED(hr))
    hr = kind->SetGUID(MF_DEVSOURCE_ATTRIBUTE_SOURCE_TYPE,
                       MF_DEVSOURCE_ATTRIBUTE_SOURCE_TYPE_VIDCAP_GUID);
  if (SUCCEEDED(hr)) hr = api.devices(kind, &all, &count);
  if (FAILED(hr)) count = 0;
  for (UINT32 i = 0; i < count; i++) {
    if (pick && i == UINT32(which) % count) {
      *pick = all[i];
    } else {
      drop(all[i]);
    }
  }
  CoTaskMemFree(all);
  drop(kind);
  return count;
}

// The sharpest mode up to full HD that is still quick.
HRESULT choose(IMFSourceReader* reader) {
  IMFMediaType* best = nullptr;
  double top = -1;
  for (DWORD i = 0;; i++) {
    IMFMediaType* t = nullptr;
    if (FAILED(reader->GetNativeMediaType(kVideo, i, &t))) break;
    UINT32 w = 0, h = 0, n = 0, d = 1;
    MFGetAttributeSize(t, MF_MT_FRAME_SIZE, &w, &h);
    MFGetAttributeRatio(t, MF_MT_FRAME_RATE, &n, &d);
    const double rate = d ? double(n) / d : 0;
    const double value =
        w > 1920 || h > 1200 ? 0 : std::min(rate, 30.0) * 100000 + double(w) * h / 1000;
    if (value > top) {
      top = value;
      drop(best);
      best = t;
    } else {
      drop(t);
    }
  }
  if (!best) return E_FAIL;
  HRESULT hr = reader->SetCurrentMediaType(kVideo, nullptr, best);
  drop(best);
  IMFMediaType* wanted = nullptr;
  if (SUCCEEDED(hr)) hr = api.type(&wanted);
  if (SUCCEEDED(hr)) {
    wanted->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Video);
    wanted->SetGUID(MF_MT_SUBTYPE, MFVideoFormat_NV12);
    hr = reader->SetCurrentMediaType(kVideo, nullptr, wanted);
  }
  drop(wanted);
  return hr;
}

HRESULT measure(IMFSourceReader* reader, int& w, int& h, int& stride) {
  IMFMediaType* t = nullptr;
  HRESULT hr = reader->GetCurrentMediaType(kVideo, &t);
  UINT32 a = 0, b = 0, s = 0;
  if (SUCCEEDED(hr)) hr = MFGetAttributeSize(t, MF_MT_FRAME_SIZE, &a, &b);
  if (SUCCEEDED(hr)) {
    w = int(a);
    h = int(b);
    stride = SUCCEEDED(t->GetUINT32(MF_MT_DEFAULT_STRIDE, &s)) ? int(INT32(s)) : w;
  }
  drop(t);
  return hr;
}
}  // namespace

int playmaker_camera_count() {
  if (!start()) return 0;
  const int count = int(list(0, nullptr));
  api.shutdown();
  return count;
}

int playmaker_camera_run(Camera* c) {
  if (!start()) return -1;
  IMFActivate* device = nullptr;
  IMFMediaSource* source = nullptr;
  IMFAttributes* options = nullptr;
  IMFSourceReader* reader = nullptr;
  int result = list(c->which, &device) == 0 ? -1 : -2, w = 0, h = 0, stride = 0;
  HRESULT hr = device ? device->ActivateObject(IID_PPV_ARGS(&source)) : E_FAIL;
  // Windows' own setting for cameras in Privacy.
  if (hr == E_ACCESSDENIED) result = -3;
  if (SUCCEEDED(hr)) hr = api.attributes(&options, 2);
  if (SUCCEEDED(hr)) {
    options->SetUINT32(MF_SOURCE_READER_ENABLE_ADVANCED_VIDEO_PROCESSING, TRUE);
    hr = api.reader(source, options, &reader);
  }
  if (SUCCEEDED(hr)) hr = choose(reader);
  if (SUCCEEDED(hr)) hr = measure(reader, w, h, stride);
  while (SUCCEEDED(hr) && !c->stop) {
    DWORD flags = 0;
    LONGLONG at = 0;
    IMFSample* sample = nullptr;
    hr = reader->ReadSample(kVideo, 0, nullptr, &flags, &at, &sample);
    if (hr == E_ACCESSDENIED) result = -3;
    if (FAILED(hr) || (flags & (MF_SOURCE_READERF_ENDOFSTREAM | MF_SOURCE_READERF_ERROR))) {
      drop(sample);
      break;
    }
    if (flags & MF_SOURCE_READERF_CURRENTMEDIATYPECHANGED) measure(reader, w, h, stride);
    if (!sample) continue;
    IMFMediaBuffer* buffer = nullptr;
    BYTE* data = nullptr;
    DWORD length = 0;
    if (SUCCEEDED(sample->ConvertToContiguousBuffer(&buffer)) &&
        SUCCEEDED(buffer->Lock(&data, nullptr, &length))) {
      if (stride >= w && length >= DWORD(stride) * DWORD(h) * 3 / 2) {
        c->state = 1;
        c->look(data, w, h, stride, data + size_t(stride) * h, stride);
      }
      buffer->Unlock();
    }
    drop(buffer);
    drop(sample);
  }
  drop(reader);
  if (source) source->Shutdown();
  drop(source);
  drop(options);
  drop(device);
  api.shutdown();
  return c->stop ? 1 : result;
}
