import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/paper.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/video.dart';
import 'fonts.dart';

/// Three slides, and two ways to go on: after the first and the second.
Play sample() {
  final p = Play('Horns');
  p.slides = [
    Stage()
      ..items = [
        Piece('Attack', const Offset(3, 9), key: 'a'),
        Piece('Attack', const Offset(9, 9), key: 'b', number: '2'),
      ]
      ..owner = 'a'
      ..lines = [
        Line('Move', [const Offset(9, 9), const Offset(9, 5)], from: 'b'),
      ],
  ];
  p.slides.add(TransitionPlan(p.slides[0]).advance()..name = 'two');
  p.slides.add(TransitionPlan(p.slides[1]).advance()..name = 'three');
  p.options = [
    Branch('If they switch', 0, [
      TransitionPlan(p.slides[0]).advance()..name = 'switch',
    ]),
    Branch('If they trap', 1, [
      TransitionPlan(p.slides[1]).advance()..name = 'trap 1',
      TransitionPlan(p.slides[1]).advance()..name = 'trap 2',
    ]),
  ];
  return p;
}

List<String> names(Play p, [Branch? o]) => [for (final s in p.path(o)) s.name];

/// A film of plain pictures, to check the times of a [Medley].
class Fake extends Scenes {
  final List<double> asked;
  @override
  final double seconds;
  int open = 0;
  Fake(this.seconds, this.asked);
  @override
  Size get natural => const Size(64, 36);
  @override
  Future<void> prepare() async => open++;
  @override
  Future<ui.Image> draw(double t, int width, int height) async {
    asked.add(t * seconds);
    final r = ui.PictureRecorder();
    Canvas(r).drawRect(
      Offset.zero & const Size(64, 36),
      Paint()..color = const Color(0xffffffff),
    );
    return r.endRecording().toImage(width, height);
  }

  @override
  void dispose() => open--;
}

