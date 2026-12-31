// GStreamer comes with every Fedora desktop and brings the decoders that are
// installed there. It is loaded late, so the app also starts without it. Only
// calls and layouts that are fixed for all of GStreamer 1.x are used.
#include <dlfcn.h>

#include <string>
#include <vector>

#include "read.h"

namespace {
struct Error {
  uint32_t domain;
  int code;
  char* message;
};

// The beginning of a GstBuffer, up to the time of the picture.
struct Buffer {
  size_t type;
  int count, lock;
  unsigned flags;
  void* calls[3];
  unsigned number;
  void* pointer;
  void* pool;
  uint64_t time;
};
static_assert(sizeof(void*) != 8 || offsetof(Buffer, time) == 72, "GstBuffer");

struct Api {
  int (*init)(int*, char***, Error**);
  void* (*launch)(const char*, Error**);
  void* (*byName)(void*, const char*);
  int (*setState)(void*, int);
  int (*getState)(void*, int*, int*, uint64_t);
  int (*seek)(void*, int, int, int64_t);
  int (*duration)(void*, int, int64_t*);
  void* (*bus)(void*);
  void* (*pop)(void*, uint64_t, int);
  void (*parse)(void*, Error**, char**);
  void (*unref)(void*);
  void (*drop)(void*);
  void* (*buffer)(void*);
  void* (*segment)(void*);
  uint64_t (*stream)(void*, int, uint64_t);
  size_t (*size)(void*);
  size_t (*extract)(void*, size_t, void*, size_t);
  void* (*pull)(void*, uint64_t);
  int (*ended)(void*);
  void (*set)(void*, const char*, ...);
  void (*freeError)(Error*);
  bool ready = false;
};
Api api;

template <class T>
bool find(void* from, const char* name, T& into) {
  into = reinterpret_cast<T>(dlsym(from, name));
  return into != nullptr;
}

bool load() {
  if (api.ready) return true;
  void* g = dlopen("libgstreamer-1.0.so.0", RTLD_NOW | RTLD_LOCAL);
  void* a = dlopen("libgstapp-1.0.so.0", RTLD_NOW | RTLD_LOCAL);
  void* o = dlopen("libgobject-2.0.so.0", RTLD_NOW | RTLD_LOCAL);
  void* b = dlopen("libglib-2.0.so.0", RTLD_NOW | RTLD_LOCAL);
  if (!g || !a || !o || !b) return false;
  api.ready =
      find(g, "gst_init_check", api.init) && find(g, "gst_parse_launch", api.launch) &&
      find(g, "gst_bin_get_by_name", api.byName) &&
      find(g, "gst_element_set_state", api.setState) &&
      find(g, "gst_element_get_state", api.getState) &&
      find(g, "gst_element_seek_simple", api.seek) &&
      find(g, "gst_element_query_duration", api.duration) &&
      find(g, "gst_element_get_bus", api.bus) &&
      find(g, "gst_bus_timed_pop_filtered", api.pop) &&
      find(g, "gst_message_parse_error", api.parse) && find(g, "gst_object_unref", api.unref) &&
      find(g, "gst_mini_object_unref", api.drop) &&
      find(g, "gst_sample_get_segment", api.segment) &&
      find(g, "gst_segment_to_stream_time", api.stream) &&
      find(g, "gst_sample_get_buffer", api.buffer) && find(g, "gst_buffer_get_size", api.size) &&
      find(g, "gst_buffer_extract", api.extract) &&
      find(a, "gst_app_sink_try_pull_sample", api.pull) &&
      find(a, "gst_app_sink_is_eos", api.ended) && find(o, "g_object_set", api.set) &&
      find(b, "g_error_free", api.freeError) && api.init(nullptr, nullptr, nullptr);
  return api.ready;
}

constexpr int kNull = 1, kPaused = 3, kPlaying = 4, kFailure = 0, kTime = 3, kErrorMessage = 2;
constexpr uint64_t kSecond = 1000000000;

struct Clip {
  void *pipe = nullptr, *sink = nullptr, *bus = nullptr;
  double from = 0, to = 0, length = 0, last = -1;
  std::vector<uint8_t> picture;
};

// What GStreamer says went wrong, or a plain sentence.
bool complain(Clip* c, uint64_t wait) {
  void* m = api.pop(c->bus, wait, kErrorMessage);
  if (!m) return false;
  Error* e = nullptr;
  api.parse(m, &e, nullptr);
  playmaker_video_fail(e ? e->message : "This video cannot be read.");
  if (e) api.freeError(e);
  api.drop(m);
  return true;
}
}  // namespace

