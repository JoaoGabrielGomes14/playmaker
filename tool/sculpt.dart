import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'package:vector_math/vector_math.dart';

// dart run tool/sculpt.dart assets/figure.bin
// Sculpts the player of the cinematic 3D style out of smooth distances, and
// writes it as a mesh with bone weights. Arms are held out while sculpting,
// so that they do not melt into the trunk.

typedef Field = double Function(Vector3 p);

// The bones, in the order of Bone in lib/performer.dart.
const pelvis = 0, belly = 1, chest = 2, neck = 3, head = 4, clavicle = 5;
const upper = 7, elbow = 9, fore = 11, hand = 13, fingers = 15;
const thigh = 17, knee = 19, shin = 21, foot = 23, toe = 25, bones = 27;
const armLength = .3, foreLength = .265, thighLength = .455, shinLength = .445;

/// How far the arms and legs are spread while sculpting.
const spreadArm = 1.15, spreadLeg = .1;

double smin(double a, double b, double k) {
  final h = max(0.0, k - (a - b).abs()) / k;
  return min(a, b) - h * h * k * .25;
}

double smax(double a, double b, double k) => -smin(-a, -b, k);
double mix(double a, double b, double t) => a + (b - a) * t;
double ease(double x) {
  final t = x.clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// A limb whose thickness follows [r] along the way from [a] to [b].
double limb(Vector3 p, Vector3 a, Vector3 b, List<double> r) {
  final d = b - a, t = ((p - a).dot(d) / d.length2).clamp(0.0, 1.0);
  final k = t * (r.length - 1), i = min(k.floor(), r.length - 2);
  final radius = mix(r[i], r[i + 1], ease(k - i));
  return (p - (a + d * t)).length - radius;
}

double ellipsoid(Vector3 p, Vector3 c, Vector3 r) {
  final q = p - c;
  final k = Vector3(q.x / r.x, q.y / r.y, q.z / r.z).length;
  final g = Vector3(
    q.x / (r.x * r.x),
    q.y / (r.y * r.y),
    q.z / (r.z * r.z),
  ).length;
  return g < 1e-9 ? -min(r.x, min(r.y, r.z)) : k * (k - 1) / g;
}

/// A trunk through ellipses of (height, half width, half depth, back).
double trunk(Vector3 p, List<(double, double, double, double)> rings) {
  final y = p.y.clamp(rings.last.$1, rings.first.$1);
  int i = 0;
  while (i < rings.length - 2 && y < rings[i + 1].$1) {
    i++;
  }
  final a = rings[i], b = rings[i + 1];
  final t = ease((a.$1 - y) / (a.$1 - b.$1));
  final w = mix(a.$2, b.$2, t), d = mix(a.$3, b.$3, t);
  final x = p.x, z = p.z - mix(a.$4, b.$4, t);
  // Between an ellipse and a box, as ribs and hips are.
  final k = pow(
    pow((x / w).abs(), 2.35) + pow((z / d).abs(), 2.35),
    1 / 2.35,
  ).toDouble();
  final g = sqrt(pow(x / (w * w), 2) + pow(z / (d * d), 2));
  final flat = k < 1e-6 ? -min(w, d) : k * (k - 1) / max(g, 1e-6);
  final side = min(flat, 0.0).abs() < min(w, d) ? flat : -min(w, d);
  final up = (p.y - y).abs();
  return up == 0 ? side : sqrt(pow(max(side, 0), 2) + up * up) + min(side, 0);
}

class Rig {
  final at = List.generate(bones, (_) => Vector3.zero());
  final turn = List.generate(bones, (_) => Matrix3.identity());
  Rig() {
    at[pelvis] = Vector3(0, .985, 0);
    at[belly] = Vector3(0, 1.085, 0);
    at[chest] = Vector3(0, 1.255, 0);
    at[neck] = Vector3(0, 1.535, 0);
    at[head] = Vector3(0, 1.635, 0);
    for (int s = 0; s < 2; s++) {
      final sign = s == 0 ? -1.0 : 1.0;
      // Raised arms lift the shoulders, as in Performer.
      final arm = Matrix3.rotationZ(sign * spreadArm);
      final down = arm.transformed(Vector3(0, -1, 0));
      at[clavicle + s] = Vector3(.03 * sign, 1.485, 0);
      at[upper + s] = Vector3(.185 * sign, 1.48, 0);
      at[elbow + s] = at[fore + s] = at[upper + s] + down * armLength;
      at[hand + s] = at[fore + s] + down * foreLength;
      at[fingers + s] = at[hand + s] + down * .09;
      for (final b in [upper, elbow, fore, hand, fingers]) {
        turn[b + s] = arm;
      }
      final leg = Matrix3.rotationZ(sign * spreadLeg);
      final low = leg.transformed(Vector3(0, -1, 0));
      at[thigh + s] = Vector3(.092 * sign, .985, 0);
      at[knee + s] = at[shin + s] = at[thigh + s] + low * thighLength;
      at[foot + s] = at[shin + s] + low * shinLength;
      at[toe + s] = at[foot + s] + Vector3(0, -.06, -.14);
      for (final b in [thigh, knee, shin]) {
        turn[b + s] = leg;
      }
    }
  }

  /// [p] as seen from a bone.
  Vector3 local(int bone, Vector3 p) =>
      turn[bone].transposed().transformed(p - at[bone]);
}

final rig = Rig();

/// The nearer side: everything comes in mirrored pairs.
int near(Vector3 p) => p.x < 0 ? 0 : 1;
double signOf(int s) => s == 0 ? -1 : 1;

double handShape(Vector3 p, int s) {
  // Hanging down, thumb forward, palm to the body.
  final q = rig.local(hand + s, p), sign = signOf(s);
  final x = q.x * sign;
  final m = Vector3(x, q.y, q.z);
  var d = limb(m, Vector3(0, .05, 0), Vector3(0, -.012, 0), [.0285, .0265]);
  final palm = ellipsoid(m, Vector3(0, -.05, 0), Vector3(.0165, .054, .0425));
  d = smin(d, palm, .026);
  // Four fingers, each with a slight bend, and a thumb set apart.
  const lengths = [.078, .088, .083, .066];
  var row = 9.0;
  for (int i = 0; i < 4; i++) {
    final z = -.0305 + i * .0203, fan = (i - 1.5) * .006;
    final a = Vector3(0, -.088, z);
    final b = Vector3(-.008, -.088 - lengths[i] * .5, z + fan * .5);
    final c = Vector3(-.026, -.088 - lengths[i], z + fan);
    final one = min(
      limb(m, a, b, const [.0103, .0098]),
      limb(m, b, c, const [.0098, .0082]),
    );
    row = min(row, one);
  }
  d = smin(d, row, .011);
  final t1 = Vector3(-.006, -.022, -.03), t2 = Vector3(-.018, -.062, -.062);
  final t3 = Vector3(-.028, -.094, -.07);
  final thumb = min(
    limb(m, t1, t2, const [.0165, .0122]),
    limb(m, t2, t3, const [.0122, .0095]),
  );
  return smin(d, thumb, .014);
}

double armShape(Vector3 p, int s) {
  final a = rig.at[upper + s], b = rig.at[fore + s], c = rig.at[hand + s];
  final up = limb(p, a, b, const [.053, .0525, .0475, .0415, .0385]);
  final low = limb(p, b, c, const [.0385, .0425, .0385, .0315, .0275]);
  return smin(up, low, .018);
}

double legShape(Vector3 p, int s) {
  final a = rig.at[thigh + s], b = rig.at[shin + s], c = rig.at[foot + s];
  final up = limb(p, a, b, const [.088, .086, .077, .066, .0555]);
  final calf = limb(p + Vector3(0, 0, -.012), b, c, const [
    .049,
    .0555,
    .051,
    .0385,
    .0335,
  ]);
  final kneecap = ellipsoid(
    p,
    b + Vector3(0, .0, -.016),
    Vector3(.043, .053, .044),
  );
  return smin(smin(up, calf, .03), kneecap, .02);
}

const ribs = [
  (1.50, .118, .068, .004),
  (1.462, .158, .087, .004),
  (1.40, .168, .1, .0),
  (1.32, .163, .105, -.002),
  (1.22, .146, .097, -.002),
  (1.12, .133, .09, .0),
  (1.05, .137, .093, .004),
  (.98, .147, .103, .008),
  (.92, .138, .098, .008),
];

double skin(Vector3 p) {
  final s = near(p);
  // Head: an egg with a jaw, a brow and nothing else. No face.
  var skull = ellipsoid(
    p,
    Vector3(0, 1.772, .006),
    Vector3(.0755, .098, .0945),
  );
  final jaw = ellipsoid(p, Vector3(0, 1.706, -.032), Vector3(.054, .068, .06));
  skull = smin(skull, jaw, .05);
  final brow = ellipsoid(
    p,
    Vector3(0, 1.757, -.078),
    Vector3(.021, .046, .018),
  );
  skull = smin(skull, brow, .034);
  final ear = ellipsoid(
    Vector3(p.x.abs(), p.y, p.z),
    Vector3(.076, 1.752, .012),
    Vector3(.0085, .025, .015),
  );
  skull = smin(skull, ear, .009);
  final column = limb(p, Vector3(0, 1.47, .01), Vector3(0, 1.69, .012), const [
    .066,
    .053,
    .0515,
    .054,
  ]);
  var d = smin(skull, column, .028);
  var body = trunk(p, ribs);
  final slope = limb(
    p,
    Vector3(0, 1.535, .012),
    Vector3(.15 * signOf(s), 1.487, .004),
    const [.043, .046],
  );
  final cap = ellipsoid(p, rig.at[upper + s], Vector3(.066, .062, .062));
  body = smin(smin(body, slope, .045), cap, .05);
  d = smin(d, body, .04);
  d = smin(d, armShape(p, s), .034);
  d = smin(d, handShape(p, s), .012);
  return smin(d, legShape(p, s), .045);
}

/// Folds of loose cloth, stronger further down.
double folds(Vector3 p, double k) {
  final turn = atan2(p.z, p.x);
  return k *
      (sin(turn * 5 + p.y * 17) * .5 +
          sin(turn * 9 - p.y * 23 + 1.3) * .32 +
          sin(p.y * 41 + turn * 3) * .18);
}

const vest = [
  (1.522, .118, .07, .004),
  (1.468, .166, .098, .004),
  (1.40, .186, .119, .0),
  (1.31, .186, .125, -.002),
  (1.2, .176, .12, -.001),
  (1.09, .17, .118, .002),
  (1.0, .176, .125, .006),
  (.95, .18, .13, .008),
];

/// A loose tank top, cut out around the neck and arms.
double shirt(Vector3 p) {
  final s = near(p), sign = signOf(s);
  var d = trunk(p, vest);
  final strap = limb(
    p,
    Vector3(.045 * sign, 1.543, .006),
    Vector3(.128 * sign, 1.512, .004),
    const [.05, .052],
  );
  d = smin(d, strap, .04);
  d += folds(p, .0042 * ease((1.36 - p.y) / .3) + .0008);
  final collar = ellipsoid(
    p,
    Vector3(0, 1.585, -.045),
    Vector3(.082, .088, .105),
  );
  d = smax(d, -collar, .008);
  // The arm hole follows the shoulder.
  final hole = ellipsoid(
    p,
    Vector3(.234 * sign, 1.462, -.004),
    Vector3(.07, .089, .125),
  );
  return smax(d, -hole, .008);
}

/// Wide shorts to just above the knee, open below.
double shorts(Vector3 p) {
  final s = near(p), q = rig.local(thigh + s, p);
  final waist = trunk(p, const [
    (1.045, .15, .107, .006),
    (.98, .166, .121, .008),
    (.9, .17, .127, .008),
    (.86, .165, .125, .006),
  ]);
  // Out and forward a little, like cloth that swings.
  final t = ((-q.y + .02) / .4).clamp(0.0, 1.0);
  final w = mix(.102, .121, ease(t)), z = mix(.112, .134, ease(t));
  final shift = Vector3(q.x - signOf(s) * .012 * t, q.y, q.z - .004);
  final k = Vector3(shift.x / w, 0, shift.z / z).length;
  var leg = (k - 1) * min(w, z);
  leg = smax(leg, q.y - .0, .05);
  leg = smax(leg, -(q.y + .385), .008);
  var d = smin(waist, leg, .05);
  d += folds(Vector3(q.x, q.y, q.z), .0062 * ease((-q.y - .02) / .3) + .001);
  // Hollow above the hem, so that the leg comes out of a dark opening.
  final hollow = smax((k - .82) * min(w, z), q.y + .31, .02);
  return smax(d, -hollow, .004);
}

double sock(Vector3 p) {
  final s = near(p), a = rig.at[shin + s], b = rig.at[foot + s];
  final d = b - a;
  final u = ((p - a).dot(d) / d.length2);
  final tube = limb(p + Vector3(0, 0, -.012), a + d * .5, b, const [
    .0565,
    .052,
    .0425,
    .0415,
  ]);
  final ridge = .0007 * sin(atan2(p.z - b.z, p.x - b.x) * 26);
  return smax(tube + ridge, (.58 - u) * shinLength, .006);
}

/// Shoe parts, seen from the ankle: x outwards, y up, z back.
Vector3 shoeSpace(Vector3 p, int s) {
  final q = p - rig.at[foot + s];
  return Vector3(q.x * signOf(s), q.y + .085, q.z);
}

/// The outline of a sole at a place along it.
double outline(double z, double grow) {
  final t = ((z + .205) / .275).clamp(0.0, 1.0);
  // Toe round and wide, waist slim, heel round.
  final w = mix(
    mix(.047, .036, ease((t - .25) / .35)),
    .0375,
    ease((t - .6) / .3),
  );
  return w * sqrt(max(0, 1 - pow((2 * t - 1).abs(), 5))) + grow;
}

double shoe(Vector3 p) {
  final q = shoeSpace(p, near(p));
  final x = q.x + .005 * ease((-.03 - q.z) / .15);
  final w = max(.002, outline(q.z, 0));
  // The height falls from the collar over the laces to the toe.
  final top = mix(.052, .125, ease((q.z + .135) / .125));
  final mid = Vector3(x, q.y - .022, q.z);
  final u = (mid.y / (top - .022)).clamp(0.0, 1.0);
  final slim = w * sqrt(max(0, 1 - pow(u, 2.6))) + .002;
  final ends = max(-.2 - q.z, q.z - .069);
  var d = smax(x.abs() - slim, ends, .02);
  d = smax(d, q.y - top, .022);
  d = smax(d, .014 - q.y, .006);
  final collar = limb(
    Vector3(x, q.y, q.z),
    Vector3(0, .07, .012),
    Vector3(0, .128, .016),
    const [.041, .0445, .046],
  );
  final cut = smax(collar, q.y - .134 - .1 * (q.z - .01), .008);
  d = smin(d, cut, .03);
  final hole = limb(
    Vector3(x, q.y, q.z),
    Vector3(0, .165, .013),
    Vector3(0, .2, .013),
    const [.034, .038],
  );
  d = smax(d, -hole, .006);
  // A tongue and four rows of laces.
  final tongue = ellipsoid(
    Vector3(x, q.y, q.z),
    Vector3(0, .128, -.03),
    Vector3(.023, .03, .011),
  );
  return smin(d, tongue, .008);
}

double sole(Vector3 p) {
  final q = shoeSpace(p, near(p));
  final x = q.x + .005 * ease((-.03 - q.z) / .15);
  final rock = .012 * ease((-q.z - .15) / .055);
  final w = outline(q.z, .0055);
  final d = smax(
    smax(x.abs() - w, max(-.209 - q.z, q.z - .076), .02),
    max(q.y - .0275 - rock * .8, rock - q.y),
    .006,
  );
  return smax(
    d,
    -(ellipsoid(q, Vector3(.052, .012, -.045), Vector3(.012, .009, .05))),
    .004,
  );
}

/// Bone weights: every bone reaches along its limb, fading around the joints.
List<(int, double)> weigh(Vector3 p, String part) {
  final s = near(p), w = List.filled(bones, 0.0);
  if (part == 'shoe') {
    final z = p.z - rig.at[foot + s].z;
    final t =
        ease((-z - .105) / .06) *
        ease((.11 - (p.y - rig.at[foot + s].y + .085)) / .05);
    w[toe + s] = t;
    w[foot + s] = 1 - t;
  } else {
    final upArm = rig.local(upper + s, p), leg = rig.local(thigh + s, p);
    final arm = part == 'shorts' || part == 'sock'
        ? 0.0
        : ease((p.x.abs() - mix(.128, .152, ease((1.5 - p.y) / .1))) / .07) *
              ease((-upArm.y + .075) / .08) *
              max(ease((p.y - 1.22) / .1), ease((p.x.abs() - .24) / .04));
    final legs = part == 'shirt'
        ? 0.0
        : part == 'shorts'
        ? ease((-leg.y + .02) / .13) * ease((p.x.abs() + .035) / .07)
        : ease((-leg.y + .03) / .1);
    if (arm > 0) {
      final y = upArm.y;
      final bend = ease((-y - armLength + .045) / .09);
      final wrist = ease((-y - armLength - foreLength + .022) / .044);
      final tips = ease((-y - armLength - foreLength - .075) / .035);
      // The elbow bone sits at half the bend and keeps the joint round.
      final mid = 4 * bend * (1 - bend) * .55;
      w[upper + s] += arm * (1 - bend) * (1 - mid);
      w[elbow + s] += arm * mid;
      final rest = arm * bend * (1 - mid);
      w[fore + s] += rest * (1 - wrist);
      final thumbSide = rig.local(hand + s, p);
      final thumb = ease((-thumbSide.z - .043) / .01);
      w[hand + s] += rest * wrist * (1 - tips * (1 - thumb));
      w[fingers + s] += rest * wrist * tips * (1 - thumb);
    }
    if (legs > 0) {
      final y = leg.y;
      final bend = part == 'shorts'
          ? 0.0
          : ease((-y - thighLength + .055) / .11);
      // Bends above the shoe's collar, which would otherwise gape behind.
      final ankle = ease((-y - thighLength - shinLength + .135) / .085);
      final mid = 4 * bend * (1 - bend) * .55;
      // Both legs share the cloth between them.
      final other = part == 'shorts' ? .5 * (1 - ease(p.x.abs() / .05)) : 0.0;
      w[thigh + s] += legs * (1 - bend) * (1 - mid) * (1 - other);
      w[thigh + 1 - s] += legs * (1 - bend) * other;
      w[knee + s] += legs * mid;
      w[shin + s] += legs * bend * (1 - mid) * (1 - ankle);
      w[foot + s] += legs * bend * (1 - mid) * ankle;
    }
    final rest = max(0.0, 1 - arm - legs);
    if (rest > 0) {
      final y = p.y;
      final up = [
        ease((1.05 - y) / .09),
        ease((1.2 - y) / .12),
        ease((1.57 - y) / .07),
        ease((1.67 - y) / .07),
      ];
      final shares = [
        up[0],
        max(0.0, up[1] - up[0]),
        max(0.0, up[2] - up[1]),
        max(0.0, up[3] - up[2]),
        1 - up[3],
      ];
      for (int i = 0; i < 5; i++) {
        w[i] += rest * shares[i];
      }
      // Shoulders move with the collar bones.
      final c = ease((p.x.abs() - .05) / .08) * ease((y - 1.4) / .06);
      w[clavicle + s] += w[chest] * c * .6;
      w[chest] *= 1 - c * .6;
    }
  }
  final list = [
    for (int i = 0; i < bones; i++)
      if (w[i] > .004) (i, w[i]),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  final best = list.take(4).toList();
  final sum = best.fold<double>(0, (a, b) => a + b.$2);
  return [for (final (i, v) in best) (i, v / sum)];
}

class Sheet {
  final points = <Vector3>[], normals = <Vector3>[], faces = <int>[];
}

/// One vertex per cell that the surface crosses, joined into quads.
Sheet surface(Field f, Aabb3 box, double cell) {
  final n = [
    for (int a = 0; a < 3; a++) ((box.max[a] - box.min[a]) / cell).ceil() + 1,
  ];
  Vector3 at(int x, int y, int z) =>
      box.min + Vector3(x * cell, y * cell, z * cell);
  int id(int x, int y, int z) => (z * n[1] + y) * n[0] + x;
  final v = Float32List(n[0] * n[1] * n[2]);
  // Far cells cannot hold the surface: probe coarsely first.
  const block = 6;
  for (int z = 0; z < n[2]; z += block) {
    for (int y = 0; y < n[1]; y += block) {
      for (int x = 0; x < n[0]; x += block) {
        final mid = f(at(x, y, z) + Vector3.all(block * cell / 2));
        final far = mid.abs() > block * cell * 1.6;
        for (int k = z; k < min(z + block, n[2]); k++) {
          for (int j = y; j < min(y + block, n[1]); j++) {
            for (int i = x; i < min(x + block, n[0]); i++) {
              v[id(i, j, k)] = far ? mid : f(at(i, j, k));
            }
          }
        }
      }
    }
  }
  final out = Sheet(), where = Int32List(v.length)..fillRange(0, v.length, -1);
  Vector3 slope(Vector3 p) {
    const e = .0012;
    return Vector3(
      f(p + Vector3(e, 0, 0)) - f(p - Vector3(e, 0, 0)),
      f(p + Vector3(0, e, 0)) - f(p - Vector3(0, e, 0)),
      f(p + Vector3(0, 0, e)) - f(p - Vector3(0, 0, e)),
    );
  }

  for (int z = 0; z < n[2] - 1; z++) {
    for (int y = 0; y < n[1] - 1; y++) {
      for (int x = 0; x < n[0] - 1; x++) {
        final sum = Vector3.zero();
        int hits = 0;
        for (int e = 0; e < 12; e++) {
          final axis = e >> 2, u = e & 1, w = (e >> 1) & 1;
          final a = [x, y, z], b = [x, y, z];
          final i = (axis + 1) % 3, j = (axis + 2) % 3;
          a[i] += u;
          b[i] += u;
          a[j] += w;
          b[j] += w;
          b[axis]++;
          final p = v[id(a[0], a[1], a[2])], q = v[id(b[0], b[1], b[2])];
          if ((p < 0) == (q < 0)) continue;
          hits++;
          sum.add(
            at(a[0], a[1], a[2]) +
                (at(b[0], b[1], b[2]) - at(a[0], a[1], a[2])) * (p / (p - q)),
          );
        }
        if (hits == 0) continue;
        var p = sum / hits.toDouble();
        // Onto the surface itself, but never far out of the cell.
        for (int k = 0; k < 3; k++) {
          final g = slope(p), l = g.length;
          if (l < 1e-9) break;
          final step = (f(p) / (l / .0024)).clamp(-cell * .35, cell * .35);
          p -= g / l * step;
        }
        where[id(x, y, z)] = out.points.length;
        out.points.add(p);
        final g = slope(p);
        out.normals.add(g.length < 1e-9 ? Vector3(0, 1, 0) : g.normalized());
      }
    }
  }
  for (int z = 1; z < n[2] - 1; z++) {
    for (int y = 1; y < n[1] - 1; y++) {
      for (int x = 1; x < n[0] - 1; x++) {
        final here = v[id(x, y, z)] < 0;
        for (int axis = 0; axis < 3; axis++) {
          final b = [x, y, z]..[axis] += 1;
          if (here == (v[id(b[0], b[1], b[2])] < 0)) continue;
          final i = (axis + 1) % 3, j = (axis + 2) % 3;
          int cellAt(int di, int dj) {
            final c = [x, y, z];
            c[i] -= di;
            c[j] -= dj;
            return where[id(c[0], c[1], c[2])];
          }

          final q = [cellAt(1, 1), cellAt(0, 1), cellAt(0, 0), cellAt(1, 0)];
          if (q.any((k) => k < 0)) continue;
          final o = here ? q : q.reversed.toList();
          // Split along the shorter diagonal.
          final p = out.points;
          if ((p[o[0]] - p[o[2]]).length2 < (p[o[1]] - p[o[3]]).length2) {
            out.faces.addAll([o[0], o[1], o[2], o[0], o[2], o[3]]);
          } else {
            out.faces.addAll([o[0], o[1], o[3], o[1], o[2], o[3]]);
          }
        }
      }
    }
  }
  return out;
}

Future<T> work<T>(T Function(int, int) f, int a, int b) =>
    Isolate.run(() => f(a, b));

void main(List<String> args) async {
  final all = BytesBuilder(), title = <String>[];
  final parts = <(String, Field, Aabb3)>[
    (
      'skin',
      skin,
      Aabb3.minMax(Vector3(-.92, .02, -.2), Vector3(.92, 1.9, .2)),
    ),
    (
      'shirt',
      shirt,
      Aabb3.minMax(Vector3(-.26, .9, -.18), Vector3(.26, 1.62, .18)),
    ),
    (
      'shorts',
      shorts,
      Aabb3.minMax(Vector3(-.34, .52, -.2), Vector3(.34, 1.1, .2)),
    ),
    (
      'sock',
      sock,
      Aabb3.minMax(Vector3(-.3, .06, -.12), Vector3(.3, .42, .12)),
    ),
    (
      'shoe',
      shoe,
      Aabb3.minMax(Vector3(-.3, -.02, -.26), Vector3(.3, .2, .14)),
    ),
    (
      'sole',
      sole,
      Aabb3.minMax(Vector3(-.3, -.03, -.26), Vector3(.3, .1, .14)),
    ),
  ];
  const cells = {
    'skin': [.0105, .019],
    'shirt': [.0125, .024],
    'shorts': [.0125, .024],
    'sock': [.0105, .02],
    'shoe': [.0066, .0125],
    'sole': [.0066, .0125],
  };
  double everything(Vector3 p) =>
      min(min(skin(p), min(shirt(p), shorts(p))), min(shoe(p), sole(p)));
  double undressed(Vector3 p) => min(skin(p), min(shoe(p), sole(p)));
  // How open the surroundings are, for soft shading in the creases.
  final random = Random(3), rays = <Vector3>[];
  while (rays.length < 26) {
    final v = Vector3(
      random.nextDouble() * 2 - 1,
      random.nextDouble() * 2 - 1,
      random.nextDouble() * 2 - 1,
    );
    if (v.length2 > .05 && v.length2 < 1) rays.add(v.normalized());
  }
  double open(Vector3 p, Vector3 n, Field around) {
    double sum = 0, total = 0;
    for (final r in rays) {
      final d = r.dot(n) < 0 ? -r : r, w = .25 + d.dot(n);
      double free = 1;
      for (final step in const [.012, .03, .065, .12]) {
        final q = p + n * .003 + d * step;
        free = min(free, (around(q) / (step * .55) + .12).clamp(0.0, 1.0));
      }
      sum += w * free;
      total += w;
    }
    return sum / total;
  }

  (String, Uint8List, Uint8List) make(int which, int detail) {
    final (name, f, box) = parts[which];
    final sheet = surface(f, box, cells[name]![detail]);
    final n = sheet.points.length;
    final data = ByteData(n * 26);
    for (int i = 0; i < n; i++) {
      final p = sheet.points[i], v = sheet.normals[i], at = i * 26;
      for (int k = 0; k < 3; k++) {
        data.setInt16(at + k * 2, (p[k] * 16000).round(), Endian.little);
        data.setInt8(at + 6 + k, (v[k] * 127).round());
      }
      // Bare, and with a uniform on.
      final bare = name == 'skin' ? open(p, v, undressed) : 1.0;
      data.setUint8(at + 9, (bare * 255).round());
      data.setUint8(at + 24, (open(p, v, everything) * 255).round());
      final under = name == 'skin' && min(shirt(p), shorts(p)) < -.013;
      final socked = name == 'skin' && sock(p) < -.002;
      data.setUint8(at + 25, (under ? 1 : 0) + (socked ? 2 : 0));
      final w = weigh(p, name == 'sole' ? 'shoe' : name);
      var left = 255;
      for (int k = 0; k < w.length; k++) {
        final share = k == w.length - 1 ? left : (w[k].$2 * 255).round();
        left -= share;
        data.setUint8(at + 10 + k, w[k].$1);
        data.setUint8(at + 14 + k, share.clamp(0, 255));
      }
      // Where this is on the unbent body, for stripes and numbers.
      final s = p.x < 0 ? 0 : 1;
      final q = name == 'shorts' || name == 'sock'
          ? rig.local(thigh + s, p)
          : p;
      data.setInt16(at + 18, (q.x * 16000).round(), Endian.little);
      data.setInt16(at + 20, (q.y * 16000).round(), Endian.little);
      data.setInt16(at + 22, (q.z * 16000).round(), Endian.little);
    }
    if (n > 65535) throw StateError('Too many points');
    return (
      '$name $detail $n ${sheet.faces.length}',
      data.buffer.asUint8List(),
      Uint16List.fromList(sheet.faces).buffer.asUint8List(),
    );
  }

  final made = await Future.wait([
    for (int detail = 0; detail < 2; detail++)
      for (int i = 0; i < parts.length; i++) work(make, i, detail),
  ]);
  for (final (name, points, faces) in made) {
    title.add(name);
    stdout.writeln(name);
    all.add(points);
    all.add(faces);
  }
  // The pose it was sculpted in, bone by bone.
  final bind = Float32List(bones * 12);
  for (int b = 0; b < bones; b++) {
    for (int k = 0; k < 3; k++) {
      bind[b * 12 + k] = rig.at[b][k];
      for (int c = 0; c < 3; c++) {
        bind[b * 12 + 3 + c * 3 + k] = rig.turn[b].entry(k, c);
      }
    }
  }
  final head = '${title.join('\n')}\n'.codeUnits;
  final size = ByteData(4)..setUint32(0, head.length, Endian.little);
  final raw = BytesBuilder()
    ..add(size.buffer.asUint8List())
    ..add(head)
    ..add(bind.buffer.asUint8List())
    ..add(all.takeBytes());
  File(args[0]).writeAsBytesSync(raw.takeBytes());
}
