import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/floors.dart';
import 'package:playmaker/formations.dart';
import 'package:playmaker/handling.dart';
import 'package:playmaker/lessons.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/skills.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/trash.dart';

const mine = '0123456789abcdef0123456789abcdef';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late Library lib;
  Library again() => Library(dir)..read('[]');
  setUp(() {
    dir = Directory.systemTemp.createTempSync();
    lib = again();
  });
  tearDown(() => dir.deleteSync(recursive: true));
  Play play(String name) {
    final p = Play(name);
    p.slides.first.items.add(Piece('Attack', const Offset(7, 7)));
    lib.add(p);
    return p;
  }

  test('a play goes to the trash and comes back byte for byte', () {
    final p = play('A'), file = lib.file('${p.id}.json');
    final before = file.readAsStringSync();
    lib.discard(p);
    expect(file.existsSync(), isFalse);
    expect(lib.plays, isEmpty);
    // Also after the app was closed.
    lib = again();
    expect(lib.plays, isEmpty);
    final s = lib.trash().single;
    expect((s.name, s.kind, s.left(DateTime.now())), ('A', Scrap.play, 30));
    lib.restore(s);
    expect(file.readAsStringSync(), before);
    expect(lib.plays.single.name, 'A');
    expect(lib.trash(), isEmpty);
    expect(again().plays.single.name, 'A');
  });
  test('a coaching play, whose name is no random one, too', () {
    lib.receive(Play('Backdoor')..id = 'clinic-01-backdoor');
    lib.discard(lib.plays.single);
    lib.restore(lib.trash().single);
    expect(again().plays.single.id, 'clinic-01-backdoor');
  });
  test('restoring never replaces what is there now', () {
    final p = play('Old');
    lib.discard(p);
    // The same play came back from a file and was changed.
    lib.receive(Play.parse(p.toJson())..name = 'New');
    lib.restore(lib.trash().single);
    expect({for (final p in again().plays) p.name}, {'Old', 'New'});
    expect({for (final p in lib.plays) p.id}.length, 2);
  });
  test('footwork and ball handling come back too', () {
    final move = curriculum().first..id = mine;
    final routine = Routine('Mine', [Part(catalogue.first.id)])..id = mine;
    lib.moves.save(move);
    lib.movements.save(routine);
    final a = lib.file('footwork/$mine.move').readAsStringSync();
    final b = lib.file('handling/$mine.routine').readAsStringSync();
    lib.discardWork(move);
    lib.discardWork(routine);
    expect(lib.moves.read(), isEmpty);
    expect(lib.movements.read(), isEmpty);
    // One of the places is taken by now.
    lib.moves.save(curriculum()[1]..id = mine);
    for (final s in lib.trash()) {
      lib.restore(s);
    }
    expect(lib.moves.read().length, 2);
    expect(lib.file('handling/$mine.routine').readAsStringSync(), b);
    expect([
      for (final f in lib.moves.directory.listSync().whereType<File>())
        f.readAsStringSync(),
    ], contains(a));
  });
  test('saved moves and formations come back too', () {
    final one = Part(catalogue.first.id, name: 'One');
    final two = Part(catalogue.first.id, name: 'Two');
    lib.saveParts([one, two]);
    lib.discardPart(one, [two]);
    expect(lib.readParts().single.name, 'Two');
    lib.saveFormations([Formation.of(play('A').slides.first, 'Mine', false)]);
    lib.discardFormation(lib.formations.single);
    expect(lib.formations, isEmpty);
    lib = again();
    for (final s in lib.trash()) {
      expect(s.name, s.kind == Scrap.part ? 'One' : 'Mine');
      lib.restore(s);
    }
    expect({for (final p in lib.readParts()) p.name}, {'One', 'Two'});
    expect(again().formations.single.name, 'Mine');
    expect(lib.trash(), isEmpty);
  });
  test('30 days, not one less', () {
    final now = DateTime.now();
    lib.discard(
      play('Stays'),
      now: now.subtract(const Duration(days: 29, hours: 23)),
    );
    lib.discard(play('Goes'), now: now.subtract(const Duration(days: 30)));
    // A clock that was wrong keeps things rather than losing them.
    lib.discard(play('Tomorrow'), now: now.add(const Duration(days: 1)));
    final left = {for (final s in lib.trash()) s.name: s.left(now)};
    expect(left['Stays'], 1);
    expect(left['Tomorrow'], 30);
    lib = again();
    expect({for (final s in lib.trash()) s.name}, {'Stays', 'Tomorrow'});
  });
  test('a floor picture stays for a play in the trash', () {
    final p = play('Floor');
    final floors = Directory('${dir.path}/floors')..createSync();
    for (final name in ['used', 'loose']) {
      File('${floors.path}/$name.jpg').writeAsBytesSync([1]);
    }
    p.look.floor = 'used';
    lib.save(p);
    lib.discard(p);
    Floors.all.directory = floors;
    lib = again();
    expect(File('${floors.path}/used.jpg').existsSync(), isTrue);
    expect(File('${floors.path}/loose.jpg').existsSync(), isFalse);
  });
  test('damaged and foreign files are never touched', () {
    final bin = Directory('${dir.path}/trash')..createSync();
    final now = DateTime.now().millisecondsSinceEpoch;
    final bad = File('${bin.path}/$now.play.bad')..writeAsStringSync('{');
    final other = File('${bin.path}/notes.txt')..writeAsStringSync('mine');
    lib = again();
    final s = lib.trash().single;
    expect(s.content, isNull);
    expect(() => lib.restore(s), throwsFormatException);
    lib.sweep(now: DateTime.now().add(const Duration(days: 40)));
    expect(bad.existsSync(), isFalse);
    expect(other.existsSync(), isTrue);
  });
  test('a full disk loses nothing', () {
    final one = Part(catalogue.first.id, name: 'One');
    lib.saveParts([one]);
    // Writing is made impossible by a folder in the way.
    Directory('${dir.path}/handling/moves.tmp').createSync();
    expect(() => lib.discardPart(one, []), throwsA(isA<FileSystemException>()));
    expect(lib.trash(), isEmpty);
    expect(
      (jsonDecode(lib.file('handling/moves').readAsStringSync()) as List)
          .length,
      1,
    );
  });
  test('unreadable saved moves are kept, not overwritten', () {
    lib.movements.directory.createSync(recursive: true);
    lib.file('handling/moves').writeAsStringSync('[{');
    expect(lib.readParts(), isEmpty);
    lib.saveParts([Part(catalogue.first.id)]);
    expect(lib.file('handling/moves.damaged').readAsStringSync(), '[{');
  });
}
