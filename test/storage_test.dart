import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/court.dart';
import 'package:flutter/widgets.dart';

void main() {
  final seed = File('assets/plays.json').readAsStringSync();
  test('draft recovery, import copy, edit and permanent deletion', () {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    Library load() => Library(dir)..read(seed);
    final lib = load(), p = lib.plays.first;
    p.name = 'Practice';
    p.slides[0].draft = Line('Move', [Offset.zero]);
    lib.save(p);
    final restored = load();
    expect(restored.plays.first.name, 'Practice');
    expect(restored.plays.first.slides[0].draft!.points.length, 1);
    restored.add(Play.decode(jsonEncode(p)));
    expect(load().plays.length, 7);
    for (final play in restored.plays.toList()) {
      restored.delete(play);
    }
    expect(load().plays, isEmpty);
    expect(() => Play.decode('{}'), throwsFormatException);
  });
  test('a damaged file never hides the other plays', () {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final lib = Library(dir)..read(seed);
    lib.file('broken.json').writeAsStringSync('{"version":1,"name":');
    lib.file('appearance').writeAsStringSync('nonsense');
    final again = Library(dir)..read(seed);
    expect((again.plays.length, again.damaged, again.theme), (6, 1, 0));
    expect(lib.file('broken.json').existsSync(), isTrue);
  });
  test('moving plays between devices keeps identity and motion', () {
    Library device() {
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      return Library(dir)..read(seed);
    }

    final pc = device(), tablet = device();
    final play = Play.decode(jsonEncode(pc.plays[1]));
    pc.add(play);
    final moved = Play.decodeAll(jsonEncode(play)).single;
    tablet.receive(moved);
    expect(tablet.plays.length, 7);
    final a = Movie(play), b = Movie(tablet.plays.first);
    for (double ms = 0; ms <= a.total; ms += 7) {
      final (i, t) = a.sample(ms);
      final (j, u) = b.sample(ms);
      expect((i, t), (j, u));
      for (final id in a.plans[i].tracks.keys) {
        expect(b.plans[j].tracks[id]!.at(u), a.plans[i].tracks[id]!.at(t));
      }
      expect(b.plans[j].ball(u), a.plans[i].ball(t));
    }
    play.name = 'Revised';
    tablet.receive(Play.decode(jsonEncode(play)), replace: true);
    expect(tablet.plays.length, 7);
    expect(tablet.plays.first.name, 'Revised');
    tablet.receive(Play.decode(jsonEncode(play)));
    expect(tablet.plays.length, 8);
    expect(Play.decodeAll(jsonEncode(pc.plays)).length, pc.plays.length);
    expect(() => Play.decodeAll('[]'), throwsFormatException);
  });
  test('players added or removed later stay consistent on every slide', () {
    final p = Play('Late')..slides = [Stage(), Stage(), Stage()];
    p.place(1, Piece('Attack', const Offset(3, 3), key: 'a'));
    expect(p.slides.map((s) => s.items.length), [0, 1, 1]);
    p.slides[1].owner = 'a';
    p.slides[1].lines.add(
      Line('Dribble', [const Offset(3, 3), const Offset(6, 3)], from: 'a'),
    );
    p.propagate(1);
    expect(p.slides[2].find('a')!.pos, const Offset(6, 3));
    expect(p.slides[2].owner, 'a');
    p.remove(2, 'a');
    expect(p.slides.map((s) => s.items.length), [0, 1, 0]);
    expect(p.slides[2].loose, isNotNull);
  });
  test('meter and pointer coordinates invert at phone and desktop sizes', () {
    for (final size in [const Size(393, 455), const Size(1000, 510)]) {
      final v = CourtView(size, true);
      final p = const Offset(3, 8) - v.center;
      final q =
          (v.wide ? Offset(p.dy, -p.dx) : p) * v.scale +
          size.center(Offset.zero);
      expect((v.local(q) - const Offset(3, 8)).distance, lessThan(1e-6));
    }
  });
  testWidgets('render straight and curved symbols in all court views', (
    t,
  ) async {
    for (final full in [false, true]) {
      for (final k in actions) {
        for (final straight in [false, true]) {
          final p = Play('Diagram')..full = full;
          final s = p.slides.first;
          s.lines.add(
            Line(k, [
              const Offset(1, 1),
              const Offset(5, 5),
              const Offset(9, 2),
            ], straight: straight),
          );
          await t.pumpWidget(CustomPaint(painter: Board(p, TransitionPlan(s))));
          expect(t.takeException(), null);
        }
      }
    }
  });

  test('looks: new plays copy the default, old plays never follow it', () {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final lib = Library(dir)..read('[]');
    expect(lib.look.attackArms && lib.look.defenseArms, isTrue);
    final first = Play('First', look: lib.look.copy());
    lib.add(first);
    lib.prefer(Look(attackArms: false, tone: 3));
    final second = Play('Second', look: lib.look.copy());
    lib.add(second);
    second.look.defenseArms = false;
    lib.save(second);
    final again = Library(dir)..read('[]');
    expect(again.look.attackArms, isFalse);
    expect(again.look.defenseArms, isTrue);
    final a = again.twin(first)!, b = again.twin(second)!;
    expect(a.look.arms('Attack') && a.look.arms('Defense'), isTrue);
    expect(a.tone, 0);
    expect(b.look.arms('Attack') || b.look.arms('Defense'), isFalse);
    expect(b.tone, 3);
    // Version 2.0 wrote no arm settings at all.
    final old = Play('Old').toJson()
      ..remove('attackArms')
      ..remove('defenseArms');
    expect(Play.parse(old).look.arms('Attack'), isTrue);
    expect(Play.parse(old).look.arms('Defense'), isTrue);
    File('${dir.path}/defaults').writeAsStringSync('{broken');
    expect((Library(dir)..read('[]')).look.attackArms, isTrue);
  });
}
