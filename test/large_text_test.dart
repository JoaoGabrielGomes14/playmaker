import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/dose.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/drills.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/plan.dart';
import 'package:playmaker/quiz.dart';
import 'package:playmaker/roster.dart';
import 'package:playmaker/scanner.dart';
import 'package:playmaker/skills.dart';
import 'package:playmaker/storage.dart';
import 'fake_camera.dart';
import 'fonts.dart';

/// Every page with the letters of the system at up to twice their size, which
/// is as far as Android goes. Nothing may run over its edge, and every button
/// says what it does to a screen reader.
void main() {
  setUpAll(loadFonts);
  final seed = File('assets/plays.json').readAsStringSync();
  final plan = patterns().first;
  final team = Team('Under sixteen girls', [
    Mate('Maria Antónia de Albuquerque', number: '23', position: 'Point guard'),
    Mate('Li', number: '4'),
  ]);

  final pages = <String, Widget Function(Library)>{
    for (final s in const [
      'All plays',
      'Coaching plays',
      'Footwork',
      'Ball Handling',
      'Practice',
      'Teams',
      'Trash',
    ])
      s: Playmaker.new,
    'Editor': (l) => Editor(l.plays.first, l),
    'Playback': (l) => Playback(l.plays.first, l),
    'Present': (l) => Playback(l.plays.first, l, staged: true),
    'Courtside': Sideline.new,
    'Print': (l) => PrintPage(l, 'Plays', plays: l.plays),
    'Plan': (l) => Planner(l, plan),
    'Timer': (l) => Courtsider(plan, Sources(l, l.language.tr)),
    'Team': (l) => TeamPage(l, team),
    'Move': (l) => Practice(l, footworkLessons().first),
    'Own move': (l) => Practice(l, footworkLessons().first, editable: true),
    'Movement': (l) => Workshop(l, starters().first),
    'Own movement': (l) => Workshop(l, starters().first, own: true),
    'Drill': (l) => Drilling(starters().first, Dose()),
    'Quiz': (l) =>
        QuizPage(l, 'Quiz', [for (final p in l.plays) ...questions(p)]),
    'Help': (l) => HelpPage(() async {}),
    'QR': (l) => HandoffPage(mine(l)),
    'QR choice': (l) => ChoosePage(l, l.plays),
    'QR code': (l) => CodePage(l, l.plays),
    'Scan': (l) => scanPage(l, FakeCamera()),
    'Scan without a camera': (l) =>
        scanPage(l, FakeCamera(trouble: Hitch.missing)),
    'Scan refused': (l) => scanPage(l, FakeCamera(trouble: Hitch.refused)),
    'Scan barred': (l) => scanPage(l, FakeCamera(trouble: Hitch.barred)),
    'Arrived': (l) => scanPage(l, FakeCamera(codes: clashing(l))),
  };

  Future<List<String>> visit(
    WidgetTester t,
    String name,
    Size size,
    double scale,
    Language language, {
    Future<void> Function()? then,
  }) async {
    final wrong = <String>[];
    final before = FlutterError.onError;
    FlutterError.onError = (d) {
      final text = '${d.exception}'.split('\n').first;
      final whole = d.toDiagnosticsNode().toStringDeep();
      final where = RegExp(r'lib/\w+\.dart:\d+').firstMatch(whole)?[0];
      wrong.add(
        '$name ${size.width.round()}x${size.height.round()} x$scale '
        '${language.name}: $text ($where)',
      );
    };
    try {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      final dir = Directory.systemTemp.createTempSync('large');
      final lib = Library(dir)
        ..read(seed)
        ..language = language;
      final page = pages[name]!(lib);
      await t.pumpWidget(
        KeyedSubtree(
          key: UniqueKey(),
          child: page is Playmaker
              ? page
              : MaterialApp(
                  theme: skin(false),
                  locale: language.locale,
                  supportedLocales: [for (final l in Language.values) l.locale],
                  localizationsDelegates: GlobalMaterialLocalizations.delegates,
                  home: page,
                ),
        ),
      );
      Future<void> settle() async {
        for (int i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 120));
        }
      }

      await settle();
      if (page is Playmaker && name != 'All plays') {
        (t.state(find.byType(Home)) as dynamic).enter(name);
        await settle();
      }
      await then?.call();
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
      dir.deleteSync(recursive: true);
    } finally {
      FlutterError.onError = before;
    }
    return wrong;
  }

  for (final (scale, languages) in const [
    (2.0, [Language.german, Language.russian]),
    (1.3, [Language.german, Language.russian, Language.portuguese]),
  ]) {
    for (final name in pages.keys) {
      testWidgets('$name with letters x$scale', (t) async {
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final wrong = <String>{};
        for (final size in const [
          Size(360, 720),
          Size(393, 873),
          Size(873, 393),
          Size(1280, 800),
        ]) {
          for (final language in languages) {
            wrong.addAll(await visit(t, name, size, scale, language));
          }
        }
        expect(wrong, isEmpty, reason: wrong.join('\n'));
      });
    }
  }

  for (final name in pages.keys) {
    testWidgets('$name for fingers, eyes and screen readers', (t) async {
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final reader = t.ensureSemantics();
      final wrong = <String>[];
      wrong.addAll(
        await visit(
          t,
          name,
          const Size(393, 873),
          1,
          Language.english,
          then: () async {
            for (final rule in [
              labeledTapTargetGuideline,
              const MinimumTapTargetGuideline(
                size: Size(40, 40),
                link: 'at least 40 by 40',
              ),
            ]) {
              final said = await rule.evaluate(t);
              if (!said.passed) wrong.add('$name: ${said.reason}');
            }
          },
        ),
      );
      reader.dispose();
      expect(wrong, isEmpty, reason: wrong.join('\n'));
    });
  }
}
