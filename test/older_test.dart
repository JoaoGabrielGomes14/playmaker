// test/old holds libraries written by the code of each older version.
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/storage.dart';

/// By names with slashes, also on Windows.
Map<String, List<int>> contents(Directory d) => {
  for (final f in d.listSync(recursive: true).whereType<File>())
    if (f.path.substring(d.path.length + 1).replaceAll(r'\', '/')
        case final name when !name.startsWith('backups/'))
      name: f.readAsBytesSync(),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Directory copyOf(Directory old) {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    for (final MapEntry(key: name, value: bytes) in contents(old).entries) {
      File('${dir.path}/$name')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes);
    }
    return dir;
  }

  final versions = Directory('test/old').listSync().whereType<Directory>();
  test('nine versions are covered', () => expect(versions.length, 9));
  for (final old in versions) {
    final name = old.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
    test('a library of $name opens whole, and is backed up first', () {
      final before = contents(old), dir = copyOf(old);
      final lib = Library(dir)..read('[]');
      int count(String suffix) =>
          before.keys.where((k) => k.endsWith(suffix)).length;
      expect(lib.damaged, 0);
      expect(lib.plays.length, count('.json'));
      expect(lib.moves.read().length, count('.move'));
      expect(lib.movements.read().length, count('.routine'));
      expect(
        lib.readParts().length,
        before.containsKey('handling/moves') ? 1 : 0,
      );
      // Opening changes nothing, and the backup is the old library exactly.
      final now = contents(dir)..remove('format');
      expect(now, before);
      expect(contents(Directory('${dir.path}/backups/before-3')), before);
      for (final p in lib.plays) {
        final j = jsonDecode(utf8.decode(before['${p.id}.json']!)) as Map;
        expect((p.name, p.description), (j['name'], j['description']));
        expect(Movie(p).total, greaterThan(0));
        // Everything the older version wrote is still there after a save.
        lib.save(p, touch: false);
        final again =
            jsonDecode(File('${dir.path}/${p.id}.json').readAsStringSync())
                as Map;
        for (final key in j.keys) {
          if (key != 'slides') expect(again[key], j[key], reason: '$key');
        }
        for (final (i, s) in (j['slides'] as List).indexed) {
          for (final key in ['name', 'description', 'actions', 'owner']) {
            expect(again['slides'][i][key], s[key], reason: 'slide $key');
          }
        }
      }
    });
  }
  test('a backup is made once, and a failed one changes nothing', () {
    final dir = copyOf(Directory('test/old/2.7.2'));
    Library(dir).read('[]');
    final lib = Library(dir)..read('[]');
    lib.delete(lib.plays.first);
    Library(dir).read('[]');
    expect(
      contents(Directory('${dir.path}/backups/before-3')),
      contents(Directory('test/old/2.7.2')),
    );

    final full = copyOf(Directory('test/old/2.7.2'));
    // A file where the folder belongs, as if the disk refused the copy.
    File('${full.path}/backups').writeAsStringSync('');
    expect(() => Library(full).read('[]'), throwsA(isA<BackupFailed>()));
    expect(File('${full.path}/format').existsSync(), isFalse);
    File('${full.path}/backups').deleteSync();
    expect((Library(full)..read('[]')).damaged, 0);
  });
  test('a new library needs no backup', () {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    Library(dir)
      ..read('[]')
      ..read('[]');
    expect(Directory('${dir.path}/backups').existsSync(), isFalse);
  });
}
