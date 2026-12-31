import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/widgets.dart' show Key;
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/quiz.dart';
import 'package:playmaker/storage.dart';
import 'fonts.dart';

Library fresh() {
  final d = Directory.systemTemp.createTempSync('quiz');
  addTearDown(() => d.deleteSync(recursive: true));
  return Library(d)..read('[]');
}

/// 1 passes to 2, 3 runs to the corner, 4 screens and 5 stays. Then 2 shoots.
Play sample() {
  Piece at(String n, double x, double y) =>
      Piece('Attack', Offset(x, y), number: n, key: 'p$n');
  final items = [
    at('1', 7.5, 9),
    at('2', 13, 6),
    at('3', 2, 6),
    at('4', 5, 5),
    at('5', 10, 2),
  ];
  final a = Stage()
    ..items = items
    ..owner = 'p1'
    ..lines = [
      Line('Pass', const [Offset(7.5, 9), Offset(13, 6)], from: 'p1', to: 'p2'),
      Line('Move', const [Offset(2, 6), Offset(1, 1.4)], from: 'p3'),
      Line('Screen', const [Offset(5, 5), Offset(5.2, 7.6)], from: 'p4'),
    ];
  final b = Stage()
    ..items = [
      at('1', 7.5, 9),
      at('2', 13, 6),
      at('3', 1, 1.4),
      at('4', 5.2, 7.6),
      at('5', 10, 2),
    ]
    ..owner = 'p2'
    ..highlights = [Highlight('Zone', const Offset(1, 1), const Offset(3, 3))]
    ..lines = [
      Line('Shot', const [Offset(13, 6), Offset(7.5, 1.6)], from: 'p2'),
    ];
  return Play('Sample')..slides = [a, b];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  test('questions have one right answer that the play itself gives', () {
    final list = questions(sample(), random: Random(3));
    Question of(Ask topic, String n, [int slide = 0]) => list.singleWhere(
      (q) => q.topic == topic && q.who.number == n && q.slide == slide,
    );
    final go = of(Ask.place, '3');
    expect((go.spots[go.right] - const Offset(1, 1.4)).distance, lessThan(.1));
    final pass = of(Ask.ball, '1');
    expect(pass.answers[pass.right], '2');
    expect(pass.answers, hasLength(4));
    for (final (n, slide, says) in const [
      ('1', 0, 'Passes the ball'),
      ('3', 0, 'Runs to another place'),
      ('4', 0, 'Sets a screen'),
      ('5', 0, 'Stays in place'),
      ('2', 1, 'Shoots'),
    ]) {
      final q = of(Ask.act, n, slide);
      expect(q.answers[q.right], says, reason: n);
    }
    // Nothing on the court gives it away.
    expect(
      list.every((q) => q.play.slides.every((s) => s.highlights.isEmpty)),
      isTrue,
    );
    expect(
      questions(
        sample(),
        only: '3',
      ).where((q) => q.topic != Ask.ball).map((q) => q.who.number).toSet(),
      {'3'},
    );
  });

  test('every coaching play gives fair questions in little time', () {
    final watch = Stopwatch()..start();
    var count = 0;
    for (final f in Directory('plays').listSync().whereType<File>()) {
      if (!f.path.endsWith('.playmaker')) continue;
      for (final p in Play.decodeAll(f.readAsStringSync())) {
        final list = questions(p, random: Random(1));
        expect(list.length, greaterThan(4), reason: p.name);
        count += list.length;
        expect(list.map((q) => q.key).toSet().length, list.length);
        for (final q in list) {
          expect(q.right, inInclusiveRange(0, q.answers.length - 1));
          expect(q.answers.toSet(), hasLength(q.answers.length));
          for (final (i, a) in q.spots.indexed) {
            for (final b in q.spots.skip(i + 1)) {
              if (q.topic == Ask.place)
                expect((a - b).distance, greaterThan(2.1), reason: p.name);
            }
          }
        }
      }
    }
    // ignore: avoid_print
    print('$count questions in ${watch.elapsedMilliseconds} ms');
    expect(watch.elapsedMilliseconds, lessThan(3000));
  });

  test('odd plays never break it', () {
    expect(questions(Play('Empty')), isEmpty);
    final twins = sample();
    for (final s in twins.slides) {
      for (final p in s.items) {
        p.number = '1';
      }
    }
    expect(questions(twins), isEmpty);
  });

  test('what is wrong comes back first, and a changed moment is new', () {
    final lib = fresh(), p = sample();
    final list = questions(p, random: Random(1));
    expect(lib.known(list), 0);
    for (final q in list) {
      lib.score(q, true);
    }
    expect(lib.known(list), list.length);
    lib.score(list[2], false);
    expect(lib.known(list), list.length - 1);
    final one = lib.round(list, most: 1).single;
    expect(one.key, list[2].key);

    // The coach sends 3 to another place: that is asked again.
    p.slides[0].lines[1].points = const [Offset(2, 6), Offset(5, 1.5)];
    p.slides[1].items[2].pos = const Offset(5, 1.5);
    final now = questions(p, random: Random(1));
    final moved = now.firstWhere(
      (q) => q.topic == Ask.place && q.who.number == '3',
    );
    expect(lib.known([moved]), 0);

    File('${lib.directory.path}/quiz').writeAsStringSync('{broken');
    expect(lib.known(list), 0);
    lib.score(list.first, true);
    expect(lib.known(list), greaterThan(0));
    lib.forgetScores();
    expect(lib.readScores(), isEmpty);
  });

  for (final (size, language) in const [
    (Size(320, 640), Language.russian),
    (Size(393, 873), Language.chinese),
    (Size(873, 393), Language.german),
    (Size(1280, 800), Language.portuguese),
  ]) {
    testWidgets('a player watches and learns at $size', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final lib = fresh()..setLanguage(language);
      final p = sample();
      lib.add(p);
      final before = jsonEncode(p.toJson());
      Finder text(String s, [Object? a, Object? b]) =>
          find.text(language.tr(s, a, b));

      await t.pumpWidget(Playmaker(lib, key: const Key('app')));
      await t.pumpAndSettle();
      final home = t.state(find.byType(Home)) as dynamic;
      home.playerMode(true);
      await t.pumpAndSettle();
      await t.tap(text('Turn on'));
      await t.pumpAndSettle();
      expect(lib.player, isTrue);
      expect(find.byType(Locker), findsOne);
      expect(text('New play'), findsNothing);

      await t.tap(text('Quiz me'));
      await t.pumpAndSettle();
      final state = t.state(find.byType(QuizPage)) as dynamic;
      final count = state.list.length as int;
      expect(count, greaterThan(4));
      for (int i = 0; i < count; i++) {
        final q = state.q as Question;
        // The first one is answered wrong.
        final pick = i == 0 ? (q.right + 1) % q.answers.length : q.right;
        final answer = q.topic == Ask.act
            ? language.tr(q.answers[pick])
            : q.answers[pick];
        await t.ensureVisible(find.text(answer).last);
        await t.tap(find.text(answer).last);
        await t.pumpAndSettle();
        final on = text(i == count - 1 ? 'Finish' : 'Next');
        await t.ensureVisible(on);
        await t.tap(on);
        await t.pumpAndSettle();
      }
      expect(text('{0} of {1} right', count - 1, count), findsOne);
      await t.ensureVisible(text('Done'));
      await t.tap(text('Done'));
      await t.pumpAndSettle();
      expect(jsonEncode(p.toJson()), before);

      // The moves have nothing that changes them.
      await t.tap(text('Footwork'));
      await t.pumpAndSettle();
      expect(find.byTooltip(language.tr('Move options')), findsNothing);
      expect(t.takeException(), isNull);
      home.playerMode(false);
      await t.pumpAndSettle();
      await t.tap(text('Leave'));
      await t.pumpAndSettle();
      expect(find.byType(Locker), findsNothing);
      expect(lib.player, isFalse);
    });
  }
}
