// What the webcams of Fedora and Windows have in common: pictures come in on
// a thread of their own, are looked at there, and only what a code said and a
// small view of the last picture are kept for the app to fetch.
#pragma once
#include <atomic>
#include <deque>
#include <mutex>
#include <vector>

#include "scan.h"

struct Camera {
  int which = 0;
  std::atomic<bool> stop{false};
  std::atomic<int> state{0};
  std::mutex lock;
  std::deque<std::vector<uint8_t>> codes;
  std::vector<uint8_t> view, last;
  int width = 0, height = 0;
  bool fresh = false;

  // One picture as NV12: brightness, then half as many pairs of color.
  void look(const uint8_t* y, int w, int h, int stride, const uint8_t* uv, int step);
};

// Runs the camera until it is told to stop. Gives the state to end with.
int playmaker_camera_run(Camera* c);
