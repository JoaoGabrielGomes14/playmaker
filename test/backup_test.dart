import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/backup.dart';
import 'package:playmaker/floors.dart';
import 'package:playmaker/formations.dart';
import 'package:playmaker/handling.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/lessons.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/skills.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/trash.dart';
import 'fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  Library fresh([Directory? from]) {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    if (from != null) {
      for (final f in from.listSync(recursive: true).whereType<File>()) {
        File('${dir.path}/${f.path.substring(from.path.length + 1)}')
          ..createSync(recursive: true)
          ..writeAsBytesSync(f.readAsBytesSync());
      }
    }
    return Library(dir)..read('[]');
  }

  Play play(Library lib, String name) {
    final p = Play(name);
    p.slides.first.items.add(Piece('Attack', const Offset(7, 7)));
    lib.add(p);
    return p;
  }

  Restoring plan(Library to, String text) =>
      Restoring(to, Backup.parse(jsonDecode(text)));
  Set<String> names(Library lib) => {for (final p in lib.plays) p.name};
  // Everything of the coach in a library, as text.
  Map<String, Object?> all(Library lib) => {
    for (final p in lib.plays) p.id: jsonEncode(p),
    for (final w in lib.moves.read()) w.id: jsonEncode(w),
    for (final w in lib.movements.read()) w.id: jsonEncode(w),
    'parts': jsonEncode(lib.readParts()),
    'formations': jsonEncode(lib.formations),
    'look': jsonEncode(lib.look),
    'theme': lib.theme,
    'language': lib.language,
  };

  test('a backup of the beta that had club packs still opens', () {
    final from = fresh();
    play(from, 'Horns');
    final j = jsonDecode(Backup.write(from)) as Map<String, dynamic>;
    (j['files'] as Map)
      ..['packs/mine'] = ['[{"id":"a","name":"U16","version":1}]', 0]
      ..['packs/a.pack'] = ['{"file":{}}', 0];
    final to = fresh(), p = plan(to, jsonEncode(j));
    expect(p.damaged, 0);
    p.apply(Clash.both);
    expect(names(to), {'Horns'});
  });

  for (final old in Directory('test/old').listSync().whereType<Directory>()) {
    test('everything of ${old.path.split('/').last} moves to a new device', () {
      final from = fresh(old);
      from.saveFormations([
        Formation.of(from.plays.first.slides.first, 'Mine', false),
      ]);
      // Edited an hour apart, as real work is.
      for (final (i, f) in [
        ...?_list(from.moves.directory),
        ...?_list(from.movements.directory),
      ].indexed) {
        f.setLastModifiedSync(DateTime(2026, 5, 1, i));
      }
      final text = Backup.write(from), to = fresh();
      final p = plan(to, text);
      expect((p.damaged, p.same, p.different.length), (0, 0, 0));
      p.apply(Clash.both, settings: true);
      expect(all(to), all(from));
      // Also after a restart, and a second time there is nothing left to do.
      final again = Library(to.directory)..read('[]');
      expect(all(again), all(from));
      expect(plan(again, text).nothing, isTrue);
      expect(plan(again, text).settings, isFalse);
      expect(
        [for (final w in again.moves.read()) w.id],
        [for (final w in from.moves.read()) w.id],
      );
    });
  }
  group('what is different here', () {
    late Library lib;
    late String text;
    setUp(() {
      lib = fresh();
      final p = play(lib, 'Horns');
      play(lib, 'Same');
      text = Backup.write(lib);
      p.name = 'Horns, changed since';
      lib.save(p);
      play(lib, 'New since');
    });
    test('is kept beside the backup', () {
      final p = plan(lib, text);
      expect((p.same, p.added.length, p.different.length), (1, 0, 1));
      p.apply(Clash.both);
      expect(names(lib), {
        'Horns',
        'Same',
        'Horns, changed since',
        'New since',
      });
      expect(names(Library(lib.directory)..read('[]')), names(lib));
      expect(lib.trash(), isEmpty);
    });
    test('goes to the trash when the backup is chosen', () {
      plan(lib, text).apply(Clash.backup);
      expect(names(lib), {'Horns', 'Same', 'New since'});
      expect(names(Library(lib.directory)..read('[]')), names(lib));
      expect(lib.trash().single.name, 'Horns, changed since');
    });
    test('stays when it is preferred', () {
      final before = all(lib);
      plan(lib, text).apply(Clash.mine);
      expect(all(lib), before);
    });
    test('looking changes nothing', () {
      final before = all(lib);
      plan(lib, text);
      expect(all(lib), before);
    });
    test('and comes back if the backup cannot be written', () {
      final id = lib.plays.firstWhere((p) => p.name.contains('changed')).id;
      final p = plan(lib, text);
      Directory('${lib.directory.path}/$id.json.tmp').createSync();
      expect(() => p.apply(Clash.backup), throwsA(anything));
      expect(names(lib), contains('Horns, changed since'));
      expect(lib.trash(), isEmpty);
    });
  });
  test('a sample nobody touched gives way without a question', () {
    final from = fresh(), to = fresh();
    final p = play(from, 'Sample, my way');
    to.save(Play('Sample')..id = p.id, touch: false);
    to.load();
    final r = plan(to, Backup.write(from));
    expect((r.added.length, r.different.length), (1, 0));
    r.apply(Clash.both);
    expect(names(to), {'Sample, my way'});
  });
  test('floor pictures travel along, once', () {
    final from = fresh(), a = play(from, 'A'), b = play(from, 'B');
    Floors.all.directory = Directory('${from.directory.path}/floors');
    const name = '0123456789abcdef0123456789abcdef';
    Floors.all.store(name, Uint8List.fromList([1, 2, 3]));
    for (final p in [a, b]) {
      p.look.floor = name;
      from.save(p);
    }
    final text = Backup.write(from), to = fresh();
    Floors.all.directory = Directory('${to.directory.path}/floors');
    plan(to, text).apply(Clash.both);
    expect(Floors.all.bytes(name), [1, 2, 3]);
  });
  test('a hostile or damaged backup writes nowhere else', () {
    final lib = fresh();
    final good = play(fresh(), 'Good');
    final r = Restoring(
      lib,
      Backup.parse({
        'backup': 1,
        'made': 0,
        'files': {
          '../../evil.json': [jsonEncode(good), 0],
          'footwork/../../evil.move': ['{}', 0],
          'other.json': [jsonEncode(good), 0],
          '${good.id}.json': ['{"half', 0],
          'initialized': ['x', 0],
        },
        'pictures': {'../evil': 'AAAA'},
      }),
    );
    expect(r.nothing, isTrue);
    expect(r.damaged, greaterThanOrEqualTo(3));
    for (final bad in [
      {'backup': 2, 'files': {}},
      {'backup': 1},
    ]) {
      expect(() => Backup.parse(bad), throwsA(anything));
    }
  });
  test('500 plays are quick', () {
    final from = fresh(), to = fresh();
    for (var i = 0; i < 500; i++) {
      play(from, 'Play $i');
    }
    final clock = Stopwatch()..start();
    final r = plan(to, Backup.write(from));
    expect(r.added.length, 500);
    // A backup is made on the main thread, so it must not freeze the app.
    expect(clock.elapsedMilliseconds, lessThan(3000));
  });
  test('the reminder is rare and only for new work', () {
    final lib = fresh();
    final now = DateTime.now();
    DateTime day(int n) => now.add(Duration(days: n));
    expect(lib.remind(now: now), isFalse);
    // Nothing made: nothing to lose.
    expect(lib.remind(now: day(60)), isFalse);
    play(lib, 'A');
    expect(lib.remind(now: day(6)), isFalse);
    expect(lib.remind(now: day(8)), isTrue);
    lib.remindLater(now: day(8));
    expect(lib.remind(now: day(21)), isFalse);
    expect(lib.remind(now: day(23)), isTrue);
    lib.markBackup(now: day(23));
    expect(lib.remind(now: day(80)), isFalse);
    lib.plays.first.changed = day(30).millisecondsSinceEpoch;
    expect(lib.remind(now: day(50)), isFalse);
    expect(lib.remind(now: day(54)), isTrue);
  });
  for (final (size, language) in const [
    (Size(320, 640), Language.russian),
    (Size(393, 873), Language.german),
    (Size(873, 393), Language.portuguese),
    (Size(1280, 800), Language.english),
  ]) {
    testWidgets('saved and restored by hand at $size', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final lib = fresh()..setLanguage(language);
      final p = play(lib, 'Horns');
      final move = curriculum().first..id = '0123456789abcdef0123456789abcdef';
      lib.moves.save(move);
      lib.saveParts([Part(catalogue.first.id, name: 'One')]);
      // Eight days old, so the line about a backup shows.
      lib.write(
        'backup',
        jsonEncode({
          'since': DateTime.now()
              .subtract(const Duration(days: 8))
              .millisecondsSinceEpoch,
        }),
      );
      final place = Directory.systemTemp.createTempSync();
      addTearDown(() => place.deleteSync(recursive: true));
      FilePicker.platform = _Picker(place);
      await t.pumpWidget(Playmaker(lib));
      await t.pumpAndSettle();
      Finder text(String s) => find.text(language.tr(s));
      // Reading and writing a file takes a real clock, and longer on a busy
      // computer.
      Future<void> tap(Finder f, {Finder? then, Finder? gone}) async {
        await t.ensureVisible(f.first);
        await t.pumpAndSettle();
        await t.tap(f.first);
        for (int i = 0; i < 100; i++) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );
          await t.pumpAndSettle();
          if ((then == null || then.evaluate().isNotEmpty) &&
              (gone == null || gone.evaluate().isEmpty)) {
            break;
          }
        }
      }

      expect(text('Your plays have no backup yet.'), findsOneWidget);
      await tap(text('Back up'), gone: text('Your plays have no backup yet.'));
      expect(place.listSync().length, 1);
      expect(text('Your plays have no backup yet.'), findsNothing);
      expect(lib.backedUp, isNotNull);

      p.name = 'Changed';
      lib.save(p);
      lib.discardWork(move);
      Future<void> restore(Finder then) async {
        await tap(find.byTooltip(language.tr('Options')));
        await tap(text('Backup'));
        await tap(text('Restore a backup'), then: then);
      }

      await restore(text('Restore this backup?'));
      expect(text('Restore this backup?'), findsOneWidget);
      await tap(text('Cancel'));
      expect(names(lib), {'Changed'});
      await restore(text('Restore this backup?'));
      await tap(text('Use the backup'));
      await tap(
        find.widgetWithText(FilledButton, language.tr('Restore')),
        gone: text('Restore this backup?'),
      );
      expect(names(lib), {'Horns'});
      expect(lib.moves.read().length, 1);
      await restore(text('Everything in it is already here.'));
      expect(text('Everything in it is already here.'), findsOneWidget);
    });
  }
}

List<File>? _list(Directory d) =>
    d.existsSync() ? d.listSync().whereType<File>().toList() : null;

/// The one file of a folder, without a system dialog.
class _Picker extends FilePicker {
  final Directory folder;
  _Picker(this.folder);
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
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    final f = folder.listSync().whereType<File>().single;
    return FilePickerResult([
      PlatformFile(
        name: f.uri.pathSegments.last,
        size: f.lengthSync(),
        path: f.path,
        bytes: f.readAsBytesSync(),
      ),
    ]);
  }
}
