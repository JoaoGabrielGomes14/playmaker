import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/court.dart';
import 'package:playmaker/storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final name in ['Bricolage', 'Figtree']) {
      final loader = FontLoader(name)
        ..addFont(
          rootBundle.load(
            name == 'Bricolage'
                ? 'assets/bricolagegrotesque.ttf'
                : 'assets/figtree.ttf',
          ),
        );
      await loader.load();
    }
  });
  final seed = File('assets/plays.json').readAsStringSync();
  for (final size in [
    const Size(320, 640),
    const Size(393, 873),
    const Size(800, 1100),
    const Size(873, 393),
    const Size(1280, 800),
  ]) {
    testWidgets('menu, slide controls and playback $size', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final lib = Library(dir)..read(seed);
      await t.pumpWidget(Playmaker(lib));
      await t.pumpAndSettle();
      expect(find.text('All plays'), findsWidgets);
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f.first);
        await t.pumpAndSettle();
        await t.tap(f.first);
        await t.pumpAndSettle();
      }

      await tap(find.text('Horns Flare'));
      await tap(find.byTooltip('Slide options'));
      await tap(find.text('Transition speed'));
      await tap(find.text('1.5×'));
      expect(lib.plays.first.slides.first.rate, 1.5);
      await tap(find.text('Attack'));
      await tap(find.byTooltip('Done'));
      await tap(find.text('Play'));
      await tap(find.byTooltip('Close'));
      await tap(find.byTooltip('Playbook'));
      await tap(find.text('New play'));
      await t.enterText(find.byType(TextFormField).first, 'Flex');
      await t.pumpAndSettle();
      await tap(find.text('Create play'));
      expect(lib.plays.first.name, 'Flex');
    });
  }
  for (final pointer in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
    testWidgets('coach editing scenario with $pointer', (t) async {
      t.view.physicalSize = pointer == PointerDeviceKind.touch
          ? const Size(393, 873)
          : const Size(1280, 800);
      t.view.devicePixelRatio = 1;
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final lib = Library(dir)..read(seed);
      await t.pumpWidget(Playmaker(lib));
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f.first);
        await t.pumpAndSettle();
        await t.tap(f.first, kind: pointer);
        await t.pumpAndSettle();
      }

      Future<void> text(String label) => tap(find.text(label));
      Future<void> button(String label) => tap(find.byTooltip(label));
      Future<void> field(String label) async {
        await t.enterText(find.byType(TextFormField).first, label);
        await t.pumpAndSettle();
      }

      await text('New play');
      await field('Test motion');
      await text('Create play');
      final b = find.byWidgetPredicate(
        (w) =>
            w is CustomPaint &&
            w.painter is Board &&
            !(w.painter as Board).preview,
      );
      Offset xy(double x, double y) {
        final r = t.getRect(b);
        return r.center +
            (Offset(x, y) - const Offset(7.5, 7)) * (r.width / 16.4);
      }

      Future<void> put(double x, double y) async {
        await t.tapAt(xy(x, y), kind: pointer);
        await t.pumpAndSettle();
      }

      Future<void> drag(double x, double y, double x2, double y2) async {
        final g = await t.startGesture(xy(x, y), kind: pointer);
        await t.pump();
        await g.moveTo(xy(x2, y2));
        await g.up();
        await t.pumpAndSettle();
      }

      await text('Attack');
      for (int i = 1; i <= 12; i++) {
        await put(i.toDouble(), 3);
      }
      await text('Defense');
      await put(7, 7);
      await text('Cone');
      await put(7, 10);
      await text('Marker');
      await put(12, 10);
      await text('Coach');
      await put(4, 10);
      await text('Ball');
      await put(6, 12);
      await text('Select');
      final s = lib.plays.first.slides.first;
      expect(s.items.length, 16);
      expect(s.loose, isNotNull);
      await drag(7, 7, 8, 7);
      final d = s.items[12];
      expect(d.pos.dx, closeTo(8, .01));
      await button('Rotate defender');
      expect(d.angle, 30);
      await field('20');
      expect(d.number, '20');
      await button('Player style');
      await text('Italic');
      await text('Diamond');
      await text('Apply');
      expect(d.shape, 'Diamond');
      expect(d.style, 'Italic');
      await button('Delete selection');
      expect(s.items.length, 15);
      await button('Undo');
      expect(lib.plays.first.slides.first.items.length, 16);
      await button('Redo');
      await put(1, 3);
      await button('Give ball');
      await text('Dribble');
      await put(1, 3);
      await put(2, 7);
      await put(5, 8);
      await text('Finish');
      await put(2, 7);
      await drag(2, 7, 3, 7);
      final slide = lib.plays.first.slides.first;
      expect(slide.lines.single.points[1].dx, closeTo(3, .01));
      await button('Straight');
      expect(slide.lines.single.straight, isTrue);
      await button('Curve');
      await button('Done');
      await text('Pass');
      await put(5, 8);
      await put(4, 3);
      await text('Finish');
      if (pointer == PointerDeviceKind.touch) {
        await button('Add slide');
      } else {
        await text('Add slide');
      }
      final next = lib.plays.first.slides.last;
      expect(next.owner, next.items[3].id);
      expect(next.items.first.pos.dx, closeTo(5, .01));
      await button('Slide notes');
      await field('Cut');
      await text('Save');
      expect(next.name, 'Cut');
      await button('Slide options');
      await text('Duplicate');
      await button('Slide options');
      await text('Move earlier');
      await button('Slide options');
      await text('Delete slide');
      await text('Delete');
      expect(lib.plays.first.slides.length, 2);
      await text('Half');
      expect(lib.plays.first.full, true);
      await button('Playbook');
      await button('Play options');
      await text('Edit play');
      await field('Updated');
      await text('Save');
      expect(lib.plays.first.name, 'Updated');
      await button('Star');
      expect(lib.plays.first.star, isTrue);
      await button('Play options');
      await text('Delete');
      await tap(find.widgetWithText(FilledButton, 'Delete'));
      expect(lib.plays.length, 6);
      await button('Appearance');
      await text('Dark');
      expect(lib.theme, 2);
    });
  }
}
