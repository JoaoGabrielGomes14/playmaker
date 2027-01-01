// Webcams through the GStreamer that comes with every Fedora desktop. It is
// loaded late, so the app also starts without it.
#include <dirent.h>
#include <dlfcn.h>
#include <fcntl.h>
#include <linux/videodev2.h>
#include <sys/ioctl.h>
#include <unistd.h>

#include <algorithm>
#include <cstdlib>
#include <string>

#include "camera.h"

namespace {
struct Api {
  int (*init)(int*, char***, void*);
  void* (*launch)(const char*, void**);
  void* (*byName)(void*, const char*);
  int (*setState)(void*, int);
  void* (*pull)(void*, uint64_t);
  void* (*buffer)(void*);
  void* (*caps)(void*);
  void* (*structure)(void*, unsigned);
  int (*number)(void*, const char*, int*);
  size_t (*size)(void*);
  size_t (*extract)(void*, size_t, void*, size_t);
  void (*drop)(void*);
  void (*unref)(void*);
  void* (*bus)(void*);
  void* (*pop)(void*, uint64_t, int);
  void (*freeError)(void*);
};

template <class T>
bool find(void* from, const char* name, T& into) {
  into = reinterpret_cast<T>(dlsym(from, name));
  return into != nullptr;
}

const Api* load() {
  static Api api;
  static const bool ready = [] {
    void* g = dlopen("libgstreamer-1.0.so.0", RTLD_NOW | RTLD_LOCAL);
    void* a = dlopen("libgstapp-1.0.so.0", RTLD_NOW | RTLD_LOCAL);
    void* b = dlopen("libglib-2.0.so.0", RTLD_NOW | RTLD_LOCAL);
    return g && a && b && find(g, "gst_init_check", api.init) &&
           find(g, "gst_parse_launch", api.launch) && find(g, "gst_bin_get_by_name", api.byName) &&
           find(g, "gst_element_set_state", api.setState) &&
           find(a, "gst_app_sink_try_pull_sample", api.pull) &&
           find(g, "gst_sample_get_buffer", api.buffer) &&
           find(g, "gst_sample_get_caps", api.caps) &&
           find(g, "gst_caps_get_structure", api.structure) &&
           find(g, "gst_structure_get_int", api.number) &&
           find(g, "gst_buffer_get_size", api.size) &&
           find(g, "gst_buffer_extract", api.extract) &&
           find(g, "gst_mini_object_unref", api.drop) && find(g, "gst_object_unref", api.unref) &&
           find(g, "gst_element_get_bus", api.bus) &&
           find(g, "gst_bus_timed_pop_filtered", api.pop) &&
           find(b, "g_error_free", api.freeError) && api.init(nullptr, nullptr, nullptr);
  }();
  return ready ? &api : nullptr;
}

constexpr int kNull = 1, kPlaying = 4, kErrorMessage = 2;
constexpr uint64_t kMillisecond = 1000000;

// Another source for tests, such as the screen of a second Playmaker.
const char* stand_in() { return getenv("PLAYMAKER_CAMERA"); }

// Every node that gives pictures. Most webcams also have one that does not.
std::vector<std::string> nodes() {
  std::vector<std::pair<int, std::string>> found;
  DIR* d = opendir("/dev");
  if (!d) return {};
  while (const dirent* e = readdir(d)) {
    const std::string name = e->d_name;
    if (name.rfind("video", 0) != 0) continue;
    const std::string path = "/dev/" + name;
    const int f = open(path.c_str(), O_RDWR | O_NONBLOCK);
    if (f < 0) continue;
    v4l2_capability cap = {};
    v4l2_fmtdesc format = {};
    format.type = V4L2_BUF_TYPE_VIDEO_CAPTURE;
    if (ioctl(f, VIDIOC_QUERYCAP, &cap) == 0 && (cap.device_caps & V4L2_CAP_VIDEO_CAPTURE) &&
        ioctl(f, VIDIOC_ENUM_FMT, &format) == 0)
      found.emplace_back(atoi(name.c_str() + 5), path);
    close(f);
  }
  closedir(d);
  std::sort(found.begin(), found.end());
  std::vector<std::string> all;
  for (const auto& f : found) all.push_back(f.second);
  return all;
}

// 1 when it gave pictures until it was told to stop, 0 when it never gave
// one and -1 when it broke off.
int play(const Api& api, Camera* c, const std::string& source) {
  const std::string text = source +
                           " ! videoconvert ! video/x-raw,format=NV12 ! "
                           "appsink name=out sync=false max-buffers=1 drop=true";
  void* error = nullptr;
  void* pipe = api.launch(text.c_str(), &error);
  if (error) api.freeError(error);
  if (!pipe) return 0;
  void* sink = error ? nullptr : api.byName(pipe, "out");
  void* bus = api.bus(pipe);
  int result = 0;
  std::vector<uint8_t> picture;
  if (sink && api.setState(pipe, kPlaying) != 0) {
    // A camera may need a few seconds to wake up.
    for (int quiet = 0; !c->stop && quiet < 60;) {
      void* sample = api.pull(sink, 100 * kMillisecond);
      if (!sample) {
        quiet++;
        if (void* m = api.pop(bus, 0, kErrorMessage)) {
          api.drop(m);
          break;
        }
        continue;
      }
      quiet = 0;
      int w = 0, h = 0;
      void* shape = api.structure(api.caps(sample), 0);
      api.number(shape, "width", &w);
      api.number(shape, "height", &h);
      void* buffer = api.buffer(sample);
      picture.resize(api.size(buffer));
      api.extract(buffer, 0, picture.data(), picture.size());
      api.drop(sample);
      // The layout GStreamer gives NV12: lines in steps of four.
      const int stride = (w + 3) & ~3, lines = (h + 1) & ~1;
      if (w < 2 || h < 2 || picture.size() < size_t(stride) * lines * 3 / 2) continue;
      result = 1;
      c->state = 1;
      c->look(picture.data(), w, h, stride, picture.data() + size_t(stride) * lines, stride);
    }
  }
  api.setState(pipe, kNull);
  if (sink) api.unref(sink);
  api.unref(bus);
  api.unref(pipe);
  return result == 1 && !c->stop ? -1 : result;
}
}  // namespace

int playmaker_camera_count() { return stand_in() ? 1 : int(nodes().size()); }

int playmaker_camera_run(Camera* c) {
  const Api* api = load();
  if (!api) return -1;
  std::vector<std::string> sources;
  if (stand_in()) {
    sources.push_back(stand_in());
  } else {
    const auto all = nodes();
    if (all.empty()) return -1;
    const std::string from = "v4l2src device=" + all[size_t(c->which) % all.size()] + " ! ";
    // Sharp and quick first. Every camera has something for the last one.
    for (const char* mode : {"image/jpeg,width=1920,height=1080,framerate=30/1 ! jpegdec",
                             "image/jpeg,width=1280,height=720,framerate=30/1 ! jpegdec",
                             "video/x-raw,width=1280,height=720", "decodebin"})
      sources.push_back(from + mode);
  }
  for (const auto& source : sources) {
    const int result = play(*api, c, source);
    if (c->stop) return 1;
    if (result < 0) return -2;
  }
  return -2;
}
