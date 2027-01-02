import 'dart:math';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/beam.dart';
import 'package:playmaker/codes.dart';
import 'lens.dart';

void main() {
  Uint8List some(int size, [int seed = 1]) {
    final r = Random(seed);
    return Uint8List.fromList([for (var i = 0; i < size; i++) r.nextInt(256)]);
  }

  /// How many codes it took, showing them in this order.
  int carry(Uint8List data, Iterable<int> numbers, {Catcher? into}) {
    final beam = Beam(data), c = into ?? Catcher();
    var n = 0, before = -1.0;
    for (final i in numbers) {
      n++;
      final done = c.add(beam.frame(i)) == Caught.done;
      expect(c.progress, greaterThanOrEqualTo(before));
      before = c.progress;
      if (done) break;
    }
    expect(c.result, data);
    expect(c.progress, 1);
    return n;
  }

  Iterable<int> from(int i) sync* {
    while (true) {
      yield i++;
    }
  }

  test('a little goes into one still code', () {
    for (final size in [1, 2, 100, 1200]) {
      expect(Beam(some(size)).count, 1);
      expect(carry(some(size), [0]), 1);
      // It is the same one again and again.
      expect(Beam(some(size)).frame(0), Beam(some(size)).frame(0));
    }
    expect(Beam(some(1300)).count, 2);
  });

  test('seen from the start, it takes as many codes as there are blocks', () {
    for (final size in [1300, 5000, 84000]) {
      expect(carry(some(size), from(0)), Beam(some(size)).count);
    }
  });

  test('from anywhere, in any order, with gaps and repeats, a few more do', () {
    for (final (k, size) in [1300, 8000, 30000, 300000].indexed) {
      final data = some(size, k), count = Beam(data).count, r = Random(k);
      var worst = 0;
      for (var round = 0; round < (size > 100000 ? 2 : 12); round++) {
        final start = r.nextInt(1 << 30);
        worst = max(worst, carry(data, from(start)) - count);
        // Two of three are missed, and what is seen is seen twice.
        final gaps = [
          for (var i = 0; i < count * 5 + 60; i++)
            if (r.nextInt(3) == 0) ...[i, i],
        ];
        carry(data, gaps);
        carry(data, gaps.toList()..shuffle(r));
      }
      // Each code more halves what can go wrong.
      expect(worst, lessThan(14));
    }
  });

  test('each code is worth one while there is something to learn', () {
    // Mixtures that depend on each other would show here.
    final data = some(839 * 200 - 16), c = Catcher();
    var wasted = 0;
    for (var i = 5000; i < 5190; i++) {
      if (c.add(Beam(data).frame(i)) == Caught.repeated) wasted++;
    }
    expect(wasted, 0);
  });

  test('damaged, unrelated and newer codes change nothing', () {
    final data = some(4000), beam = Beam(data), c = Catcher();
    expect(c.add(beam.frame(0)), Caught.more);
    final before = c.progress;
    final r = Random(3);
    for (var i = 0; i < 300; i++) {
      final broken = beam.frame(1);
      broken[4 + r.nextInt(broken.length - 4)] ^= 1 + r.nextInt(255);
      expect(c.add(broken), Caught.damaged);
    }
    expect(
      c.add(Uint8List.fromList('https://example.com'.codeUnits)),
      Caught.other,
    );
    expect(c.add(Uint8List(0)), Caught.other);
    expect(c.add(Uint8List.fromList([...Beam.mark, 1])), Caught.damaged);
    expect(c.add(Uint8List.fromList([...Beam.mark, 2, 9, 9])), Caught.newer);
    expect(c.progress, before);
    expect(carry(data, from(1), into: c), beam.count - 1);
  });

  test('another transfer begins anew, and a finished one stays', () {
    final c = Catcher(), a = some(4000, 1), b = some(5000, 2);
    c.add(Beam(a).frame(0));
    c.add(Beam(a).frame(1));
    expect(carry(b, from(0), into: c), Beam(b).count);
    expect(c.add(Beam(b).frame(0)), Caught.repeated);
    expect(c.result, b);
  });

  test('the format is the one of 4.1, whatever is changed later', () {
    final beam = Beam(
      Uint8List.fromList([for (var i = 0; i < 9000; i++) i * 7 & 255]),
    );
    int sum(Uint8List d) => d.fold(7, (a, b) => (a * 31 + b) & 0xffffffff);
    expect([
      for (final i in [0, 10, 11, 12345, 4000000000]) sum(beam.frame(i)),
    ], golden);
  });

  group('through a camera:', () {
    final data = some(4100), beam = Beam(data);
    final ways = <String, Lens>{
      'straight': Lens(blur: .6, noise: 5),
      'out of focus': Lens(
        width: 1920,
        height: 1080,
        fill: .7,
        blur: 2.4,
        noise: 6,
      ),
      'tilted': Lens(tilt: 24, lean: 14, blur: .6, noise: 5),
      'turned': Lens(turn: 131, fill: .7, blur: .6, noise: 5),
      'upside down': Lens(turn: 180, blur: .6, noise: 5),
      'small': Lens(width: 1920, height: 1080, fill: .42, blur: .9, noise: 6),
      'in the dark': Lens(
        width: 1920,
        height: 1080,
        fill: .7,
        black: 8,
        white: 75,
        room: 3,
        blur: 1.2,
        noise: 14,
      ),
      'glaring': Lens(black: 120, white: 255, room: 200, blur: .8, noise: 5),
      'a poor webcam': Lens(
        width: 640,
        height: 480,
        fill: .85,
        blur: .6,
        noise: 9,
      ),
    };
    for (final e in ways.entries) {
      test(e.key, () {
        final c = Catcher();
        var shown = 0;
        // Caught in the middle of it, with a few to spare.
        for (var i = 900; c.result == null && shown < beam.count + 6; i++) {
          shown++;
          final read = Code.read(
            e.value.take(beam.code(i)),
            e.value.width,
            e.value.height,
          );
          if (read != null) c.add(read);
        }
        expect(c.result, data);
      });
    }
    test('pictures taken while the code changes never mix two', () {
      final lens = Lens(noise: 5, blur: .6);
      for (final cut in [.1, .3, .5, .7, .9]) {
        final read = Code.read(
          lens.take(beam.code(1), next: beam.code(2), cut: cut, mix: .3),
          lens.width,
          lens.height,
        );
        if (read != null) expect(Catcher().add(read), isNot(Caught.done));
        if (read != null)
          expect([beam.frame(1), beam.frame(2)], contains(equals(read)));
      }
    });
    test('the densest still code', () {
      final one = Beam(some(1236)),
          lens = Lens(
            width: 1920,
            height: 1080,
            fill: .7,
            blur: 1,
            tilt: 6,
            noise: 5,
          );
      expect(one.count, 1);
      expect(
        Catcher().add(Code.read(lens.take(one.code(0)), 1920, 1080)!),
        Caught.done,
      );
    });
  });
}

const golden = [2371533519, 2553567502, 1975730754, 778140538, 3481866481];
