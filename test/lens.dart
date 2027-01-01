import 'dart:math';
import 'dart:typed_data';
import 'package:playmaker/codes.dart';

/// A camera in front of a screen that shows a code, as grey pictures. It can
/// be out of focus, tilted, turned, far away, in the dark and noisy.
class Lens {
  final int width, height;

  /// How much of the shorter side the code with its white edge takes.
  final double fill;

  /// Degrees around the axis of the lens, and how far the screen leans back.
  final double turn, tilt, lean;

  /// The radius of the blur in pixels of the camera.
  final double blur;

  /// The brightness of the black and white squares, 0 to 255, and how much
  /// the pixels differ by chance.
  final double black, white, noise;

  /// How bright the room around the screen is.
  final double room;
  final Random random;
  Lens({
    this.width = 1280,
    this.height = 720,
    this.fill = .8,
    this.turn = 0,
    this.tilt = 0,
    this.lean = 0,
    this.blur = 0,
    this.black = 20,
    this.white = 235,
    this.noise = 0,
    this.room = 90,
    int seed = 1,
  }) : random = Random(seed);

  /// One picture. When the screen changes to [next] while it is taken, the
  /// lines from [cut] on already show that one, with [mix] of both between.
  Uint8List take(Code code, {Code? next, double cut = 1, double mix = .2}) {
    final side = code.side + 8.0;
    final half = min(width, height) * fill / 2;
    final a = turn * pi / 180, b = tilt * pi / 180, l = lean * pi / 180;
    // From the camera back to the plane of the screen, three times as far
    // away as the code is wide.
    const far = 6.0;
    final ca = cos(a), sa = sin(a), cb = cos(b), sb = sin(b);
    final cl = cos(l), sl = sin(l);
    // The axes of the screen and its normal.
    final ux = cb * ca, uy = cb * sa, uz = -sb;
    final vx = sl * sb * ca - cl * sa,
        vy = sl * sb * sa + cl * ca,
        vz = sl * cb;
    final nx = uy * vz - uz * vy,
        ny = uz * vx - ux * vz,
        nz = ux * vy - uy * vx;
    final light = Float32List(width * height);
    double at(Code c, double u, double v) {
      final x = ((u + 1) / 2 * side).floor() - 4;
      final y = ((v + 1) / 2 * side).floor() - 4;
      if (x < 0 || y < 0 || x >= c.side || y >= c.side) return white;
      return c.dark[y * c.side + x] == 1 ? black : white;
    }

    // Four looks at each pixel, as its surface gathers light.
    const parts = [(-.25, -.25), (.25, -.25), (-.25, .25), (.25, .25)];
    for (var y = 0; y < height; y++) {
      // How much of the next code this line has seen.
      final seen = next == null
          ? 0.0
          : ((y / height - cut) / max(mix, 1e-6) + .5).clamp(0.0, 1.0);
      for (var x = 0; x < width; x++) {
        var sum = 0.0;
        for (final (dx, dy) in parts) {
          final px = (x + .5 + dx - width / 2) / half / far;
          final py = (y + .5 + dy - height / 2) / half / far;
          final k = far * nz / (nx * px + ny * py + nz);
          final qx = px * k, qy = py * k, qz = k - far;
          final u = qx * ux + qy * uy + qz * uz,
              v = qx * vx + qy * vy + qz * vz;
          if (u.abs() > 1 || v.abs() > 1) {
            sum += room;
          } else {
            sum += seen == 0
                ? at(code, u, v)
                : at(code, u, v) * (1 - seen) + at(next!, u, v) * seen;
          }
        }
        light[y * width + x] = sum / 4;
      }
    }
    var picture = light;
    if (blur > 0) {
      // Two passes of a box come close to a lens out of focus.
      for (var i = 0; i < 2; i++) {
        picture = _box(_box(picture, true), false);
      }
    }
    final out = Uint8List(width * height);
    for (var i = 0; i < out.length; i++) {
      final grain = noise == 0
          ? 0
          : noise *
                (random.nextDouble() +
                    random.nextDouble() +
                    random.nextDouble() -
                    1.5) *
                2;
      out[i] = (picture[i] + grain).round().clamp(0, 255);
    }
    return out;
  }

  Float32List _box(Float32List from, bool across) {
    final out = Float32List(from.length);
    final (lines, length, step, next) = across
        ? (height, width, 1, width)
        : (width, height, width, 1);
    final whole = blur.floor(), rest = blur - whole, sum = 1 + 2 * blur;
    for (var j = 0; j < lines; j++) {
      double at(int i) => from[j * next + i.clamp(0, length - 1) * step];
      var run = 0.0;
      for (var i = -whole; i <= whole; i++) {
        run += at(i);
      }
      for (var i = 0; i < length; i++) {
        out[j * next + i * step] =
            (run + rest * (at(i - whole - 1) + at(i + whole + 1))) / sum;
        run += at(i + whole + 1) - at(i - whole);
      }
    }
    return out;
  }
}