void main() {
  setUpAll(loadFonts);
  test('a play without options is saved exactly as before', () {
    final p = Play('Plain');
    expect(p.toJson().containsKey('options'), isFalse);
    for (final f in Directory('plays').listSync().whereType<File>()) {
      if (!f.path.endsWith('.playmaker')) continue;
      for (final p in Play.decodeAll(f.readAsStringSync())) {
        expect(p.options, isEmpty);
        expect(p.toJson().containsKey('options'), isFalse);
        expect(p.path(), same(p.slides));
        expect(p.along(null), same(p));
      }
    }
  });

  test('options survive saving, and share the slides before them', () {
    final p = Play.decode(jsonEncode(sample()));
    expect(p.options.map((o) => o.name), ['If they switch', 'If they trap']);
    expect(names(p, p.options[0]), ['', 'switch']);
    expect(names(p, p.options[1]), ['', 'two', 'trap 1', 'trap 2']);
    final view = p.along(p.options[1]);
    expect(view.name, 'Horns · If they trap');
    expect(view.slides[1], same(p.slides[1]));
    expect(view.look, same(p.look));
    expect(Movie(view).ends, hasLength(4));
    expect(p.notes, contains('If they trap'));
  });

  test('a damaged option is refused, a wrong place is mended', () {
    final j = jsonDecode(jsonEncode(sample())) as Map<String, dynamic>;
    j['options'][0]['after'] = 99;
    expect(Play.parse(j).options[0].after, 2);
    j['options'][0]['after'] = -3;
    expect(Play.parse(j).options[0].after, 0);
    j['options'][0]['slides'] = [];
    expect(() => Play.parse(j), throwsFormatException);
  });

  test('a change before an option reaches it, one inside stays there', () {
    final p = sample();
    final [first, second] = p.options;
    p.slides[0].lines.single.points.last = const Offset(12, 4);
    p.propagate(0);
    for (final s in p.all.skip(1)) {
      expect(s.find('b')!.pos, const Offset(12, 4), reason: s.name);
    }
    second.slides[0].find('a')!
      ..pos = const Offset(1, 1)
      ..manual = true;
    p.propagate(2, second);
    expect(second.slides[1].find('a')!.pos, const Offset(1, 1));
    expect(p.slides[2].find('a')!.pos, const Offset(3, 9));
    expect(first.slides[0].find('a')!.pos, const Offset(3, 9));

    p.place(1, Piece('Cone', const Offset(2, 2), key: 'c'));
    expect(
      [for (final s in p.all) s.find('c') != null],
      [
        false, true, true, false, true, true, //
      ],
    );
    p.place(
      3,
      Piece('Cone', const Offset(2, 3), key: 'd', number: '7'),
      second,
    );
    expect(
      [for (final s in p.all) s.find('d') != null],
      [
        false, false, false, false, false, true, //
      ],
    );
    expect(p.numbers(3, 'Cone', second), {'1', '7'});
    p.remove(0, 'a');
    expect(p.all.every((s) => s.find('a') == null), isTrue);
  });

  test('options keep their place while slides come, go and move', () {
    var p = sample();
    p.insert(1, Stage()..name = 'new');
    expect(p.options.map((o) => o.after), [0, 2]);
    p.shift(2, 3);
    expect(names(p), ['', 'new', 'three', 'two']);
    expect(p.options.map((o) => o.after), [0, 3]);
    p.drop(3);
    expect(names(p, p.options[1]), ['', 'new', 'three', 'trap 1', 'trap 2']);
    p.drop(0);
    expect(p.options[0].after, 0);

    p = sample();
    final trap = p.options[1];
    p.insert(2, Stage()..name = 'first', trap);
    expect(names(p, trap), ['', 'two', 'first', 'trap 1', 'trap 2']);
    p.shift(2, 4, trap);
    expect(names(p, trap), ['', 'two', 'trap 1', 'trap 2', 'first']);
    p.shift(4, 0, trap);
    expect(names(p, trap), ['', 'two', 'first', 'trap 1', 'trap 2']);
    expect(names(p), ['', 'two', 'three']);
    for (var i = 0; i < 3; i++) {
      p.drop(2, trap);
    }
    expect(p.options.map((o) => o.name), ['If they switch']);
  });

  test(
    'one after another, a film names each option and starts where it begins',
    () async {
      final a = <double>[], b = <double>[];
      final first = Fake(4, a), second = Fake(6, b);
      final m = Medley([
        (name: '', scene: first, from: () => 0),
        (name: 'If they switch', scene: second, from: () => 2.5),
      ]);
      await m.prepare();
      expect(m.seconds, closeTo(4 + 3.5 + Medley.title, 1e-9));
      expect((first.open, second.open), (1, 0));
      for (final at in [0.0, 3.9, 4.1, 5.3, 5.4 + 1, m.seconds]) {
        (await m.draw(at / m.seconds, 64, 36)).dispose();
      }
      expect(a.map((x) => x.toStringAsFixed(2)), ['0.00', '3.90']);
      // The name stands over a still picture, then the play moves on.
      expect(b.map((x) => x.toStringAsFixed(2)), [
        '2.50',
        '2.50',
        '3.50',
        '6.00',
      ]);
      m.dispose();
      expect((first.open, second.open), (0, 0));
    },
  );

  test('a print shows every option, and cards one for each', () {
    String tr(String k, [Object? a]) => k;
    for (final n in [0, 2, 12]) {
      final p = sample();
      p.options = p.options.take(n).toList();
      for (var i = 2; i < n; i++) {
        p.options.add(Branch('More $i', 1, [p.slides[1].copy()]));
      }
      for (final paper in Paper.values) {
        final press = Press(paper, tr)..play(p);
        expect(press.sheets.length, n < 12 ? 1 : greaterThan(1));
        final cards = Press(paper, tr)..cards([p], 'Cards');
        expect(cards.sheets.length, n < 12 ? 1 : 2);
      }
    }
  });

  Future<Library> open(
    WidgetTester t,
    Size size,
    Play p,
    Widget Function(Library) page,
  ) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final dir = Directory.systemTemp.createTempSync('playmaker-options');
    addTearDown(() => dir.deleteSync(recursive: true));
    final lib = Library(dir)..read('[]');
    lib.plays.add(p);
    await t.pumpWidget(
      MaterialApp(
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: page(lib),
      ),
    );
    await t.pumpAndSettle();
    return lib;
  }

  for (final size in const [
    Size(320, 640),
    Size(393, 873),
    Size(873, 393),
    Size(1280, 800),
  ]) {
    testWidgets('an option is added, watched, renamed and deleted at $size', (
      t,
    ) async {
      final p = sample()..options = [];
      final lib = await open(t, size, p, (lib) => Editor(p, lib));
      expect(find.byType(Ways), findsNothing);
      Future<void> menu(String tip, String item) async {
        final button = find.byTooltip(tip);
        await t.ensureVisible(button);
        await t.tap(button);
        await t.pumpAndSettle();
        await t.tap(find.text(item).last);
        await t.pumpAndSettle();
      }

      await menu('Slide options', 'Add an option');
      await t.ensureVisible(find.text('If they switch'));
      await t.pumpAndSettle();
      await t.tap(find.text('If they switch'));
      await t.pumpAndSettle();
      Play now() => lib.plays.single;
      expect(now().options.single.after, 0);
      expect(find.byType(Ways), findsOneWidget);
      await t.tap(find.byTooltip('Add slide'));
      await t.pumpAndSettle();
      expect(now().options.single.slides, hasLength(2));
      expect(now().slides, hasLength(3));
      // Back to the main line and in again.
      for (final name in ['Main line', 'If they switch']) {
        // A sideways phone has them in a list.
        final list = find.byTooltip('Options in a play');
        if (list.evaluate().isNotEmpty) {
          await t.tap(list);
          await t.pumpAndSettle();
        }
        await t.ensureVisible(find.text(name).last);
        await t.pumpAndSettle();
        await t.tap(find.text(name).last);
        await t.pumpAndSettle();
        expect(
          find.byTooltip('Change this option'),
          name == 'Main line' ? findsNothing : findsOneWidget,
        );
      }
      await menu('Change this option', 'Rename the option');
      await t.enterText(find.byType(TextField).last, 'Switch!');
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(now().options.single.name, 'Switch!');

      await t.tap(find.text('Play').first);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(Playback), findsOneWidget);
      expect(find.textContaining('/3'), findsOneWidget);
      await t.tap(
        find.descendant(
          of: find.byType(Playback),
          matching: find.text('Main line'),
        ),
      );
      await t.pump(const Duration(milliseconds: 50));
      expect(find.text('1/3'), findsOneWidget);
      await t.pageBack().catchError(
        (_) async => t.tap(find.byTooltip('Close')),
      );
      await t.pumpAndSettle();

      await menu('Change this option', 'Delete the option');
      await t.tap(find.text('Delete').last);
      await t.pumpAndSettle();
      expect(now().options, isEmpty);
      expect(find.byType(Ways), findsNothing);
      await t.tap(find.byTooltip('Undo'));
      await t.pumpAndSettle();
      expect(now().options.single.slides, hasLength(2));
      expect(find.text('Switch!'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets(
      'every way plays by itself, each from where it begins, at $size',
      (t) async {
        final p = sample();
        await open(t, size, p, (lib) => Playback(p, lib));
        final all = find.text('One after another');
        await t.ensureVisible(all);
        await t.tap(all);
        await t.pump();
        final seen = <String>[];
        for (var i = 0; i < 300; i++) {
          await t.pump(const Duration(milliseconds: 100));
          for (final e in find.textContaining(RegExp(r'^\d/\d$')).evaluate()) {
            final now = (e.widget as Text).data!;
            if (seen.lastOrNull != now) seen.add(now);
          }
        }
        // A last slide without lines only shows where everyone ended.
        expect(seen, ['1/3', '2/3', '1/2', '2/4', '3/4']);
        expect(t.takeException(), isNull);
      },
    );

    testWidgets('a presentation goes on from one way to the next at $size', (
      t,
    ) async {
      final p = sample();
      await open(t, size, p, (lib) => Playback(p, lib, staged: true));
      await t.ensureVisible(find.text('One after another'));
      await t.pumpAndSettle();
      await t.tap(find.text('One after another'));
      await t.pumpAndSettle();
      expect(find.text('1/2'), findsOneWidget);
      // The main line has two steps, then each option its own.
      for (var i = 0; i < 6; i++) {
        final next = find.byTooltip('Next step');
        if (next.evaluate().isEmpty) break;
        await t.tap(next);
        await t.pumpAndSettle();
      }
      expect(find.text('3/3'), findsOneWidget);
      final chip = t.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'If they trap'),
      );
      expect(chip.selected, isTrue);
      expect(t.takeException(), isNull);
    });
  }
}
