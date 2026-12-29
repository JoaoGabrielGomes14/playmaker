import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/acting.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/storage.dart';

const rim = Offset(7.5, 1.575);

// Ball handlers in order, including the final shooter. A changed target
// can otherwise round-trip correctly while teaching the wrong read.
const touches = {
  'clinic-01-backdoor': '12',
  'clinic-02-ucla': '121',
  'clinic-03-high-pick': '15',
  'clinic-04-short-corner': '31254',
  'clinic-05-three-lanes': '123',
  'clinic-06-diamond': '3145',
  'clinic-07-box-cross': '24',
  'clinic-08-return': '141',
  'clinic-09-hammer': '12',
  'clinic-10-x-out': '143',
};

// Playmaker infers the target from distances when the screener arrives.
const screenTargets = {
  'clinic-02-ucla': 'x1',
  'clinic-03-high-pick': 'x1',
  'clinic-07-box-cross': 'x4',
  'clinic-08-return': 'x1',
  'clinic-09-hammer': 'x2',
};

void main() {
  final files =
      Directory('plays')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.playmaker'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  test('Playbook imports together without replacing another play', () {
    final plays = files.map((f) => Play.decode(f.readAsStringSync())).toList();
    expect(plays.map((p) => p.id), containsAll(touches.keys));
    final ids = Play.decodeAll(
      File('assets/plays.json').readAsStringSync(),
    ).map((p) => p.id).toSet();
    for (final p in plays) {
      expect(ids.add(p.id), isTrue, reason: p.name);
    }
    expect(
      Play.decodeAll(Library.bundle(plays)).map(jsonEncode),
      plays.map(jsonEncode),
    );
  });
  for (final f in files) {
    test(f.path, () async {
      final dir = Directory('build').createTempSync('play-library-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final p = Play.decode(inputFile(f.path, f.readAsStringSync()));
      final lib = Library(dir)..read('[]');
      final original = jsonEncode(p);
      lib.receive(p);
      final saved = (Library(dir)..read('[]')).plays.single;
      FilePicker.platform = _Destination(dir);
      final shared = File((await lib.export([saved]))!);
      final copy = Play.decodeAll(shared.readAsStringSync()).single;
      copy.changed = 0;
      expect(jsonEncode(copy), original);
      expect(copy.description.trim(), isNotEmpty);
      final acting = Acting(copy);
      final movie = acting.movie;
      final passes = [for (final plan in movie.plans) ...plan.transfers];
      if (touches[copy.id] case final order?) {
        expect(passes.map((f) => f.from), order.split('').map((n) => 'a$n'));
      }
      if (copy.id == 'clinic-09-hammer') {
        final shot = movie.plans.last;
        final release =
            acting.startOf(movie.plans.length - 1) +
            shot.transfers.single.start * shot.duration / 1000;
        expect(release / copy.rate, lessThan(6));
        expect(shot.inside, isEmpty);
        final shooter = acting.actors.singleWhere((a) => a.id == 'a2');
        for (final foot
            in shooter.pose(acting.startOf(movie.plans.length - 1)).foot) {
          expect(
            foot.sole.x,
            inInclusiveRange(.17, .7),
            reason: 'Leave room for the shoes between sideline and arc',
          );
        }
      }
      if (screenTargets[copy.id] case final target?) {
        final plan = movie.plans.singleWhere(
          (plan) => plan.stage.lines.any((l) => l.kind == 'Screen'),
        );
        final screen = plan.stage.lines.singleWhere((l) => l.kind == 'Screen');
        final end = plan.advance();
        final spot = end.find(screen.from)!.pos;
        double gap(Piece p) => (p.pos - spot).distance;
        final defenders = end.items.where((p) => p.kind == 'Defense').toList()
          ..sort((a, b) => gap(a).compareTo(gap(b)));
        expect(defenders.first.id, target);
        expect(gap(defenders.first), lessThan(1.65));
        expect(
          plan.next!.lines.where((l) => l.from == screen.from),
          isEmpty,
          reason: 'Hold the screen through the cut',
        );
      }
      final ids = copy.slides.first.items.map((p) => p.id).toSet();
      expect(copy.slides.length, greaterThanOrEqualTo(3));
      for (final (i, plan) in movie.plans.indexed) {
        final s = plan.stage;
        final msg = '${copy.name} / ${s.name}';
        expect(s.name.trim(), isNotEmpty);
        expect(s.description.trim(), isNotEmpty);
        expect(s.items.map((p) => p.id).toSet(), ids);
        for (final p in s.items) {
          final original = copy.slides.first.find(p.id)!;
          expect((p.kind, p.number), (original.kind, original.number));
        }
        expect(s.find(s.owner)?.kind, 'Attack');
        expect(s.draft, isNull);
        expect(s.lines, isNotEmpty);
        for (final l in s.lines) {
          expect(l.points.first, s.find(l.from)?.pos, reason: msg);
          if (flight(l.kind) || l.kind == 'Dribble') {
            expect(l.from, s.owner, reason: msg);
          }
          if (l.kind == 'Move') expect(l.from, isNot(s.owner), reason: msg);
          if (l.kind == 'Pass') {
            expect(s.find(l.to)?.kind, 'Attack');
            expect(l.to, isNot(l.from));
            expect(l.points.last, s.find(l.to)!.pos);
          }
          if (l.kind == 'Shot') {
            expect(i, copy.slides.length - 1);
            expect(l.points.last, rim);
            expect(plan.layups.containsKey(l), l.layup);
          }
        }
        expect(
          plan.transfers.length,
          s.lines.where((l) => flight(l.kind)).length,
          reason: msg,
        );
        if (plan.next case final next?) {
          final end = TransitionPlan(s).advance();
          expect(next.owner, end.owner, reason: msg);
          for (final p in next.items) {
            expect(p.pos, end.find(p.id)!.pos, reason: msg);
          }
        }
        checkMotion(acting, i, plan, msg);
      }
      expect(movie.plans.last.transfers.single.kind, 'Shot');
    });
  }
}

