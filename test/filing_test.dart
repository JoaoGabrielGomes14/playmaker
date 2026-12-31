import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/backup.dart';
import 'package:playmaker/filing.dart';
import 'package:playmaker/footwork.dart';
import 'package:playmaker/handling.dart';
import 'package:playmaker/lessons.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/skills.dart';
import 'package:playmaker/storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Library fresh() {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    return Library(dir)..read('[]');
  }

  Play play(
    Library lib,
    String name, {
    String folder = '',
    List<String>? tags,
  }) {
    final p = Play(name)
      ..folder = folder
      ..tags = tags ?? [];
    lib.add(p);
    return p;
  }

  test('folder and tags stay with plays, moves and movements', () {
    final p = Play('A')
      ..folder = 'U16'
      ..tags = ['Against zone'];
    final m = curriculum().first
      ..id = uid()
      ..folder = 'U16'
      ..tags = ['Pivot'];
    final r = Routine('R', [Part(catalogue.first.id)])
      ..folder = 'U9'
      ..tags = ['Warm-up'];
    for (final (a, b) in <(Filed, Filed)>[
      (p, Play.decode(jsonEncode(p))),
      (m, Exercise.decode(jsonEncode(m))),
      (r, Routine.decode(jsonEncode(r))),
    ]) {
      expect((b.folder, b.tags.single), (a.folder, a.tags.single));
    }
    // Without them the file is as it always was.
    expect(Play('B').toJson().keys, isNot(contains('folder')));
    expect(Play('B').toJson().keys, isNot(contains('tags')));
  });
  test('anything strange in a file is left out, and the play opens', () {
    final j = Play('A').toJson()
      ..['folder'] = 7
      ..['tags'] = [
        '  a  b ',
        '',
        'A B',
        null,
        3,
        'x' * 200,
        ...List.generate(50, (i) => 't$i'),
      ];
    final p = Play.parse(j);
    expect(p.folder, '');
    expect(p.tags.first, 'a b');
    expect(p.tags[1].length, Filed.longest);
    expect(p.tags.length, Filed.most);
  });
  test('the search finds every word, anywhere', () {
    final p = Play('Horns Flare', description: 'High post entry')
      ..folder = 'U16'
      ..tags = ['Against zone'];
    p.slides.first
      ..name = 'Weak side'
      ..description = 'Five screens for Three';
    bool hit(String q) => p.matches(Filed.terms(q));
    for (final q in ['', 'horns', 'FIVE screens', 'u16 flare', 'zone weak']) {
      expect(hit(q), isTrue, reason: q);
    }
    expect(hit('horns press'), isFalse);
    // The card says why it is there, unless the name already does.
    expect(p.found(Filed.terms('horns')), isNull);
    expect(p.found(Filed.terms('horns screens')), 'Five screens for Three');
  });
  test('folders: made, renamed, let go, never losing a play', () {
    final lib = fresh();
    play(lib, 'A', folder: 'U16');
    play(lib, 'B', folder: 'U9');
    final m = curriculum().first
      ..id = uid()
      ..folder = 'U16';
    lib.moves.save(m);
    final time = DateTime(2026, 2, 3);
    lib.file('footwork/${m.id}.move').setLastModifiedSync(time);
    final changed = lib.plays.last.changed;
    lib
      ..addFolder('Empty')
      ..addFolder('  empty ');
    expect(lib.folders, ['Empty', 'U9', 'U16']);
    lib.renameFolder('U16', 'U18');
    expect(lib.folders, ['Empty', 'U9', 'U18']);
    expect(lib.moves.read().single.folder, 'U18');
    // Filing is not editing: the order of the library stays.
    expect(lib.file('footwork/${m.id}.move').lastModifiedSync(), time);
    expect(lib.plays.last.changed, changed);
    lib.renameFolder('U18', 'u18');
    expect(lib.folders, ['Empty', 'U9', 'u18']);
    // Two folders become one.
    lib.renameFolder('u18', 'U9');
    expect(lib.folders, ['Empty', 'U9']);
    lib.renameFolder('U9', '');
    expect(lib.folders, ['Empty']);
    final again = Library(lib.directory)..read('[]');
    expect(again.plays.length, 2);
    expect(again.plays.every((p) => p.folder.isEmpty), isTrue);
    expect(again.folders, ['Empty']);
  });
  test('an update from a file keeps the folder it has here', () {
    final lib = fresh(), p = play(lib, 'A', folder: 'U16', tags: ['Mine']);
    final sent = Play.parse(p.toJson())
      ..name = 'Newer'
      ..folder = 'Other'
      ..tags = [];
    lib.receive(sent, replace: true);
    final q = lib.plays.single;
    expect((q.name, q.folder, q.tags.single), ('Newer', 'U16', 'Mine'));
  });
  test('a backup brings the folders, also empty ones', () {
    final from = fresh()..addFolder('Empty'), to = fresh();
    play(from, 'A', folder: 'U16', tags: ['Zone']);
    Restoring(
      to,
      Backup.parse(jsonDecode(Backup.write(from))),
    ).apply(Clash.both);
    expect(to.folders, ['Empty', 'U16']);
    expect(to.plays.single.tags, ['Zone']);
  });
  test('500 plays are searched at once', () {
    final list = [
      for (var i = 0; i < 500; i++)
        Play.decode(File('plays/01-backdoor.playmaker').readAsStringSync()),
    ];
    final terms = Filed.terms('defender wing nothing');
    // The best of ten: the other tests run at the same time.
    var best = 1 << 30;
    for (var k = 0; k < 10; k++) {
      final clock = Stopwatch()..start();
      expect(list.where((p) => p.matches(terms)), isEmpty);
      best = min(best, clock.elapsedMicroseconds);
    }
    // Less than one frame for each letter typed, even on the slow computers
    // of GitHub. Here it takes about a fifth of that.
    expect(best, lessThan(16000));
  });
}
