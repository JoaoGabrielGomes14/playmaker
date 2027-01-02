import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/dose.dart';
import 'package:playmaker/handling.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/plan.dart';
import 'package:playmaker/skills.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/whistle.dart';
import 'fonts.dart';

void main() {
  setUpAll(loadFonts);
  final blown = <bool>[];
  setUp(() {
    blown.clear();
    Whistle.heard = blown.add;
  });
  tearDown(() => Whistle.heard = null);

  test('the other hand is the exact mirror of every movement', () {
    final own = Routine('Drawn', [
      Part('jog', way: const [Offset(5, 9), Offset(6, 6)]),
      Part('cross', set: {'turn': 20}, read: Read(Cue.left, 'Go left')),
      Part('layup', set: {'finish': 1}),
    ], start: const Offset(4, 12));
    for (final r in [
      ...starters(),
      own,
      for (final s in catalogue)
        for (final hand in [1.0, -1.0])
          Routine(
            s.id,
            [
              Part(
                s.id,
                set: {
                  if (s.option('hand') != null) 'hand': hand,
                  if (s.option('finish') != null) 'finish': hand,
                },
                edits: {
                  0: {
                    'hand1': [.05, .02, .03, 0],
                  },
                },
              ),
              if (!s.finishes && s.id != 'pass') Part('cross'),
            ],
            start: const Offset(6, 9),
            facing: 10,
          ),
    ]) {
      final a = Motion(r), b = Motion(r.mirrored());
      expect(b.total, closeTo(a.total, 1e-9), reason: r.name);
      // One that has no place of its own starts in the middle of the floor.
      final mid = (a.root(0).dx + b.root(0).dx) / 2;
      for (double t = 0; t <= a.total; t += .11) {
        final p = a.root(t), q = b.root(t);
        final why = '${r.name} at $t';
        expect(q.dx, closeTo(2 * mid - p.dx, 1e-4), reason: why);
        expect(q.dy, closeTo(p.dy, 1e-4), reason: why);
        final x = a.ball(t), y = b.ball(t);
        // Out of the net it may roll to either side.
        if (x != null && y != null && t <= (a.release ?? a.total)) {
          expect(y.x, closeTo(2 * mid - x.x, .005), reason: why);
          expect(y.y, closeTo(x.y, .005), reason: why);
        }
      }
      final twice = r.mirrored().mirrored();
      final c = Motion(twice);
      expect((c.root(c.total) - a.root(a.total)).distance, lessThan(1e-4));
    }
    final read = own.mirrored().parts[1].read!;
    expect((read.cue, read.right), (Cue.right, 'Go right'));
    expect(own.parts[1].read!.cue, Cue.left);
  });

  test('sets, hands and rest follow each other', () {
    final d = Dose(sets: 2, reps: 5, rest: 20);
    final all = d.bouts(4);
    expect(
      [for (final b in all) (b.spell.name, b.set, b.left, b.seconds)],
      [
        ('ready', 0, false, 5.0),
        ('work', 0, false, 20.0),
        ('change', 0, true, 5.0),
        ('work', 0, true, 20.0),
        ('rest', 1, false, 20.0),
        ('work', 1, false, 20.0),
        ('change', 1, true, 5.0),
        ('work', 1, true, 20.0),
      ],
    );
    expect(d.minutes(4), 2);
    final timed = Dose(sets: 3, timed: true, seconds: 45, rest: 0)
      ..hands = Hands.left;
    expect(timed.bouts(4).where((b) => b.works).map((b) => b.seconds), [
      45.0,
      45.0,
      45.0,
    ]);
    expect(timed.bouts(4).every((b) => b.left), true);
    expect(timed.bouts(4).length, 4);
  });

  test('a drill is saved with a movement and with a plan', () {
    final r = starters().first..dose = Dose(sets: 4, reps: 6, rest: 45);
    expect(jsonEncode(starters().first).contains('drill'), false);
    final back = Routine.decode(jsonEncode(r)).dose!;
    expect(jsonEncode(back), jsonEncode(r.dose));
    final plan = Plan(
      'P',
      activities: [
        Activity('A', topic: Topic.handling, link: 'x', dose: back),
        Activity('B'),
      ],
    );
    final again = Plan.decode(jsonEncode(plan));
    expect(jsonEncode(again.activities.first.dose), jsonEncode(back));
    expect(again.activities.last.dose, isNull);
    expect(jsonEncode(plan.activities.last).contains('drill'), false);
    // Odd numbers become possible ones.
    final odd = Dose.parse({'sets': 900, 'reps': -4, 'rest': 'x', 'hands': 7})!;
    expect((odd.sets, odd.reps, odd.rest, odd.hands), (20, 1, 30, Hands.both));
    expect(Dose.parse('no'), isNull);
  });

  Widget app(Language language, Widget home) => MaterialApp(
    locale: language.locale,
    supportedLocales: [for (final l in Language.values) l.locale],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: home,
  );

  for (final size in const [
    Size(320, 640),
    Size(393, 873),
    Size(873, 393),
    Size(1280, 800),
  ]) {
    for (final language in Language.values) {
      testWidgets('a drill runs through at $size, ${language.name}', (t) async {
        t.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final r = Routine('A movement with quite a long name', [
          Part('cross'),
          Part('jog'),
        ]);
        final once = Motion(r).total;
        final dose = Dose(sets: 2, reps: 2, rest: 10);
        await t.pumpWidget(app(language, Drilling(r, dose)));
        await t.pump();
        String tr(String s, [Object? a, Object? b]) => language.tr(s, a, b);
        Future<void> pass(double seconds) async {
          await t.pump();
          for (double s = 0; s < seconds; s += .25) {
            await t.pump(const Duration(milliseconds: 250));
          }
        }

        expect(find.text(tr('Get ready')), findsOneWidget);
        await pass(5.3);
        expect(blown.where((b) => !b).length, 3);
        expect(blown.where((b) => b).length, 1);
        expect(find.text(tr('Get ready')), findsNothing);
        expect(find.textContaining(tr('Right hand')), findsOneWidget);
        expect(find.text('1 / 2', findRichText: true), findsOneWidget);
        await pass(once);
        expect(find.text('2 / 2', findRichText: true), findsOneWidget);
        await pass(once);
        expect(find.text(tr('Change hands')), findsOneWidget);
        expect(find.textContaining(tr('Left hand')), findsOneWidget);
        // Paused, nothing goes on.
        await t.tap(find.byTooltip(tr('Pause')));
        await pass(30);
        expect(find.text(tr('Change hands')), findsOneWidget);
        await t.tap(find.byTooltip(tr('Go on')));
        await t.pump();
        await t.tap(find.byTooltip(tr('Next set')));
        await t.pump();
        expect(find.text('1 / 2', findRichText: true), findsOneWidget);
        await pass(once * 2 + .5);
        expect(find.text(tr('Rest')), findsOneWidget);
        await pass(10 + once * 4 + 5 + 2);
        expect(find.text(tr('Drill finished')), findsOneWidget);
        await t.tap(find.text(tr('Again')));
        await t.pump();
        expect(find.text(tr('Get ready')), findsOneWidget);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      });

      testWidgets('asked for and planned at $size, ${language.name}', (
        t,
      ) async {
        t.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final dir = Directory.systemTemp.createTempSync();
        addTearDown(() => dir.deleteSync(recursive: true));
        final lib = Library(dir)..read('[]');
        String tr(String s, [Object? a]) => language.tr(s, a);
        final r = Routine('Mine', [Part('jog'), Part('cross')]);
        lib.movements.save(r);
        final plan = Plan(
          'Monday',
          activities: [Activity('Mine', topic: Topic.handling, link: r.id)],
        );
        lib.plans.save(plan);
        Future<void> tap(Finder f) async {
          await t.ensureVisible(f.first);
          await t.pump();
          await t.tap(f.first);
          for (int i = 0; i < 5; i++) {
            await t.pump(const Duration(milliseconds: 120));
          }
        }

        await t.pumpWidget(app(language, Planner(lib, plan)));
        await t.pump(const Duration(milliseconds: 300));
        await tap(find.text('Mine'));
        await tap(find.text(tr('Run it as a drill')));
        await tap(find.byTooltip(tr('More')));
        await tap(find.text(tr('Time')));
        await tap(find.text(tr('Left')));
        await tap(find.text(tr('Save')));
        final a = lib.plans.read().single.activities.single;
        expect(
          (a.dose!.sets, a.dose!.timed, a.dose!.hands),
          (4, true, Hands.left),
        );
        expect(a.minutes, a.dose!.minutes(3));
        // The row stays short: the sets are told where they are changed.
        expect(find.textContaining('4 × ', skipOffstage: false), findsNothing);
        await tap(find.text('Mine'));
        expect(
          t.widget<SwitchListTile>(find.byType(SwitchListTile).first).value,
          isTrue,
        );
        await tap(find.text(tr('Cancel')));

        await t.pumpWidget(app(language, Workshop(lib, r, own: true)));
        await t.pump(const Duration(milliseconds: 300));
        final button = find.text(tr('Drill'));
        await tap(
          button.evaluate().isEmpty
              ? find.byTooltip(tr('Practise as a drill'))
              : button,
        );
        await tap(find.text(tr('Start')));
        expect(find.text(tr('Get ready')), findsOneWidget);
        expect(lib.movements.read().single.dose!.sets, 3);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 5));
      });
    }
  }
}
