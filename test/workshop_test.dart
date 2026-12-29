import 'dart:convert';
import 'dart:io';
import 'dart:math' show max, sin;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/handling.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/skills.dart';
import 'package:playmaker/storage.dart';

class _Transfer extends Library {
  String text = '';
  _Transfer(super.directory);
  @override
  Future<String?> exportText(
    String title,
    String text, {
    String suffix = extension,
  }) async {
    expect(suffix, 'playmaker');
    this.text = text;
    return title;
  }

  @override
  Future<String?> pick() async => text;
}

Future<_Transfer> open(WidgetTester t, Size size, [Language? lang]) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  final dir = Directory.systemTemp.createTempSync();
  addTearDown(() => dir.deleteSync(recursive: true));
  final lib = _Transfer(dir)..read('[]');
  if (lang != null) lib.setLanguage(lang);
  await t.pumpWidget(Playmaker(lib));
  await t.pumpAndSettle();
  return lib;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final font in ['Bricolage', 'Figtree']) {
      await (FontLoader(font)..addFont(
            rootBundle.load(
              'assets/${font == 'Bricolage' ? 'bricolagegrotesque' : 'figtree'}.ttf',
            ),
          ))
          .load();
    }
  });

  testWidgets('build, change, undo and share a movement on a computer', (
    t,
  ) async {
    final lib = await open(t, const Size(1280, 860));
    Future<void> tap(Finder f) async {
      await t.tap(f);
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
    }

    Future<void> hold(LogicalKeyboardKey key, {bool shift = false}) async {
      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      if (shift) await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await t.sendKeyEvent(key);
      if (shift) await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await t.pump(const Duration(milliseconds: 300));
    }

    List<String> ids() => [
      for (final p in lib.movements.read().single.parts) p.skill,
    ];
    await tap(find.text('Ball Handling'));
    expect(find.text('Between, behind and finish'), findsOneWidget);
    await tap(find.text('New movement'));
    // The moves are beside the court, also while the movement is empty.
    Future<void> pick(String name) async {
      final item = find.byWidgetPredicate(
        (w) => w is Tooltip && w.message == skillNamed(name).about,
      );
      final area = find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first;
      await t.scrollUntilVisible(item, 80, scrollable: area);
      await t.pump(const Duration(milliseconds: 100));
      await tap(item);
      await t.pump(const Duration(seconds: 6));
    }

    Future<void> add(String name) async {
      if (find.text('How does it start?').evaluate().isEmpty) {
        await tap(find.text('Add slide'));
      }
      await pick(name);
    }

    for (final name in [
      'Jogging dribble',
      'Between the legs',
      'Behind the back',
      'Jogging dribble',
      'Layup',
    ]) {
      await add(name);
    }
    expect(ids(), ['jog', 'between', 'behind', 'jog', 'layup']);
    // A further move goes in before the finish.
    await add('Crossover');
    expect(ids(), ['jog', 'between', 'behind', 'jog', 'cross', 'layup']);
    await hold(LogicalKeyboardKey.keyZ);
    expect(ids().length, 5);
    await hold(LogicalKeyboardKey.keyZ, shift: true);
    expect(ids().length, 6);
    await t.sendKeyEvent(LogicalKeyboardKey.delete);
    await t.pump(const Duration(milliseconds: 300));
    expect(ids(), ['jog', 'between', 'behind', 'jog', 'layup']);

    // Settings: one dribble more, and the other hand.
    for (int i = 0; i < 5; i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await t.pump(const Duration(milliseconds: 300));
    }
    await tap(find.text('More settings'));
    await tap(find.byTooltip('More dribbles'));
    expect(lib.movements.read().single.parts.first.get('count'), 3);
    await tap(find.text('Left').first);
    expect(lib.movements.read().single.parts.first.get('hand'), -1);

    // The menu of a move.
    Future<void> menu(String action) async {
      await tap(find.byTooltip('Slide options'));
      await tap(find.text(action).last);
    }

    await menu('Duplicate');
    expect(ids(), ['jog', 'jog', 'between', 'behind', 'jog', 'layup']);
    await menu('Delete slide');
    await tap(find.widgetWithText(FilledButton, 'Delete'));
    expect(ids().length, 5);
    await menu('Replace');
    expect(find.text('Replace with'), findsOneWidget);
    await pick('Walking dribble');
    expect(ids().length, 5);
    expect(ids().contains('walk'), true);

    // By hand: choose a part, type an exact place, put it back.
    await tap(
      find
          .byWidgetPredicate((w) => w is Text && w.data == 'Between the legs')
          .last,
    );
    await tap(find.text('Adjust by hand'));
    await tap(find.byTooltip('Foot'));
    await tap(find.text('Left').last);
    await tap(find.text('0 cm').first);
    await t.enterText(find.byType(TextField).last, '12');
    await tap(find.text('Save'));
    Part between() => lib.movements.read().single.parts.firstWhere(
      (p) => p.skill == 'between',
    );
    expect(between().edits.values.single.values.single[0].abs(), .12);
    await tap(find.byTooltip('Reset'));
    await tap(find.text('Reset all changes by hand'));
    expect(between().edited, false);
    await hold(LogicalKeyboardKey.keyZ);
    expect(between().edited, true);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pump(const Duration(milliseconds: 300));

    // Kept under a name of its own, with the changes.
    await menu('Save as my move');
    await t.enterText(find.byType(TextField).last, 'Wide between');
    await tap(find.text('Save'));
    expect(lib.readParts().single.name, 'Wide between');
    expect(lib.readParts().single.edited, true);
    await tap(find.text('Add slide'));
    expect(find.text('My moves'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pump(const Duration(milliseconds: 300));

    // Shared as a file and opened again, next to the original.
    await tap(find.text('Share'));
    await tap(find.text('Share movement'));
    expect(jsonDecode(lib.text)['handling'], 1);
    await tap(find.byTooltip('Ball Handling'));
    await tap(find.text('Import'));
    await tap(find.text('Keep both'));
    expect(lib.movements.read().length, 2);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  for (final touch in [false, true]) {
    testWidgets(
      'press the floor to send the player, with ${touch ? 'touch' : 'a mouse'}',
      (t) async {
        if (touch) {
          debugDefaultTargetPlatformOverride = TargetPlatform.android;
        }
        try {
          final lib = await open(
            t,
            touch ? const Size(393, 873) : const Size(1280, 860),
          );
          final kind = touch
              ? PointerDeviceKind.touch
              : PointerDeviceKind.mouse;
          Future<void> wait() async {
            await t.pump(const Duration(milliseconds: 400));
            await t.pump(const Duration(milliseconds: 400));
          }

          Future<void> tap(Finder f) async {
            await t.tap(f);
            await wait();
          }

          List<Part> parts() => lib.movements.read().single.parts;
          await tap(find.text('Ball Handling').first);
          await tap(find.text('New movement'));
          final court = t.getRect(find.byKey(const ValueKey('floor')));
          Offset at(double x, double y) =>
              court.topLeft + Offset(court.width * x, court.height * y);
          Future<void> press(double x, double y) async {
            await t.tapAt(at(x, y), kind: kind);
            await wait();
          }

          // Three presses are one slide with a curve through all of them.
          await press(.32, .62);
          expect(parts().single.way.length, 1);
          await press(.3, .48);
          await press(.6, .45);
          expect(parts().single.way.length, 3);
          expect(find.text('Press further to continue the path'), findsOne);

          // The points stay to be dragged, and only the held one moves.
          final before = [...parts().single.way];
          final hand = await t.startGesture(at(.3, .48), kind: kind);
          await hand.moveBy(const Offset(-20, 12));
          await t.pump(const Duration(milliseconds: 50));
          await hand.moveBy(const Offset(-20, 12));
          await t.pump(const Duration(milliseconds: 50));
          await hand.up();
          await wait();
          final way = parts().single.way;
          expect(way.length, 3);
          expect(way[0], before[0]);
          expect(way[2], before[2]);
          expect((way[1] - before[1]).distance, greaterThan(.3));

          // Done, and the next press is a slide of its own.
          await tap(find.text('Done'));
          await t.pump(const Duration(seconds: 1));
          await press(.5, .75);
          expect(parts().length, 2);
          await tap(find.byTooltip('Undo'));
          expect(parts().length, 1);
          expect(Motion(lib.movements.read().single).troubles, isEmpty);

          // One stroke is a slide that keeps the curve of the line.
          final pen = await t.startGesture(at(.68, .5), kind: kind);
          for (int i = 1; i <= 20; i++) {
            await pen.moveTo(at(.68 + .1 * sin(i * .157), .5 + .016 * i));
            await t.pump(const Duration(milliseconds: 16));
          }
          await pen.up();
          await wait();
          expect(parts().length, 2);
          final curve = parts().last.way;
          expect(curve.length, inInclusiveRange(2, 9));
          expect(
            curve.map((p) => p.dx).reduce(max) - curve.last.dx,
            greaterThan(.4),
          );
          expect(find.text('Done'), findsNothing);

          // Two fingers move the court and never draw.
          if (touch) {
            final a = await t.startGesture(at(.4, .8), pointer: 7);
            await a.moveBy(const Offset(4, 4));
            final b = await t.startGesture(at(.6, .8), pointer: 8);
            for (int i = 0; i < 6; i++) {
              await a.moveBy(const Offset(0, -12));
              await b.moveBy(const Offset(0, -12));
              await t.pump(const Duration(milliseconds: 16));
            }
            await a.up();
            await b.up();
            await wait();
            expect(parts().length, 2);
          }
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 6));
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );
  }

  testWidgets('hold and drag a slide to another place by touch', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      final lib = await open(t, const Size(393, 873));
      lib.movements.save(
        Routine('Order', [Part('jog'), Part('cross'), Part('spin')]),
      );
      await t.tap(find.text('Ball Handling').first);
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.text('Order'));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
      final hold = await t.startGesture(t.getCenter(find.text('Crossover')));
      await t.pump(const Duration(milliseconds: 700));
      for (int i = 0; i < 6; i++) {
        await hold.moveBy(const Offset(-22, 0));
        await t.pump(const Duration(milliseconds: 60));
      }
      await hold.up();
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
      expect(
        [for (final p in lib.movements.read().single.parts) p.skill],
        ['cross', 'jog', 'spin'],
      );
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 6));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('changing a ready-made movement makes a copy', (t) async {
    final lib = await open(t, const Size(1280, 860));
    Future<void> tap(Finder f) async {
      await t.tap(f);
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
    }

    final original = jsonEncode(starters().first);
    await tap(find.text('Ball Handling'));
    await tap(find.text('Between, behind and finish'));
    expect(lib.movements.read(), isEmpty);
    await tap(find.text('Sprint'));
    expect(find.textContaining('Saved as your own copy'), findsOneWidget);
    expect(lib.movements.read().single.name, 'Between, behind and finish copy');
    expect(lib.movements.read().single.parts.first.skill, 'sprint');
    expect(jsonEncode(starters().first).length, original.length);
    // Again, and it is still the same copy.
    await tap(find.text('Walk'));
    expect(lib.movements.read().length, 1);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('problems are shown with a way out', (t) async {
    final lib = await open(t, const Size(1280, 860));
    lib.movements.save(
      Routine('Twice', [Part('jog'), Part('pickup'), Part('jog')]),
    );
    await t.tap(find.text('Ball Handling'));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.text('Twice'));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Double dribble'), findsOneWidget);
    await t.tap(find.text('Keep dribbling instead'));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Double dribble'), findsNothing);
    expect(lib.movements.read().single.parts.length, 2);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a way that ends under the basket makes room for the finish', (
    t,
  ) async {
    final lib = await open(t, const Size(1280, 860));
    lib.movements.save(
      Routine('Near', [
        Part('jog', way: const [Offset(7.5, 4.2)]),
        Part('cross'),
        Part('layup'),
      ], start: const Offset(7.5, 11)),
    );
    await t.tap(find.text('Ball Handling'));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.text('Near'));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.text('Fit the path to the finish'));
    await t.pump(const Duration(milliseconds: 500));
    final r = lib.movements.read().single;
    expect(Motion(r).troubles, isEmpty);
    // The player still goes where they were sent, only not as far.
    expect(
      (r.parts.first.way.last - const Offset(7.5, 4.2)).distance,
      lessThan(3),
    );
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a path that leaves the court comes back', (t) async {
    final lib = await open(t, const Size(1280, 860));
    lib.movements.save(
      Routine('Out', [
        Part('jog')..set.addAll({'distance': 12, 'turn': 70}),
        Part('sprint')..set['distance'] = 14,
        Part('sprint')..set['distance'] = 14,
      ])..start = const Offset(12, 10),
    );
    await t.tap(find.text('Ball Handling'));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.text('Out'));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.text('Bring it back onto the court'));
    await t.pump(const Duration(milliseconds: 500));
    expect(Motion(lib.movements.read().single).troubles, isEmpty);
    await t.pumpWidget(const SizedBox());
  });

  for (final lang in Language.values) {
    for (final size in const [
      Size(320, 640),
      Size(393, 873),
      Size(873, 393),
      Size(800, 1200),
      Size(1024, 700),
    ]) {
      testWidgets('every part of the editor fits $size in ${lang.label}', (
        t,
      ) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        try {
          await open(t, size, lang);
          Future<void> tap(Finder f) async {
            await t.ensureVisible(f);
            await t.pump(const Duration(milliseconds: 200));
            await t.tap(f);
            await t.pump(const Duration(milliseconds: 500));
            await t.pump(const Duration(milliseconds: 500));
          }

          await tap(find.text(lang.tr('Ball Handling')).first);
          await tap(find.text(lang.tr('Between, behind and finish')));
          await tap(find.text(lang.tr('Between the legs')).last);
          final more = find.text(lang.tr('More settings'));
          await t.scrollUntilVisible(
            more,
            60,
            scrollable: find.byType(Scrollable).last,
          );
          await tap(more);
          final adjust = find.text(lang.tr('Adjust by hand'));
          await t.scrollUntilVisible(
            adjust,
            60,
            scrollable: find.byType(Scrollable).last,
          );
          await tap(adjust);
          expect(find.text(lang.tr('Key moment')), findsOneWidget);
          final foot = find.byTooltip(lang.tr('Foot'));
          await t.scrollUntilVisible(
            foot,
            40,
            scrollable: find
                .byWidgetPredicate(
                  (w) => w is Scrollable && w.axis == Axis.vertical,
                )
                .last,
          );
          await tap(foot);
          await tap(find.text(lang.tr('Left')).last);
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 1));
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });
    }
  }
}

Skill skillNamed(String name) => catalogue.firstWhere((s) => s.name == name);
