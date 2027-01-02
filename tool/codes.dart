// Measures which size and speed of codes a camera reads, with the real reader
// and a simulated lens: flutter test tool/codes.dart
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/codes.dart';
import '../test/lens.dart';

typedef Scene = ({
  String name,
  int w,
  int h,
  double fill,
  double tilt,
  double blur,
  double noise,
  double black,
  double white,
});
const scenes = <Scene>[
  (
    name: 'steady 1080',
    w: 1920,
    h: 1080,
    fill: .75,
    tilt: 5,
    blur: .8,
    noise: 5,
    black: 25,
    white: 230,
  ),
  (
    name: 'hand 1080',
    w: 1920,
    h: 1080,
    fill: .6,
    tilt: 14,
    blur: 1.5,
    noise: 9,
    black: 40,
    white: 220,
  ),
  (
    name: 'soft 1080',
    w: 1920,
    h: 1080,
    fill: .7,
    tilt: 8,
    blur: 2.5,
    noise: 8,
    black: 40,
    white: 220,
  ),
  (
    name: 'far 1080',
    w: 1920,
    h: 1080,
    fill: .42,
    tilt: 8,
    blur: 1.2,
    noise: 8,
    black: 40,
    white: 220,
  ),
  (
    name: 'dark 1080',
    w: 1920,
    h: 1080,
    fill: .65,
    tilt: 8,
    blur: 1.8,
    noise: 22,
    black: 12,
    white: 120,
  ),
  (
    name: 'glare 1080',
    w: 1920,
    h: 1080,
    fill: .65,
    tilt: 8,
    blur: 2,
    noise: 8,
    black: 110,
    white: 250,
  ),
  (
    name: 'steady 720',
    w: 1280,
    h: 720,
    fill: .75,
    tilt: 5,
    blur: .7,
    noise: 6,
    black: 30,
    white: 225,
  ),
  (
    name: 'hand 720',
    w: 1280,
    h: 720,
    fill: .65,
    tilt: 12,
    blur: 1.2,
    noise: 9,
    black: 40,
    white: 220,
  ),
  (
    name: 'webcam 480',
    w: 640,
    h: 480,
    fill: .8,
    tilt: 6,
    blur: .6,
    noise: 8,
    black: 40,
    white: 220,
  ),
];
const versions = [15, 18, 20, 22, 25, 28];

Uint8List data(Random r, int size) =>
    Uint8List.fromList([for (var i = 0; i < size; i++) r.nextInt(256)]);

/// Runs [jobs] on several cores and keeps their order.
Future<List<R>> spread<T, R>(List<T> jobs, R Function(T) work) async {
  final out = List<R?>.filled(jobs.length, null);
  var next = 0;
  await Future.wait([
    for (var k = 0; k < max(2, Platform.numberOfProcessors - 2); k++)
      () async {
        while (next < jobs.length) {
          final i = next++;
          out[i] = await Isolate.run(() => work(jobs[i]));
        }
      }(),
  ]);
  return out.cast<R>();
}

/// How many of [n] pictures of a full code were read.
int still((int, int, Scene, int) job) {
  final (version, level, s, n) = job;
  final r = Random(version * 100 + level);
  var good = 0;
  for (var i = 0; i < n; i++) {
    final bytes = data(r, Code.room(version, level));
    double about(double v) => v * (.8 + r.nextDouble() * .4);
    final picture = Lens(
      width: s.w,
      height: s.h,
      fill: s.fill * (.95 + r.nextDouble() * .1),
      turn: r.nextDouble() * 16 - 8,
      tilt: about(s.tilt) * (r.nextBool() ? 1 : -1),
      lean: about(s.tilt) * (r.nextBool() ? .7 : -.7),
      blur: about(s.blur),
      noise: s.noise,
      black: s.black,
      white: s.white,
      seed: i,
    ).take(Code.of(bytes, level: level, version: version));
    final read = Code.read(picture, s.w, s.h);
    if (read != null &&
        read.length == bytes.length &&
        read.first == bytes.first)
      good++;
  }
  return good;
}

/// Different codes caught in a second, showing [rate] a second to a camera
/// that takes [fps] pictures with [open] ms of light and [roll] ms from the
/// first line to the last. The pixels of the screen need 8 ms to change.
double moving((int, int, double, double, double, double) job) {
  final (version, rate, fps, open, roll, start) = job;
  final codes = <int, Code>{}, seen = <int>{};
  Code shown(int i) => codes[i] ??= Code.of(
    data(Random(i), Code.room(version, 0)),
    version: version,
  );
  const seconds = 1.5;
  final phase = start / fps;
  var n = 0;
  for (var t = phase; t < seconds; t = phase + ++n / fps) {
    final whole = (roll + open + 8) / 1000;
    final i = (t * rate).floor(), change = (i + 1) / rate;
    // When, seen from the first line, the next code begins to show.
    final cut = (change - t) * 1000 / roll;
    final picture =
        Lens(
          width: 960,
          height: 720,
          fill: .8,
          blur: .7,
          noise: 7,
          seed: n,
        ).take(
          shown(i),
          next: change < t + whole ? shown(i + 1) : null,
          cut: cut - (open + 8) / 2 / roll,
          mix: (open + 8) / roll,
        );
    final read = Code.read(picture, 960, 720);
    if (read == null) continue;
    for (final k in [i, i + 1]) {
      if (codes[k] != null &&
          data(Random(k), 4).indexed.every((e) => read[e.$1] == e.$2))
        seen.add(k);
    }
  }
  return seen.length / seconds;
}

void main() {
  test('sizes', () async {
    const n = 8;
    final jobs = [
      for (final s in scenes)
        for (final level in [0])
          for (final v in versions) (v, level, s, n),
    ];
    final got = await spread(jobs, still);
    final out = StringBuffer(
      'read of $n   ${versions.map((v) => '$v'.padLeft(5)).join()}\nbytes at L  ${versions.map((v) => '${Code.room(v, 0)}'.padLeft(5)).join()}\n',
    );
    for (var i = 0; i < jobs.length; i += versions.length) {
      out.writeln(
        '${jobs[i].$3.name.padRight(11)}${'LM'[jobs[i].$2]}${got.sublist(i, i + versions.length).map((g) => '$g'.padLeft(5)).join()}',
      );
    }
    stdout.writeln(out);
  }, timeout: const Timeout(Duration(minutes: 5)));
  test('speed', () async {
    const cameras = [
      (30.0, 10.0, 20.0),
      (29.0, 30.0, 25.0),
      (24.0, 40.0, 30.0),
      (14.0, 60.0, 30.0),
    ];
    const rates = [8, 10, 12, 15, 20], starts = [.1, .4, .7];
    final jobs = [
      for (final (fps, open, roll) in cameras)
        for (final rate in rates)
          for (final s in starts) (20, rate, fps, open, roll, s),
    ];
    final got = await spread(jobs, moving);
    stdout.writeln('codes caught a second, shown at ${rates.join(', ')}');
    for (var i = 0; i < jobs.length; i += rates.length * starts.length) {
      final means = [
        for (
          var k = i;
          k < i + rates.length * starts.length;
          k += starts.length
        )
          got.sublist(k, k + starts.length).reduce((a, b) => a + b) /
              starts.length,
      ];
      stdout.writeln(
        '${jobs[i].$3} fps, ${jobs[i].$4} ms light: ${means.map((v) => v.toStringAsFixed(1).padLeft(6)).join()}',
      );
    }
  }, timeout: const Timeout(Duration(minutes: 2)));
}
