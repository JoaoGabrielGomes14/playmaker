import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/backup.dart';
import 'package:playmaker/drills.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/merge.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/pack.dart';
import 'package:playmaker/plan.dart';
import 'package:playmaker/roster.dart';
import 'package:playmaker/skills.dart';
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

  Play play(Library lib, String name, {String folder = ''}) {
    final p = Play(name)..folder = folder;
    p.slides.first.items.add(Piece('Attack', const Offset(7, 7)));
    lib.add(p);
    return p;
  }

  /// The file as it is sent, one version further.
  Pack send(Library lib, Recipe r) {
    final text = jsonEncode(Pack.write(lib, r));
    r.version++;
    return Pack.parse(jsonDecode(text));
  }

  Play named(Library lib, String name) =>
      lib.plays.firstWhere((p) => p.name == name);

  test('a pack brings folders, things and what its practices need', () {
    final club = fresh(), coach = fresh();
    final a = play(club, 'Horns', folder: 'U14'), b = play(club, 'Loose');
    play(club, 'Private');
    final move = footworkLessons().first.copy()..name = 'Our drop step';
    club.moves.save(move);
    final routine = starters().first.copy()..name = 'Our dribble';
    club.movements.save(routine);
    final plan = Plan(
      'Monday',
      activities: [
        Activity('Loose', topic: Topic.play, link: b.id),
        Activity('x', topic: Topic.footwork, link: move.id),
        Activity('y', topic: Topic.handling, link: routine.id),
        Activity('z', topic: Topic.footwork, ready: true, link: 'Up and under'),
      ],
    );
    club.plans.save(plan);
    final r = Recipe('Club', folders: {'U14'}, things: {keyOf(plan)});
    final pack = send(club, r);
    expect(pack.things.keys.toSet(), {
      keyOf(a), keyOf(b), keyOf(move), keyOf(routine), keyOf(plan), //
    });
    final got = Receiving(coach, pack);
    expect(got.all.map((x) => x.meet).toSet(), {Meet.fresh});
    got.apply();
    expect(coach.plays.map((p) => p.name).toSet(), {'Horns', 'Loose'});
    // A folder stays, loose things come together under the name of the pack.
    expect(named(coach, 'Horns').folder, 'U14');
    expect(named(coach, 'Loose').folder, 'Club');
    expect(coach.plans.read().single.activities.first.link, b.id);
    // The same file again changes nothing.
    final again = Receiving(coach, pack);
    expect(again.nothing, isTrue);
    // A play put into the folder later comes along by itself.
    play(club, 'Fist', folder: 'U14');
    final next = Receiving(coach, send(club, r));
    expect(next.of(Meet.fresh).single.name, 'Fist');
    expect(next.known!.version, 1);
  });

  test('an update replaces only what nobody changed here', () {
    final club = fresh(), coach = fresh();
    final all = [for (final n in 'ABCDEF'.split('')) play(club, n)];
    final r = Recipe('Club', things: {for (final p in all) keyOf(p)});
    Receiving(coach, send(club, r)).apply();
    void edit(Library lib, String name, String text) =>
        lib.save(named(lib, name)..description = text);
    // The coach stars and files one, which is not a change of the play.
    coach.save(
      named(coach, 'A')
        ..star = true
        ..folder = 'Mine'
        ..tags = ['zone'],
    );
    edit(club, 'A', 'club');
    edit(coach, 'B', 'coach');
    edit(club, 'C', 'club');
    edit(coach, 'C', 'coach');
    coach.discard(named(coach, 'D'));
    club.discard(named(club, 'E'));
    final got = Receiving(coach, send(club, r));
    String meets(Meet m) => got.of(m).map((a) => a.name).join();
    expect(meets(Meet.newer), 'A');
    expect(meets(Meet.mine), 'B');
    expect(meets(Meet.clash), 'C');
    expect(meets(Meet.dropped), 'D');
    expect(meets(Meet.gone), 'E');
    expect(meets(Meet.same), 'F');
    expect(coach.trash().length, 1, reason: 'nothing happened yet');
    got.apply();
    final a = named(coach, 'A');
    expect(
      [a.description, a.star, a.folder, a.tags.single],
      [
        'club', true, 'Mine', 'zone', //
      ],
    );
    expect(named(coach, 'B').description, 'coach');
    // Both versions of the one that changed on both sides.
    expect(
      coach.plays.where((p) => p.name == 'C').map((p) => p.description).toSet(),
      {'club', 'coach'},
    );
    expect(coach.plays.any((p) => p.name == 'D'), isFalse);
    expect(coach.plays.any((p) => p.name == 'E'), isTrue);
    // The version it replaced can be brought back.
    expect(coach.trash().where((s) => s.name == 'A').length, 1);

    // Next time the copy follows the club, and the own one is left alone.
    edit(club, 'C', 'club 3');
    final third = Receiving(coach, send(club, r));
    expect(third.of(Meet.newer).map((a) => a.name), ['C']);
    third.apply();
    expect(
      coach.plays.where((p) => p.name == 'C').map((p) => p.description).toSet(),
      {'club 3', 'coach'},
    );
  });

  test('the coach decides about each thing that changed on both sides', () {
    final club = fresh(), coach = fresh();
    final all = [for (final n in 'ABC'.split('')) play(club, n)];
    final r = Recipe('Club', things: {for (final p in all) keyOf(p)});
    Receiving(coach, send(club, r)).apply();
    for (final lib in [club, coach]) {
      for (final p in [...lib.plays]) {
        lib.save(p..description = lib == club ? 'club' : 'coach');
      }
    }
    coach.discard(named(coach, 'C'));
    final got = Receiving(coach, send(club, r));
    for (final a in got.all) {
      if (a.name == 'A') a.pick = Pick.theirs;
      if (a.name == 'B') a.pick = Pick.mine;
      if (a.name == 'C') a.again = true;
    }
    got.apply();
    expect(
      {for (final p in coach.plays) p.name: p.description},
      {'A': 'club', 'B': 'coach', 'C': 'club'},
    );
    expect(
      coach.trash().where((s) => s.name == 'A').single.content,
      isA<Play>().having((p) => p.description, 'mine', 'coach'),
    );
    // Decided once, it is not asked again until the club changes it.
    expect(Receiving(coach, send(club, r)).nothing, isTrue);
  });

  test('a play that was here before is never taken for the pack’s own', () {
    final club = fresh(), coach = fresh(), p = play(club, 'A');
    coach.receive(Play.parse(p.toJson())..description = 'older, my notes');
    final got = Receiving(coach, send(club, Recipe('X', things: {keyOf(p)})));
    expect(got.all.single.meet, Meet.clash);
  });

  test('names only go along when chosen', () {
    final club = fresh(), p = play(club, 'A');
    final team = Team('U14', [Mate('Miguel', number: '12')]);
    club.teams.save(team);
    club.cast(p, Cast(who: {'1': Who.mate(team.mates.single.id)}));
    final r = Recipe('X', things: {keyOf(p)});
    expect(jsonEncode(Pack.write(club, r)), isNot(contains('Miguel')));
    r.names = true;
    final coach = fresh();
    Receiving(coach, send(club, r)).apply();
    expect(coach.readTeams().single.mates.single.name, 'Miguel');
    expect(coach.plays.single.names['1']!.name, 'Miguel');
    final kept = Backup.write(coach, names: false);
    expect(kept, isNot(contains('Miguel')));
  });

  test('damaged and hostile packs are refused, or lose only what is bad', () {
    final club = fresh(), p = play(club, 'A'), q = play(club, 'B');
    final r = Recipe('X', things: {keyOf(p), keyOf(q)});
    Json file() => jsonDecode(jsonEncode(Pack.write(club, r)));
    for (final bad in <Object?>[
      null,
      [],
      {'pack': 2},
      file()..remove('id'),
      file()..['id'] = '../../etc',
      file()..['version'] = 'x',
      file()..['play'] = [],
    ]) {
      expect(() => Pack.parse(bad), throwsFormatException);
    }
    final one = file();
    one['play'][0]['id'] = '../../../evil';
    one['play'].add({'version': 1});
    final pack = Pack.parse(one);
    expect([pack.things.length, pack.damaged], [1, 2]);
  });

  test('it says in words what is different', () {
    final lib = fresh(), a = play(lib, 'A');
    final b = Play.parse(a.toJson())
      ..name = 'B'
      ..description = 'x';
    b.slides.first.items.first.pos = const Offset(1, 1);
    b.slides.add(Stage());
    expect(differences(a, b).map((d) => d.$1), [
      'New name: {0}',
      'Slides: {0} → {1}',
      'Changed slides: {0}',
      'Other notes',
    ]);
    expect(differences(a, Play.parse(a.toJson())), isEmpty);
  });

  test('what was made and opened comes back with a backup', () {
    final club = fresh(), p = play(club, 'A');
    final r = Recipe('X', things: {keyOf(p)});
    final coach = fresh();
    Receiving(coach, send(club, r)).apply();
    club.saveRecipe(r);
    for (final lib in [club, coach]) {
      final there = fresh();
      Restoring(
        there,
        Backup.parse(jsonDecode(Backup.write(lib))),
      ).apply(Clash.both);
      expect(there.readRecipes().length, lib == club ? 1 : 0);
      expect(there.readPacks().length, lib == club ? 0 : 1);
    }
    // The next version still knows what is unchanged.
    club.save(p..description = 'new');
    final there = fresh();
    Restoring(
      there,
      Backup.parse(jsonDecode(Backup.write(coach))),
    ).apply(Clash.both);
    expect(Receiving(there, send(club, r)).of(Meet.newer).length, 1);
  });

  test('a large club pack opens quickly', () {
    final club = fresh(), coach = fresh();
    for (var i = 0; i < 300; i++) {
      final p = play(club, 'Play $i', folder: 'All');
      for (var k = 0; k < 5; k++) {
        p.slides.add(p.slides.first.copy());
      }
      club.save(p);
    }
    final pack = send(club, Recipe('Big', folders: {'All'}));
    Receiving(coach, pack).apply();
    final watch = Stopwatch()..start();
    final next = Receiving(coach, pack);
    expect(next.nothing, isTrue);
    expect(watch.elapsedMilliseconds, lessThan(3000));
    // ignore: avoid_print
    print('300 plays compared in ${watch.elapsedMilliseconds} ms');
  });

  for (final (size, language) in const [
    (Size(320, 640), Language.russian),
    (Size(393, 873), Language.portuguese),
    (Size(873, 393), Language.german),
    (Size(1280, 800), Language.english),
  ]) {
    testWidgets('a pack is made and opened at $size', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final club = fresh(), coach = fresh()..setLanguage(language);
      final a = play(club, 'Horns', folder: 'U14'), b = play(club, 'Fist');
      play(coach, 'Own');
      Finder text(String s, [Object? x]) =>
          find.text(x == null ? language.tr(s) : language.tr(s, x));
      Finder tip(String s) => find.byTooltip(language.tr(s));

      // Making one.
      await t.pumpWidget(Playmaker(coach));
      await t.pumpAndSettle();
      final home = t.state(find.byType(Home)) as dynamic;
      if (size.width >= 950) {
        await t.tap(text('Options'));
      } else {
        await t.tap(tip('Options'));
      }
      await t.pumpAndSettle();
      await t.ensureVisible(text('Club packs'));
      await t.tap(text('Club packs'));
      await t.pumpAndSettle();
      await t.tap(text('New pack'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).last, 'Mine');
      await t.pump();
      await t.tap(text('Create'));
      await t.pumpAndSettle();
      expect(text('Choose what goes in.'), findsOne);
      await t.tap(text('Plays').last);
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Own').last);
      await t.tap(find.text('Own').last);
      await t.pumpAndSettle();
      expect(coach.readRecipes().single.things, hasLength(1));
      expect(text('Choose what goes in.'), findsNothing);
      await t.tap(tip('Back'));
      await t.pumpAndSettle();
      expect(find.text('Mine'), findsOne);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();

      // Opening one, and its next version.
      final r = Recipe('Club', things: {keyOf(a), keyOf(b)}, note: 'Hello');
      Future<void> open() async {
        final file = jsonEncode(Pack.write(club, r));
        r.version++;
        home.receive(file);
        await t.pumpAndSettle();
      }

      await open();
      expect(find.text('Hello'), findsOne);
      await t.tap(text('Add to my library'));
      await t.pumpAndSettle();
      expect(coach.plays, hasLength(3));
      // The message about it leaves the buttons free again.
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      for (final lib in [club, coach]) {
        lib.save(
          named(lib, 'Horns')..description = lib == club ? 'club' : 'own',
        );
      }
      club.save(named(club, 'Fist')..slides.add(Stage()));
      await open();
      await t.dragUntilVisible(
        text('Use the new one'),
        find.byType(ListView).last,
        const Offset(0, -80),
      );
      await t.pumpAndSettle();
      await t.tap(text('Use the new one'));
      await t.pumpAndSettle();
      await t.tap(text('Update my library'));
      await t.pumpAndSettle();
      expect(coach.plays, hasLength(3));
      expect(
        named(coach, 'Horns').description,
        named(club, 'Horns').description,
      );
      expect(named(coach, 'Fist').slides, hasLength(2));
      expect(t.takeException(), isNull);
    });
  }
}
