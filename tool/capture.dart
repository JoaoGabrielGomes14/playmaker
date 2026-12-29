import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:vector_math/vector_math.dart';

// dart run tool/capture.dart <folder with the BVH files> assets/motion.bin
// Turns stretches of the CMU captures into the features lib/performer.dart
// blends: no names, no skeleton, only where limbs are relative to a body.

/// A stretch of a capture. Loops start and end with the left foot below the
/// body. Actions carry the moment the ball leaves the hands.
class Take {
  final String name, file;
  final double from, to;
  final double? event;

  /// Contacts of a loop: left, right and left again.
  final List<double>? loop;

  /// The direction faced: along the path, or as the hips point at the event.
  final bool travels;
  const Take(
    this.name,
    this.file,
    this.from,
    this.to, {
    this.event,
    this.loop,
    this.travels = false,
  });
}

const takes = [
  Take('idle', '124_04', .3, 3.1),
  Take('ready', '78_26', 2.02, 2.68),
  Take('walk', '35_01', .07, 1.22, loop: [.07, .63, 1.22], travels: true),
  Take('jog', '35_17', .28, 1.03, loop: [.28, .66, 1.03], travels: true),
  Take('run', '78_12', .13, .78, loop: [.13, .43, .78], travels: true),
  Take('right', '78_26', .51, 1.13, loop: [.51, .96, 1.13]),
  Take('left', '78_27', .68, 1.30, loop: [.68, 1.16, 1.30]),
  Take('stop', '16_57', .38, 1.7, event: 1.15),
  Take('shot', '124_05', 2.5, 4.5, event: 3.42),
  Take('layup', '124_06', 2.2, 4.3, event: 3.42),
];
const rate = 60, width = 57;

class Bvh {
  final names = <String>[], parents = <int>[], offsets = <Vector3>[];
  final channels = <int>[];
  late final List<List<double>> frames;
  Bvh(String path) {
    final lines = File(path).readAsLinesSync(), stack = <int>[];
    int i = 0;
    for (; !lines[i].startsWith('MOTION'); i++) {
      final w = lines[i].trim().split(RegExp(r'\s+'));
      switch (w.first) {
        case 'ROOT' || 'JOINT' || 'End':
          names.add(w.first == 'End' ? 'End${names[stack.last]}' : w[1]);
          parents.add(stack.lastOrNull ?? -1);
          stack.add(names.length - 1);
          channels.add(0);
        case 'OFFSET':
          offsets.add(
            Vector3(double.parse(w[1]), double.parse(w[2]), double.parse(w[3])),
          );
        case 'CHANNELS':
          channels[stack.last] = int.parse(w[1]);
        case '}':
          stack.removeLast();
      }
    }
    frames = [
      for (final l in lines.skip(i + 3))
        if (l.trim().isNotEmpty)
          l.trim().split(RegExp(r'\s+')).map(double.parse).toList(),
    ];
  }

  /// Positions in metres and turns, y up, facing -z with x to the right.
  (List<Vector3>, List<Matrix3>) at(double seconds) {
    // The first frame of every file is a reference pose.
    final k = (1 + seconds * 120).clamp(1, frames.length - 1.0);
    final a = frames[k.floor()], b = frames[min(k.ceil(), frames.length - 1)];
    int c = 0;
    double next() {
      final x = a[c], y = b[c++];
      final d = (y - x + 180) % 360 - 180;
      return (c <= 3 ? x + (y - x) * (k % 1) : x + d * (k % 1));
    }

    final at = <Vector3>[], turn = <Matrix3>[];
    for (int j = 0; j < names.length; j++) {
      final offset = channels[j] == 6
          ? Vector3(next(), next(), next())
          : offsets[j];
      final r = channels[j] == 0
          ? Matrix3.identity()
          : Matrix3.rotationZ(radians(next())) *
                    Matrix3.rotationY(radians(next())) *
                    Matrix3.rotationX(radians(next()))
                as Matrix3;
      final p = parents[j];
      at.add(p < 0 ? offset : at[p] + (turn[p].transformed(offset)));
      turn.add(p < 0 ? r : turn[p] * r as Matrix3);
    }
    // Half a turn about y, so that the front is -z like in the app.
    final half = Matrix3.rotationY(pi);
    return (
      [for (final p in at) half.transformed(p) * (.0254 / .45)],
      [for (final r in turn) half * r * half as Matrix3],
    );
  }
}

