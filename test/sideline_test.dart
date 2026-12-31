import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/court.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/storage.dart';

import 'fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  Library fresh() {
    final dir = Directory.systemTemp.createTempSync('sideline');
    addTearDown(() => dir.deleteSync(recursive: true));
    return Library(dir)..read('[]');
  }

  Play sample() =>
      Play.decode(File('plays/01-backdoor.playmaker').readAsStringSync());

  test('a drawing is kept, and a play without one is stored as before', () {
    final p = sample();
    expect(jsonEncode(p), isNot(contains('"ink"')));
    p.slides[1].ink.add(
      Scribble(0xffd90429, const [Offset(1.234, 2), Offset(3, 4.5)]),
    );
    final q = Play.decode(jsonEncode(p));
    expect(q.slides[0].ink, isEmpty);
    expect(q.slides[1].ink.single.color, 0xffd90429);
    expect(q.slides[1].ink.single.points, const [
      Offset(1.23, 2),
      Offset(3, 4.5),
    ]);
    // A new slide carries on with the players, not with the drawing.
    expect(TransitionPlan(q.slides[1]).advance().ink, isEmpty);
    expect((Stage()..ink = q.slides[1].ink).blank, isFalse);
    for (final bad in [
      [1],
      [1, 2, 3],
      [900, 2],
      ['x', 2],
    ]) {
      final j = jsonDecode(jsonEncode(q)) as Map<String, dynamic>;
      j['slides'][1]['ink'][0]['points'] = bad;
      expect(() => Play.parse(j), throwsA(anything), reason: '$bad');
    }
  });

  for (final size in const [
    Size(320, 640),
    Size(393, 873),
    Size(873, 393),
    Size(1280, 800),
  ]) {
    testWidgets('a board in two taps, kept only if asked, at $size', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final lib = fresh();
      final play = sample()
        ..star = true
        ..name = 'Mine';
      lib.add(play);
      final before = jsonEncode(play);
      await t.pumpWidget(
        MaterialApp(
          theme: skin(false),
          home: Home(lib, onLanguage: (_) {}, theme: (_) {}),
        ),
      );
      await t.pumpAndSettle();
      Finder tip(String s) => find.byTooltip(s);
      Future<void> tap(Finder f) async {
        await t.tap(f);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }

      final way = tip('Courtside').evaluate().isEmpty
          ? find.text('Courtside')
          : tip('Courtside');
      await tap(way);
      // In sight at once: no scrolling between the two taps.
      final card = find.ancestor(
        of: find.text('Mine'),
        matching: find.byType(InkWell),
      );
      final seen = t.getRect(card);
      expect(seen.top + 48, lessThan(size.height));
      await t.tapAt(seen.topCenter + const Offset(0, 24));
      await t.pumpAndSettle();
      expect(find.byType(Slate), findsOneWidget);

      Board board() => t
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((p) => p.painter)
          .whereType<Board>()
          .last;
      Stage slide() => board().live!().$1.stage;
      final middle = t.getCenter(find.byType(Pen));

      // One finger draws at once. A second one changes nothing.
      final one = await t.startGesture(middle, pointer: 1);
      final two = await t.startGesture(
        middle + const Offset(30, 30),
        pointer: 2,
      );
      await one.moveBy(const Offset(40, 0));
      await two.moveBy(const Offset(0, 40));
      await two.up();
      await one.moveBy(const Offset(0, 30));
      await one.up();
      await t.pumpAndSettle();
      expect(slide().ink, hasLength(1));
      expect(slide().ink.single.points, hasLength(3));

      // Clearing is one tap, and can be taken back.
      await t.dragFrom(middle, const Offset(-30, 30));
      await t.pumpAndSettle();
      expect(slide().ink, hasLength(2));
      await tap(tip('Clear the drawing'));
      expect(slide().ink, isEmpty);
      await tap(tip('Undo'));
      expect(slide().ink, hasLength(2));
      await tap(tip('Undo'));
      expect(slide().ink, hasLength(1));

      // The next slide has a drawing of its own.
      await tap(tip('Next slide'));
      expect(slide().ink, isEmpty);
      await tap(tip('Previous slide'));

      // Players move like the magnets of a board, and back.
      await tap(tip('Move players'));
      final view = CourtView(t.getSize(find.byType(Pen)), play.full);
      final from = slide().items.first.pos;
      await t.dragFrom(
        t.getTopLeft(find.byType(Pen)) + view.screen(from),
        Offset(view.scale, 0),
      );
      await t.pumpAndSettle();
      expect(slide().items.first.pos.dx, closeTo(from.dx + 1, .7));
      expect(slide().items.first.pos, isNot(from));
      await tap(tip('Undo'));
      expect(slide().items.first.pos, from);
      expect(slide().ink, hasLength(1));

      // Left without saving: nothing is kept, until the coach says so.
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.byType(Slate), findsNothing);
      expect(lib.plays, hasLength(1));
      expect(jsonEncode(play), before);
      await tap(find.text('Save'));
      expect(lib.plays, hasLength(2));
      expect(jsonEncode(play), before);
      final kept = lib.plays.first;
      expect(kept.name, startsWith('Mine · '));
      expect(kept.id, isNot(play.id));
      expect(kept.star, isFalse);
      expect(kept.look.tone, play.look.tone);
      expect(kept.slides.first.ink, hasLength(1));
      await t.pumpAndSettle(const Duration(seconds: 9));
    });
  }

  testWidgets('a blank board fills with players, and saves once', (t) async {
    final lib = fresh();
    await t.pumpWidget(
      MaterialApp(theme: skin(false), home: Slate(lib, full: true)),
    );
    await t.pumpAndSettle();
    Finder tip(String s) => find.byTooltip(s);
    await t.tap(tip('Move players'));
    await t.pumpAndSettle();
    await t.tap(tip('Save as a play'));
    await t.pumpAndSettle();
    expect(lib.plays, hasLength(1));
    expect(lib.plays.single.full, isTrue);
    expect(lib.plays.single.slides.single.items, hasLength(10));
    // Drawn on after that, it is still the same play.
    await t.tap(find.bySemanticsLabel('Color 2'));
    await t.pumpAndSettle();
    await t.dragFrom(t.getCenter(find.byType(Pen)), const Offset(50, 50));
    await t.pumpAndSettle();
    await t.tap(tip('Save as a play'));
    await t.pumpAndSettle();
    expect(lib.plays, hasLength(1));
    expect(lib.plays.single.slides.single.ink.single.color, 0xffd90429);
    expect(t.takeException(), isNull);
    await t.pumpAndSettle(const Duration(seconds: 9));
  });
}
