import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/acting.dart';
import 'package:playmaker/arena.dart' show Pace;
import 'package:playmaker/main.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/storage.dart';
import '../tool/review.dart' show drill;

void main() {
  test('detail drops only when playback really stutters', () {
    int steps(int Function(int i) ms, [int frames = 600]) {
      final pace = Pace();
      return [
        for (int i = 0; i < frames; i++)
          if (pace.stutters(Duration(milliseconds: ms(i)))) i,
      ].length;
    }

    expect(steps((i) => 17), 0);
    expect(steps((i) => i % 10 == 0 ? 33 : 17), 0);
    expect(steps((i) => i < 60 ? 200 : 17), 0);
    expect(steps((i) => 33), 9);
    expect(steps((i) => 33, 120), 1);
    expect(steps((i) => i.isEven ? 33 : 17), 9);
  });

  final seed = File('assets/plays.json').readAsStringSync();
  final clips = Captures(
    File('assets/motion.bin').readAsBytesSync().buffer.asByteData(),
  );
  Library device() {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    return Library(dir)..read('[]');
  }

  test('older and unknown plays keep the first 3D style', () {
    for (final p in Play.decodeAll(seed)) {
      expect(p.look.style, '');
      expect(p.toJson().containsKey('style'), false);
    }
    final play = drill('five').toJson();
    expect(Play.parse({...play, 'style': 'hologram'}).look.style, '');
    expect(Play.parse({...play, 'style': 7}).look.style, '');
  });
  test('the 3D style is saved, shared and copied with the play', () {
    final pc = device(), phone = device();
    final play = drill('five')..look.style = Look.cinema;
    pc.add(play);
    pc.load();
    expect(pc.plays.single.look.style, Look.cinema);
    expect(pc.plays.single.look.copy().style, Look.cinema);
    phone.receive(Play.decodeAll(Library.bundle(pc.plays)).single);
    phone.load();
    expect(phone.plays.single.look.style, Look.cinema);
    // Going back leaves no trace, so older versions read the same file.
    play.look.style = '';
    pc.save(play);
    pc.load();
    expect(pc.plays.single.toJson().containsKey('style'), false);
  });
  test('the style never changes who is where, or when', () {
    for (final name in ['five', 'pullup', 'handoff']) {
      final a = Acting(drill(name));
      final b = Acting(drill(name), above: 2.42, finish: 2.5, settle: .9);
      for (double t = 0; t < a.movie.total / 1000; t += .05) {
        for (int i = 0; i < a.actors.length; i++) {
          expect(b.actors[i].place(t), a.actors[i].place(t));
        }
        final p = a.ball(t), q = b.ball(t);
        expect(p == null, q == null);
        if (p != null) {
          expect(Offset(p.x - q!.x, p.z - q.z).distance, lessThan(1e-5));
        }
      }
    }
  });

  final plays = {
    for (final n in [
      'screen', 'left', 'layup', 'shot', 'pullup', 'bounce', 'pass', //
      'catch', 'handoff', 'paces', 'walk', 'sprint', 'brake', 'jumpstop',
      'run', 'cross', 'guard', 'defense', 'crowded', 'five',
    ])
      n: () => drill(n),
    for (final (i, p) in Play.decodeAll(seed).indexed) 'sample $i': () => p,
  };
  for (final MapEntry(key: name, value: make) in plays.entries) {
    test('captured movement holds together in $name', () {
      final acting = Acting(make(), above: 2.42, finish: 2.5, settle: .9);
      final cast = [
        for (final a in acting.actors)
          if (a.person) Performer(a, clips),
      ];
      const dt = 1 / 60;
      for (final p in cast) {
        Figure? last;
        var before = false;
        for (double t = 0; t <= acting.total; t += dt) {
          final here = p.actor.here(t), f = p.pose(t);
          for (final (k, v) in f.at.indexed) {
            expect(v.length.isFinite, true, reason: 'bone $k at $t');
          }
          final hips = f.at[Bone.pelvis], at = p.actor.place(t);
          expect(
            (Offset(hips.x, hips.z) - at).distance,
            lessThan(.33),
            reason: 'away from the play at $t',
          );
          for (int s = 0; s < 2; s++) {
            expect(f.at[Bone.toe + s].y, greaterThan(-.03), reason: '$t');
            // Bones keep their length: nothing is torn apart.
            expect(
              (f.at[Bone.upper + s] - f.at[Bone.fore + s]).length,
              closeTo(Performer.upperArm, .02),
            );
            expect(
              (f.at[Bone.thigh + s] - f.at[Bone.shin + s]).length,
              closeTo(Performer.thigh, .02),
            );
          }
          if (last != null && before && here) {
            for (int s = 0; s < 2; s++) {
              if (f.planted[s] && last.planted[s]) {
                expect(
                  (f.sole[s] - last.sole[s]).length,
                  lessThan(.004),
                  reason: 'a planted foot slides at $t',
                );
              }
            }
            for (int k = 0; k < Bone.count; k++) {
              expect(
                (f.at[k] - last.at[k]).length / dt,
                lessThan(k >= Bone.fore && k < Bone.thigh ? 26 : 19),
                reason: 'bone $k snaps at $t',
              );
            }
          }
          last = f;
          before = here;
        }
      }
    });
  }
  test('hands are on the ball at every release and catch', () {
    for (final name in plays.keys) {
      final acting = Acting(plays[name]!(), above: 2.42, finish: 2.5);
      double start = 0;
      for (final (i, plan) in acting.movie.plans.indexed) {
        for (final f in plan.transfers) {
          for (final (id, u) in [(f.from, f.start), (f.to, f.end)]) {
            final a = acting.actors.where((a) => a.id == id).firstOrNull;
            if (a == null) continue;
            final t = start + u * plan.duration / 1000;
            final ball = acting.ball(t)!, pose = Performer(a, clips).pose(t);
            final gap = min(
              (pose.palm(0) - ball).length,
              (pose.palm(1) - ball).length,
            );
            expect(gap, lessThan(.2), reason: '$name ${f.kind} $id at $t');
          }
        }
        start = acting.movie.ends[i] / 1000;
      }
    }
  });

  testWidgets('the 3D style is chosen for new plays and per video', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(420, 900);
    addTearDown(t.view.reset);
    var value = '', ready = false;
    late StateSetter update;
    Object? asked;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (c, set) {
              update = set;
              return Column(
                children: [
                  Styles(
                    value,
                    (v) => set(() => value = v),
                    ready: (id) => id.isEmpty || ready,
                  ),
                  TextButton(
                    onPressed: () async => asked = await askSeat(
                      c,
                      drill('five')..look.style = Look.cinema,
                    ),
                    child: const Text('video'),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    await t.tap(find.text('Cinema'));
    expect(value, '');
    update(() => ready = true);
    await t.pump();
    await t.tap(find.text('Cinema'));
    await t.pump();
    expect(value, Look.cinema);
    await t.tap(find.text('video'));
    await t.pumpAndSettle();
    await t.tap(find.text('Make video'));
    await t.pumpAndSettle();
    expect((asked as (Object, String, Object)).$2, Look.cinema);
  });
}
