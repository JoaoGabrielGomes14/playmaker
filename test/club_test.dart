import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/club.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/merge.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/pack.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/trash.dart';
import 'fonts.dart';

Directory temp() {
  final d = Directory.systemTemp.createTempSync('club');
  addTearDown(() => d.deleteSync(recursive: true));
  return d;
}

Library fresh() => Library(temp())..read('[]');

Play play(Library lib, String name) {
  final p = Play(name)..description = 'First';
  lib.add(p);
  return p;
}

Play named(Library lib, String name) =>
    lib.plays.singleWhere((p) => p.name == name);

void note(Library lib, String name, String text) =>
    lib.save(named(lib, name)..description = text);

/// Two coaches with a play of the first one in common.
Future<(Directory, Club, Club)> two() async {
  final folder = temp();
  final a = Club(fresh(), FolderDepot(folder.path), me: 'Ana');
  final b = Club(fresh(), FolderDepot(folder.path), me: 'Rui');
  await a.look();
  await a.add([play(a.library, 'Horns')]);
  await b.look();
  await b.apply();
  return (folder, a, b);
}

Future<void> sync(Club c) async {
  await c.look();
  await c.apply();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  test('what one coach changes reaches the other, back and forth', () async {
    final (folder, a, b) = await two();
    expect(named(b.library, 'Horns').description, 'First');
    note(a.library, 'Horns', 'Second');
    await sync(a);
    await b.look();
    final s = b.all.single;
    expect((s.meet, s.from!.by), (Meet.newer, 'Ana'));
    await b.apply();
    expect(named(b.library, 'Horns').description, 'Second');
    expect(b.library.trash(), hasLength(1));
    note(b.library, 'Horns', 'Third');
    await sync(b);
    await sync(a);
    expect(named(a.library, 'Horns').description, 'Third');
    await a.look();
    await b.look();
    expect((a.nothing, b.nothing), (true, true));
    // Nothing was ever written twice.
    expect(folder.listSync(), hasLength(3));
  });

  for (final pick in Pick.values) {
    test('both change the same play at once: $pick', () async {
      final (_, a, b) = await two();
      note(a.library, 'Horns', 'Ana');
      note(b.library, 'Horns', 'Rui');
      // Neither saw the other one yet.
      await a.look();
      await b.look();
      await a.apply();
      await b.apply();
      expect(named(a.library, 'Horns').description, 'Ana');
      expect(named(b.library, 'Horns').description, 'Rui');

      await a.look();
      expect(a.all.single.meet, Meet.clash);
      a.all.single.pick = pick;
      await a.apply();
      final kept = pick == Pick.mine ? 'Ana' : 'Rui';
      expect(named(a.library, 'Horns').description, kept);
      if (pick == Pick.both)
        expect(named(a.library, 'Horns (mine)').description, 'Ana');
      expect(a.library.plays, hasLength(pick == Pick.both ? 2 : 1));
      await a.look();
      expect(a.nothing, isTrue);

      await b.look();
      expect(b.all.single.meet, pick == Pick.mine ? Meet.newer : Meet.same);
      await b.apply();
      expect(named(b.library, 'Horns').description, kept);
      await b.look();
      expect(b.nothing, isTrue);
    });
  }

  test('three versions at once are all decided about', () async {
    final (folder, a, b) = await two();
    final c = Club(fresh(), FolderDepot(folder.path));
    await sync(c);
    for (final (club, text) in [(a, 'A'), (b, 'B'), (c, 'C')]) {
      note(club.library, 'Horns', text);
      await club.look();
    }
    for (final club in [a, b, c]) {
      await club.apply();
    }
    final seen = <String>{};
    for (int i = 0; i < 2; i++) {
      await a.look();
      final s = a.all.single;
      expect(s.meet, Meet.clash);
      seen.add((s.there! as Play).description);
      s.pick = Pick.mine;
      await a.apply();
    }
    expect(seen, {'B', 'C'});
    await a.look();
    expect(a.nothing, isTrue);
    for (final club in [b, c]) {
      await sync(club);
      expect(named(club.library, 'Horns').description, 'A');
    }
  });

  test('taking out, deleting here and adding again', () async {
    final (_, a, b) = await two();
    // Rui deletes his copy: the club keeps the play.
    b.library.discard(named(b.library, 'Horns'));
    await b.look();
    expect((b.all.single.meet, b.nothing), (Meet.dropped, true));
    await b.apply();
    expect(b.library.plays, isEmpty);
    await b.look();
    b.all.single.again = true;
    await b.apply();
    expect(named(b.library, 'Horns').description, 'First');
    // Ana takes it out for everybody: Rui still has his.
    await a.look();
    await a.remove(a.all.single);
    expect(a.all, isEmpty);
    await b.look();
    expect(b.all.single.meet, Meet.gone);
    await b.apply();
    expect(b.library.plays, hasLength(1));
    await b.look();
    expect(b.all, isEmpty);
    await b.add([b.library.plays.single]);
    await a.look();
    expect(a.nothing, isTrue);
  });

  test('someone changes what another one takes out', () async {
    final (_, a, b) = await two();
    note(b.library, 'Horns', 'Rui');
    await b.look();
    await a.look();
    await a.remove(a.all.single);
    await b.apply();
    // The work is not lost.
    await a.look();
    expect(a.all, hasLength(1));
    await b.look();
    expect(named(b.library, 'Horns').description, 'Rui');
  });

  test('files on their way, strange and damaged ones change nothing', () async {
    final (folder, a, b) = await two();
    note(a.library, 'Horns', 'Second');
    await sync(a);
    final list = folder.listSync().whereType<File>().toList()
      ..sort((x, y) => x.lastModifiedSync().compareTo(y.lastModifiedSync()));
    final late = list.firstWhere(
      (f) => f.readAsStringSync().contains('Second'),
    );
    final whole = late.readAsStringSync();
    late.writeAsStringSync(whole.substring(0, whole.length ~/ 2));
    File('${folder.path}/holiday.jpg').writeAsBytesSync([1, 2, 3]);
    File('${folder.path}/play-x.1-1.club').writeAsStringSync('{}');
    File('${late.path} (conflicted copy)').writeAsStringSync('x');
    await b.look();
    expect((b.arriving, b.nothing), (2, true));
    await b.apply();
    expect(named(b.library, 'Horns').description, 'First');
    late.writeAsStringSync(whole);
    await sync(b);
    expect(named(b.library, 'Horns').description, 'Second');

    // An empty folder is one that did not arrive yet, not a wish to delete.
    for (final f in folder.listSync()) {
      f.deleteSync();
    }
    await b.look();
    expect((b.missing, b.nothing), (1, true));
    await b.apply();
    expect(b.library.plays, hasLength(1));
    folder.deleteSync();
    await expectLater(b.look(), throwsA(isA<FileSystemException>()));
    folder.createSync();
  });

  test('older files may arrive after newer ones', () async {
    final (folder, a, b) = await two();
    final first = folder.listSync().single as File;
    final text = first.readAsStringSync();
    for (final t in ['Second', 'Third']) {
      note(a.library, 'Horns', t);
      await sync(a);
    }
    first.deleteSync();
    await sync(b);
    expect(named(b.library, 'Horns').description, 'Third');
    first.writeAsStringSync(text);
    await b.look();
    expect(b.nothing, isTrue);
  });

  test('old versions go, the state stays after a restart', () async {
    final (folder, a, b) = await two();
    for (final t in ['Second', 'Third']) {
      note(a.library, 'Horns', t);
      await sync(a);
    }
    await a.tidy(now: DateTime.now().add(const Duration(days: 30)));
    expect(folder.listSync(), hasLength(3));
    await a.tidy(now: DateTime.now().add(const Duration(days: 90)));
    expect(folder.listSync(), hasLength(1));
    final again = Club.joined(b.library)!;
    expect(again.me, 'Rui');
    await sync(again);
    expect(named(b.library, 'Horns').description, 'Third');
    again.leave();
    expect(Club.joined(b.library), isNull);
    expect(folder.listSync(), hasLength(1));
  });

  test('a full disk loses nothing', () async {
    final (_, a, _) = await two();
    note(a.library, 'Horns', 'Mine');
    final full = Club(a.library, _Full(a.depot))..me = 'Ana';
    final c = Club.joined(a.library)!;
    await c.look();
    await full.look();
    await expectLater(full.add([play(a.library, 'New')]), throwsA(anything));
    expect(named(a.library, 'Horns').description, 'Mine');
    await sync(c);
    await c.look();
    expect(c.nothing, isTrue);
  });

  for (final (size, language) in const [
    (Size(320, 640), Language.russian),
    (Size(393, 873), Language.german),
    (Size(873, 393), Language.portuguese),
    (Size(1280, 800), Language.chinese),
  ]) {
    testWidgets('the club page at $size', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      late Club a, b;
      late Directory folder;
      // Files need real time.
      Future<void> settle() async {
        for (int i = 0; i < 60; i++) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 3)),
          );
          await t.pump(const Duration(milliseconds: 10));
        }
      }

      await t.runAsync(() async {
        (folder, a, b) = await two();
        final d = Club(fresh(), a.depot, me: 'Eva');
        await d.look();
        await d.add([play(d.library, 'Fist')]);
        note(a.library, 'Horns', 'Ana');
        note(b.library, 'Horns', 'Rui');
        await sync(a);
      });
      expect(folder.existsSync(), isTrue);
      final lib = b.library..setLanguage(language);
      play(lib, 'Own');
      Finder text(String s, [Object? x]) => find.text(language.tr(s, x));
      Finder tip(String s) => find.byTooltip(language.tr(s));
      await t.pumpWidget(Playmaker(lib));
      await t.pumpAndSettle();
      (t.state(find.byType(Home)) as dynamic).clubhouse();
      await settle();
      expect(text('Changed by both: {0}', 1), findsOne);
      expect(find.textContaining('Ana'), findsOne);
      await t.ensureVisible(text('Use the new one'));
      await t.tap(text('Use the new one'));
      await t.pump();
      await t.tap(text('Bring both up to date'));
      await settle();
      expect(named(lib, 'Horns').description, 'Ana');
      expect(named(lib, 'Fist').description, 'First');
      expect(text('You and the club have the same.'), findsOne);

      // The message leaves again, and the buttons are free.
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      await t.tap(text('Add to the club'));
      await t.pumpAndSettle();
      await t.tap(find.text('Own'));
      await t.pumpAndSettle();
      await t.tap(find.byType(FilledButton).first);
      await settle();
      expect(text('In the club library: {0}', 3), findsOne);
      await t.tap(text('In the club library: {0}', 3));
      await t.pumpAndSettle();
      await t.ensureVisible(tip('Take out').last);
      await t.tap(tip('Take out').last);
      await t.pumpAndSettle();
      await t.tap(text('Take out'));
      await settle();
      expect(text('In the club library: {0}', 2), findsOne);

      // A folder that is gone changes nothing.
      folder.renameSync('${folder.path}-away');
      await t.tap(tip('Look again'));
      await settle();
      expect(
        find.textContaining(
          language.tr(
            'The folder cannot be read now. Nothing was changed. Check that it is still there, then look again.',
          ),
        ),
        findsOne,
      );
      Directory('${folder.path}-away').renameSync(folder.path);
      expect(lib.plays, hasLength(3));

      await t.tap(tip('Options').last);
      await t.pumpAndSettle();
      await t.tap(text('Leave the club library'));
      await t.pumpAndSettle();
      await t.tap(text('Leave'));
      await t.pumpAndSettle();
      expect(text('Choose the folder'), findsOne);
      expect(t.takeException(), isNull);
    });
  }
}

class _Full extends Depot {
  final Depot real;
  _Full(this.real);
  @override
  String get name => real.name;
  @override
  Json toJson() => real.toJson();
  @override
  Future<List<String>> names() => real.names();
  @override
  Future<String> read(String name) => real.read(name);
  @override
  Future<void> write(String name, String text) =>
      throw const FileSystemException('No space left on device');
  @override
  Future<void> drop(String name) => real.drop(name);
}
