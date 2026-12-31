import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/acting.dart';
import 'package:playmaker/court.dart';
import 'package:playmaker/defense.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/storage.dart';
import 'fonts.dart';

const rim = Offset(7.5, 1.575);
Play shooting(Offset from) => Play('Shot')
  ..slides = [
    Stage()
      ..items = [
        Piece('Attack', from, key: 'a'),
        Piece('Attack', const Offset(11, 4), key: 'b', number: '2'),
        Piece('Defense', const Offset(9.5, 3.4), key: 'd', number: '2'),
        Piece('Defense', Offset.lerp(from, rim, .25)!, key: 'e'),
      ]
      ..owner = 'a'
      ..lines = [
        Line('Shot', [from, rim], from: 'a'),
      ],
  ];
Line shot(Play p) => p.slides.first.lines.firstWhere((l) => l.kind == 'Shot');

void main() {
  setUpAll(loadFonts);

  test('the ball comes off the rim on the court, never behind the board', () {
    for (final hoop in const [rim, Offset(7.5, 26.425)]) {
      final far = hoop.dy > 14;
      for (var x = .3; x < 15; x += .7) {
        for (var y = .4; y < 12; y += .7) {
          final from = Offset(x, far ? 28 - y : y);
          final (:contact, :landing) = carom(from, hoop);
          expect((contact - hoop).distance, closeTo(.2, .001));
          final deep = far ? 28 - landing.dy : landing.dy;
          expect(deep, greaterThan(1.6), reason: '$from');
          expect((landing - hoop).distance, inInclusiveRange(1.1, 2.7));
          expect(landing.dx, inInclusiveRange(1, 14));
        }
      }
    }
  });

  test('saved, opened and undone; other shots stay as they were', () {
    final p = shooting(const Offset(2.5, 6));
    final before = jsonEncode(p);
    expect(before, isNot(contains('missed')));
    miss(p, 0, shot(p), missed: true, by: 'd');
    final q = Play.decode(jsonEncode(p));
    expect(shot(q).missed, isTrue);
    expect(shot(q).rebound, 'd');
    // Choosing someone else, and then a make, leaves nothing behind.
    miss(p, 0, shot(p), missed: true, by: 'b');
    expect(p.slides.first.lines.where((l) => l.from == 'd'), isEmpty);
    miss(p, 0, shot(p), missed: false);
    expect(jsonEncode(p), before);
    // Without the rebounder the shot is still there.
    q.remove(0, 'd');
    expect(shot(q).missed, isTrue);
    expect(shot(q).rebound, isNull);
  });

  test('the rebounder has the ball, and goes on with it', () {
    for (final from in const [
      Offset(2.5, 6),
      Offset(7.5, 9),
      Offset(14.2, 1.5),
      Offset(8, 3),
    ]) {
      for (final by in ['a', 'b', 'd', null]) {
        final p = shooting(from);
        miss(p, 0, shot(p), missed: true, by: by);
        final plan = TransitionPlan(p.slides.first);
        expect(plan.finalOwner, by, reason: '$from $by');
        p.slides.add(plan.advance());
        p.propagate(0);
        expect(p.slides[1].owner, by);
        if (by == null) expect(p.slides[1].loose, isNotNull);
        final [up, down] = Movie(p).plans.first.transfers;
        expect(down.start, closeTo(up.end, 1e-9));
        expect(down.end, lessThanOrEqualTo(1));
        expect(
          (up.path.samples.last - down.path.samples.first).distance,
          lessThan(1e-9),
        );
        // In the air long enough to be believed.
        expect((up.end - up.start) * plan.duration, greaterThan(300));

        final acting = Acting(p);
        expect(acting.makes, isEmpty);
        Offset? last;
        double? high;
        var top = 0.0;
        for (var t = 0.0; t < acting.total; t += 1 / 60) {
          final b = acting.ball(t)!;
          final at = Offset(b.x, b.z);
          if (last != null) {
            expect((at - last).distance, lessThan(.45), reason: '$from $by $t');
            expect((b.y - high!).abs(), lessThan(.35), reason: '$from $by $t');
          }
          expect(b.y, greaterThan(.1));
          (last, high, top) = (at, b.y, top > b.y ? top : b.y);
          for (final actor in acting.actors) {
            final pose = actor.pose(t);
            expect(pose.hips.y.isFinite, isTrue);
          }
        }
        expect(top, greaterThan(rimHeight));
        if (by != null) {
          // Caught in the air, with both feet off the floor.
          final who = acting.actors.firstWhere((a) => a.id == by);
          final caught = down.end * plan.duration / 1000;
          final pose = who.pose(caught);
          expect(pose.foot.every((f) => f.sole.y > .15), isTrue);
          final ball = acting.ball(caught)!;
          expect(ball.y, greaterThan(2.2));
          for (final hand in pose.hand) {
            expect((hand - ball).length, lessThan(.55), reason: '$from $by');
          }
        }
      }
    }
  });

  test('defenders box out between their player and the basket', () {
    final p = shooting(const Offset(2.5, 6));
    final s = p.slides.first;
    miss(p, 0, shot(p), missed: true, by: 'b');
    expect(boxOut(p, 0, shot(p)), 2);
    final plan = TransitionPlan(s);
    for (final (d, m) in [('d', 'b'), ('e', 'a')]) {
      final at = plan.tracks[d]!.at(1), man = plan.tracks[m]!.at(1);
      expect((at - rim).distance, lessThan((man - rim).distance));
      expect((at - man).distance, inInclusiveRange(.7, 1.7));
      // Back to the player, eyes on the ball.
      final look = plan.bearing(d, 1);
      expect(wrap(look - bearingOf(rim - at)).abs(), lessThan(1));
    }
    expect(boxOut(p, 0, shot(p)), 0);
  });

  for (final size in const [
    Size(320, 640),
    Size(393, 873),
    Size(873, 393),
    Size(1280, 800),
  ]) {
    testWidgets('chosen in the editor at $size', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final dir = Directory.systemTemp.createTempSync('playmaker-miss');
      addTearDown(() => dir.deleteSync(recursive: true));
      final lib = Library(dir)..read('[]');
      final play = shooting(const Offset(2.5, 6));
      lib.plays.add(play);
      await t.pumpWidget(
        MaterialApp(
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Editor(play, lib),
        ),
      );
      await t.pumpAndSettle();
      final board = find
          .byWidgetPredicate(
            (w) =>
                w is CustomPaint &&
                w.painter is Board &&
                !(w.painter as Board).preview &&
                w.size.isEmpty,
          )
          .last;
      final box = t.getRect(board), view = CourtView(box.size, false);
      Future<void> press(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await t.tapAt(box.topLeft + view.screen(const Offset(6, 2.9)));
      await t.pumpAndSettle();
      await press(find.text('Missed'));
      Line now() => shot(lib.plays.single);
      expect(now().missed, isTrue);
      expect(now().rebound, isNotNull);
      await press(find.byTooltip('Who gets the rebound'));
      await press(find.text('2').last);
      expect(now().rebound, 'b');
      await press(find.byTooltip('Box out'));
      expect(
        lib.plays.single.slides.first.lines.where((l) => l.suggested),
        hasLength(2),
      );
      await press(find.byTooltip('Who gets the rebound'));
      await press(find.text('Nobody').last);
      expect(now().rebound, isNull);
      await press(find.text('Goes in'));
      expect(now().missed, isFalse);
      expect(t.takeException(), isNull);
    });
  }
}
