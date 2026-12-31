import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/handling.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/skills.dart';
import 'package:playmaker/storage.dart';

import 'fonts.dart';

Routine cued(Cue cue, {double hand = 1, String then = 'layup'}) =>
    Routine(cue.name, [
      Part('jog', set: {'hand': hand}),
      Part('cross', read: Read(cue)),
      Part('jog'),
      Part(then),
    ]);

void main() {
  setUpAll(loadFonts);

  test('the defender moves like a person beside every movement', () {
    final all = [
      ...starters(),
      for (final cue in Cue.values)
        for (final hand in [1.0, -1.0]) cued(cue, hand: hand),
      for (final s in catalogue)
        Routine(s.id, [Part('jog'), if (s.id != 'jog') Part(s.id)]),
    ];
    for (final r in all) {
      for (final room in rooms.values) {
        final m = Motion(r..room = room), d = m.shadow;
        const dt = 1 / 60;
        var last = d.pose(0);
        for (double t = dt; t <= m.total; t += dt) {
          final why = '${r.name} $room at ${t.toStringAsFixed(2)}';
          final p = d.pose(t), at = d.root(t), ball = m.ball(t);
          expect((at - m.root(t)).distance, greaterThan(.68), reason: why);
          expect((at - d.root(t - dt)).distance / dt, lessThan(6.5));
          expect(at.dx, inInclusiveRange(0, 15), reason: why);
          expect(p.hips.y, inInclusiveRange(.5, 1.75), reason: why);
          for (int s = 0; s < 2; s++) {
            // A shoe on the floor stays where it is.
            if (p.foot[s].planted && last.foot[s].planted) {
              expect(
                (p.foot[s].sole - last.foot[s].sole).length,
                lessThan(.002),
                reason: why,
              );
            }
            expect(
              (p.foot[s].ankle - p.hip[s]).length,
              lessThan(.93),
              reason: why,
            );
            // Near the ball, but never on it.
            if (ball != null) {
              expect((p.hand[s] - ball).length, greaterThan(.12), reason: why);
            }
          }
          expect((p.hips - last.hips).length / dt, lessThan(9), reason: why);
          last = p;
        }
      }
    }
  });

  test('each reaction is what it says, to the side the player sees', () {
    for (final hand in [1.0, -1.0]) {
      ({double side, double ahead, double up, double hand}) at(Cue? cue) {
        final r = cued(cue ?? Cue.jump, hand: hand);
        if (cue == null) r.parts[1].read = null;
        final m = Motion(r), t = m.clip(1)!.start;
        final way = rimSpot - m.root(t), f = way / way.distance;
        final d = m.shadow.root(t) - m.root(t);
        var up = 0.0, near = 9.0;
        for (double k = t - .5; k < t + .1; k += .02) {
          final p = m.shadow.pose(k);
          up = max(up, min(p.foot[0].sole.y, p.foot[1].sole.y));
          final b = m.ball(k)!;
          near = [near, for (final h in p.hand) (h - b).length].reduce(min);
        }
        return (
          side: d.dy * f.dx - d.dx * f.dy,
          ahead: d.dx * f.dx + d.dy * f.dy,
          up: up,
          hand: near,
        );
      }

      final plain = at(null);
      expect(at(Cue.left).side, lessThan(plain.side - .2));
      expect(at(Cue.right).side, greaterThan(plain.side + .2));
      expect(at(Cue.back).ahead, greaterThan(plain.ahead + .25));
      expect(at(Cue.close).ahead, lessThan(plain.ahead - .1));
      expect(at(Cue.jump).up, greaterThan(.15));
      expect(at(Cue.reach).hand, lessThan(plain.hand + 1e-6));
    }
  });

  test('the player and the ball never change for the defender', () {
    final plain = cued(Cue.left)..parts[1].read = null;
    final a = Motion(plain), b = Motion(cued(Cue.left)..room = 1.05);
    expect(b.total, a.total);
    for (double t = 0; t < a.total; t += .1) {
      final p = a.sample(t), q = b.sample(t, defender: true);
      expect(p.players.length, 1);
      expect(q.players.length, 2);
      expect(q.players.first.hips, p.players.first.hips);
      expect(q.ball, p.ball);
    }
  });

  test('reads are saved, left out when there are none, and stay readable', () {
    final r = cued(Cue.back)..room = 2.1;
    r.parts[1].read!.answer = 'Pass to the corner';
    final back = Routine.decode(jsonEncode(r));
    expect(back.room, 2.1);
    expect(back.parts[1].read!.cue, Cue.back);
    expect(back.parts[1].read!.right, 'Pass to the corner');
    expect(back.parts[0].read, isNull);
    final plain = jsonEncode(starters().first);
    expect(plain.contains('read'), false);
    expect(plain.contains('room'), false);
    // Something from a later version is left out, the movement still opens.
    final j = jsonDecode(jsonEncode(r)) as Map<String, dynamic>;
    j['parts'][1]['read'] = {'cue': 'dances'};
    j['room'] = 'wide';
    final odd = Routine.decode(jsonEncode(j));
    expect(odd.parts[1].read, isNull);
    expect(odd.room, rooms['Normal']);
  });

  test('three different answers, one of them right', () {
    for (final cue in Cue.values) {
      for (final a in ['', 'My own idea', ...Cue.answers]) {
        final o = Read(cue, a).options;
        expect(o.toSet().length, 3, reason: '$cue $a');
        expect(o, contains(Read(cue, a).right));
      }
    }
  });

  for (final size in const [
    Size(320, 640),
    Size(393, 873),
    Size(873, 393),
    Size(1280, 800),
  ]) {
    for (final language in Language.values) {
      testWidgets('a read is made and practised at $size, ${language.name}', (
        t,
      ) async {
        t.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final dir = Directory.systemTemp.createTempSync();
        addTearDown(() => dir.deleteSync(recursive: true));
        final lib = Library(dir)..read('[]');
        lib.setLanguage(language);
        final r = cued(Cue.left)..parts[1].read = null;
        lib.movements.save(r);
        await t.pumpWidget(
          MaterialApp(
            locale: language.locale,
            supportedLocales: [for (final l in Language.values) l.locale],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Workshop(lib, r, own: true),
          ),
        );
        Future<void> pass() async {
          for (int i = 0; i < 5; i++) {
            await t.pump(const Duration(milliseconds: 120));
          }
        }

        await pass();
        String tr(String s) => language.tr(s);
        Future<void> tap(Finder f) async {
          if (f.evaluate().isEmpty) {
            // Further down in the settings of the slide.
            await t.scrollUntilVisible(
              f,
              60,
              scrollable: find
                  .descendant(
                    of: find.byKey(const ValueKey((false, false, false))),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            );
          }
          await t.ensureVisible(f.first);
          await t.pump();
          await t.tap(f.first);
          await pass();
        }

        expect(r.view.defender, false);
        await tap(
          find.byTooltip(tr('Next slide')).hitTestable().evaluate().isEmpty
              ? find.text(tr('Crossover'))
              : find.byTooltip(tr('Next slide')),
        );
        await tap(find.byType(Switch));
        expect(r.view.defender, true);
        await tap(find.text(tr('Nothing special')));
        await tap(find.text(tr('Steps left')).last);
        expect(r.parts[1].read!.right, 'Go right');
        await tap(find.text(tr('Practise the reads')));
        await t.pump(const Duration(seconds: 4));
        await pass();
        expect(find.text(tr('What now?')), findsOneWidget);
        // Nothing on the screen gives the answer away.
        expect(find.text(tr('Right answer')), findsNothing);
        expect(find.text(tr('Steps left')), findsNothing);
        await tap(find.widgetWithText(FilledButton, tr('Go left')));
        expect(find.text(tr('Not this time')), findsOneWidget);
        await tap(find.text(tr('Look again')));
        await t.pump(const Duration(seconds: 2));
        await pass();
        await tap(find.widgetWithText(FilledButton, tr('Go right')));
        expect(find.text(tr('Right!')), findsOneWidget);
        await tap(find.text(tr('Go on')));
        await t.pump(const Duration(seconds: 8));
        await pass();
        expect(
          find.text(language.tr('{0} of {1} right', 1, 2)),
          findsOneWidget,
        );
        await t.pump(const Duration(seconds: 5));
        expect(t.takeException(), isNull);
        final saved = lib.movements.read().single;
        expect(saved.parts[1].read!.cue, Cue.left);
        expect(saved.view.defender, true);
      });
    }
  }
}
