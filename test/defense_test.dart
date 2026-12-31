import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/court.dart';
import 'package:playmaker/defense.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/storage.dart';
import 'fonts.dart';

List<Play> coaching() => [
  for (final f in Directory('plays').listSync().whereType<File>())
    if (f.path.endsWith('.playmaker')) ...Play.decodeAll(f.readAsStringSync()),
];

/// The same play with nobody defending.
Play bare(Play from) {
  final p = Play.decode(jsonEncode(from));
  final ids = {
    for (final s in p.all)
      for (final i in s.items)
        if (i.kind == 'Defense') i.id,
  };
  for (final id in ids) {
    p.remove(0, id);
  }
  return p;
}

/// Everything but the defenders.
String attack(Play from) => jsonEncode(bare(from).slides);
const rim = Offset(7.5, 1.575);

void main() {
  setUpAll(loadFonts);
  test('every cover on every coaching play is believable', () {
    for (final whole in coaching()) {
      for (final (cover, switches) in [
        for (final c in Cover.values) (c, false),
        (Cover.man, true),
      ]) {
        final p = bare(whole), before = attack(p);
        suggestDefense(p, cover, switches: switches);
        final name = '${p.name} ${cover.name} $switches';
        expect(attack(p), before, reason: name);
        Play.decode(jsonEncode(p));
        final men = p.slides.first.items.where((i) => i.kind == 'Attack');
        final team = p.slides.first.items.where((i) => i.kind == 'Defense');
        expect(team.length, cover == Cover.man ? min(5, men.length) : 5);
        expect(team.map((d) => d.number).toSet(), hasLength(team.length));
        final court = Rect.fromLTRB(0, 0, 15, p.full ? 28 : 14);
        var closest = 9.0, fastest = 0.0, touch = 9.0;
        final m = Movie(p);
        for (final (i, plan) in m.plans.indexed) {
          final ids = [
            for (final x in plan.stage.items)
              if (x.kind == 'Defense') x.id,
          ];
          final foes = [
            for (final x in plan.stage.items)
              if (x.kind == 'Attack') x.id,
          ];
          for (final id in ids) {
            final track = plan.tracks[id]!;
            expect(court.contains(track.at(1)), isTrue, reason: name);
            if (m.ends[i] - (i == 0 ? 0 : m.ends[i - 1]) > 0) {
              fastest = max(fastest, track.length / plan.duration * 1000);
            }
            for (var u = 0.0; u <= 1; u += .05) {
              for (final o in ids) {
                if (o == id) continue;
                closest = min(
                  closest,
                  (track.at(u) - plan.tracks[o]!.at(u)).distance,
                );
              }
              for (final o in foes) {
                touch = min(
                  touch,
                  (track.at(u) - plan.tracks[o]!.at(u)).distance,
                );
              }
            }
          }
        }
        expect(closest, greaterThan(.7), reason: name);
        expect(touch, greaterThan(.7), reason: name);
        expect(fastest, lessThan(6), reason: name);
      }
    }
  });

  Play shape(String name) =>
      coaching().firstWhere((p) => p.name.contains(name));
  Piece x(Play p, int slide, String number) => p.slides[slide].items.firstWhere(
    (i) => i.kind == 'Defense' && i.number == number,
  );

  test('man to man stands between the ball and the basket', () {
    for (final whole in coaching().where((p) => !p.full)) {
      final p = bare(whole);
      suggestDefense(p, Cover.man);
      final s = p.slides.first, ball = s.find(s.owner);
      if (ball == null || ball.pos.dy < .5) continue;
      final near = s.items
          .where((i) => i.kind == 'Defense')
          .reduce(
            (a, b) => (a.pos - ball.pos).distance < (b.pos - ball.pos).distance
                ? a
                : b,
          );
      expect((near.pos - ball.pos).distance, inInclusiveRange(1, 2.2));
      expect(
        (near.pos - rim).distance,
        lessThan((ball.pos - rim).distance),
        reason: p.name,
      );
    }
  });

  test('a zone shifts to the side of the ball', () {
    final p = bare(shape('Short Corner'));
    suggestDefense(p, Cover.twoThree);
    double middle(int slide) {
      final all = p.slides[slide].items.where((i) => i.kind == 'Defense');
      return all.map((i) => i.pos.dx).reduce((a, b) => a + b) / all.length;
    }

    // From the left wing over the top to the right.
    expect(middle(0), lessThan(7));
    expect(middle(2), greaterThan(8));
  });

  test('switching defenders swap at a ball screen, others stay', () {
    double off(Play p, String d, String man, int slide) =>
        (x(p, slide, d).pos -
                p.slides[slide].items
                    .firstWhere((i) => i.kind == 'Attack' && i.number == man)
                    .pos)
            .distance;
    final stay = bare(shape('High Pick')), swap = bare(shape('High Pick'));
    suggestDefense(stay, Cover.man);
    suggestDefense(swap, Cover.man, switches: true);
    expect(off(stay, '1', '1', 3), lessThan(off(stay, '5', '1', 3)));
    expect(off(swap, '5', '1', 3), lessThan(off(swap, '1', '1', 3)));
    expect(off(swap, '1', '5', 3), lessThan(2));
  });

  test('asking again gives the same, and never doubles anyone', () {
    final p = bare(shape('Hammer'));
    suggestDefense(p, Cover.man);
    String look() => [
      for (final s in p.slides)
        for (final i in s.items)
          if (i.kind == 'Defense') '${i.number} ${i.pos} ${i.angle}',
    ].join();
    final first = look();
    suggestDefense(p, Cover.man);
    expect(look(), first);
    suggestDefense(p, Cover.threeTwo);
    expect(look(), isNot(first));
    for (final s in p.slides) {
      expect(s.items.where((i) => i.kind == 'Defense'), hasLength(5));
    }
  });

  test('what the coach changed or placed stays', () {
    final p = bare(shape('Hammer'));
    // One defender of the coach's own.
    p.place(0, Piece('Defense', const Offset(1, 12), key: 'own', number: '3'));
    suggestDefense(p, Cover.man);
    expect(
      p.slides.first.items.where((i) => i.kind == 'Defense'),
      hasLength(5),
    );
    for (final s in p.slides) {
      expect(s.find('own')!.pos, const Offset(1, 12));
      expect(s.lines.where((l) => l.from == 'own'), isEmpty);
    }
    // One place and one run of the suggestion, changed by hand.
    final moved = x(p, 2, '2')..pos = const Offset(6, 6);
    adopt(p.slides, 2, moved);
    final line = p.slides[0].lines.firstWhere(
      (l) => l.suggested && l.from != moved.id,
    );
    line.points = [line.points.first, const Offset(9, 11)];
    adopt(p.slides, 0, line);
    p.propagate(0);
    for (final cover in Cover.values) {
      suggestDefense(p, cover);
      expect(p.slides[2].find(moved.id)!.pos, const Offset(6, 6));
      expect(p.slides[0].lines, contains(line));
      expect(p.slides[1].find(line.from)!.pos, const Offset(9, 11));
      expect(
        p.slides.first.items.where((i) => i.kind == 'Defense'),
        hasLength(5),
      );
      Play.decode(jsonEncode(p));
    }
  });

  test('options are defended too, from where they branch off', () {
    final p = bare(shape('Hammer'));
    final start = TransitionPlan(p.slides[1], p.slides[2]).advance();
    p.options.add(
      Branch('Help comes', 1, [start, Stage.parse(start.toJson())]),
    );
    final o = p.options.single;
    final a1 = o.slides[0].items.firstWhere((i) => i.kind == 'Attack');
    o.slides[0].lines.add(
      Line('Move', [a1.pos, const Offset(7.5, 8)], from: a1.id),
    );
    p.propagate(1);
    suggestDefense(p, Cover.man);
    for (final s in p.all) {
      expect(s.items.where((i) => i.kind == 'Defense'), hasLength(5));
    }
    expect(o.slides[0].lines.where((l) => l.suggested), isNotEmpty);
    for (final d in o.slides[0].items.where((i) => i.kind == 'Defense')) {
      expect((d.pos - p.slides[2].find(d.id)!.pos).distance, lessThan(.01));
    }
  });

  test('nobody to defend, a last still slide, and one attacker', () {
    final empty = Play('Empty');
    suggestDefense(empty, Cover.twoThree);
    expect(empty.slides.single.items, isEmpty);
    expect(defendable(empty), isFalse);
    final one = Play('One')..place(0, Piece('Attack', const Offset(7.5, 9)));
    one.slides.add(TransitionPlan(one.slides[0]).advance());
    final length = Movie(one).total;
    suggestDefense(one, Cover.man);
    expect(one.slides[0].items, hasLength(2));
    expect(one.slides[1].lines, isEmpty);
    expect(Movie(one).total, length);
  });

  for (final size in const [
    Size(320, 640),
    Size(393, 873),
    Size(873, 393),
    Size(1280, 800),
  ]) {
    testWidgets('chosen in the editor at $size', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final dir = Directory.systemTemp.createTempSync('playmaker-guard');
      addTearDown(() => dir.deleteSync(recursive: true));
      final lib = Library(dir)..read('[]');
      final play = bare(shape('Hammer'));
      lib.plays.add(play);
      await t.pumpWidget(
        MaterialApp(
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Editor(play, lib),
        ),
      );
      await t.pumpAndSettle();
      Iterable<Piece> team() =>
          lib.plays.single.slides.first.items.where((i) => i.kind == 'Defense');
      // The preview goes round and round, so there is nothing to settle.
      Future<void> press(Finder f) async {
        await t.ensureVisible(f);
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(f);
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400));
      }

      await press(find.byTooltip('Suggest a defense'));
      await press(find.text('Man-to-man'));
      await press(find.text('Switch players'));
      await press(find.text('2-3 zone'));
      expect(find.text('Switch players'), findsNothing);
      expect(team(), isEmpty);
      expect(t.takeException(), isNull);
      await press(find.text('Add'));
      await t.pumpAndSettle();
      expect(team(), hasLength(5));
      expect(team().every((d) => d.suggested), isTrue);

      // Dragged by hand, one is the coach's own.
      final board = find
          .byWidgetPredicate(
            (w) =>
                w is CustomPaint &&
                w.painter is Board &&
                !(w.painter as Board).preview &&
                w.size.isEmpty,
          )
          .last;
      final box = t.getRect(board), view = CourtView(box.size, false);
      final d = team().first, from = d.pos;
      await t.dragFrom(
        box.topLeft + view.screen(from),
        view.screen(from + const Offset(0, 2)) - view.screen(from),
      );
      await t.pumpAndSettle();
      expect((d.pos - from).distance, greaterThan(1));
      expect(d.suggested, isFalse);
      expect(team().where((d) => d.suggested), hasLength(4));
      await press(find.byTooltip('Undo'));
      await press(find.byTooltip('Undo'));
      expect(team(), isEmpty);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}
