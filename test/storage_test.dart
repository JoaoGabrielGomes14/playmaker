import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/court.dart';
import 'package:flutter/widgets.dart';

void main() {
  final seed = File('assets/plays.json').readAsStringSync();
  test('draft recovery, import copy, edit and permanent deletion', () {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    Library load() => Library(dir)..read(seed);
    final lib = load(), p = lib.plays.first;
    p.name = 'Practice';
    p.slides[0].draft = Line('Move', [Offset.zero]);
    lib.save(p);
    final restored = load();
    expect(restored.plays.first.name, 'Practice');
    expect(restored.plays.first.slides[0].draft!.points.length, 1);
    restored.add(Play.decode(jsonEncode(p)));
    expect(load().plays.length, 7);
    for (final play in restored.plays.toList()) {
      restored.delete(play);
    }
    expect(load().plays, isEmpty);
    expect(() => Play.decode('{}'), throwsFormatException);
  });
  test('meter and pointer coordinates invert at phone and desktop sizes', () {
    for (final size in [const Size(393, 455), const Size(1000, 510)]) {
      final v = CourtView(size, true);
      final p = const Offset(3, 8) - v.center;
      final q =
          (v.wide ? Offset(p.dy, -p.dx) : p) * v.scale +
          size.center(Offset.zero);
      expect((v.local(q) - const Offset(3, 8)).distance, lessThan(1e-6));
    }
  });
  testWidgets('render straight and curved symbols in all court views', (
    t,
  ) async {
    for (final full in [false, true]) {
      for (final k in actions) {
        for (final straight in [false, true]) {
          final p = Play('Diagram')..full = full;
          final s = p.slides.first;
          s.lines.add(
            Line(k, [
              const Offset(1, 1),
              const Offset(5, 5),
              const Offset(9, 2),
            ], straight: straight),
          );
          await t.pumpWidget(CustomPaint(painter: Board(p, TransitionPlan(s))));
          expect(t.takeException(), null);
        }
      }
    }
  });
}
