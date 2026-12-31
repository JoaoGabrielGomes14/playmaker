import 'dart:convert';
import 'dart:io';
import 'dart:ui' hide Size, Offset;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/backup.dart';
import 'package:playmaker/court.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/roster.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/trash.dart';
import 'fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  Library fresh() {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    return Library(dir)..read('[]');
  }

  Play five([String name = 'Horns']) {
    final p = Play(name);
    for (var i = 1; i <= 5; i++) {
      p.slides.first.items.add(
        Piece('Attack', Offset(2.0 * i, 7), number: '$i'),
      );
    }
    p.slides.first.items.add(Piece('Defense', const Offset(7, 5)));
    return p;
  }

  Team wolves() => Team('U14', [
    Mate('Rui', number: '9', position: 'Center'),
    Mate('Miguel', number: '12', position: 'Power forward'),
    Mate('Ana', number: '00', position: 'Point guard'),
    Mate('Zé', number: '7'),
  ]);

  test('a list of players is read the way people write it', () {
    String read(String s) {
      final m = Mate.typed(s);
      return m == null ? '-' : '${m.number}|${m.name}';
    }

    expect(read('12 Miguel'), '12|Miguel');
    expect(read('#12  Miguel Costa'), '12|Miguel Costa');
    expect(read('7. Ana'), '7|Ana');
    expect(read('7) Ana'), '7|Ana');
    expect(read('Ana\t00'), '00|Ana');
    expect(read('Ana;5'), '5|Ana');
    expect(read('李明 8'), '8|李明');
    expect(read('Ana'), '|Ana');
    expect(read('12'), '-');
    expect(read('  '), '-');
    expect(Mate.typed('x' * 200)!.name.length, Mate.longest);
  });

  test('a team fills the numbers by position, nobody twice', () {
    final t = wolves(), got = t.suggest(['1', '2', '3', '4', '5']);
    String of(String n) => t.mates.firstWhere((m) => m.id == got[n]).name;
    expect(
      [of('1'), of('4'), of('5'), of('2')],
      ['Ana', 'Miguel', 'Rui', 'Zé'],
    );
    expect(got.containsKey('3'), isFalse);
    expect(got.values.toSet().length, got.length);
  });

  test('no file of a play holds a name unless asked', () {
    final lib = fresh(), p = five(), t = wolves();
    lib.teams.save(t);
    lib.add(p);
    lib.cast(p, Cast(team: t.id, who: {'4': Who.mate(t.mates[1].id)}));
    expect(p.names['4']!.name, 'Miguel');
    lib.save(p);
    expect(lib.file('${p.id}.json').readAsStringSync(), isNot(contains('Mig')));
    expect(Library.bundle([p]), isNot(contains('Miguel')));
    // With names, another device shows them without having the team.
    final sent = Library.bundle([p], lib.casting([p]));
    expect(sent, contains('Miguel'));
    expect(sent, isNot(contains('Rui')), reason: 'only who plays');
    final there = fresh(), got = Play.decodeAll(sent).single;
    there.receive(got);
    expect(got.names['4']!.name, 'Miguel');
    expect(there.teams.read(), isEmpty);
    expect(
      there.file('${got.id}.json').readAsStringSync(),
      isNot(contains('Miguel')),
    );
    // Nor does an unnamed copy, or an option of it, show any.
    lib.nameAll();
    p.options.add(Branch('If they switch', 0, [Stage()]));
    expect(p.along(p.options.single).names, isNotEmpty);
    expect(p.unnamed.names, isEmpty);
    expect(p.unnamed.along(p.options.single).names, isEmpty);
  });

  test('names in 2D and 3D cost nothing worth measuring', () {
    final lib = fresh(), p = five();
    lib.add(p);
    final board = Board(p, TransitionPlan(p.slides.first), playing: true);
    double paint() {
      final watch = Stopwatch()..start();
      for (var i = 0; i < 300; i++) {
        final r = PictureRecorder();
        board.paint(Canvas(r), const Size(800, 750));
        r.endRecording().dispose();
      }
      return watch.elapsedMicroseconds / 300;
    }

    paint();
    lib.cast(
      p,
      Cast(
        who: {for (var i = 1; i <= 5; i++) '$i': Who.called('Bartolomeu $i')},
      ),
    );
    paint();
    expect(paint(), lessThan(6000));
  });

  test('names received later never replace the ones chosen here', () {
    final lib = fresh(), p = five();
    lib.add(p);
    lib.cast(p, Cast(who: {'4': const Who.called('Tiago')}));
    final other = Play.parse(p.toJson())
      ..cast = Cast(who: {'4': const Who.called('Miguel')}).toJson();
    lib.receive(other, replace: true);
    expect(other.names['4']!.name, 'Tiago');
  });

  test('taking a player or a team away hides the name everywhere', () {
    final lib = fresh(), p = five(), t = wolves();
    lib.teams.save(t);
    lib.add(p);
    lib.cast(p, Cast(who: {'4': Who.mate(t.mates[1].id)}, shirts: true));
    expect(p.names['4'], (name: 'Miguel', number: '12'));
    final bin = lib.discardWork(t);
    lib.nameAll();
    expect(p.names, isEmpty);
    lib.restore(bin);
    expect(p.names['4']!.name, 'Miguel');
    t.mates.removeAt(1);
    lib.teams.save(t);
    lib.nameAll();
    expect(p.names, isEmpty);
  });

  test('who played is forgotten with the play, not before', () {
    final lib = fresh(), p = five();
    lib.add(p);
    lib.cast(p, Cast(who: {'1': const Who.called('Ana')}));
    final bin = lib.discard(p);
    var again = Library(lib.directory)..read('[]');
    expect(again.readCasts(), contains(p.id));
    again.erase(again.trash().single);
    expect(bin.file.existsSync(), isFalse);
    again = Library(lib.directory)..read('[]');
    expect(again.readCasts(), isEmpty);
  });

  test('damaged teams and lineups never stop the library', () {
    final lib = fresh(), p = five();
    lib.add(p);
    Directory('${lib.directory.path}/teams').createSync();
    lib.file('teams/${'a' * 32}.team').writeAsStringSync('{"team":1');
    lib.write('lineups', '{"x":');
    final again = Library(lib.directory)..read('[]');
    expect(again.teams.read(), isEmpty);
    expect(again.plays.single.names, isEmpty);
    again.cast(again.plays.single, Cast(who: {'1': const Who.called('Ana')}));
    expect(again.plays.single.names['1']!.name, 'Ana');
    expect(again.file('lineups.damaged').existsSync(), isTrue);
    expect(
      Cast.parse(jsonDecode('{"who":{"4":7,"zz":"a","x1":{"name":""}}}')).who,
      isEmpty,
    );
  });

  test('a backup brings teams and names back, or leaves them out', () {
    final lib = fresh(), p = five(), t = wolves();
    lib.teams.save(t);
    lib.add(p);
    lib.cast(p, Cast(who: {'4': Who.mate(t.mates[1].id)}));
    final bare = Backup.write(lib, names: false);
    for (final m in t.mates) {
      expect(bare, isNot(contains(m.name)));
    }
    final there = fresh();
    final plan = Restoring(there, Backup.parse(jsonDecode(Backup.write(lib))));
    expect(plan.damaged, 0);
    plan.apply(Clash.both);
    expect(there.readTeams().single.name, 'U14');
    expect(there.plays.single.names['4']!.name, 'Miguel');
    // Once more, there is nothing left to do.
    final twice = Restoring(there, Backup.parse(jsonDecode(Backup.write(lib))));
    expect([twice.nothing, twice.casting], [true, false]);
  });

  testWidgets('sharing asks about the names, and only when there are any', (
    t,
  ) async {
    final lib = fresh(), p = five();
    lib.add(p);
    await t.pumpWidget(Playmaker(lib));
    await t.pumpAndSettle();
    Future<void> film() async {
      await t.tap(find.byTooltip('Play options').first);
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Share'));
      await t.tap(find.text('Share'));
      await t.pumpAndSettle();
      await t.tap(find.text('Share animation'));
      await t.pumpAndSettle();
    }

    await film();
    expect(find.text('Which animation?'), findsOne);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    lib.cast(p, Cast(who: {'4': const Who.called('Miguel')}));
    await film();
    expect(find.text('The names of your players'), findsOne);
    expect(find.text('Which animation?'), findsNothing);
    await t.tap(find.text('Without names'));
    await t.pumpAndSettle();
    expect(find.text('Which animation?'), findsOne);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
  });

  for (final (size, language) in const [
    (Size(320, 640), Language.russian),
    (Size(393, 873), Language.portuguese),
    (Size(873, 393), Language.german),
    (Size(1280, 800), Language.english),
  ]) {
    testWidgets('a team is written down and put in a play at $size', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final lib = fresh()..setLanguage(language);
      final p = five();
      lib.add(p);
      await t.pumpWidget(Playmaker(lib));
      await t.pumpAndSettle();
      Finder text(String s) => find.text(language.tr(s));
      Finder tip(String s) => find.byTooltip(language.tr(s));
      if (size.width >= 950) {
        await t.tap(text('Teams'));
      } else {
        await t.tap(tip('Options'));
        await t.pumpAndSettle();
        await t.ensureVisible(text('Teams'));
        await t.tap(text('Teams'));
      }
      await t.pumpAndSettle();
      expect(text('No teams yet'), findsOne);
      await t.ensureVisible(text('New team').last);
      await t.tap(text('New team').last);
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).last, 'U14');
      await t.pump();
      await t.tap(text('Create'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), '12 Miguel\n7 Ana\n\n7 Rui');
      await t.pumpAndSettle();
      expect(find.text('Miguel'), findsOne);
      expect(tip('This number is there twice'), findsNWidgets(2));
      expect(lib.teams.read().single.mates.length, 3);
      await t.ensureVisible(find.text('Rui'));
      await t.tap(
        find.descendant(
          of: find.widgetWithText(ListTile, 'Rui'),
          matching: tip('Take out of the team'),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Rui'), findsNothing);
      await t.tap(text('Undo'));
      await t.pumpAndSettle();
      expect(lib.teams.read().single.mates.length, 3);
      await t.tap(tip('Teams').first);
      await t.pumpAndSettle();
      expect(find.text('U14'), findsOne);

      // Into the play.
      final state = t.state(find.byType(Home)) as dynamic;
      state.enter('All plays');
      await t.pumpAndSettle();
      await t.tap(tip('Play options').first);
      await t.pumpAndSettle();
      await t.ensureVisible(text('Who plays?'));
      await t.tap(text('Who plays?'));
      await t.pumpAndSettle();
      await t.tap(text('Fill in'));
      await t.pumpAndSettle();
      expect(p.names.keys, containsAll(['1', '2', '3']));
      expect(p.names['1']!.name, 'Miguel');
      final row = tip('Who plays {0}?').evaluate().isEmpty
          ? find.byTooltip(language.tr('Who plays {0}?', '4'))
          : tip('Who plays {0}?');
      await t.ensureVisible(row);
      await t.tap(row);
      await t.pumpAndSettle();
      await t.tap(find.text('Miguel').last);
      await t.pumpAndSettle();
      expect(p.names['4']!.name, 'Miguel');
      expect(p.names.containsKey('1'), isFalse, reason: 'not in two places');
      await t.tap(text('Done'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}
