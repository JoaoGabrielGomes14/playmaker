import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/defense.dart';
import 'package:playmaker/formations.dart';
import 'package:playmaker/hints.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/storage.dart';
import 'defense_test.dart' show bare, coaching;
import 'fonts.dart';

const rim = Offset(7.5, 1.575);
Piece at(String n, double x, double y, [String kind = 'Attack']) =>
    Piece(kind, Offset(x, y), key: '$kind$n', number: n);
Line move(Piece p, Offset to, [String kind = 'Move']) =>
    Line(kind, [p.pos, to], from: p.id, straight: true);

/// Three attackers with room, 1 has the ball.
Play good() {
  final one = at('1', 7.5, 9), two = at('2', 1.5, 5), three = at('3', 13.5, 5);
  return Play('Good')
    ..slides = [
      Stage()
        ..items = [one, two, three]
        ..owner = one.id
        ..lines = [move(two, const Offset(3, 3))],
    ];
}

List<String> found(Play p) => [
  for (final h in hintsFor(p))
    '${h.slide} ${h.doubt.name} ${h.words.join(' ')}',
];
Play then(Play p) {
  p.slides.add(TransitionPlan(p.slides.last).advance());
  return p..propagate(0);
}

void main() {
  setUpAll(loadFonts);

  test('plays that are right get no hints', () {
    expect(found(good()), isEmpty);
    expect(found(Play('Empty')), isEmpty);
    for (final whole in coaching()) {
      expect(found(whole), isEmpty, reason: whole.name);
      for (final c in Cover.values) {
        final p = bare(whole);
        suggestDefense(p, c);
        expect(found(p), isEmpty, reason: '${whole.name} $c');
      }
    }
    for (final f in [...attack, ...defense]) {
      for (final full in [false, true]) {
        final p = Play('F')..full = full;
        f.apply(p, 0);
        expect(found(then(p)), isEmpty, reason: f.name);
      }
    }
  });

  test('a run nobody could make, and enough time for it', () {
    final p = good(), s = p.slides.single;
    s
      ..lines = [move(s.items[1], const Offset(1.5, 13))]
      ..rate = 3;
    expect(found(p), ['0 speed 2 36']);
    s.rate = 1;
    expect(found(p), isEmpty);
  });

  test('players in one spot, or too close for no reason', () {
    final p = good(), s = p.slides.single;
    s.lines = [move(s.items[1], s.items[2].pos)];
    expect(found(p), ['0 same 2 3']);
    // A handoff or a screen is a reason.
    final q = good(), t = q.slides.single;
    t.items.add(at('4', 13.4, 6.3));
    expect(found(q), ['0 close 3 4']);
    t.lines.add(move(t.items.last, const Offset(12.8, 6), 'Screen'));
    expect(found(q), isEmpty);
  });

  test('a ball that jumps, is missing or lies there', () {
    final p = then(good());
    p.slides[1].owner = p.slides[1].items[1].id;
    expect(found(p), ['0 jump 1 2']);
    p.slides[1]
      ..owner = null
      ..loose = null
      ..lines = [move(p.slides[1].items[2], const Offset(11, 3))];
    expect(found(p), ['1 missing ']);
    p.slides[1].loose = const Offset(7, 7);
    expect(found(p), ['1 floor ']);
  });

  test('out of bounds, but not for a throw-in', () {
    final p = good(), s = p.slides.single;
    s.lines = [move(s.items[0], const Offset(15.8, 9), 'Dribble')];
    expect(found(p), ['0 outside 1']);
    final q = good(), t = q.slides.single;
    t.items[0].pos = const Offset(-.6, 9);
    t.lines = [
      Line(
        'Pass',
        [t.items[0].pos, t.items[2].pos],
        from: 'Attack1',
        to: 'Attack3',
      ),
    ];
    expect(found(q), isEmpty);
  });

  test('over and back, on a full court only', () {
    Play build(bool full) {
      final p = good()..full = full;
      final s = p.slides.single;
      s.items[0].pos = const Offset(7.5, 12);
      s.items[1].pos = const Offset(5, 16);
      s.lines = [
        Line(
          'Pass',
          [s.items[0].pos, s.items[1].pos],
          from: 'Attack1',
          to: 'Attack2',
        ),
      ];
      then(p);
      final n = p.slides[1];
      n.lines = [move(n.items[1], const Offset(5, 9), 'Dribble')];
      then(p);
      final e = p.slides[2];
      e.lines = [
        Line('Shot', [e.items[1].pos, rim], from: 'Attack2'),
      ];
      return p;
    }

    // Towards the near basket the ball comes from the far half.
    expect(found(build(true)), ['0 halfway ']);
    expect(found(build(false)).where((h) => h.contains('halfway')), isEmpty);
  });

  test('a long stay in the lane, and too many players', () {
    final p = good();
    p.slides.single.items.add(at('5', 7.5, 4));
    for (var i = 0; i < 3; i++) {
      then(p);
      final s = p.slides.last;
      s.lines = [
        move(s.items[1], Offset(i.isEven ? 1.5 : 3, i.isEven ? 5 : 3)),
      ];
    }
    expect(found(p), ['2 lane 5 7']);
    // Stepping out in between starts the count again.
    p.slides[1].lines.add(move(p.slides[1].items[3], const Offset(11.5, 4)));
    p.propagate(1);
    expect(found(p), isEmpty);

    final q = good();
    for (var i = 4; i < 7; i++) {
      q.slides.single.items.add(at('$i', 2.0 + 2 * i, 11));
    }
    expect(found(q), isEmpty, reason: 'a drill');
    for (var i = 1; i < 6; i++) {
      q.slides.single.items.add(at('$i', 2.0 * i, 7.5, 'Defense'));
    }
    expect(found(q), ['0 many 6']);
  });

  test('options are looked at, and hidden hints stay hidden', () {
    final p = then(good());
    final way = Branch('Other', 0, [Stage.parse(p.slides[1].toJson())]);
    way.slides.single.owner = 'Attack3';
    p.options.add(way);
    final [h] = hintsFor(p);
    expect((h.doubt, h.slide), (Doubt.jump, 0));
    final before = jsonEncode(p);
    expect(before, isNot(contains('quiet')));
    p.quiet = {h.key};
    final q = Play.decode(jsonEncode(p));
    expect(hintsFor(q), isEmpty);
    expect(hintsFor(q, all: true), hasLength(1));
    q.quiet = {};
    expect(jsonEncode(q), before);
  });

  test('every hint reads well in every language', () {
    for (final d in Doubt.values) {
      for (final l in Language.values) {
        final text = l.tr(d.text, '12', 'x3');
        expect(text.contains('{'), isFalse);
        if (l != Language.english) expect(text, isNot(d.text));
        expect(text.contains('12'), d.text.contains('{0}'), reason: text);
        expect(text.contains('x3'), d.text.contains('{1}'), reason: text);
      }
    }
  });

  for (final size in const [
    Size(320, 640),
    Size(393, 873),
    Size(873, 393),
    Size(1280, 800),
  ]) {
    testWidgets('looked up, followed, hidden and brought back at $size', (
      t,
    ) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final dir = Directory.systemTemp.createTempSync('playmaker-hints');
      addTearDown(() => dir.deleteSync(recursive: true));
      final lib = Library(dir)..read('[]');
      final play = then(good());
      final s = play.slides[1];
      s.lines = [move(s.items[1], s.items[2].pos)];
      lib.plays.add(play);
      Future<void> open() async {
        await t.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Editor(lib.plays.single, lib),
          ),
        );
        await t.pumpAndSettle();
        await t.pump(const Duration(seconds: 1));
        await t.pumpAndSettle();
      }

      Future<void> press(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      final lamp = find.byTooltip('Hints for this play');
      Future<void> check() async {
        await press(find.byTooltip('Slide options'));
        await press(find.text('Check this play'));
      }

      // Nothing by itself, unless asked for.
      await open();
      expect(lamp, findsNothing);
      await check();
      expect(find.text('2 and 3 end up in the same place.'), findsOneWidget);
      await press(find.text('2 and 3 end up in the same place.'));
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('2 selected'), findsOneWidget);
      await press(find.byTooltip('Done'));

      lib.givesHints = true;
      await open();
      await press(lamp);
      await press(find.byTooltip('Hide this hint'));
      expect(find.text('Nothing stands out. Well drawn.'), findsOneWidget);
      await press(find.text('Close'));
      await t.pump(const Duration(seconds: 1));
      await t.pumpAndSettle();
      expect(lamp, findsNothing);
      expect(lib.plays.single.quiet, hasLength(1));
      await check();
      await press(find.text('Show hidden hints (1)'));
      expect(find.text('2 and 3 end up in the same place.'), findsOneWidget);
      await press(find.text('Close'));
      expect(lib.plays.single.quiet, isEmpty);
      lib.givesHints = false;
      expect(lib.givesHints, isFalse);
      await t.pump(const Duration(seconds: 1));
      expect(t.takeException(), isNull);
    });
  }
}
