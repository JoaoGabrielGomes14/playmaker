import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as codec;
import 'package:playmaker/backup.dart';
import 'package:playmaker/beam.dart';
import 'package:playmaker/drills.dart';
import 'package:playmaker/filing.dart';
import 'package:playmaker/floors.dart';
import 'package:playmaker/footwork.dart';
import 'package:playmaker/handling.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/parcel.dart';
import 'package:playmaker/roster.dart';
import 'package:playmaker/skills.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/trash.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Library fresh([Directory? from, String seeds = '[]']) {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    if (from != null) {
      for (final f in from.listSync(recursive: true).whereType<File>()) {
        File('${dir.path}/${f.path.substring(from.path.length + 1)}')
          ..createSync(recursive: true)
          ..writeAsBytesSync(f.readAsBytesSync());
      }
    }
    return Library(dir)..read(seeds);
  }

  /// Floors belong to one library at a time.
  T on<T>(Library lib, T Function() work) {
    Floors.all.directory = Directory('${lib.directory.path}/floors');
    return work();
  }

  final coach = [
    for (final f in Directory('plays').listSync().whereType<File>())
      if (f.path.endsWith('.playmaker')) f.readAsStringSync(),
  ]..sort();
  final odd = 'Saída “Ação” · 战术 № 5 · Übung · Комбинация 🏀 \\ " \n{}';

  /// A different play for every number, with everything a play can have.
  Play play(int i) {
    final r = Random(i),
        p = Play.decode(coach[i % coach.length])
          ..id = uid()
          ..name = '$odd $i'
          ..description = 'Notes $i: çãõéü 防守'
          ..star = i.isEven
          ..folder = i % 3 == 0 ? 'Sub-16 ção' : ''
          ..tags = [if (i % 4 == 0) 'contra zona', 'última bola']
          ..full = i % 5 == 0
          ..rate = [.5, 1.0, 1.5][i % 3]
          ..quiet = {if (i % 2 == 0) 'spacing'};
    p.look
      ..tone = i % 4
      ..fans = i % 2 == 0
      ..uniforms = i % 3 == 0
      ..wall = i % 7 == 0
      ..floor = ['', Floors.wood, Floors.fiba][i % 3]
      ..style = i % 2 == 0 ? Look.cinema : '';
    for (final s in p.slides) {
      s
        ..name = 'Slide $i'
        ..description = odd
        ..caption = Caption('Corta já! $i', at: Caption.top, hold: 1.5);
      s.ink.add(
        Scribble(0xffff0000, [
          for (var k = 0; k < 9; k++)
            Offset(r.nextDouble() * 14, r.nextDouble() * 13),
        ]),
      );
      for (final x in s.items) {
        x.pos += Offset(r.nextDouble() * .5, r.nextDouble() * .5);
      }
    }
    p.options.add(Branch('Se trocam', 0, [p.slides.last.copy()]));
    return p;
  }

  final lessons = footworkLessons(), ball = starters();
  Exercise move(int i) => lessons[i % lessons.length].copy()
    ..name = '$odd $i'
    ..description = 'Pé de apoio $i'
    ..keyPoint = 'Ä $i'
    ..mistake = '错误 $i'
    ..level = i % 4
    ..drill = i.isOdd
    ..folder = i.isEven ? 'Pivôs' : ''
    ..tags = ['treino $i']
    ..view = Orbit(
      speed: .5,
      loop: true,
      guides: false,
      style: Look.cinema,
      mirrored: i % 3 == 0,
    );
  Routine movement(int i) => ball[i % ball.length].copy()
    ..name = '$odd $i'
    ..note = 'Mão fraca $i'
    ..start = Offset(3 + i % 9, 6)
    ..facing = i * 7 % 360
    ..tags = ['drible'];

  void fill(Library lib, int n) {
    for (var i = 0; i < n; i++) {
      switch (i % 3) {
        case 0:
          lib.save(play(i));
        case 1:
          lib.moves.save(move(i));
        case 2:
          lib.movements.save(movement(i));
      }
    }
    lib.load();
  }

  /// Everything of it, without when it was edited.
  Map<String, String> all(Library lib) => {
    for (final p in lib.plays) p.id: jsonEncode(p.toJson()..remove('changed')),
    for (final w in lib.moves.read()) w.id: jsonEncode(w),
    for (final w in lib.movements.read()) w.id: jsonEncode(w),
  };

  /// Through the codes, beginning at [from].
  Parcel send(
    Library lib, {
    Iterable<Filed>? items,
    bool pictures = false,
    bool names = false,
    int from = 0,
  }) => on(lib, () {
    final list = (items ?? Parcel.own(lib)).toList();
    final beam = Beam(
      Parcel.pack(
        list,
        pictures: pictures,
        casts: names ? lib.casting(list.whereType<Play>()) : const {},
      ),
    );
    final c = Catcher();
    for (var i = from; c.result == null; i += i % 3 == 0 ? 2 : 1) {
      c.add(beam.frame(i));
    }
    return Parcel.open(c.result!);
  });

  /// Adds it to [lib], with the floors of that one.
  Restoring receive(Parcel parcel, Library lib, [Clash clash = Clash.both]) =>
      on(lib, () => parcel.into(lib)..apply(clash));

  for (final n in [1, 10, 100, 500]) {
    test('$n of everything arrive as they were', () {
      final a = fresh(), b = fresh();
      fill(a, n);
      final sent = all(a);
      expect(sent.length, n);
      final parcel = send(a, from: n == 1 ? 0 : 40);
      expect(parcel.length, n);
      final plan = parcel.into(b);
      expect(
        (plan.added.length, plan.same, plan.damaged, plan.different.length),
        (n, 0, 0, 0),
      );
      plan.apply(Clash.both);
      expect(all(b), sent);
      // Also after a restart, in the same order, and in the folders.
      final again = Library(b.directory)..read('[]');
      expect(all(again), sent);
      if (n > 1) expect(again.folders, contains('Sub-16 ção'));
      // A second time there is nothing to do.
      final twice = send(a).into(again);
      expect((twice.nothing, twice.same), (true, n));
    }, timeout: const Timeout(Duration(minutes: 2)));
  }

  test('the order of the library stays', () {
    final a = fresh(), b = fresh();
    fill(a, 30);
    for (final (i, p) in a.plays.indexed) {
      a.save(p..changed = 1000 + i, touch: false);
    }
    a.load();
    receive(send(a), b, Clash.both);
    b.load();
    expect([for (final p in b.plays) p.id], [for (final p in a.plays) p.id]);
    expect(
      [for (final w in b.moves.read()) w.id],
      [for (final w in a.moves.read()) w.id],
    );
  });

  for (final old in Directory('test/old').listSync().whereType<Directory>()) {
    test('everything of ${old.path.split('/').last} arrives', () {
      final a = fresh(old, File('assets/plays.json').readAsStringSync()),
          b = fresh();
      final own = {
        for (final w in Parcel.own(a)) (w is Play ? w.id : (w as Item).id),
      };
      final sent = all(a)..removeWhere((id, _) => !own.contains(id));
      final custom = {
        for (final w in Parcel.own(a))
          if (Parcel.pictured(w)) w,
      };
      if (sent.isNotEmpty) receive(send(a, pictures: true), b);
      // Automatic pictures are made again over there.
      Map<String, String> plain(Map<String, String> m) => {
        for (final e in m.entries)
          e.key: jsonEncode(
            (jsonDecode(e.value) as Json)
              ..removeWhere((k, v) => k == 'cover' && v['custom'] == false),
          ),
      };
      expect(plain(all(b)), plain(sent));
      for (final w in custom.whereType<Play>()) {
        expect(on(b, () => Floors.all.bytes(w.look.floor)), isNotNull);
      }
    });
  }

  test('examples nobody touched stay out', () {
    final a = fresh(null, File('assets/plays.json').readAsStringSync());
    expect(a.plays, isNotEmpty);
    expect(on(a, () => Parcel.own(a)), isEmpty);
    // A new name or look does not count as an edit, but it is the coach's.
    a.save(a.plays.first..name = 'Mine', touch: false);
    a.save(a.plays.last..look.tone += 1, touch: false);
    expect(on(a, () => Parcel.own(a)).toSet(), {a.plays.first, a.plays.last});
  });

  group('what is here already', () {
    late Library a, b;
    late Play shared;
    late Exercise step;
    setUp(() {
      a = fresh();
      b = fresh();
      shared = play(1);
      step = move(1);
      a.save(shared);
      a.moves.save(step);
      a.load();
      receive(send(a), b, Clash.both);
      b.load();
      // Filed elsewhere here, and changed over there.
      b.refile(
        b.plays.single
          ..folder = 'Mine'
          ..star = true,
      );
    });
    test('is not new only because it is in another folder', () {
      final plan = send(a).into(b);
      expect((plan.nothing, plan.same), (true, 2));
    });
    test('is updated when asked, and the old one waits in the trash', () {
      a.save(a.plays.single..name = 'Newer');
      final plan = send(a).into(b);
      expect((plan.added.length, plan.different.length, plan.same), (0, 1, 1));
      expect(b.plays.single.name, isNot('Newer'), reason: 'nothing yet');
      plan.apply(Clash.backup);
      expect(b.plays.single.name, 'Newer');
      expect((b.plays.single.folder, b.plays.single.star), ('Mine', true));
      expect((b.trash().single.content as Play).name, startsWith('Saída'));
    });
    test('is kept beside the other when asked', () {
      a.moves.save(a.moves.read().single..keyPoint = 'Other');
      receive(send(a), b, Clash.both);
      expect(
        {for (final w in b.moves.read()) w.keyPoint},
        {'Other', step.keyPoint},
      );
      expect(b.trash(), isEmpty);
    });
    test('an untouched example is asked about too', () {
      final seeds = File('assets/plays.json').readAsStringSync();
      final c = fresh(null, seeds), d = fresh(null, seeds);
      c.save(c.plays.first..name = 'Changed');
      expect(send(c).into(d).different, hasLength(1));
    });
  });

  group('pictures', () {
    late Library a;
    late Uint8List photo, cover;
    setUp(() {
      Uint8List grain(int w, int h) {
        final r = Random(w), image = codec.Image(width: w, height: h);
        for (final p in image) {
          p.setRgb(r.nextInt(256), r.nextInt(256), r.nextInt(256));
        }
        return codec.encodeJpg(image, quality: 60);
      }

      photo = grain(400, 300);
      cover = grain(640, 360);
      a = fresh();
      on(a, () => Floors.all.store('photo1', photo));
      a.save(play(1)..look.floor = 'photo1');
      a.moves.save(move(1)..setCover(cover));
      a.movements.save(movement(1)..setCover(cover, custom: false));
      a.load();
    });
    test('come along when asked', () {
      final b = fresh();
      receive(send(a, pictures: true), b, Clash.both);
      expect(on(b, () => Floors.all.bytes('photo1')), photo);
      expect(b.plays.single.look.floor, 'photo1');
      expect(b.moves.read().single.cover, cover);
      expect(b.moves.read().single.customCover, true);
      expect(b.movements.read().single.cover, null);
    });
    test('are left out otherwise, and the usual look takes their place', () {
      final small = on(a, () => Parcel.pack(Parcel.own(a)));
      final large = on(a, () => Parcel.pack(Parcel.own(a), pictures: true));
      expect(large.length, greaterThan(small.length + photo.length * .9));
      final b = fresh();
      receive(send(a), b, Clash.both);
      expect(b.plays.single.look.floor, '');
      expect(b.moves.read().single.cover, null);
      expect(a.plays.single.look.floor, 'photo1', reason: 'the own one stays');
    });
    test('that are here already are not lost to a copy without them', () {
      final b = fresh();
      receive(send(a, pictures: true), b, Clash.both);
      final again = send(a);
      expect(on(b, () => again.into(b)).nothing, true);
      a.save(a.plays.single..name = 'Newer');
      receive(send(a), b, Clash.backup);
      expect(
        (b.plays.single.name, b.plays.single.look.floor),
        ('Newer', 'photo1'),
      );
    });
  });

  test('names of players only go when asked', () {
    final a = fresh(), p = play(1);
    a.save(p);
    a.load();
    a.cast(a.plays.single, Cast(who: {'1': Who.called('Miguel', '23')}));
    final quiet = fresh(), told = fresh();
    expect(
      String.fromCharCodes(utf8.encode(jsonEncode(send(a).plays))),
      isNot(contains('Miguel')),
    );
    receive(send(a), quiet, Clash.both);
    expect(quiet.readCasts(), isEmpty);
    a.nameAll();
    receive(send(a, names: true), told, Clash.both);
    expect(told.castOf(told.plays.single)!.who['1']!.name, 'Miguel');
  });

  test('what cannot be read is refused as a whole', () {
    final a = fresh();
    fill(a, 3);
    final good = on(a, () => Parcel.pack(Parcel.own(a)));
    expect(Parcel.open(good).length, 3);
    for (final bad in [
      Uint8List(40),
      Uint8List.sublistView(good, 0, good.length ~/ 2),
      Uint8List.fromList(ZLibEncoder().convert(utf8.encode('{}'))),
    ]) {
      expect(() => Parcel.open(bad), throwsA(anything));
    }
  });

  test('one play takes a still code or two', () {
    for (final t in coach) {
      final size = Parcel.pack([Play.decode(t)..id = uid()]).length;
      expect(
        Beam.timeFor(size).inSeconds,
        lessThanOrEqualTo(2),
        reason: '$size',
      );
    }
  });
}