void main(List<String> args) {
  final out = BytesBuilder(), head = <String>[];
  for (final take in takes) {
    final b = Bvh('${args[0]}/${take.file}.bvh');
    int j(String n) => b.names.indexOf(n);
    final n = ((take.to - take.from) * rate).round() + 1;
    double when(int i) => take.from + (take.to - take.from) * i / (n - 1);
    final hips = [for (int i = 0; i < n; i++) b.at(when(i)).$1[j('Hips')]];
    final travel = hips.last - hips.first;
    final speed = Vector2(travel.x, travel.z).length / (take.to - take.from);
    // One heading for the whole stretch.
    Vector3 front;
    if (take.travels) {
      front = Vector3(travel.x, 0, travel.z)..normalize();
    } else {
      front = Vector3.zero();
      for (int i = 0; i < n; i++) {
        final d = when(i) - (take.event ?? when(i));
        if (d.abs() > .12) continue;
        final m = b.at(when(i)).$2[j('Spine1')];
        front.add(m.transformed(Vector3(0, 0, -1))..y = 0);
      }
      front.normalize();
    }
    final right = Vector3(-front.z, 0, front.x);
    Vector3 local(Vector3 v) => Vector3(v.dot(right), v.y, -v.dot(front));
    final rest = b.at(take.from).$1;
    double span(String a, String c) => (rest[j(a)] - rest[j(c)]).length;
    final leg = span('LeftUpLeg', 'LeftLeg') + span('LeftLeg', 'LeftFoot');
    final arm =
        span('LeftArm', 'LeftForeArm') + span('LeftForeArm', 'LeftHand');
    final ground = [
      for (int i = 0; i < n; i++)
        for (final s in ['Left', 'Right']) b.at(when(i)).$1[j('${s}Foot')].y,
    ]..sort();
    final floor = ground[ground.length ~/ 20];
    final rows = <List<double>>[];
    for (int i = 0; i < n; i++) {
      final (p, r) = b.at(when(i));
      final row = <double>[];
      void put(Vector3 v) => row.addAll([v.x, v.y, v.z]);
      final centre = (p[j('LeftUpLeg')] + p[j('RightUpLeg')]) * .5;
      final middle = Vector3.zero();
      // Loops sway about an even walk, actions about the event.
      if (take.loop != null) {
        middle.setFrom(hips.first + travel * (i / (n - 1)));
      } else {
        middle.setFrom(
          hips[((take.event ?? take.from) - take.from) * rate ~/ 1],
        );
      }
      final off = local(p[j('Hips')] - middle);
      put(Vector3(off.x, centre.y - floor, off.z) / leg);
      for (final bone in ['Hips', 'Spine1', 'Head']) {
        put(local(r[j(bone)].transformed(Vector3(1, 0, 0))));
        put(local(r[j(bone)].transformed(Vector3(0, 1, 0))));
      }
      Vector3 pole(Vector3 a, Vector3 mid, Vector3 c) {
        final d = (c - a)..normalize();
        final v = mid - a;
        return local((v - d * v.dot(d)) / arm);
      }

      final chest = r[j('Spine1')], neck = p[j('Neck')];
      for (final s in ['Left', 'Right']) {
        final a = p[j('${s}Arm')], h = p[j('${s}Hand')];
        put(chest.transposed().transformed(a - neck) / arm);
        put(local(h - a) / arm);
        put(pole(a, p[j('${s}ForeArm')], h));
      }
      for (final s in ['Left', 'Right']) {
        final a = p[j('${s}UpLeg')], f = p[j('${s}Foot')];
        put(local(f - a) / leg);
        put(pole(a, p[j('${s}Leg')], f));
        put(local((p[j('${s}ToeBase')] - f)..normalize()));
      }
      rows.add(row);
    }
    if (take.loop != null) {
      // Spread the small gap between the ends over the whole cycle.
      final gap = [
        for (int k = 0; k < width; k++) rows.last[k] - rows.first[k],
      ];
      for (int i = 0; i < n; i++) {
        for (int k = 0; k < width; k++) {
          rows[i][k] -= gap[k] * (i / (n - 1) - .5);
        }
      }
    }
    final l = take.loop;
    head.add(
      [
        take.name,
        n,
        (take.to - take.from).toStringAsFixed(4),
        ((take.event ?? take.from) - take.from).toStringAsFixed(4),
        l == null ? 0 : ((l[1] - l[0]) / (l[2] - l[0])).toStringAsFixed(4),
        (speed / leg).toStringAsFixed(4),
      ].join(' '),
    );
    final data = Int16List(n * width);
    for (int i = 0; i < n; i++) {
      for (int k = 0; k < width; k++) {
        data[i * width + k] = (rows[i][k] * 8192).round().clamp(-32768, 32767);
      }
    }
    out.add(data.buffer.asUint8List());
    stdout.writeln(
      '${head.last}  leg ${leg.toStringAsFixed(2)} arm ${arm.toStringAsFixed(2)}'
      ' hips ${rows.map((r) => r[1]).reduce(min).toStringAsFixed(2)}'
      '-${rows.map((r) => r[1]).reduce(max).toStringAsFixed(2)}',
    );
  }
  final title = '${head.join('\n')}\n'.codeUnits;
  final size = ByteData(4)..setUint32(0, title.length, Endian.little);
  File(args[1]).writeAsBytesSync([
    ...size.buffer.asUint8List(),
    ...title,
    ...out.takeBytes(),
  ]);
}
