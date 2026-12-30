import '../tool/review.dart' show drill;
import 'dart:typed_data';
import 'dart:ui';
import 'package:playmaker/floors.dart';
import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/court.dart';
import 'package:flutter/widgets.dart';

// A small picture, twice as wide as tall.
Future<Uint8List> sample(int w, int h) async {
  final r = PictureRecorder();
  Canvas(r)
    ..drawColor(const Color(0xff204060), BlendMode.src)
    ..drawCircle(
      const Offset(20, 20),
      9,
      Paint()..color = const Color(0xffff0000),
    );
  final image = await r.endRecording().toImage(w, h);
  return (await image.toByteData(
    format: ImageByteFormat.png,
  ))!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'sparse saves retain the original defaults and attacker angle marker',
    () {
      final p = Play('Test');
      final stage = p.slides.single;
      stage.items.addAll([
        Piece('Attack', const Offset(4, 5), angle: 87),
        Piece('Defense', const Offset(8, 6), angle: -0.0, activeArms: true),
      ]);
      stage.lines.add(Line('Move', const [Offset(4, 5), Offset(5, 6)]));
      final encoded = jsonEncode(p);
      final raw = jsonDecode(encoded);
      expect(raw['attackArms'], true);
      expect(raw['slides'].single['items'].first.containsKey('shape'), false);
      final copy = Play.decode(encoded);
      final s = copy.slides.single;
      expect(s.items.first.angle, 87);
      expect(s.items.last.angle.isNegative, true);
      expect(s.items.last.activeArms, true);
      expect(s.items.first.number, '1');
      expect(s.items.first.shape, 'Circle');
      expect(s.items.first.style, 'Bold');
      expect(s.lines.single.straight, false);
      expect(s.manualBall, false);
      expect(s.rate, 1);
      expect(copy.rate, 1);
      expect(jsonEncode(copy), encoded);
    },
  );
  final seed = File('assets/plays.json').readAsStringSync();
  test(
    'technique choices survive disk, bundle and import, old plays use defaults',
    () {
      Library device() {
        final dir = Directory.systemTemp.createTempSync();
        addTearDown(() => dir.deleteSync(recursive: true));
        return Library(dir)..read('[]');
      }

      final pc = device(), phone = device();
      for (final name in ['layup', 'defense', 'bounce']) {
        pc.add(drill(name));
      }
      pc.load();
      for (final p in Play.decodeAll(Library.bundle(pc.plays))) {
        phone.receive(p);
      }
      phone.load();
      Stage stage(String name) =>
          phone.plays.singleWhere((p) => p.name == name).slides.first;
      expect(stage('layup').lines.single.layup, true);
      expect(stage('defense').items.single.activeArms, true);
      expect(stage('bounce').lines.last.bounce, true);
      for (final s in Play.decodeAll(seed).expand((p) => p.slides)) {
        expect(s.items.any((p) => p.activeArms), false);
        expect(s.lines.any((l) => l.layup || l.bounce), false);
      }
    },
  );
  test(
    '3D appearance travels through saving and sharing, absent in legacy files',
    () {
      Library device() {
        final dir = Directory.systemTemp.createTempSync();
        addTearDown(() => dir.deleteSync(recursive: true));
        return Library(dir)..read('[]');
      }

      final pc = device(), phone = device();
      final old = Play.decodeAll(seed).first;
      expect(old.look.uniforms, isFalse);
      expect(old.look.fans, isFalse);
      final play = drill('five');
      play.look.uniforms = true;
      play.look.fans = true;
      pc.add(play);
      pc.load();
      final single = Play.decode(jsonEncode(pc.plays.single));
      expect(single.look.copy().uniforms, isTrue);
      expect(single.look.copy().fans, isTrue);
      phone.receive(Play.decodeAll(Library.bundle(pc.plays)).single);
      phone.load();
      expect(phone.plays.single.look.uniforms, isTrue);
      expect(phone.plays.single.look.fans, isTrue);
    },
  );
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

  test('a floor picture travels with its play', () async {
    final a = Directory.systemTemp.createTempSync(),
        b = Directory.systemTemp.createTempSync();
    addTearDown(() => a.deleteSync(recursive: true));
    addTearDown(() => b.deleteSync(recursive: true));
    final here = Library(a)..read('[]');
    final name = await Floors.all.add(await sample(3000, 1500), uid());
    final play = Play('Picture', look: Look(floor: name, attackArms: false));
    final wood = Play('Wood', look: Look(floor: Floors.wood));
    final twin = Play('Same picture', look: Look(floor: name));
    [twin, wood, play].forEach(here.add);
    final jpeg = Floors.all.bytes(name)!;
    // Kept in shape, only smaller.
    final image = await decodeImageFromList(jpeg);
    expect((image.width, image.height), (2048, 1024));
    final text = Library.bundle([play, wood, twin]);
    expect('"picture"'.allMatches(text).length, 1);
    expect(jsonEncode(play), isNot(contains('"picture"')));

    final there = Library(b)..read('[]');
    expect(Floors.all.bytes(name), isNull);
    final got = Play.decodeAll(text);
    got.reversed.forEach(there.receive);
    expect(Floors.all.bytes(name), jpeg);
    final again = Library(b)..read('[]');
    final copy = again.twin(play)!;
    expect(copy.look.floor, name);
    expect(copy.look.attackArms, isFalse);
    expect(again.twin(wood)!.look.floor, Floors.wood);
    expect(File('${b.path}/floors/$name.jpg').existsSync(), isTrue);
    final ground = await Floors.all.load(name);
    expect(ground!.average.b, greaterThan(ground.average.r));

    // The picture goes once nothing uses it, but never while a file is unreadable.
    again.delete(copy);
    again.delete(again.twin(twin)!);
    File('${b.path}/broken.json').writeAsStringSync('{');
    Library(b).read('[]');
    expect(File('${b.path}/floors/$name.jpg').existsSync(), isTrue);
    File('${b.path}/broken.json').deleteSync();
    Library(b).read('[]');
    expect(File('${b.path}/floors/$name.jpg').existsSync(), isFalse);
    // A play whose picture is missing still opens on its plain color.
    expect(await Floors.all.load('gone'), isNull);
    // A name cannot leave the folder.
    expect(
      () => Floors.all.store('../x', jpeg),
      throwsA(isA<FormatException>()),
    );
  });
}
