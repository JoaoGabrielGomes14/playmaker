import 'dart:io';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/icons.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/plan.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/whistle.dart';
import 'fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  Library fresh() {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    return Library(dir)..read('[]');
  }

  void view(WidgetTester t, Size size) {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  test('every pattern points at something, and adds up', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final from = Sources(fresh(), (s) => s);
    for (final p in patterns()) {
      for (final a in p.activities) {
        expect(from.lost(a), isFalse, reason: '${p.name}: ${a.link}');
        for (final text in [a.name, a.note, a.gear, p.name]) {
          if (text.isNotEmpty) expect(knows(text), isTrue, reason: text);
        }
      }
    }
    expect([for (final p in patterns()) p.minutes], [90, 60, 45]);
  });

  for (final (size, language) in const [
    (Size(320, 640), Language.russian),
    (Size(393, 873), Language.portuguese),
    (Size(873, 393), Language.german),
    (Size(1280, 800), Language.english),
  ]) {
    testWidgets('a practice from a pattern at $size', (t) async {
      view(t, size);
      final lib = fresh()..setLanguage(language);
      final p = Play('Horns');
      p.slides.first.items.add(Piece('Attack', const Offset(7, 7)));
      lib.add(p);
      await t.pumpWidget(Playmaker(lib));
      await t.pumpAndSettle();
      Finder text(String s) => find.text(language.tr(s));
      Finder tip(String s) => find.byTooltip(language.tr(s));
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f.first);
        await t.pumpAndSettle();
        await t.tap(f.first);
        await t.pumpAndSettle();
      }

      await tap(text('Practice').last);
      await tap(text('New practice').first);
      await tap(text('Day before a game'));
      Plan saved() => lib.plans.read().single;
      expect(saved().minutes, 45);
      expect(find.text(language.tr('{0} min', 45)), findsWidgets);

      // Add the play, by a click or from the sheet.
      final wide = size.width >= 860;
      if (!wide) {
        await tap(text('Add'));
        await tap(find.text('Horns'));
        await t.tapAt(const Offset(20, 20));
        await t.pumpAndSettle();
      } else {
        await tap(find.text('Horns'));
      }
      expect(saved().activities.last.link, p.id);
      expect(saved().minutes, 55);
      await tap(tip('Undo'));
      expect(saved().minutes, 45);
      await tap(tip('Redo'));
      expect(saved().minutes, 55);

      // Everything about one activity.
      await t.drag(find.byType(ReorderableListView), const Offset(0, 2000));
      await t.pumpAndSettle();
      await tap(text('Warm-up'));
      Finder inside(Finder f) =>
          find.descendant(of: find.byType(AlertDialog), matching: f);
      await tap(inside(tip('More time')));
      // Name, notes, equipment, group.
      await t.ensureVisible(inside(find.byType(TextField)).at(3));
      await t.enterText(inside(find.byType(TextField)).at(3), 'Guards');
      await tap(text('Save'));
      expect(saved().activities.first.group, 'Guards');
      expect(saved().activities.first.minutes, 9);
      expect(find.textContaining('Guards'), findsOneWidget);

      // Two groups at the same time: the shorter one takes no extra time.
      await t.drag(find.byType(ReorderableListView), const Offset(0, 2000));
      await t.pumpAndSettle();
      await tap(
        find.descendant(
          of: find.ancestor(
            of: text('Shooting in pairs'),
            matching: find.byType(IntrinsicHeight),
          ),
          matching: tip('Activity options'),
        ),
      );
      await tap(text('At the same time as the one before'));
      expect(saved().activities[1].along, isTrue);
      expect(saved().minutes, 56 - 8);
    });
  }

  testWidgets('dragged with the mouse, from the library and in the plan', (
    t,
  ) async {
    view(t, const Size(1280, 800));
    final lib = fresh();
    lib.add(Play('Horns'));
    final plan = Plan(
      'Tuesday',
      activities: [Activity('One'), Activity('Two', minutes: 20)],
    );
    await t.pumpWidget(
      MaterialApp(theme: skin(false), home: Planner(lib, plan)),
    );
    await t.pumpAndSettle();
    final g = await t.startGesture(
      t.getCenter(find.text('Horns')),
      kind: PointerDeviceKind.mouse,
    );
    // Tests run as a tablet, where a hold comes before the drag.
    await t.pump(const Duration(milliseconds: 700));
    await g.moveBy(const Offset(60, 0));
    await t.pump();
    await g.moveTo(t.getCenter(find.text('Two')));
    await t.pumpAndSettle();
    await g.up();
    await t.pumpAndSettle();
    expect([for (final a in plan.activities) a.name], ['One', 'Horns', 'Two']);

    final h = await t.startGesture(
      t.getCenter(find.byIcon(I.gripVertical).last),
      kind: PointerDeviceKind.mouse,
    );
    await t.pump(const Duration(milliseconds: 50));
    await h.moveBy(const Offset(0, -30));
    await t.pump(const Duration(milliseconds: 50));
    await h.moveBy(const Offset(0, -170));
    await t.pumpAndSettle();
    await h.up();
    await t.pumpAndSettle();
    expect([for (final a in plan.activities) a.name], ['Two', 'One', 'Horns']);
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await t.pumpAndSettle();
    expect([for (final a in plan.activities) a.name], ['One', 'Horns', 'Two']);
  });

  for (final size in const [
    Size(320, 640),
    Size(393, 873),
    Size(873, 393),
    Size(1280, 800),
  ]) {
    testWidgets('run at the side of the court at $size', (t) async {
      view(t, size);
      final heard = <bool>[];
      Whistle.heard = heard.add;
      addTearDown(() => Whistle.heard = null);
      final plan = Plan(
        'Tuesday',
        activities: [
          Activity(
            'Warm-up',
            minutes: 1,
            note: 'Running and stretching',
            gear: 'Balls',
          ),
          Activity('Shooting at the far basket', group: 'Guards'),
          Activity('Post moves', group: 'Bigs', along: true),
        ],
      );
      final from = Sources(fresh(), (s) => s);
      await t.pumpWidget(
        MaterialApp(
          theme: skin(false),
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () => Navigator.push(
                c,
                MaterialPageRoute(builder: (_) => Courtsider(plan, from)),
              ),
              child: const Text('go'),
            ),
          ),
        ),
      );
      await t.tap(find.text('go'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.text('Warm-up'), findsOneWidget);
      expect(find.textContaining('Shooting at the far basket'), findsOneWidget);
      await t.tap(find.byTooltip('Pause'));
      await t.pump();
      expect(find.byTooltip('Go on'), findsOneWidget);
      await t.tap(find.text('+1 min'));
      await t.pump();
      expect(find.textContaining(RegExp(r'^(1:5\d|2:00)$')), findsOneWidget);
      // Both groups are on at once.
      await t.tap(find.byTooltip('Next activity'));
      await t.pump();
      expect(find.text('10:00'), findsOneWidget);
      expect(find.text('Guards'), findsOneWidget);
      expect(find.text('Bigs', skipOffstage: false), findsOneWidget);
      // Leaving in the middle is asked about.
      await t.tap(find.byTooltip('Stop'));
      await t.pumpAndSettle();
      expect(find.text('Stop this practice?'), findsOneWidget);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Finish practice'));
      await t.pumpAndSettle();
      expect(find.text('Practice finished'), findsOneWidget);
      expect(heard, [true]);
      await t.tap(find.text('Done'));
      await t.pumpAndSettle();
      expect(find.text('go'), findsOneWidget);
    });
  }
  test('the sounds are whole and never clip', () {
    for (final s in [Whistle.blow, Whistle.beep]) {
      expect(s.first.abs() + s.last.abs(), lessThan(400));
      expect(s.reduce((a, b) => a > b ? a : b), greaterThan(12000));
      final wav = Whistle.wav(s);
      expect(String.fromCharCodes(wav.take(4)), 'RIFF');
      expect(wav.length, 44 + s.length * 2);
    }
  });
  test('a shared plan brings its plays, and replaces nothing', () {
    final a = fresh(), b = fresh();
    final p = Play('Horns');
    p.slides.first.items.add(Piece('Attack', const Offset(7, 7)));
    a.add(p);
    final plan = Plan(
      'Tuesday',
      activities: [Activity('Horns', topic: Topic.play, link: p.id)],
    );
    a.plans.save(plan);
    final text = a.bundlePlan(plan);
    b.receivePlan(text);
    expect(b.plays.single.id, p.id);
    expect(b.plans.read().single.id, plan.id);
    // Once more: still one of each, and the coach's own change stays.
    b.plays.single.name = 'Mine';
    b.receivePlan(text);
    expect((b.plays.length, b.plays.single.name), (1, 'Mine'));
    expect(b.plans.read().length, 1);
    expect(() => b.receivePlan('{"practice":1}'), throwsFormatException);
  });
}
