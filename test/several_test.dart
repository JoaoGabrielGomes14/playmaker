import 'dart:convert';
import 'dart:io';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/acting.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/several.dart';
import 'package:playmaker/court.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/storage.dart';
import 'fonts.dart';

List<Play> coaching() => [
  for (final f in Directory('plays').listSync().whereType<File>())
    if (f.path.endsWith('.playmaker')) ...Play.decodeAll(f.readAsStringSync()),
];
Offset flip(Offset p) => Offset(15 - p.dx, p.dy);

void main() {
  setUpAll(loadFonts);
  test('a mirrored play moves, turns and dribbles as its reflection', () {
    var dribbles = 0, layups = 0;
    for (final a in coaching()) {
      final b = Play.decode(jsonEncode(a));
      mirrorPlay(b);
      final x = Movie(a), y = Movie(b);
      expect(y.ends, x.ends);
      for (var i = 0; i < x.plans.length; i++) {
        final p = x.plans[i], q = y.plans[i];
        for (var u = 0.0; u <= 1; u += .05) {
          for (final id in p.tracks.keys) {
            expect(
              (flip(p.tracks[id]!.at(u)) - q.tracks[id]!.at(u)).distance,
              lessThan(1e-6),
              reason: '${a.name} $i $id',
            );
            expect(
              wrap(p.bearing(id, u) + q.bearing(id, u)).abs(),
              lessThan(1e-6),
            );
          }
        }
        expect(q.layups.values, p.layups.values.map((h) => 1 - h));
        layups += p.layups.length;
        final j = p.dribble(.5), k = q.dribble(.5);
        expect(j == null, k == null);
        if (j != null) dribbles++;
      }
      // Twice is where it began.
      mirrorPlay(b);
      for (final (i, s) in a.slides.indexed) {
        for (final (k, item) in s.items.indexed) {
          final back = b.slides[i].items[k];
          expect((back.pos - item.pos).distance, lessThan(1e-9));
          expect((back.angle - item.angle) % 360, closeTo(0, 1e-9));
        }
      }
      expect(Acting(b).total, Acting(a).total);
    }
    expect(dribbles, greaterThan(3));
    debugPrint('$dribbles dribbles, $layups layups');
  });

  test('a dribble past a defender changes hands in the mirror', () {
    Play drive() => Play('Drive')
      ..slides = [
        Stage()
          ..items = [
            Piece('Attack', const Offset(4, 10), key: 'a'),
            Piece('Defense', const Offset(4.9, 7), key: 'd'),
          ]
          ..owner = 'a'
          ..lines = [
            Line('Dribble', [
              const Offset(4, 10),
              const Offset(4, 3),
            ], from: 'a'),
          ],
      ];
    final a = drive(), b = drive();
    mirrorPlay(b);
    double left(Play p) {
      final plan = Movie(p).plans.single;
      var most = 0.0;
      for (var u = .1; u < .95; u += .02) {
        if (plan.dribble(u) case final beat?) {
          most = most < plan.leftShare(beat, u)
              ? plan.leftShare(beat, u)
              : most;
        }
      }
      return most;
    }

    // The ball stays on the side away from the defender.
    expect(left(a), greaterThan(.9));
    expect(left(b), lessThan(.1));
  });

  test('mirroring one slide keeps it, and the next ones follow', () {
    final p = coaching().firstWhere((p) => p.slides.length > 3);
    final before = p.slides[0].items.map((i) => i.pos).toList();
    final at = p.slides[1].items.map((i) => i.pos).toList();
    mirrorSlide(p, 1);
    expect(p.slides[0].items.map((i) => i.pos), before);
    expect(p.slides[1].items.map((i) => i.pos), at.map(flip));
    final end = TransitionPlan(p.slides[1]).advance();
    for (final i in p.slides[2].items.where((i) => !i.manual)) {
      expect(i.pos, end.find(i.id)!.pos);
    }
  });

  Play four() => Play('Four')
    ..slides = [
      Stage()
        ..items = [
          Piece('Attack', const Offset(2, 5), key: 'a'),
          Piece('Attack', const Offset(6, 7), key: 'b', number: '2'),
          Piece('Attack', const Offset(12, 6), key: 'c', number: '3'),
          Piece('Cone', const Offset(1, 13), key: 'k'),
        ]
        ..owner = 'a'
        ..lines = [
          Line(
            'Pass',
            [const Offset(2, 5), const Offset(6, 7)],
            from: 'a',
            to: 'b',
          ),
          Line('Move', [const Offset(12, 6), const Offset(12, 2)], from: 'c'),
        ],
    ];

  test('things move together and stop at the edge of the court', () {
    final p = four(), s = p.slides[0], c = s.find('c')!, k = s.find('k')!;
    final bunch = Bunch(s, [c, k, s.lines[1]]);
    bunch.move(const Offset(1, .5), false);
    expect(c.pos, const Offset(13, 6.5));
    expect(k.pos, const Offset(2, 13.5));
    expect(s.lines[1].points, const [Offset(13, 6.5), Offset(13, 2.5)]);
    bunch.move(const Offset(50, 50), false);
    expect(c.pos, const Offset(15, 7));
    expect(k.pos, const Offset(4, 14));
    // Players alone may stand behind the line.
    Bunch(s, [c]).move(const Offset(9, 0), false);
    expect(c.pos.dx, 15.45);
  });

  test('an area takes what is wholly in it', () {
    final s = four().slides[0], plan = TransitionPlan(s);
    expect(inside(s, plan, const Rect.fromLTRB(1, 4, 7, 8)), {
      s.find('a'), s.find('b'), s.lines[0], //
    });
    expect(inside(s, plan, const Rect.fromLTRB(11, 4, 13, 8)), {s.find('c')});
  });

  test('aligned in a row, in a column and evenly', () {
    final s = four().slides[0], three = s.items.take(3).toList();
    align(three, Alignments.row);
    expect(three.map((p) => p.pos.dy).toSet(), {6});
    align(three, Alignments.even);
    expect(three.map((p) => p.pos.dx), [2, 7, 12]);
    align(three, Alignments.column);
    expect(three.map((p) => p.pos.dx).toSet(), {7});
    // Too few, or all in one place, changes nothing.
    align(three.take(1), Alignments.row);
    for (final p in three) {
      p.pos = const Offset(3, 3);
    }
    align(three, Alignments.even);
    expect(three.map((p) => p.pos).toSet(), {const Offset(3, 3)});
  });

  test('pasted on the same slide, players are doubled beside', () {
    final p = four(), s = p.slides[0];
    p.slides.add(TransitionPlan(s).advance());
    final copied = Copied(s, [s.find('a')!, s.find('c')!, ...s.lines]);
    final out = copied.paste(p, 0);
    expect(s.items, hasLength(6));
    expect(p.slides[1].items, hasLength(6));
    expect(s.items.map((i) => i.id).toSet(), hasLength(6));
    expect(
      s.items.where((i) => i.kind == 'Attack').map((i) => i.number).toSet(),
      hasLength(5),
    );
    // The cut comes along, the pass does not: the double has no ball.
    expect(s.lines, hasLength(3));
    expect(s.lines.last.kind, 'Move');
    expect(s.owner, 'a');
    expect(out, hasLength(3));
    Play.decode(jsonEncode(p));
  });

  test('pasted on another slide, the same players take their places', () {
    final p = four(), s = p.slides[0];
    p.slides.add(Stage.parse(s.toJson()));
    final n = p.slides[1]..lines = [];
    n.find('a')!.pos = const Offset(9, 9);
    Copied(s, [s.find('a')!, s.lines[0]]).paste(p, 1);
    expect(n.items, hasLength(4));
    expect(n.find('a')!.pos, const Offset(2, 5));
    expect(n.lines.single.to, 'b');

    // In another play, everyone is new and brings the ball.
    final q = Play('Other');
    Copied(s, [...s.items, ...s.lines]).paste(q, 0);
    expect(q.slides[0].items, hasLength(4));
    expect(q.slides[0].lines, hasLength(2));
    expect(q.slides[0].owner, isNotNull);
    Play.decode(jsonEncode(q));
    // And a line alone is repeated from where it ended.
    Copied(s, [s.lines[1]]).paste(p, 0);
    expect(TransitionPlan(s).tracks['c']!.at(1).dy, closeTo(0, .5));
    // Without its player it stays away.
    expect(Copied(s, [s.lines[1]]).paste(Play('Empty'), 0), isEmpty);
  });

  for (final size in const [
    Size(320, 640),
    Size(393, 873),
    Size(873, 393),
    Size(1280, 800),
  ]) {
    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      testWidgets(
        'chosen, moved, copied and deleted with ${kind.name} at $size',
        (t) async {
          t.view
            ..physicalSize = size
            ..devicePixelRatio = 1;
          addTearDown(t.view.reset);
          final dir = Directory.systemTemp.createTempSync('playmaker-several');
          addTearDown(() => dir.deleteSync(recursive: true));
          final lib = Library(dir)..read('[]');
          final start = four()..full = size.width > 1000;
          lib.plays.add(start);
          await t.pumpWidget(
            MaterialApp(
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: Editor(start, lib),
            ),
          );
          await t.pumpAndSettle();
          Stage s() => lib.plays.single.slides.single;
          final board = find
              .byWidgetPredicate(
                (w) =>
                    w is CustomPaint &&
                    w.painter is Board &&
                    !(w.painter as Board).preview &&
                    w.size.isEmpty,
              )
              .last;
          Board painter() => t.widget<CustomPaint>(board).painter as Board;
          Offset at(double x, double y) {
            final box = t.getRect(board);
            return box.topLeft +
                CourtView(box.size, start.full).screen(Offset(x, y));
          }

          Future<void> drag(Offset a, Offset b) async {
            final g = await t.startGesture(a, kind: kind);
            for (var i = 1; i <= 8; i++) {
              await g.moveTo(Offset.lerp(a, b, i / 8)!);
              await t.pump(const Duration(milliseconds: 16));
            }
            await g.up();
            await t.pumpAndSettle();
          }

          Future<void> tap(Offset a) async {
            await t.tapAt(a, kind: kind);
            await t.pumpAndSettle();
          }

          // A box around players 1 and 2 also takes the pass between them.
          await drag(at(.6, 3.6), at(8, 8.6));
          expect(painter().group, hasLength(3));
          expect(find.text('3 selected'), findsOneWidget);
          await drag(at(6, 7), at(7, 9));
          expect(
            (s().find('b')!.pos - const Offset(7, 9)).distance,
            lessThan(.2),
          );
          expect(
            (s().find('a')!.pos - const Offset(3, 7)).distance,
            lessThan(.2),
          );
          expect(s().find('c')!.pos, const Offset(12, 6));

          Future<void> press(String tip) async {
            await t.ensureVisible(find.byTooltip(tip));
            await t.pumpAndSettle();
            await t.tap(find.byTooltip(tip));
            await t.pumpAndSettle();
          }

          await press('Align');
          await t.tap(find.text('In a row'));
          await t.pumpAndSettle();
          final a = painter(),
              wide = CourtView(t.getSize(board), start.full).wide;
          expect(a.group, hasLength(3));
          final (p, q) = (s().find('a')!.pos, s().find('b')!.pos);
          expect(wide ? p.dx - q.dx : p.dy - q.dy, closeTo(0, 1e-9));
          await press('Copy');
          await press('Paste');
          expect(s().items, hasLength(6));
          await press('Delete selection');
          expect(s().items, hasLength(4));
          for (var i = 0; i < 4; i++) {
            await press('Undo');
          }
          expect(s().find('b')!.pos, const Offset(6, 7));

          // One after another, and one out again.
          if (kind == PointerDeviceKind.touch) {
            await press('Select several');
          } else {
            await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          }
          await tap(at(2, 5));
          await tap(at(12, 6));
          await tap(at(1, 13));
          expect(painter().group, {
            s().find('a'),
            s().find('c'),
            s().find('k'),
          });
          await tap(at(12, 6));
          expect(painter().group, {s().find('a'), s().find('k')});
          await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          // Nothing there: nothing chosen.
          await tap(at(9, 11));
          expect(painter().group, isEmpty);
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('the keyboard chooses, copies, nudges and deletes', (t) async {
    t.view
      ..physicalSize = const Size(1280, 800)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final dir = Directory.systemTemp.createTempSync('playmaker-several');
    addTearDown(() => dir.deleteSync(recursive: true));
    final lib = Library(dir)..read('[]');
    lib.plays.add(four());
    await t.pumpWidget(
      MaterialApp(
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Editor(lib.plays.single, lib),
      ),
    );
    await t.pumpAndSettle();
    Stage s() => lib.plays.single.slides.single;
    Future<void> press(LogicalKeyboardKey key, {bool control = false}) async {
      if (control) await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await t.sendKeyEvent(key);
      if (control) await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await t.pumpAndSettle();
    }

    await press(LogicalKeyboardKey.keyA, control: true);
    expect(find.text('6 selected'), findsOneWidget);
    await press(LogicalKeyboardKey.arrowRight);
    await press(LogicalKeyboardKey.arrowUp);
    expect(
      (s().find('a')!.pos - const Offset(2.1, 4.9)).distance,
      lessThan(1e-9),
    );
    await press(LogicalKeyboardKey.keyC, control: true);
    await press(LogicalKeyboardKey.keyV, control: true);
    expect(s().items, hasLength(8));
    await press(LogicalKeyboardKey.delete);
    expect(s().items, hasLength(4));
    await press(LogicalKeyboardKey.keyA, control: true);
    await press(LogicalKeyboardKey.delete);
    expect(s().items, isEmpty);
    expect(s().lines, isEmpty);
    await press(LogicalKeyboardKey.keyZ, control: true);
    expect(s().items, hasLength(4));
    expect(t.takeException(), isNull);
  });

  testWidgets('a slide and a play are mirrored from the menu', (t) async {
    t.view
      ..physicalSize = const Size(393, 873)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final dir = Directory.systemTemp.createTempSync('playmaker-several');
    addTearDown(() => dir.deleteSync(recursive: true));
    final lib = Library(dir)..read('[]');
    final p = four();
    p.slides.add(Stage.parse(p.slides[0].toJson()));
    lib.plays.add(p);
    await t.pumpWidget(
      MaterialApp(
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Editor(p, lib),
      ),
    );
    await t.pumpAndSettle();
    double x(int slide) => lib.plays.single.slides[slide].find('k')!.pos.dx;
    for (final (item, a, b) in [
      ('Mirror the whole play', 14.0, 14.0),
      ('Mirror the whole play', 1.0, 1.0),
      ('Mirror this slide', 14.0, 14.0),
    ]) {
      await t.tap(find.byTooltip('Slide options'));
      await t.pumpAndSettle();
      await t.tap(find.text(item));
      await t.pumpAndSettle();
      expect((x(0), x(1)), (a, b));
    }
  });
}
