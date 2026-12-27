import 'package:flutter/services.dart';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/main.dart';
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
}