// Sample the actual splines and ball flights, including moving catches.
void checkMotion(Acting acting, int index, TransitionPlan plan, String msg) {
  final seconds = plan.duration / 1000;
  final steps = (seconds * 60).ceil();
  final people = plan.stage.items;
  var gap = 100.0, lane = 100.0, fastest = 0.0;
  var pair = '', block = '', runner = '';
  for (var k = 0; k <= steps; k++) {
    final u = k / steps, t = acting.startOf(index) + u * seconds;
    final ball = acting.ball(t)!;
    final floor = plan.ball(u)!;
    expect(
      (floor - Offset(ball.x, ball.z)).distance,
      lessThan(.0001),
      reason: msg,
    );
    final spots = [for (final p in people) plan.tracks[p.id]!.at(u)];
    for (final (j, p) in people.indexed) {
      final pos = spots[j];
      final track = plan.tracks[p.id]!;
      if (k > 0) {
        final speed =
            (pos - track.at((k - 1) / steps)).distance * steps / seconds;
        if (speed > fastest) {
          fastest = speed;
          runner = p.id;
        }
      }
      if (pos.dx < 0 ||
          pos.dx > 15 ||
          pos.dy < 0 ||
          pos.dy > (acting.play.full ? 28 : 14)) {
        expect(p.id, acting.play.slides.first.owner, reason: msg);
        expect(
          index == 0 ||
              plan.stage.owner == p.id ||
              acting.play.slides[index - 1].owner == p.id,
          isTrue,
        );
      }
      for (int h = 0; h < j; h++) {
        final d = (pos - spots[h]).distance;
        if (d < gap) {
          gap = d;
          pair = '${p.id}/${people[h].id} at $k';
        }
      }
      if (p.kind == 'Defense' && ball.y < 2.1) {
        final d = (pos - floor).distance;
        if (d < lane) {
          lane = d;
          block = '${p.id} at $k';
        }
      }
    }
  }
  expect(gap, greaterThanOrEqualTo(1), reason: '$msg $pair');
  expect(lane, greaterThan(.55), reason: '$msg $block');
  expect(fastest, lessThan(7.6), reason: '$msg $runner');
}

// Exercise Library.export on disk without a system dialog in the test runner.
class _Destination extends FilePicker {
  final Directory folder;
  _Destination(this.folder);
  @override
  Future<String?> saveFile({
    String? dialogTitle,
    String? fileName,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Uint8List? bytes,
    bool lockParentWindow = false,
  }) async => '${folder.path}/$fileName';
}
