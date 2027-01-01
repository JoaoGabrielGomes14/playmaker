#include "camera.h"

#include <algorithm>
#include <thread>

void Camera::look(const uint8_t* y, int w, int h, int stride, const uint8_t* uv, int step) {
  {
    const int by = std::max(1, (std::max(w, h) + 639) / 640), a = w / by, b = h / by;
    const std::lock_guard<std::mutex> hold(lock);
    view.resize(size_t(a) * b * 4);
    for (int j = 0; j < b; j++) {
      const uint8_t* line = y + size_t(j) * by * stride;
      const uint8_t* color = uv + size_t(j) * by / 2 * step;
      // Mirrored, as everyone expects to see themselves.
      uint8_t* out = view.data() + (size_t(j) * a + a - 1) * 4;
      for (int i = 0; i < a; i++, out -= 4) {
        const int x = i * by, l = 298 * (line[x] - 16) + 128;
        const int u = color[x / 2 * 2] - 128, v = color[x / 2 * 2 + 1] - 128;
        out[0] = uint8_t(std::clamp((l + 459 * v) >> 8, 0, 255));
        out[1] = uint8_t(std::clamp((l - 55 * u - 136 * v) >> 8, 0, 255));
        out[2] = uint8_t(std::clamp((l + 541 * u) >> 8, 0, 255));
        out[3] = 255;
      }
    }
    width = a;
    height = b;
    fresh = true;
  }
  uint8_t data[2953];
  const int size = playmaker_code_read(y, w, h, stride, data, sizeof data);
  if (size == 0) return;
  std::vector<uint8_t> code(data, data + size);
  const std::lock_guard<std::mutex> hold(lock);
  // The same one is usually in several pictures.
  if (code == last && !codes.empty()) return;
  last = code;
  codes.push_back(std::move(code));
  while (codes.size() > 64) codes.pop_front();
}

void* playmaker_camera_open(int which) {
  auto* c = new Camera;
  c->which = which;
  // It frees itself, so closing never makes the app wait.
  std::thread([c] {
    {
      // The one before may still be letting go of the camera.
      static std::mutex turn;
      const std::lock_guard<std::mutex> mine(turn);
      if (!c->stop) c->state = playmaker_camera_run(c);
    }
    while (!c->stop) std::this_thread::sleep_for(std::chrono::milliseconds(20));
    delete c;
  }).detach();
  return c;
}

int playmaker_camera_state(void* camera) { return static_cast<Camera*>(camera)->state; }

int playmaker_camera_code(void* camera, uint8_t* out, int room) {
  auto* c = static_cast<Camera*>(camera);
  const std::lock_guard<std::mutex> hold(c->lock);
  if (c->codes.empty()) return 0;
  const auto code = std::move(c->codes.front());
  c->codes.pop_front();
  if (int(code.size()) > room) return 0;
  std::copy(code.begin(), code.end(), out);
  return int(code.size());
}

int playmaker_camera_view(void* camera, uint8_t* out) {
  auto* c = static_cast<Camera*>(camera);
  const std::lock_guard<std::mutex> hold(c->lock);
  if (!c->fresh) return 0;
  c->fresh = false;
  std::copy(c->view.begin(), c->view.end(), out);
  return c->width << 16 | c->height;
}

void playmaker_camera_close(void* camera) { static_cast<Camera*>(camera)->stop = true; }
