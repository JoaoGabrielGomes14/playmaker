#include "camera.h"

#include <algorithm>
#include <thread>

#include "view.h"

void Camera::look(const uint8_t* y, int w, int h, int stride, const uint8_t* uv, int step) {
  {
    const std::lock_guard<std::mutex> hold(lock);
    // Mirrored, as everyone expects to see themselves.
    playmaker_view({y, uv, uv + 1, w, h, stride, step, 2}, 640, 0, true, view, width, height);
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
