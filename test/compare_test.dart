import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/drills.dart';
import 'package:playmaker/duel.dart';
import 'package:playmaker/footwork.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/lessons.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/mistakes.dart';
import 'package:playmaker/storage.dart';
import 'fonts.dart';

Exercise held(List<Moment> steps) => Exercise('Test', steps);
Moment at(Shoe l, Shoe r, [Hold hold = Hold.chest]) =>
    Moment('', l, r, hold: hold);
Shoe down(double x, double z) => Shoe(x, z, 0);
Shoe up(double x, double z) => Shoe(x, z, 0, Contact.lifted);

void main() {
  setUpAll(loadFonts);

  test('article 25: what may and may not be done with the ball', () {
    // Caught standing: one foot steps, the other holds.
    expect(
      travel(
        held([
          at(down(-.2, 0), down(.2, 0)),
          at(down(-.2, -.4), down(.2, 0)),
          at(down(-.4, .1), down(.2, 0)),
        ]),
      ),
      isNull,
    );
    // A jump with both feet, back down before the ball is gone.
    final jump = travel(
      held([
        at(down(-.2, 0), down(.2, 0)),
        at(up(-.2, 0), up(.2, 0)),
        at(down(-.2, 0), down(.2, 0)),
      ]),
    )!;
    expect(jump.step, 2);
    // Released in the air, the landing is free.
    expect(
      travel(
        held([
          at(down(-.2, 0), down(.2, 0)),
          at(up(-.2, 0), up(.2, 0), Hold.release),
          at(down(-.2, 0), down(.2, 0), Hold.empty),
        ]),
      ),
      isNull,
    );
    // On the move the foot already down does not count: gather, one, two.
    final stride = [
      at(up(-.2, .8), down(.1, .6), Hold.gather),
      at(down(-.2, .1), up(.1, .4)),
      at(up(-.2, -.1), down(.1, -.4)),
    ];
    expect(travel(held(stride)), isNull);
    final third = travel(held([...stride, at(down(-.2, -.8), down(.1, -.4))]))!;
    expect((third.step, third.foot), (3, 0));
    // The same foot twice.
    final hop = travel(held([stride.first, at(up(-.2, .3), down(.1, .1))]))!;
    expect((hop.step, hop.foot), (1, 1));
    // Without the ball everything goes.
    expect(
      travel(
        held([for (final m in stride + stride) m.copy()..hold = Hold.empty]),
      ),
      isNull,
    );
  });

  test('lessons are clean, and mistakes are the mistakes they say', () {
    for (final m in footworkLessons()) {
      expect(travel(m), isNull, reason: m.name);
    }
    const walks = {
      0: (5, 1),
      1: (1, 1),
      4: (4, 1),
      6: (2, 1),
      8: (2, 1),
      10: (2, 0),
      11: (3, 0),
      12: (3, 0),
      13: (3, 1),
    };
    expect(mistakes, curriculum().length);
    for (int i = 0; i < mistakes; i++) {
      final right = curriculum()[i], wrong = mistakeOf(i)!;
      expect(jsonEncode(wrong.steps), isNot(jsonEncode(right.steps)));
      Exercise.decode(jsonEncode(wrong));
      final slip = travel(wrong);
      expect(
        slip == null ? null : (slip.step, slip.foot),
        walks[i],
        reason: wrong.name,
      );
      for (final l in Language.values.skip(1)) {
        final told = mistakeOf(i)!.speak(l.tr);
        expect(told.name, isNot(wrong.name));
        expect(told.description, isNot(wrong.description));
      }
      // Nothing jumps, whatever the feet do.
      for (final mirrored in [false, true]) {
        final study = Study(wrong, mirrored: mirrored);
        var last = study.sample(0).players.first.hips;
        for (double t = 0; t <= wrong.duration; t += 1 / 60) {
          final hips = study.sample(t).players.first.hips;
          expect((hips - last).length, lessThan(.12), reason: wrong.name);
          last = hips;
        }
      }
    }
    expect(mistakeOf(null), isNull);
    expect(mistakeOf(mistakes), isNull);
  });

  test('both start every step together', () {
    for (int i = 0; i < mistakes; i++) {
      final d = Duel(curriculum()[i], mistakeOf(i)!, Orbit(), wrong: true);
      for (int k = 0; k < d.count; k++) {
        final t = d.start(k) + 1e-6;
        expect(d.step(t), k);
        for (final m in [d.left, d.right]) {
          if (k < m.steps.length) expect(m.index(d.moment(m, t)), k);
        }
      }
      for (final m in [d.left, d.right]) {
        expect(d.moment(m, d.length), closeTo(m.duration, 1e-6));
        var last = 0.0;
        for (double t = 0; t < d.length; t += .01) {
          final now = d.moment(m, t);
          expect(now, greaterThanOrEqualTo(last - 1e-9));
          last = now;
        }
      }
      d.together = false;
      expect(d.moment(d.left, .3), .3);
      expect(d.moment(d.left, 99), d.left.duration);
    }
    final [a, b] = Duel.split(const Size(800, 400));
    expect((a.width, b.right, a.overlaps(b)), (398.5, 800, false));
    final [c, e] = Duel.split(const Size(300, 500));
    expect((c.height, e.bottom, c.overlaps(e)), (248.5, 500, false));
  });

  for (final size in const [
    Size(320, 640),
    Size(393, 873),
    Size(873, 393),
    Size(1280, 800),
  ]) {
    testWidgets('a lesson beside its mistake at $size', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final dir = Directory.systemTemp.createTempSync('playmaker-compare');
      addTearDown(() => dir.deleteSync(recursive: true));
      final lib = Library(dir)..read('[]');
      final lesson = footworkLessons()[12];
      await t.pumpWidget(
        MaterialApp(
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Practice(lib, lesson),
        ),
      );
      Future<void> settle() async {
        for (int i = 0; i < 12; i++) {
          await t.pump(const Duration(milliseconds: 60));
        }
      }

      Future<void> press(Finder f) async {
        await t.ensureVisible(f);
        await settle();
        await t.tap(f);
        await settle();
      }

      await settle();
      await press(find.text('Compare'));
      expect(find.text('A third step'), findsOneWidget);
      for (int i = 0; i < 3; i++) {
        await press(find.byTooltip('Next step'));
      }
      expect(find.textContaining('Possible travel.'), findsOneWidget);
      await press(find.byTooltip('Previous step'));
      expect(find.textContaining('Possible travel.'), findsNothing);
      await press(find.text('Step by step'));
      await press(find.byTooltip('Play'));
      expect(find.byTooltip('Pause'), findsOneWidget);
      await press(find.byTooltip('Pause'));
      await press(find.text('Another move'));
      await t.scrollUntilVisible(
        find.text('Drop step').first,
        80,
        scrollable: find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await press(find.text('Drop step').first);
      expect(find.text('A third step'), findsNothing);
      expect(find.text('Drop step'), findsOneWidget);
      await press(find.byTooltip('Back'));
      expect(find.byType(Compare), findsNothing);
      expect(t.takeException(), isNull);
    });
  }
}
