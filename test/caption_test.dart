import 'dart:convert';
import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/caption.dart';
import 'package:playmaker/drills.dart';
import 'package:playmaker/footwork.dart';
import 'package:playmaker/handling.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/skills.dart';

void main() {
  final bundled = jsonDecode(File('assets/plays.json').readAsStringSync());

  test('a slide has no caption unless the coach writes one', () {
    final p = Play.parse(bundled[1]);
    expect(p.slides.every((s) => s.caption == null), true);
    expect(jsonEncode(p.toJson()).contains('caption'), false);
  });

  test('captions with accents, long words and holds travel with the file', () {
    final p = Play.parse(bundled[1]);
    p.slides[0].caption = Caption(
      'Bloqueio direto à direita\nSpielzugeröffnungsvarianteüberladung',
      at: Caption.bottom,
      hold: 1.5,
    );
    final back = Play.parse(jsonDecode(jsonEncode(p.toJson())));
    final c = back.slides[0].caption!;
    expect(c.text, p.slides[0].caption!.text);
    expect(c.at, Caption.bottom);
    expect(c.hold, 1.5);
    expect(back.slides[1].caption, null);
  });

  test('footwork moments and ball handling moves keep their captions', () {
    final m = footworkLessons().first.steps.first.copy()
      ..caption = Caption('Pivot on the left foot');
    final again = Moment.parse(jsonDecode(jsonEncode(m.toJson())));
    expect(again.caption!.text, 'Pivot on the left foot');
    // The ball's own hold is not disturbed by the caption's.
    expect(again.hold, m.hold);
    expect(m.mirror().caption!.text, 'Pivot on the left foot');
    final part = Part(skills.keys.first, caption: Caption('Low and quick'));
    expect(
      Part.parse(jsonDecode(jsonEncode(part.toJson()))).caption!.text,
      'Low and quick',
    );
  });

  test('holds stop the animation at the end of their slide only', () {
    final track = Captions([
      (0, 2, Caption('One')),
      (2, 4, Caption('Two', hold: 1)),
      (4, 6, null),
    ], 6);
    expect(track.total, 7);
    expect(track.content(1), 1);
    expect(track.content(4), 4);
    expect(track.content(4.5), 4);
    expect(track.content(5), 4);
    expect(track.content(6), 5);
    expect(track.content(7), 6);
    for (double t = 0; t <= 6; t += .25) {
      expect(track.content(track.real(t)), closeTo(t, 1e-9));
    }
    // Each caption fades in and out; the hold belongs to its slide.
    expect(track.at(.0)!.$1.text, 'One');
    expect(track.at(3)!.$1.text, 'Two');
    expect(track.at(4.6)!.$1.text, 'Two');
    expect(track.at(4.6)!.$2, 1);
    expect(track.at(5.5), null);
    expect(track.at(2.05)!.$2, lessThan(1));
  });

  test('without captions playback keeps its own length', () {
    final p = Play.parse(bundled[1]);
    final movie = Movie(p), track = movie.captions(p);
    expect(track.any, false);
    expect(track.total, closeTo(movie.total / 1000 / p.rate, 1e-9));
    expect(track.content(1.234), closeTo(1.234, 1e-9));
  });

  test('reading time warns about long lines only', () {
    expect(Caption.reading('Roll'), lessThan(2.4));
    expect(
      Caption.reading('The defence has to choose between the roll and the pop'),
      greaterThan(2.4),
    );
  });

  test('automatic place avoids where the play is', () {
    expect(topFree([const Offset(.5, .8), const Offset(.4, .9)]), true);
    expect(topFree([const Offset(.5, .1), const Offset(.4, .2)]), false);
    expect(topFree(const []), true);
  });

  testWidgets('an editor stops for a held end, then goes on', (t) async {
    final clock = AnimationController(vsync: const TestVSync());
    var resumed = 0;
    final captions = Captions([
      (0, 1, Caption('Read me', hold: .5)),
      (1, 2, null),
    ], 2);
    late final Pauses pauses;
    void go() {
      resumed++;
      final left = (1 - clock.value) * 2;
      clock.animateTo(
        1,
        duration: Duration(milliseconds: (left * 1000).round()),
      );
    }

    pauses = Pauses(captions, clock, () => 2, go);
    clock.animateTo(1, duration: const Duration(seconds: 2));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1100));
    expect(pauses.holding, true);
    expect(clock.isAnimating, false);
    expect(clock.value * 2, closeTo(1, 1e-3));
    final during = pauses.real();
    expect(during, greaterThan(1));
    await t.pump(const Duration(milliseconds: 600));
    expect(pauses.holding, false);
    expect(resumed, 1);
    await t.pump(const Duration(milliseconds: 1100));
    expect(clock.value, 1);
    expect(resumed, 1);
    pauses.dispose();
    clock.dispose();
  });
}
