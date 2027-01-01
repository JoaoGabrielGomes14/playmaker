import 'dart:io';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/icons.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/lessons.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/model.dart';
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

  Play play(Library lib, String name) {
    final p = Play(name);
    p.slides.first.items.add(Piece('Attack', const Offset(7, 7)));
    lib.add(p);
    return p;
  }

  for (final (size, language) in const [
    (Size(320, 640), Language.russian),
    (Size(393, 873), Language.portuguese),
    (Size(873, 393), Language.german),
    (Size(1280, 800), Language.english),
  ]) {
    testWidgets('sorting a library at $size', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final lib = fresh()..setLanguage(language);
      final c = play(lib, 'Third'), b = play(lib, 'Second');
      final a = play(lib, 'First');
      b.slides.first.description = 'Watch the shooter';
      lib.save(b, touch: false);
      await t.pumpWidget(Playmaker(lib));
      await t.pumpAndSettle();
      Finder text(String s) => find.text(language.tr(s));
      Finder tip(String s) => find.byTooltip(language.tr(s));
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f.first);
        await t.pumpAndSettle();
        await t.tap(f.first);
        await t.pumpAndSettle();
      }

      // In the list, all three are in sight on a phone too.
      await tap(tip('List view'));

      // One play, with a new folder and a tag of its own.
      await tap(tip('Play options'));
      await tap(text('Folder and tags'));
      await tap(find.widgetWithText(ActionChip, language.tr('New folder')));
      await t.enterText(find.byType(TextField).last, 'U16');
      await tap(text('Save').last);
      await t.enterText(find.byType(TextField).last, 'Quick');
      await tap(text('Against zone'));
      await tap(find.widgetWithText(FilledButton, language.tr('Save')));
      expect(a.folder, 'U16');
      expect(a.tags.toSet(), {language.tr('Against zone'), 'Quick'});
      expect(lib.folders, ['U16']);

      // Tags show only what has them.
      await tap(find.widgetWithText(FilterChip, 'Quick'));
      expect(find.text('First'), findsWidgets);
      expect(find.text('Second'), findsNothing);
      await tap(find.widgetWithText(FilterChip, 'Quick'));

      // Two at once. They already differ, and what is not touched stays.
      await t.ensureVisible(find.text('Second'));
      await t.pumpAndSettle();
      await t.longPress(find.text('Second'));
      await t.pumpAndSettle();
      // A phone on its side shows two rows, so back to the top.
      await t.drag(find.byType(GridView), const Offset(0, 2000));
      await t.pumpAndSettle();
      await tap(find.text('First'));
      expect(find.text(language.tr('{0} selected', 2)), findsOneWidget);
      await tap(tip('Folder and tags'));
      // The one in the window, not the one in the row behind it.
      await tap(find.widgetWithText(FilterChip, 'Quick').last);
      await tap(find.widgetWithText(FilledButton, language.tr('Save')));
      expect(b.tags, ['Quick']);
      expect((a.folder, b.folder), ('U16', ''));
      expect(a.tagged(language.tr('Against zone')), isTrue);

      // The folder as a place of its own. A new play belongs to it.
      Future<void> go(String name, {bool own = false}) async {
        if (size.width < 950) {
          // Its arrow: on tablets the section switch stands before it.
          await tap(
            find.descendant(
              of: find.byWidgetPredicate(
                (w) =>
                    w is PopupMenuButton<String> && w.child is ConstrainedBox,
              ),
              matching: find.byIcon(I.chevronDown),
            ),
          );
        }
        await tap(own ? find.text(name).last : text(name).last);
      }

      await go('U16', own: true);
      expect(find.text('Second'), findsNothing);
      expect(find.text('First'), findsWidgets);
      await tap(tip('Folder options'));
      await tap(text('Rename folder'));
      await t.enterText(find.byType(TextField).last, 'U18');
      await tap(text('Save').last);
      expect(a.folder, 'U18');
      expect(find.text('First'), findsWidgets);
      await tap(tip('Folder options'));
      await tap(text('Remove folder'));
      await tap(find.widgetWithText(FilledButton, language.tr('Remove')));
      expect(lib.folders, isEmpty);
      expect(lib.plays.length, 3);

      // Escape ends a selection, wherever the focus was.
      await tap(tip('Select several'));
      expect(find.text(language.tr('{0} selected', 0)), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(find.text(language.tr('{0} selected', 0)), findsNothing);

      // Everything goes and comes back at once.
      final order = [for (final p in lib.plays) p.id]..sort();
      await tap(tip('Select several'));
      await tap(tip('Select all'));
      await tap(tip('Delete'));
      expect(lib.plays, isEmpty);
      expect(lib.trash().length, 3);
      await tap(text('Undo'));
      expect([for (final p in lib.plays) p.id]..sort(), order);

      // The search reads the notes and shows them.
      await t.enterText(find.byType(TextField).first, 'SHOOTER watch');
      await t.pumpAndSettle();
      expect(find.text('Watch the shooter'), findsOneWidget);
      expect(find.text(c.name), findsNothing);
    });
  }
  for (final (size, language) in const [
    (Size(320, 640), Language.russian),
    (Size(873, 393), Language.german),
    (Size(1280, 800), Language.english),
  ]) {
    testWidgets('filling a new folder at $size', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final lib = fresh()..setLanguage(language);
      final a = play(lib, 'First'), b = play(lib, 'Second');
      final c = play(lib, 'Third')..folder = 'Old';
      lib.save(c, touch: false);
      await t.pumpWidget(Playmaker(lib));
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f.last);
        await t.pumpAndSettle();
        await t.tap(f.last);
        await t.pumpAndSettle();
      }

      if (size.width < 950) {
        await tap(
          find.descendant(
            of: find.byType(PopupMenuButton<String>),
            matching: find.byIcon(I.chevronDown),
          ),
        );
      }
      final make = find.text(language.tr('New folder'));
      await tap(
        make.evaluate().isEmpty
            ? find.byTooltip(language.tr('New folder'))
            : make,
      );
      await t.enterText(find.byType(TextField).last, 'U16');
      await tap(find.text(language.tr('Save')));
      // The new folder is open, empty, and says how to fill it.
      expect(find.text('First'), findsNothing);
      final add = language.tr('Add to this folder');
      await tap(find.text(add));
      await tap(find.text('First'));
      await tap(find.text('Third'));
      await tap(find.widgetWithText(FilledButton, '${language.tr('Add')}  2'));
      expect((a.folder, b.folder, c.folder), ('U16', '', 'U16'));
      expect(find.text('First'), findsWidgets);
      expect(find.text('Second'), findsNothing);
      // And kept, without changing the order of the library.
      final again = Library(lib.directory)..read('[]');
      expect(again.plays.where((p) => p.folder == 'U16').length, 2);
      // A folder with plays takes more, and Cancel changes nothing.
      Future<void> more() async {
        if (size.width >= 650) return tap(find.byTooltip(add));
        await tap(find.byTooltip(language.tr('Folder options')));
        await tap(find.text(add));
      }

      await more();
      await tap(find.text('Second'));
      await tap(find.text(language.tr('Cancel')));
      expect(b.folder, '');
      await more();
      await tap(find.text('Second'));
      await tap(find.widgetWithText(FilledButton, '${language.tr('Add')}  1'));
      expect(b.folder, 'U16');
      // Nothing is left to add.
      expect(find.byTooltip(add), findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('an empty folder takes moves too', (t) async {
    t.view
      ..physicalSize = const Size(393, 873)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final lib = fresh()..addFolder('U16');
    lib.moves.save(
      curriculum().first
        ..id = uid()
        ..name = 'Mine',
    );
    await t.pumpWidget(Playmaker(lib));
    await t.pumpAndSettle();
    Future<void> tap(Finder f) async {
      await t.tap(f.last);
      await t.pumpAndSettle();
    }

    await tap(find.text('Footwork'));
    await tap(find.text('All folders'));
    await tap(find.text('U16'));
    expect(find.text('Mine'), findsNothing);
    await tap(find.text('Add to this folder'));
    await tap(find.text('Mine'));
    await tap(find.widgetWithText(FilledButton, 'Add  1'));
    expect(lib.moves.read().single.folder, 'U16');
    expect(find.text('Mine'), findsWidgets);
  });

  testWidgets('footwork has the same folders and tags', (t) async {
    t.view
      ..physicalSize = const Size(393, 873)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final lib = fresh()..addFolder('U16');
    for (final (i, m) in curriculum().take(2).indexed) {
      lib.moves.save(
        m
          ..id = uid()
          ..name = 'Mine $i',
      );
    }
    await t.pumpWidget(Playmaker(lib));
    await t.pumpAndSettle();
    await t.tap(find.text('Footwork'));
    await t.pumpAndSettle();
    await t.longPress(find.textContaining('Mine').first);
    await t.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    await t.tap(find.byTooltip('Select all'));
    await t.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    await t.tap(find.byTooltip('Folder and tags'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(ChoiceChip, 'U16'));
    await t.pumpAndSettle();
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(lib.moves.read().every((m) => m.folder == 'U16'), isTrue);
    await t.tap(find.text('All folders'));
    await t.pumpAndSettle();
    await t.tap(find.text('U16').last);
    await t.pumpAndSettle();
    expect(find.textContaining('Mine'), findsNWidgets(2));
    expect(find.text('Drills'), findsOneWidget);
    // Back ends the selection, then leads to the plays, then out.
    await t.longPress(find.textContaining('Mine').first);
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('1 selected'), findsNothing);
    expect(find.textContaining('Mine'), findsNWidgets(2));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('All plays'), findsWidgets);
    expect(find.textContaining('Mine'), findsNothing);
  });
  testWidgets('500 plays stay quick', (t) async {
    t.view
      ..physicalSize = const Size(1280, 800)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final lib = fresh();
    final sample = Play.decode(
      File('plays/03-high-pocket.playmaker').existsSync()
          ? File('plays/03-high-pocket.playmaker').readAsStringSync()
          : Directory(
              'plays',
            ).listSync().whereType<File>().first.readAsStringSync(),
    );
    for (var i = 0; i < 500; i++) {
      lib.add(
        Play.parse(sample.toJson())
          ..name = 'Play $i'
          ..folder = 'Team ${i % 12}'
          ..tags = ['Tag ${i % 25}'],
      );
    }
    final clock = Stopwatch()..start();
    final again = Library(lib.directory)..read('[]');
    final opened = clock.elapsedMilliseconds;
    expect(again.plays.length, 500);
    await t.pumpWidget(Playmaker(lib));
    await t.pumpAndSettle();
    final waits = <int>[];
    for (final q in ['p', 'pl', 'play 4', 'play 49', 'play 499']) {
      clock.reset();
      await t.enterText(find.byType(TextField).first, q);
      await t.pump();
      waits.add(clock.elapsedMilliseconds);
    }
    // The best one: other tests run at the same time.
    final typed = waits.reduce(min);
    // ignore: avoid_print
    print('opened 500 in $opened ms, one letter $typed ms');
    expect(find.text('Play 499'), findsOneWidget);
    // Test code is several times slower than the finished app, and the
    // computers of GitHub are slower still.
    expect(opened, lessThan(4000));
    expect(typed, lessThan(200));
  });
}
