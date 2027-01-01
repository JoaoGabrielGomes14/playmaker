import 'dart:math';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/codes.dart';
import 'lens.dart';

void main() {
  test('every byte survives in every size of code, full to the brim', () {
    final random = Random(1);
    for (final version in [1, 7, 15, 22, 27, 33, 40]) {
      for (var level = 0; level < 4; level++) {
        final data = Uint8List.fromList([
          for (var i = 0; i < Code.room(version, level); i++)
            random.nextInt(256),
        ]);
        final code = Code.of(data, level: level, version: version);
        expect(code.side, 17 + 4 * version);
        final side = (code.side + 8) * 3;
        expect(
          Code.read(
            Lens(width: side, height: side, fill: 1).take(code),
            side,
            side,
          ),
          data,
        );
      }
    }
  });
  test('more than fits is refused, and a picture without a code is none', () {
    expect(() => Code.of(Uint8List(2954)), throwsArgumentError);
    expect(Code.read(Uint8List(640 * 480), 640, 480), null);
    final noise = Random(2);
    expect(
      Code.read(
        Uint8List.fromList([
          for (var i = 0; i < 640 * 480; i++) noise.nextInt(256),
        ]),
        640,
        480,
      ),
      null,
    );
  });
}
