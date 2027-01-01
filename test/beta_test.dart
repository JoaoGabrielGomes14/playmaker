import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/storage.dart';
import 'fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  for (final language in Language.values) {
    testWidgets('the beta explains itself once in ${language.label}', (
      t,
    ) async {
      t.view
        ..physicalSize = const Size(360, 640)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final lib = Library(dir)
        ..read('[]')
        ..setLanguage(language)
        ..greet = true;
      await t.pumpWidget(Playmaker(lib));
      await t.pumpAndSettle();
      expect(find.text(language.tr('Welcome to the beta')), findsOneWidget);
      await t.tap(find.text(language.tr('Start')));
      await t.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(lib.file('greeted').existsSync(), isTrue);
    });
  }
  testWidgets('a failed backup is explained and can be tried again', (t) async {
    t.view
      ..physicalSize = const Size(320, 480)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    var tries = 0;
    await t.pumpWidget(
      Unopened(
        const BackupFailed(FileSystemException('No space left on device')),
        () => tries++,
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('not enough space'), findsOneWidget);
    expect(find.textContaining('Nothing was changed'), findsOneWidget);
    await t.ensureVisible(find.text('Try again'));
    await t.tap(find.text('Try again'));
    expect(tries, 1);
  });
}
