import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/formations.dart';
import 'package:playmaker/handling.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/lessons.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/skills.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/trash.dart';
import 'fonts.dart';

const mine = '0123456789abcdef0123456789abcdef';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  for (final (size, language) in const [
    (Size(320, 640), Language.russian),
    (Size(393, 873), Language.portuguese),
    (Size(873, 393), Language.german),
    (Size(1280, 800), Language.english),
    (Size(960, 420), Language.russian),
  ]) {
    testWidgets('undo and the trash at $size', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final lib = Library(dir)
        ..read('[]')
        ..setLanguage(language);
      for (final name in ['Horns', 'A play with a very long name, U16 girls']) {
        final p = Play(name);
        p.slides.first.items.add(Piece('Attack', const Offset(7, 7)));
        lib.add(p);
      }
      // One of each kind, deleted before.
      final move = curriculum().first..id = mine;
      final routine = Routine('Mine', [Part(catalogue.first.id)])..id = mine;
      final part = Part(catalogue.first.id, name: 'One');
      lib.moves.save(move);
      lib.movements.save(routine);
      lib.saveParts([part]);
      lib.saveFormations([
        Formation.of(lib.plays.first.slides.first, 'Box', false),
      ]);
      lib
        ..discardWork(move)
        ..discardWork(routine)
        ..discardPart(part, [])
        ..discardFormation(lib.formations.single);
      await t.pumpWidget(Playmaker(lib));
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f.first);
        await t.pumpAndSettle();
        await t.tap(f.first);
        await t.pumpAndSettle();
      }

      Finder text(String s) => find.text(language.tr(s));
      Finder tip(String s) => find.byTooltip(language.tr(s));
      Future<void> delete() async {
        await tap(tip('Play options'));
        await tap(text('Delete'));
      }

      await delete();
      expect(lib.plays.length, 1);
      await tap(text('Undo'));
      expect(lib.plays.length, 2);
      await delete();
      expect(lib.trash().length, 5);
      // The message leaves by itself.
      await t.pump(const Duration(seconds: 9));
      await t.pumpAndSettle();
      expect(text('Undo'), findsNothing);

      if (size.width >= 950) {
        await tap(text('Trash'));
      } else {
        await tap(tip('Options'));
        await tap(text('Trash'));
      }
      expect(text('What you delete stays here for 30 days.'), findsOneWidget);
      final compact = size.width < 650;
      final restore = compact ? tip('Restore') : text('Restore');
      expect(restore, findsWidgets);
      await tap(restore);
      expect(lib.plays.length, 2);
      expect(lib.trash().length, 4);
      // One forever, asked first.
      await tap(tip('Delete forever'));
      await tap(text('Cancel'));
      expect(lib.trash().length, 4);
      await tap(tip('Delete forever'));
      await tap(find.widgetWithText(FilledButton, language.tr('Delete')));
      expect(lib.trash().length, 3);
      await tap(text('Empty trash'));
      await tap(find.widgetWithText(FilledButton, language.tr('Delete')));
      expect(lib.trash(), isEmpty);
      expect(text('The trash is empty'), findsOneWidget);
      expect(lib.plays.length, 2);
    });
  }
  testWidgets('a formation comes back inside its window', (t) async {
    t.view
      ..physicalSize = const Size(393, 873)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final lib = Library(dir)..read('[]');
    final p = Play('Horns');
    p.slides.first.items.add(Piece('Attack', const Offset(7, 7)));
    lib.add(p);
    lib.saveFormations([Formation.of(p.slides.first, 'Mine', false)]);
    await t.pumpWidget(Playmaker(lib));
    await t.pumpAndSettle();
    await t.tap(find.text('Horns'));
    await t.pumpAndSettle();
    await t.tap(find.text('Formation'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Delete formation'));
    await t.pumpAndSettle();
    expect(lib.formations, isEmpty);
    await t.tap(find.widgetWithText(TextButton, 'Undo'));
    await t.pumpAndSettle();
    expect(lib.formations.single.name, 'Mine');
    expect(lib.trash(), isEmpty);
  });
}
