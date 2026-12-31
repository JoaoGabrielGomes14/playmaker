// Media Foundation is part of Windows and brings its own H.264 encoder.
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>

#include <codecapi.h>
#include <mfapi.h>
#include <mferror.h>
#include <mfidl.h>
#include <mfreadwrite.h>

#include <cstdio>
#include <string>

#include "read.h"

namespace {
std::string error;

template <class T>
void drop(T*& p) {
  if (p) p->Release();
  p = nullptr;
}

struct Film {
  IMFSinkWriter* writer = nullptr;
  DWORD stream = 0;
  std::wstring path;
  int w = 0, h = 0, fps = 30;
  LONGLONG frame = 0;
};

bool failed(HRESULT hr, const char* what) {
  if (SUCCEEDED(hr)) return false;
  char code[24];
  snprintf(code, sizeof code, " (0x%08lx)", static_cast<unsigned long>(hr));
  error = std::string(what) + code;
  return true;
}

// Each call may arrive on another thread, and each needs COM.
void join() { CoInitializeEx(nullptr, COINIT_MULTITHREADED); }

IMFMediaType* video(const GUID& kind, int w, int h, int fps) {
  IMFMediaType* t = nullptr;
  if (FAILED(MFCreateMediaType(&t))) return nullptr;
  t->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Video);
  t->SetGUID(MF_MT_SUBTYPE, kind);
  t->SetUINT32(MF_MT_INTERLACE_MODE, MFVideoInterlace_Progressive);
  MFSetAttributeSize(t, MF_MT_FRAME_SIZE, UINT32(w), UINT32(h));
  MFSetAttributeRatio(t, MF_MT_FRAME_RATE, UINT32(fps), 1);
  MFSetAttributeRatio(t, MF_MT_PIXEL_ASPECT_RATIO, 1, 1);
  t->SetUINT32(MF_MT_VIDEO_PRIMARIES, MFVideoPrimaries_BT709);
  t->SetUINT32(MF_MT_TRANSFER_FUNCTION, MFVideoTransFunc_709);
  t->SetUINT32(MF_MT_YUV_MATRIX, MFVideoTransferMatrix_BT709);
  t->SetUINT32(MF_MT_VIDEO_NOMINAL_RANGE, MFNominalRange_16_235);
  return t;
}

void dispose(Film* f) {
  drop(f->writer);
  delete f;
  MFShutdown();
}
}  // namespace

const char* playmaker_video_error() { return error.c_str(); }

void playmaker_video_fail(const char* why) { error = why; }

void* playmaker_video_open(const char* path, int width, int height, int fps) {
  join();
  // Media Foundation is loaded late (see CMakeLists.txt). The N editions of
  // Windows lack it until the Media Feature Pack is added.
  if (!LoadLibraryExW(L"mfplat.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32) ||
      !LoadLibraryExW(L"mfreadwrite.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32)) {
    error = "Windows has no video features. Add the Media Feature Pack in Settings, Optional features";
    return nullptr;
  }
  if (failed(MFStartup(MF_VERSION, MFSTARTUP_LITE), "Windows has no media features installed"))
    return nullptr;
  auto* f = new Film;
  f->w = width;
  f->h = height;
  f->fps = fps;
  const int n = MultiByteToWideChar(CP_UTF8, 0, path, -1, nullptr, 0);
  f->path.resize(size_t(n));
  MultiByteToWideChar(CP_UTF8, 0, path, -1, &f->path[0], n);
  f->path.resize(size_t(n > 0 ? n - 1 : 0));

  IMFAttributes* options = nullptr;
  IMFMediaType *out = nullptr, *in = nullptr;
  HRESULT hr = MFCreateAttributes(&options, 2);
  if (SUCCEEDED(hr)) {
    options->SetGUID(MF_TRANSCODE_CONTAINERTYPE, MFTranscodeContainerType_MPEG4);
    // Frames come as fast as they are drawn, not in real time.
    options->SetUINT32(MF_SINK_WRITER_DISABLE_THROTTLING, TRUE);
    hr = MFCreateSinkWriterFromURL(f->path.c_str(), nullptr, options, &f->writer);
  }
  if (SUCCEEDED(hr)) {
    out = video(MFVideoFormat_H264, width, height, fps);
    in = video(MFVideoFormat_NV12, width, height, fps);
    if (!out || !in) hr = E_OUTOFMEMORY;
  }
  if (SUCCEEDED(hr)) {
    out->SetUINT32(MF_MT_AVG_BITRATE, 10000000);
    out->SetUINT32(MF_MT_MPEG2_PROFILE, eAVEncH264VProfile_High);
    in->SetUINT32(MF_MT_DEFAULT_STRIDE, UINT32(width));
    hr = f->writer->AddStream(out, &f->stream);
  }
  if (SUCCEEDED(hr)) hr = f->writer->SetInputMediaType(f->stream, in, nullptr);
  if (SUCCEEDED(hr)) hr = f->writer->BeginWriting();
  drop(out);
  drop(in);
  drop(options);
  if (failed(hr, "Windows could not start its video encoder")) {
    dispose(f);
    return nullptr;
  }
  return f;
}

int playmaker_video_add(void* film, const uint8_t* rgba) {
  join();
  auto* f = static_cast<Film*>(film);
  const DWORD size = DWORD(f->w) * DWORD(f->h) * 3 / 2;
  IMFMediaBuffer* buffer = nullptr;
  IMFSample* sample = nullptr;
  BYTE* data = nullptr;
  HRESULT hr = MFCreateMemoryBuffer(size, &buffer);
  if (SUCCEEDED(hr)) hr = buffer->Lock(&data, nullptr, nullptr);
  if (SUCCEEDED(hr)) {
    BYTE* chroma = data + size_t(f->w) * f->h;
    playmaker_yuv(rgba, f->w, f->h, data, f->w, chroma, chroma + 1, f->w, 2);
    buffer->Unlock();
    hr = buffer->SetCurrentLength(size);
  }
  if (SUCCEEDED(hr)) hr = MFCreateSample(&sample);
  if (SUCCEEDED(hr)) hr = sample->AddBuffer(buffer);
  if (SUCCEEDED(hr)) {
    const LONGLONG start = f->frame * 10000000 / f->fps;
    sample->SetSampleTime(start);
    sample->SetSampleDuration((f->frame + 1) * 10000000 / f->fps - start);
    hr = f->writer->WriteSample(f->stream, sample);
    f->frame++;
  }
  drop(sample);
  drop(buffer);
  return failed(hr, "The video encoder stopped") ? 0 : 1;
}

int playmaker_video_close(void* film, int keep) {
  join();
  auto* f = static_cast<Film*>(film);
  const std::wstring path = f->path;
  const bool ok = !keep || !failed(f->writer->Finalize(), "The video could not be finished");
  dispose(f);
  if (!keep || !ok) DeleteFileW(path.c_str());
  return ok ? 1 : 0;
}
