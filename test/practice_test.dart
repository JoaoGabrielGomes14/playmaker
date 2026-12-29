import 'dart:io';
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/footwork.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/studio.dart';

// Only the platform file chooser is substituted. Drive the actual menus
// and transfer UTF-8 bytes between independent files.
class _Transfer extends Library {
  _Transfer(super.directory);
  File get sent => file('move.footwork');
  @override
  Future<String?> exportText(
    String title,
    String text, {
    String suffix = extension,
  }) async {
    expect(suffix, 'footwork');
    sent.writeAsStringSync(text, flush: true);
    return sent.path;
  }

  @override
  Future<String?> pick() async => sent.readAsStringSync();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final font in ['Bricolage', 'Figtree']) {
      await (FontLoader(font)..addFont(
            rootBundle.load(
              'assets/${font == 'Bricolage' ? 'bricolagegrotesque' : 'figtree'}.ttf',
            ),
          ))
          .load();
    }
  });
  for (final lang in Language.values.skip(1)) {
    testWidgets('phone move library, lesson and controls in ${lang.label}', (
      t,
    ) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      addTearDown(t.view.reset);
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final lib = Library(dir)
        ..read('[]')
        ..setLanguage(lang);
      await t.pumpWidget(Playmaker(lib));
      await t.pumpAndSettle();
      Future<void> tap(Finder item) async {
        await t.tap(item.first);
        await t.pumpAndSettle();
      }

      await tap(find.text(lang.tr('Footwork')));
      await tap(find.text(lang.tr('Up and under')));
      await tap(find.byTooltip(lang.tr('Camera')));
      await tap(find.text(lang.tr('Feet')).last);
      await tap(find.text(lang.tr('Copy & edit')));
      await t.scrollUntilVisible(
        find.byTooltip(lang.tr('Ball')),
        95,
        scrollable: find.byType(Scrollable).last,
      );
      await t.ensureVisible(find.byTooltip(lang.tr('Ball')));
      await t.pumpAndSettle();
      await tap(find.byTooltip(lang.tr('Ball')));
      await tap(find.text(lang.tr('Chest')).last);
      await tap(find.byTooltip(lang.tr('Precise values')));
      await tap(find.text(lang.tr('Apply')));
      expect(lib.moves.read().single.steps.first.hold, Hold.chest);
    });
  }
  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
    testWidgets('build three moves with $kind', (t) async {
      final desktop = kind == PointerDeviceKind.mouse;
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = desktop
          ? const Size(1280, 860)
          : const Size(393, 873);
      addTearDown(t.view.reset);
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final lib = Library(dir)..read('[]');
      await t.pumpWidget(Playmaker(lib));
      Future<void> idle() async {
        await t.pump();
        await t.pump(const Duration(milliseconds: 450));
        await t.pump();
      }

      Future<void> tap(Finder f) async {
        await t.ensureVisible(f.first);
        await idle();
        await t.tap(f.first, kind: kind);
        await idle();
      }

      Future<void> text(String name) => tap(find.text(name));
      await idle();
      await text('Footwork');
      for (final (n, name) in ['Jab', 'Defensive reach', 'Post turn'].indexed) {
        await text('New move');
        await t.enterText(
          find
              .descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(TextField),
              )
              .first,
          name,
        );
        await text('Save');
        await tap(find.byTooltip('Add slide'));
        await tap(find.byTooltip('Camera'));
        await text('Above');
        final pad = find.byKey(const ValueKey('floor handles'));
        await t.ensureVisible(pad);
        await idle();
        final move = lib.moves.read().singleWhere((m) => m.name == name);
        final view = FloorView.at(
          move,
          move.view,
          t.getSize(pad),
          Study(move).sample(0),
        );
        await t.dragFrom(
          t.getTopLeft(pad) + view.project(move.steps.last.feet.first.toe),
          [
            const Offset(-12, -44),
            const Offset(-39, 0),
            const Offset(8, 49),
          ][n],
          kind: kind,
        );
        await idle();
        final saved = lib.moves.read().singleWhere((m) => m.name == name);
        expect(saved.steps, hasLength(2));
        expect(
          (saved.steps.first.feet.first.toe - saved.steps.last.feet.first.toe)
              .distance,
          greaterThan(.1),
        );
        await text('Right');
        await text('Pivot');
        await tap(find.byTooltip('Undo'));
        expect(
          lib.moves
              .read()
              .singleWhere((m) => m.name == name)
              .steps
              .last
              .feet
              .last
              .contact,
          Contact.planted,
        );
        await tap(find.byTooltip('Redo'));
        await tap(find.byTooltip('Camera'));
        await text('Feet');
        await text('Watch');
        await text('Mirror');
        await tap(find.byTooltip('Repeat'));
        await tap(find.byTooltip('Play'));
        await t.pump(const Duration(milliseconds: 900));
        await tap(find.byTooltip('Pause'));
        await tap(find.byTooltip('Footwork'));
      }
      expect(lib.moves.read().length, 3);
      expect(
        lib.moves.read().every(
          (m) => m.steps.last.feet.last.contact == Contact.pivot,
        ),
        true,
      );
    });
  }

  test('floor projection round trips every camera preset', () {
    final move = upUnder();
    for (final preset in ['Front', 'Side', 'Above', 'Behind', 'Feet']) {
      final view = FloorView.at(
        move,
        Orbit()..preset(preset),
        const Size(540, 361),
        Study(move).sample(.56),
      );
      for (final shoe in move.steps[1].feet) {
        expect(
          (view.ground(view.project(shoe.toe))! - shoe.toe).distance,
          lessThan(.00001),
        );
      }
    }
  });
  for (final size in [
    const Size(390, 845),
    const Size(880, 412),
    const Size(1280, 800),
  ]) {
    testWidgets('floor tap, curved route and one undo $size', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final lib = Library(dir)..read('[]');
      final move = Exercise('Arc', [
        Moment('Base', Shoe(-.23, 0, -8), Shoe(.23, 0, 8), hold: Hold.guard),
      ]);
      await t.pumpWidget(
        MaterialApp(
          theme: skin(false),
          home: Practice(lib, move, editable: true),
        ),
      );
      await t.pumpAndSettle();
      final pad = find.byKey(const ValueKey('floor handles'));
      expect(find.byTooltip('Add slide').hitTestable(), findsOneWidget);
      await t.tap(find.byTooltip('Camera'));
      await t.pumpAndSettle();
      await t.tap(find.text('Above'));
      await t.pumpAndSettle();
      Offset at(Offset p) =>
          t.getTopLeft(pad) +
          FloorView.at(
            move,
            move.view,
            t.getSize(pad),
            Study(move).sample(0),
          ).project(p);
      const target = Offset(.15, -.65);
      await t.tapAt(at(target));
      await t.pumpAndSettle();
      expect(
        (stanceCentre(move.steps.first) - target).distance,
        lessThan(.001),
      );
      await t.ensureVisible(find.text('Draw path'));
      await t.pumpAndSettle();
      await t.tap(find.text('Draw path'));
      await t.pumpAndSettle();
      final drag = await t.startGesture(
        at(target),
        kind: size.width > 1000
            ? PointerDeviceKind.mouse
            : PointerDeviceKind.touch,
      );
      for (final p in [
        const Offset(.56, -.58),
        const Offset(.85, -.32),
        const Offset(.82, .09),
        const Offset(.4, .45),
        const Offset(.05, .56),
      ]) {
        await drag.moveTo(at(p));
        await t.pump();
      }
      await drag.up();
      await t.pumpAndSettle();
      expect(move.steps.length, greaterThan(6));
      expect(
        (stanceCentre(move.steps.last) - const Offset(.05, .56)).distance,
        lessThan(.01),
      );
      final saved = lib.moves.read().single;
      for (int i = 1; i < saved.steps.length; i++) {
        expect(
          [0, 1].where(
            (j) => saved.steps[i].feet[j].toe == saved.steps[i - 1].feet[j].toe,
          ),
          hasLength(1),
        );
      }
      // A new route selects its final slide. One press must play the
      // movement, not just wait out that slide's stationary tail.
      await t.tap(find.byTooltip('Play'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 650));
      expect(find.byTooltip('Pause'), findsOneWidget);
      await t.tap(find.byTooltip('Pause'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Undo'));
      await t.pumpAndSettle();
      expect(lib.moves.read().single.steps, hasLength(1));
    });
  }
  testWidgets('mirror, share, copy, reopen and import from the move library', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1240, 880);
    addTearDown(t.view.reset);
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final lib = _Transfer(dir)..read('[]');
    await t.pumpWidget(Playmaker(lib));
    Future<void> tap(Finder f) async {
      await t.tap(f.first);
      await t.pumpAndSettle();
    }

    await t.pumpAndSettle();
    await tap(find.text('Footwork'));
    await tap(find.text('Up and under'));
    await tap(find.text('Mirror'));
    await tap(find.text('Share'));
    await tap(find.text('Share move'));
    final sent = Exercise.decode(lib.sent.readAsStringSync());
    expect(sent.rightHanded, true);
    await tap(find.text('Copy & edit'));
    final saved = lib.moves.read().single;
    expect(saved.steps.first.feet.first.contact, Contact.pivot);
    expect(saved.rightHanded, true);
    await tap(find.byTooltip('Footwork'));
    await tap(find.text(saved.name));
    expect(find.text('Add slide'), findsOneWidget);
    await tap(find.byTooltip('Footwork'));
    await tap(find.text('Import'));
    expect(lib.moves.read(), hasLength(2));
    expect(lib.moves.read().every((m) => m.rightHanded), true);
    await tap(find.byTooltip('Footwork'));
    sent.name = 'Edited on the phone';
    lib.sent.writeAsStringSync(sent.bundle());
    await tap(find.text('Import'));
    await tap(find.text('Cancel'));
    expect(lib.moves.read().any((m) => m.name == sent.name), false);
    await tap(find.text('Import'));
    await tap(find.text('Update'));
    expect(
      lib.moves.read().singleWhere((m) => m.id == sent.id).name,
      sent.name,
    );
    await tap(find.byTooltip('Footwork'));
    await tap(find.text('Import'));
    await tap(find.text('Keep both'));
    await tap(find.byTooltip('Footwork'));
    expect(lib.moves.read().map((m) => m.id).toSet().length, 3);
    lib.sent.writeAsStringSync(sent.bundle().substring(0, 120));
    await tap(find.text('Import'));
    expect(find.text('This file could not be opened.'), findsOneWidget);
    expect(
      lib.moves.read().singleWhere((m) => m.id == sent.id).bundle(),
      sent.bundle(),
    );
    expect(() => inputFile('Wrong.footwork', '[]'), throwsFormatException);
    expect(lib.plays, isEmpty);
  });
  testWidgets('recreate the nine-slide up and under in the editor', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1280, 1200);
    addTearDown(t.view.reset);
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final lib = Library(dir)..read('[]');
    await t.pumpWidget(Playmaker(lib));
    Future<void> idle() async {
      await t.pump();
      await t.pump(const Duration(milliseconds: 450));
      await t.pump();
    }

    Future<void> hit(Finder f) async {
      await t.ensureVisible(f);
      await idle();
      await t.tap(f, kind: PointerDeviceKind.mouse);
      await idle();
    }

    Future<void> tap(String text) => hit(find.text(text).last);
    await idle();
    await tap('Footwork');
    await tap('New move');
    final lesson = upUnder();
    await t.enterText(
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextField),
          )
          .first,
      lesson.name,
    );
    await tap('Save');
    for (final (i, step) in lesson.steps.indexed) {
      if (i > 0) await tap('Add slide');
      for (final (j, shoe) in step.feet.indexed) {
        await hit(find.text(j == 0 ? 'Left' : 'Right').first);
        await tap(['Planted', 'Pivot', 'Lifted'][shoe.contact.index]);
      }
      await hit(find.byTooltip('Precise values'));
      final values = [
        for (final f in step.feet) ...[
          f.toe.dx * 100,
          -f.toe.dy * 100,
          f.angle,
        ],
        step.yaw,
        step.twist,
        step.weight * 100,
        step.bend * 100,
        step.rise * 100,
        step.seconds,
      ];
      for (final (k, v) in values.indexed) {
        await t.enterText(find.byType(TextField).at(k), v.toStringAsFixed(2));
      }
      await tap('Apply');
      await hit(find.byTooltip('Ball'));
      await tap(
        [
          'Chest',
          'Hip',
          'Shot fake',
          'Sweep',
          'Hook',
          'Release',
          'No ball',
          'Gather',
        ][step.hold.index],
      );
      await hit(find.byTooltip('Slide notes'));
      await t.enterText(find.byType(TextField).first, step.name);
      await t.enterText(find.byType(TextField).last, step.note);
      await tap('Save');
      final result = lib.moves.read().single.steps[i];
      expect(result.toJson()..remove('feet'), step.toJson()..remove('feet'));
      for (int side = 0; side < 2; side++)
        expect(result.feet[side].toJson(), step.feet[side].toJson());
    }
    expect(lib.moves.read().single.name, lesson.name);
    expect(lib.moves.read().single.duration, lesson.duration);
  });
}
