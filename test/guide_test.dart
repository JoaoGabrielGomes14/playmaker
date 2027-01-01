import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/court.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/storage.dart';
import 'fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  Future<Library> open(WidgetTester t, Size size, Set<String> unseen) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final lib = Library(dir)
      ..read('[]')
      ..unseen = {...unseen};
    await t.pumpWidget(Playmaker(lib));
    await t.pumpAndSettle();
    return lib;
  }

  for (final (size, language) in const [
    (Size(320, 640), Language.russian),
    (Size(393, 873), Language.portuguese),
    (Size(873, 393), Language.german),
    (Size(1280, 800), Language.english),
  ]) {
    testWidgets('a first play, doing only what the guide says, $size', (
      t,
    ) async {
      final lib = await open(t, size, {'welcome'});
      Finder text(String s) => find.text(language.tr(s));
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f.first);
        await t.pumpAndSettle();
        await t.tap(f.first);
        await t.pumpAndSettle();
      }

      // The first question comes in the language that is chosen right there.
      expect(find.text('Welcome to Playmaker'), findsOneWidget);
      await tap(find.text(language.label));
      expect(lib.language, language);
      await tap(text('Make a play'));
      expect(lib.plays.single.name, language.tr('My first play'));

      String says() => t.widget<GuideBar>(find.byType(GuideBar)).text;
      Future<void> court(Offset pos) async {
        final rect = t.getRect(
          find.byWidgetPredicate(
            (w) =>
                w is CustomPaint &&
                w.painter is Board &&
                !(w.painter as Board).preview,
          ),
        );
        await t.tapAt(
          rect.center + (pos - const Offset(7.5, 7)) * (rect.width / 16.4),
        );
        await t.pumpAndSettle();
      }

      expect(says(), startsWith('Choose a formation'));
      await tap(text('Horns'));
      expect(says(), startsWith('Now a pass.'));
      final s = lib.plays.single.slides.first;
      final passer = s.find(s.owner)!;
      final mate = s.items.firstWhere(
        (p) => p.kind == 'Attack' && p.id != passer.id,
      );
      await tap(text('Pass'));
      expect(says(), 'Tap the player with the ball.');
      await court(passer.pos);
      expect(says(), 'Tap the teammate who gets it.');
      await court(mate.pos);
      expect(says(), 'Press “[Finish]”.');
      await tap(text('Finish'));
      expect(says(), startsWith('Now someone runs.'));
      // Going back is understood too.
      await tap(find.byTooltip(language.tr('Undo')));
      expect(says(), isNot(startsWith('Now someone runs.')));
      await tap(find.byTooltip(language.tr('Redo')));
      expect(says(), startsWith('Now someone runs.'));
      await tap(text('Move'));
      await court(passer.pos);
      expect(says(), 'Tap where they run to.');
      await court(const Offset(7.5, 5));
      await tap(text('Finish'));
      expect(says(), startsWith('Add a slide.'));
      await tap(find.byTooltip(language.tr('Add slide')));
      expect(says(), startsWith('Press “[Play]”'));
      await tap(text('Play'));
      await tap(find.byTooltip(language.tr('Close')));
      expect(says(), startsWith('That is your first play.'));
      await tap(find.widgetWithText(TextButton, language.tr('Done')));
      expect(find.byType(GuideBar), findsNothing);
      await tap(find.byTooltip(language.tr('Playbook')));
      expect(lib.plays.single.slides.length, 2);
      // It never asks again.
      expect(lib.file('unseen').readAsStringSync(), '[]');
    });
  }
  testWidgets('it can be left at any time, and found again', (t) async {
    final lib = await open(t, const Size(393, 873), {'welcome'});
    await t.tap(find.text('Look around first'));
    await t.pumpAndSettle();
    expect(lib.plays, isEmpty);
    await t.tap(find.byTooltip('Options'));
    await t.pumpAndSettle();
    await t.tap(find.text('How it works'));
    await t.pumpAndSettle();
    // Every word counts, in any part of a tip.
    await t.enterText(find.byType(TextField), 'bounce arms');
    await t.pumpAndSettle();
    expect(find.text('Shots, passes and arms'), findsOneWidget);
    expect(find.text('Place'), findsNothing);
    await t.enterText(find.byType(TextField), 'xyz');
    await t.pumpAndSettle();
    expect(find.text('Nothing found'), findsOneWidget);
    await t.enterText(find.byType(TextField), '');
    await t.pumpAndSettle();
    await t.tap(find.text('Make a play step by step'));
    await t.pumpAndSettle();
    expect(find.byType(GuideBar), findsOneWidget);
    await t.tap(find.text('Skip'));
    await t.pumpAndSettle();
    expect(find.byType(GuideBar), findsNothing);
    // Nothing was drawn, so nothing is kept.
    await t.tap(find.byTooltip('Playbook'));
    await t.pumpAndSettle();
    expect(lib.plays, isEmpty);
  });
  testWidgets('a section introduces itself once', (t) async {
    final lib = await open(t, const Size(1280, 800), {'Footwork'});
    await t.tap(find.text('Footwork'));
    await t.pumpAndSettle();
    expect(find.text('Welcome to Footwork'), findsOneWidget);
    await t.tap(find.text('Got it'));
    await t.pumpAndSettle();
    await t.tap(find.text('All plays'));
    await t.pumpAndSettle();
    await t.tap(find.text('Footwork'));
    await t.pumpAndSettle();
    expect(find.text('Welcome to Footwork'), findsNothing);
    expect(lib.unseen, isEmpty);
    // This one was never new here.
    await t.tap(find.text('Ball Handling'));
    await t.pumpAndSettle();
    expect(find.text('Welcome to Ball Handling'), findsNothing);
  });
}