void* playmaker_read_open(const char* path, int side, double from, double seconds) {
  if (!load()) {
    playmaker_video_fail("GStreamer is missing on this computer.");
    return nullptr;
  }
  const std::string n = std::to_string(side);
  // Upright and with square pixels.
  const std::string text =
      "filesrc name=src ! decodebin ! videoconvert ! videoflip video-direction=auto ! "
      "videoscale method=bilinear ! "
      "video/x-raw,format=I420,width=[2," + n + "],height=[2," + n +
      "],pixel-aspect-ratio=1/1 ! jpegenc quality=82 ! "
      "appsink name=out sync=false max-buffers=4";
  Error* e = nullptr;
  auto* c = new Clip;
  c->pipe = api.launch(text.c_str(), &e);
  if (e || !c->pipe) {
    playmaker_video_fail(e ? e->message : "GStreamer could not start.");
    if (e) api.freeError(e);
    if (c->pipe) api.unref(c->pipe);
    delete c;
    return nullptr;
  }
  void* source = api.byName(c->pipe, "src");
  api.set(source, "location", path, nullptr);
  api.unref(source);
  c->sink = api.byName(c->pipe, "out");
  c->bus = api.bus(c->pipe);
  c->from = from;
  c->to = from + seconds;
  int state = 0;
  const bool bad = api.setState(c->pipe, kPaused) == kFailure ||
                   api.getState(c->pipe, &state, nullptr, 20 * kSecond) == kFailure ||
                   state < kPaused;
  if (bad) {
    if (!complain(c, 0)) playmaker_video_fail("This video cannot be read.");
    playmaker_read_close(c);
    return nullptr;
  }
  int64_t all = 0;
  if (api.duration(c->pipe, kTime, &all) && all > 0) c->length = double(all) / kSecond;
  // Flushing and exact.
  if (from > 0) api.seek(c->pipe, kTime, 1 | 2, int64_t(from * kSecond));
  api.setState(c->pipe, kPlaying);
  return c;
}

double playmaker_read_length(void* clip) { return static_cast<Clip*>(clip)->length; }

int playmaker_read_next(void* clip, const uint8_t** jpeg, int* size, double* time) {
  auto* c = static_cast<Clip*>(clip);
  while (true) {
    void* sample = api.pull(c->sink, 20 * kSecond);
    if (!sample) {
      if (complain(c, 0)) return -1;
      if (api.ended(c->sink)) return 0;
      playmaker_video_fail("The video stopped.");
      return -1;
    }
    void* buffer = api.buffer(sample);
    // Encoders shift their times. The segment knows by how much.
    const uint64_t raw = static_cast<Buffer*>(buffer)->time;
    const uint64_t at = api.stream(api.segment(sample), kTime, raw);
    *time = double(at == UINT64_MAX ? raw : at) / kSecond - c->from;
    // More than 60 a second are not needed.
    if (c->last >= 0 && *time - c->last < 1 / 61.0) {
      api.drop(sample);
      continue;
    }
    c->last = *time;
    c->picture.resize(api.size(buffer));
    api.extract(buffer, 0, c->picture.data(), c->picture.size());
    api.drop(sample);
    *jpeg = c->picture.data();
    *size = int(c->picture.size());
    return *time > c->to - c->from ? 0 : 1;
  }
}

void playmaker_read_close(void* clip) {
  auto* c = static_cast<Clip*>(clip);
  api.setState(c->pipe, kNull);
  if (c->sink) api.unref(c->sink);
  if (c->bus) api.unref(c->bus);
  api.unref(c->pipe);
  delete c;
}
