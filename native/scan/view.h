// A small picture for the app to show, out of what a camera gives.
#pragma once
#include <algorithm>
#include <cstdint>
#include <vector>

struct Yuv {
  const uint8_t *y, *u, *v;
  int width, height, stride;  // of the brightness
  int step, pixel;            // from line to line and from pair to pair of color
};

// As RGBA with [side] as its longest side at most, turned clockwise by [turn]
// degrees and then mirrored. Gives its size.
inline void playmaker_view(const Yuv& p, int side, int turn, bool mirror, std::vector<uint8_t>& out,
                           int& width, int& height) {
  const int by = std::max(1, (std::max(p.width, p.height) + side - 1) / side);
  const int a = p.width / by, b = p.height / by;
  const bool across = turn == 90 || turn == 270;
  width = across ? b : a;
  height = across ? a : b;
  out.resize(size_t(a) * b * 4);
  // Where the first pixel goes, and how far each step moves.
  int to = 0, right = 1, down = width;
  if (turn == 90) to = width - 1, right = width, down = -1;
  if (turn == 180) to = a * b - 1, right = -1, down = -width;
  if (turn == 270) to = (height - 1) * width, right = -width, down = 1;
  for (int j = 0; j < b; j++) {
    const uint8_t* line = p.y + size_t(j) * by * p.stride;
    const size_t pair = size_t(j) * by / 2 * p.step;
    for (int i = 0; i < a; i++) {
      const int x = i * by, l = 298 * (line[x] - 16) + 128;
      const size_t c = pair + size_t(x) / 2 * p.pixel;
      const int u = p.u[c] - 128, v = p.v[c] - 128;
      int at = to + j * down + i * right;
      if (mirror) at += width - 1 - 2 * (at % width);
      uint8_t* q = &out[size_t(at) * 4];
      q[0] = uint8_t(std::clamp((l + 459 * v) >> 8, 0, 255));
      q[1] = uint8_t(std::clamp((l - 55 * u - 136 * v) >> 8, 0, 255));
      q[2] = uint8_t(std::clamp((l + 541 * u) >> 8, 0, 255));
      q[3] = 255;
    }
  }
}
