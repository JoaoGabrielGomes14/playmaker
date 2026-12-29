import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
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
      for (final p in lib.readRoutines().single.parts) p.skill,
    ];
    await tap(find.text('Ball Handling'));
    expect(find.text('Between, behind and finish'), findsOneWidget);
    await tap(find.text('New movement'));
    // The library is the first list below the cameras.
    Future<void> add(String name) async {
      final item = find.byWidgetPredicate(
        (w) => w is Tooltip && w.message == skillNamed(name).about,
      );
      final list = find.byType(Scrollable).evaluate().firstWhere((e) {
        final box = e.renderObject as RenderBox?;
        return box != null &&
            box.size.width < 260 &&
            box.localToGlobal(Offset.zero).dx < 60;
      });
      final area = find.byElementPredicate((e) => e == list);
      await t.scrollUntilVisible(item, 80, scrollable: area);
      await t.pump(const Duration(milliseconds: 100));
      await tap(item);
      await t.drag(area, const Offset(0, 2000));
      await t.pump(const Duration(milliseconds: 300));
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
    await tap(find.byTooltip('More dribbles'));
    expect(lib.readRoutines().single.parts.first.get('count'), 3);
    await tap(find.text('Left').first);
    expect(lib.readRoutines().single.parts.first.get('hand'), -1);

    // The menu of a move.
    Future<void> menu(String action) async {
      await tap(find.byTooltip('Move options'));
      await tap(find.text(action).last);
    }

    await menu('Duplicate');
    expect(ids(), ['jog', 'jog', 'between', 'behind', 'jog', 'layup']);
    await menu('Delete');
    await menu('Replace');
    expect(find.text('Replace with'), findsOneWidget);
    await add('Walking dribble');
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
    Part between() =>
        lib.readRoutines().single.parts.firstWhere((p) => p.skill == 'between');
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
    expect(find.text('My moves'), findsOneWidget);

    // Shared as a file and opened again, next to the original.
    await tap(find.text('Share'));
    await tap(find.text('Share movement'));
    expect(jsonDecode(lib.text)['handling'], 1);
    await tap(find.byTooltip('Ball Handling'));
    await tap(find.text('Import'));
    await tap(find.text('Keep both'));
    expect(lib.readRoutines().length, 2);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('problems are shown with a way out', (t) async {
    final lib = await open(t, const Size(1280, 860));
    lib.saveRoutine(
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
    expect(lib.readRoutines().single.parts.length, 2);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a path that leaves the court comes back', (t) async {
    final lib = await open(t, const Size(1280, 860));
    lib.saveRoutine(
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
    expect(Motion(lib.readRoutines().single).troubles, isEmpty);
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
          await tap(find.text(lang.tr('Copy & edit')).last);
          await tap(find.text(lang.tr('Between the legs')).last);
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
