import 'dart:math';
import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/acting.dart';
import 'package:playmaker/drills.dart';
import 'package:playmaker/footwork.dart';
import 'package:playmaker/handling.dart';
import 'package:playmaker/skills.dart';
import 'package:vector_math/vector_math.dart';

double seg(Vector3 a, Vector3 b, Vector3 c, Vector3 d) {
  var m = 9.0;
  for (var i = 0; i <= 8; i++)
    for (var j = 0; j <= 8; j++) {
      final l = ((a + (b - a) * (i / 8)) - (c + (d - c) * (j / 8))).length;
      if (l < m) m = l;
    }
  return m;
}

// Depth inside an elliptical trunk, in metres.
double trunk(Pose p, Vector3 q, double r) {
  final axis = p.neck - p.hips, len = axis.length, a = axis / len;
  final d = q - p.hips;
  final h = d.dot(a);
  if (h < 0 || h > len + .02) return 0;
  final o = d - a * h;
  final right = Vector3(cos(p.chestYaw), 0, sin(p.chestYaw));
  final x = o.dot(right), z = sqrt(max(0, o.length2 - x * x));
  final w = .135 + r, k = .085 + r; // slim: only a clear intrusion counts
  final e = sqrt(x * x / (w * w) + z * z / (k * k));
  return e >= 1 ? 0 : (1 - e) * k;
}

final worst = <String, (double, double)>{};

// Legs may brush past each other, arms and ball must stay out of the trunk.
void note(String k, double v, double t) {
  final limit = k.contains('trunk') || k.contains('head') ? .012 : .035;
  if (v > limit && v > (worst[k]?.$1 ?? 0)) worst[k] = (v, t);
}

void look(String name, Pose p, Vector3? ball, double t) {
  final head = p.neck + Vector3(0, .17, 0);
  for (int s = 0; s < 2; s++) {
    for (final u in [.3, .5, .7, .85, 1.0])
      note(
        '$name forearm$s-trunk',
        trunk(p, p.elbow[s] + (p.hand[s] - p.elbow[s]) * u, .032),
        t,
      );
    note('$name elbow$s-trunk', trunk(p, p.elbow[s], .035), t);
    for (final u in [.5, .8, 1.0])
      note(
        '$name hand$s-head',
        .125 - ((p.elbow[s] + (p.hand[s] - p.elbow[s]) * u) - head).length,
        t,
      );
    for (final u in [.6, 1.0])
      note(
        '$name knee$s-trunk',
        trunk(p, p.hip[s] + (p.knee[s] - p.hip[s]) * u, .05),
        t,
      );
    for (int o = 0; o < 2; o++) {
      note(
        '$name forearm$s-thigh$o',
        .095 -
            seg(
              p.elbow[s],
              p.hand[s],
              p.hip[o] + (p.knee[o] - p.hip[o]) * .25,
              p.knee[o],
            ),
        t,
      );
    }
  }
  note(
    '$name shins',
    .09 - seg(p.knee[0], p.foot[0].ankle, p.knee[1], p.foot[1].ankle),
    t,
  );
  note(
    '$name thighs',
    .12 -
        seg(
          p.hip[0] + (p.knee[0] - p.hip[0]) * .5,
          p.knee[0],
          p.hip[1] + (p.knee[1] - p.hip[1]) * .5,
          p.knee[1],
        ),
    t,
  );
  note(
    '$name forearms',
    .06 - seg(p.elbow[0], p.hand[0], p.elbow[1], p.hand[1]),
    t,
  );
  if (ball != null) {
    note('$name ball-trunk', trunk(p, ball, .11), t);
    note('$name ball-head', .22 - (ball - head).length, t);
    for (int o = 0; o < 2; o++) {
      note(
        '$name ball-thigh$o',
        .175 - seg(ball, ball, p.hip[o], p.knee[o]),
        t,
      );
      note(
        '$name ball-shin$o',
        .16 - seg(ball, ball, p.knee[o], p.foot[o].ankle),
        t,
      );
    }
  }
}

void main() {
  setUp(worst.clear);

  test('no limb and no ball goes through a body in the footwork lessons', () {
    for (final m in footworkLessons()) {
      final s = Study(m);
      for (double t = 0; t < m.duration; t += .02) {
        final f = s.sample(t);
        look(m.name, f.players[0], f.ball, t);
        look('${m.name}, defender', f.players[1], null, t);
      }
    }
    expect(worst, isEmpty);
  });

  test('nor in any ball handling move or ready-made movement', () {
    for (final r in [
      ...starters(),
      for (final s in catalogue)
        for (final h in [1.0, -1.0])
          Routine('${s.id} $h', [
            Part(s.id, set: {if (s.option('hand') != null) 'hand': h}),
            if (!s.finishes && s.id != 'pass') Part('cross'),
          ], start: const Offset(6, 9)),
    ]) {
      final m = Motion(r);
      for (double t = 0; t < m.total; t += .02) {
        final f = m.sample(t);
        look(r.name, f.players[0], f.ball, t);
      }
    }
    expect(worst, isEmpty);
  });
}
