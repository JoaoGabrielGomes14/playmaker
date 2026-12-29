import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Offset, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as jpeg;
import 'package:playmaker/arena.dart';
import 'package:playmaker/court_side.dart';
import 'package:playmaker/cover.dart';
import 'package:playmaker/drills.dart';
import 'package:playmaker/footwork.dart';
import 'package:playmaker/handling.dart';
import 'package:playmaker/acting.dart';
import 'package:playmaker/skills.dart';
import 'package:playmaker/storage.dart';

void main() {
  test('the 3D style travels with a move, and older files have the first', () {
    for (final Work w in [upUnder(), starters().first]) {
      expect(jsonEncode(w), isNot(contains('"style"')));
      w.view.style = 'cinema';
      final Work back = w is Routine
          ? Routine.decode(jsonEncode(w))
          : Exercise.decode(jsonEncode(w));
      expect(back.view.style, 'cinema');
      expect(back.view.copy().style, 'cinema');
    }
    final odd = Orbit(style: 'cinema').toJson()..['style'] = 'unknown';
    expect(Orbit.parse(odd).style, '');
  });

  test('every ready-made movement has a picture and a moment', () {
    final all = starters(), seen = <String>{};
    expect(movementShots, hasLength(all.length));
    for (final r in all) {
      final (t, _) = suggestedShot(r, Motion(r));
      expect(t, inInclusiveRange(0, Motion(r).total));
      final bytes = File(packagedCover(r)!).readAsBytesSync();
      expect(seen.add(base64Encode(bytes)), true, reason: r.name);
      final img = jpeg.decodeJpg(bytes)!;
      expect((img.width, img.height), (640, 360));
      final own = r.copy();
      expect(own.example, isNull);
      final (at, view) = suggestedShot(own, Motion(own));
      expect(at, inExclusiveRange(0, Motion(own).total));
      expect(view.style, own.view.style);
    }
  });

  test('a movement keeps its picture on disk and in a shared file', () {
    final root = Directory.systemTemp.createTempSync();
    addTearDown(() => root.deleteSync(recursive: true));
    final lib = Library(root)..read('[]');
    final art = File(movementArt(0)).readAsBytesSync();
    final r = starters()[1].copy()..name = 'Mine';
    lib.movements.save(r);
    final stamp = DateTime(2020);
    final file = lib.movements.directory.listSync().single as File;
    file.setLastModifiedSync(stamp);
    expect(lib.movements.cacheCover(r, jsonEncode(r), art), true);
    expect(file.lastModifiedSync(), stamp);
    expect(lib.movements.read().single.cover, art);
    final sent = Routine.decode(jsonEncode(r));
    expect(sent.cover, art);
    expect(sent.customCover, false);
    sent.refreshCover();
    expect(sent.cover, isNull);
    final before = Routine.decode(jsonEncode(r));
    r.setCover(null);
    r.restore(before);
    expect(r.cover, art);
  });

  test('the camera never stands inside the net', () {
    for (final r in starters()) {
      final side = Courtside(r);
      for (final view in ['Front', 'Side', 'Behind']) {
        side.view.preset(view);
        var last = side.lens(0, const Size(16, 9)).position;
        for (double t = 0; t < side.length; t += 1 / 60) {
          final eye = side.lens(t, const Size(16, 9)).position;
          final near = (Offset(eye.x, eye.z) - rimSpot).distance;
          if (near < .6) expect(eye.y, lessThan(2.5), reason: r.name);
          expect((eye - last).length, lessThan(.35), reason: '${r.name} $view');
          last = eye;
        }
      }
    }
  });

  test('the sculpted body stands and holds the ball like the first one', () {
    var worst = 0.0, where = '';
    void near(String what, double off) {
      expect(off.isFinite, true, reason: what);
      if (off <= worst) return;
      worst = off;
      where = what;
    }

    void check(String name, StudyFrame frame) {
      for (final p in frame.players) {
        final pose = p, f = figureOf(pose, frame.ball);
        double gap(int a, int b, double long) =>
            ((f.at[a] - f.at[b]).length - long).abs();
        for (int s = 0; s < 2; s++) {
          near(
            '$name thigh',
            gap(Bone.thigh + s, Bone.knee + s, Performer.thigh),
          );
          near('$name shin', gap(Bone.shin + s, Bone.foot + s, Performer.shin));
          expect((f.sole[s] - pose.foot[s].sole).length, lessThan(1e-6));
          expect(f.planted[s], pose.foot[s].planted);
        }
      }
    }

    for (final r in starters()) {
      final m = Motion(r);
      for (double t = 0; t < m.total; t += .05) {
        check('${r.name} $t', m.sample(t));
      }
    }
    for (final w in footworkLessons()) {
      final s = Study(w);
      for (double t = 0; t < w.duration; t += .05) {
        check('${w.name} $t', s.sample(t));
      }
    }
    expect(worst, lessThan(.02), reason: where);
  });
}
