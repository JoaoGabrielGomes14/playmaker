import 'package:playmaker/acting.dart';
import 'package:playmaker/language.dart';
import 'dart:convert';
import 'package:vector_math/vector_math.dart' show Vector3;
import 'package:playmaker/footwork_grip.dart';
import 'dart:io';
import 'package:playmaker/storage.dart';
import 'package:playmaker/trash.dart';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/lessons.dart';
import 'package:playmaker/footwork.dart';
import 'package:playmaker/model.dart';

void main() {
  test('move file and play files remain independent', () {
    final root = Directory.systemTemp.createTempSync();
    addTearDown(() => root.deleteSync(recursive: true));
    final lib = Library(root)..read('[]');
    final move = upUnder();
    lib.moves.save(move);
    lib.load();
    expect(lib.plays, isEmpty);
    final restored = lib.moves.read().single;
    expect(jsonEncode(restored), jsonEncode(move));
    final sent = Exercise.decode(jsonEncode(restored));
    expect(sent.id, move.id);
    final copy = sent.copy();
    expect(copy.id, isNot(sent.id));
    lib.moves.save(copy);
    lib.discardWork(restored);
    expect(lib.moves.read().single.id, copy.id);
    sent.steps.first.feet.first.toe = const Offset(5, 2);
    expect(() => Exercise.decode(jsonEncode(sent)), throwsFormatException);
  });
  test(
    'versioned file persists viewing options, repeat and a reflected hand',
    () {
      final move = curriculum().last;
      move.view
        ..preset('Feet')
        ..angle = .73
        ..speed = .25
        ..defender = true
        ..footprints = false
        ..guides = false
        ..start = .15
        ..end = .57
        ..loop = true;
      final restored = Exercise.decode(move.bundle());
      expect(restored.id, move.id);
      expect(jsonEncode(restored), jsonEncode(move));
      move.view.mirrored = true;
      final mirrored = Exercise.decode(move.bundle());
      expect(mirrored.id, move.id);
      expect(mirrored.rightHanded, true);
      expect(mirrored.view.mirrored, false);
      expect(mirrored.view.defender, true);
      expect(mirrored.view.zoom, move.view.zoom);
      expect(move.rightHanded, false);
      final old = move.toJson()
        ..['footwork'] = 1
        ..remove('id')
        ..remove('settings')
        ..remove('rightHanded');
      final previous = Exercise.decode(jsonEncode(old));
      expect(previous.view.toJson(), Orbit().toJson());
      expect(previous.duration, move.duration);
    },
  );
  test('reject malformed settings, paths, unknown schema and bad contacts', () {
    final m = upUnder();
    for (final change in <void Function(Json)>[
      (j) => j['footwork'] = 5,
      (j) => j['id'] = '../escape',
      (j) => j['steps'][0]['feet'].removeLast(),
      (j) => j['steps'][0]['feet'][0]['contact'] = 'gone',
      (j) => j['steps'][0]['seconds'] = -1,
      (j) => j['settings']['end'] = 0,
      (j) => j['settings']['speed'] = .78,
      (j) => j['settings']['defender'] = 1,
      (j) => j['settings'].remove('zoom'),
    ]) {
      final j = m.toJson();
      change(j);
      expect(() => Exercise.decode(jsonEncode(j)), throwsFormatException);
    }
    for (final text in ['', '{', '[]', jsonEncode(Play('Wrong file'))]) {
      expect(() => Exercise.decode(text), throwsFormatException);
    }
  });
  test('warn on a returned pivot with the ball still held', () {
    final m = upUnder();
    expect(travelHint(m, 8), isNull);
    m.steps[5].feet.last.contact = Contact.planted;
    expect(travelHint(m, 5), contains('travel'));
  });
  test('contest arms stay on their own side of the defender', () {
    final study = Study(upUnder());
    for (double t = 0; t < study.move.duration; t += .02) {
      final p = study.sample(t).players.last;
      for (int i = 0; i < 2; i++) {
        expect(
          (p.hand[i].x - p.neck.x) * (p.shoulder[i].x - p.neck.x),
          greaterThan(0),
        );
        expect((p.elbow[i] - p.hand[i]).length, closeTo(.31, .0001));
      }
    }
  });
  test('a long release clears the net and stays out of the hand', () {
    final move = upUnder()..steps.removeRange(7, 9);
    move.steps.last.seconds = 3;
    final study = Study(move);
    final hit = study.sample(move.at(6)).hit!;
    final rim = study.sample(hit.time).ball!;
    expect(rim.y, closeTo(3.05, 1e-5));
    expect(rim.z, closeTo(hit.rim.dy, 1e-5));
    for (double dt = 0; dt < 3; dt += .01) {
      expect(
        study.sample(move.at(6) + dt).ball!.y,
        greaterThanOrEqualTo(.11999),
      );
    }
    expect(study.sample(move.duration).ball!.y, closeTo(.12, 1e-5));
  });
  test('pivot stays on its toe through the fake, step, lift and release', () {
    final move = upUnder();
    for (final mirror in [false, true]) {
      final study = Study(move, mirrored: mirror);
      final side = mirror ? 0 : 1;
      final anchor = study.moment(0).feet[side].toe + origin;
      for (double t = 0; t <= move.at(4); t += .004) {
        final f = study.sample(t).players.first.foot[side];
        expect(f.planted, isTrue);
        expect(
          (Offset(f.sole.x, f.sole.z) + ahead(f.yaw) * .15 - anchor).distance,
          lessThan(1e-5),
        );
      }
      expect(study.sample(move.at(5)).players.first.foot[side].planted, false);
      expect(
        study.sample(move.at(6)).players.first.foot.every((f) => !f.planted),
        true,
      );
    }
  });
  test(
    'gather, alternate contacts and no pivot after a two-foot second landing',
    () {
      final jump = curriculum().singleWhere(
        (m) => m.name == 'Jump stop on two',
      );
      final stride = curriculum().singleWhere((m) => m.name == 'Stride stop');
      expect(travelHint(jump, 3), isNull);
      jump.steps[4].feet.first.contact = Contact.pivot;
      expect(travelHint(jump, 4), contains('Neither'));
      stride.steps[1].feet.first.contact = Contact.lifted;
      stride.steps[1].feet.last.contact = Contact.planted;
      expect(travelHint(stride, 1), contains('consecutive'));
      final finish = curriculum().last;
      final study = Study(finish);
      final old = study.sample(0).players.first.foot.last;
      final push = study.sample(finish.at(1) * .55).players.first.foot.last;
      expect(push.planted, true);
      expect(push.sole, old.sole);
      expect(push.pitch, greaterThan(old.pitch));
      finish.steps[3].feet.first.contact = Contact.planted;
      expect(travelHint(finish, 3), contains('travel'));
    },
  );
  test('saving a mirrored copy preserves the ball hand, knee and defender', () {
    for (final move in curriculum()) {
      final mirrored = Study(move, mirrored: true);
      final copy = Exercise.decode(jsonEncode(move.copy(mirror: true)));
      expect(copy.rightHanded, true);
      expect(copy.id, isNot(move.id));
      final newSide = Study(copy);
      for (double t = 0; t < move.duration; t += .027) {
        final a = mirrored.sample(t), b = newSide.sample(t);
        expect(a.ball, b.ball);
        for (final i in [0, 1]) {
          expect(a.players[i].hand, b.players[i].hand);
          expect(a.players[i].knee, b.players[i].knee);
        }
      }
    }
  });
  test('awkward angles, crossed heels and split stances stay editable', () {
    final m = Moment('', Shoe(-.09, 0, -38), Shoe(.09, 0, 38));
    expect(stanceHint(m), contains('shoes'));
    m.feet = [Shoe(.2, 0, 0), Shoe(-.2, 0, 0)];
    expect(stanceHint(m), contains('cross'));
    m.feet = [Shoe(-.2, 0, 170), Shoe(.2, 0, 0)];
    expect(stanceHint(m), contains('hips'));
    m.feet = [Shoe(-.53, 0, -25), Shoe(.52, 0, 25)];
    m.weight = 1;
    final study = Study(Exercise('Reach', [m]));
    final p = study.sample(0).players.first;
    for (final i in [0, 1]) {
      expect((p.knee[i] - p.foot[i].ankle).length, closeTo(.45, .0001));
    }
    expect(turn(0, 180, .5), -turn(0, -180, .5));
  });
  for (final move in curriculum()) {
    test('${move.name} timing, symmetry, reach and save round trip', () {
      final restored = Exercise.decode(jsonEncode(move));
      expect(jsonEncode(restored), jsonEncode(move));
      expect(travelHint(move, move.steps.length - 1), isNull);
      for (final m in move.steps) {
        expect(stanceHint(m), isNull, reason: m.name);
      }
      final a = Study(move), b = Study(restored, mirrored: true);
      for (int i = 0; i < move.steps.length; i++)
        expect(move.index(move.at(i)), i);
      for (double t = 0; t <= move.duration; t += .01) {
        final left = a.sample(t), right = b.sample(t);
        final p = left.players.first, q = right.players.first;
        expect(right.ball == null, left.ball == null);
        if (left.ball != null) {
          expect(left.ball!.x + right.ball!.x, closeTo(origin.dx * 2, 1e-5));
          expect(left.ball!.z, closeTo(right.ball!.z, 1e-5));
        }
        for (final i in [0, 1]) {
          final foot = p.foot[i], other = q.foot[1 - i];
          expect(foot.sole.x + other.sole.x, closeTo(origin.dx * 2, 1e-5));
          expect(foot.sole.z, closeTo(other.sole.z, 1e-5));
          expect(foot.sole.y, greaterThanOrEqualTo(-1e-6));
          expect(foot.pitch, inInclusiveRange(0, pi / 2));
          expect((p.hip[i] - p.knee[i]).length, closeTo(.45, 1e-4));
          expect(
            (p.knee[i] - foot.ankle).length,
            closeTo(.45, 1e-4),
            reason: '$t',
          );
          expect((p.elbow[i] - p.hand[i]).length, closeTo(.31, 1e-4));
          expect((p.shoulder[i] - p.elbow[i]).length, closeTo(.30, 1e-4));
        }
      }
    });
  }

  test(
    'pressure, ball grip and shoulder motion remain continuous through the shows',
    () {
      final move = curriculum().singleWhere((m) => m.name == 'Dream Shake');
      final study = Study(move);
      final release = move.at(move.steps.indexWhere((m) => m.hold.released));
      for (double t = .001; t < release; t += .005) {
        final a = study.sample(t), b = study.sample(t - .001);
        expect(
          (a.ball! - b.ball!).length,
          lessThan(.015),
          reason: 'ball at $t',
        );
        final p = a.players.first;
        expect(
          p.hand.map((h) => (h - a.ball!).length).reduce(min),
          lessThan(.17),
          reason: 'grip at $t',
        );
        for (int j = 0; j < 2; j++) {
          expect(
            (p.shoulder[j] - b.players.first.shoulder[j]).length,
            lessThan(.015),
          );
        }
      }
      final shows = [
        for (int i = 0; i < move.steps.length; i++)
          if (move.steps[i].hold == Hold.fake) move.at(i),
      ];
      expect(
        study.sample(shows.first + .22).players.last.foot.first.planted,
        true,
      );
      expect(
        study.sample(shows.last + .22).players.last.foot.first.planted,
        false,
      );
      final held = Study(
        Exercise('Hold', [move.steps.first.copy()..seconds = 2]),
      );
      final a = held.sample(0).players.first, b = held.sample(.5).players.first;
      expect(a.foot.first.sole, b.foot.first.sole);
      expect((a.neck - b.neck).length, inInclusiveRange(.001, .025));
    },
  );
  test('finger pads curl along the ball and open on release', () {
    for (final side in [0, 1]) {
      final ball = Vector3(0, -.013, .139);
      final closed = gripJoints(side, ball, .7).toList();
      final open = gripJoints(side, null, .7).toList();
      expect(closed.length, 12);
      for (final (_, end, r) in closed) {
        expect((end - ball).length, greaterThanOrEqualTo(.119 + r - .000001));
      }
      expect(closed[5].$2.z, greaterThan(open[5].$2.z));
    }
  });
  test('the defender never teleports, skates or crowds, in any move', () {
    final random = Random(7);
    final moves = [
      ...curriculum(),
      for (int k = 0; k < 40; k++)
        () {
          var at = const Offset(0, .6);
          return Exercise('Move $k', [
            for (int i = 0; i < 6; i++)
              () {
                at += Offset(
                  random.nextDouble() - .5,
                  random.nextDouble() * .7 - .5,
                );
                Shoe shoe(double x) => Shoe(
                  at.dx + x,
                  at.dy,
                  random.nextDouble() * 60 - 30,
                  random.nextInt(4) == 0 ? Contact.lifted : Contact.planted,
                );
                return Moment(
                  '',
                  shoe(-.2),
                  shoe(.2),
                  weight: random.nextDouble(),
                  bend: random.nextDouble(),
                  seconds: .15 + random.nextDouble() * .6,
                  hold: Hold.values[random.nextInt(Hold.values.length)],
                );
              }(),
          ]);
        }(),
    ];
    for (final move in moves) {
      final study = Study(move);
      Pose? last;
      for (double t = 0; t < move.duration; t += 1 / 120) {
        final frame = study.sample(t);
        final p = frame.players.last;
        expect(p.hips.storage.every((v) => v.isFinite), true);
        if (last != null) {
          expect((p.hips - last.hips).length, lessThan(.11), reason: move.name);
          for (int i = 0; i < 2; i++) {
            final a = last.foot[i], b = p.foot[i];
            if (a.planted && b.planted)
              expect((a.sole - b.sole).length, lessThan(.012));
          }
        }
        last = p;
      }
    }
    for (final move in curriculum()) {
      final study = Study(move);
      for (double t = 0; t < move.duration; t += .02) {
        final [a, b] = study.sample(t).players;
        expect(
          Offset(a.hips.x - b.hips.x, a.hips.z - b.hips.z).distance,
          greaterThan(.6),
          reason: move.name,
        );
      }
    }
  });
  test('every lesson speaks every language', () {
    for (final language in Language.values.skip(1)) {
      for (final (i, move) in curriculum().indexed) {
        final original = curriculum()[i];
        String known(String key) {
          if (key.isNotEmpty) expect(knows(key), true, reason: key);
          return language.tr(key);
        }

        move.speak(known);
        expect(move.keyPoint, isNot(original.keyPoint));
        expect(Exercise.decode(jsonEncode(move)).name, move.name);
      }
    }
  });
}
