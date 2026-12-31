import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/clinic.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/storage.dart';
import 'fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  final originals = [
    for (final f in Coaching.files)
      Play.decode(File('plays/$f.playmaker').readAsStringSync()),
  ];
  test('all ten ship, and every word of them is translated', () {
    expect(
      Directory('plays').listSync().map((f) => f.uri.pathSegments.last).toSet(),
      {for (final f in Coaching.files) '$f.playmaker'},
    );
    final numbers = RegExp(r'X?\d');
    for (final p in originals) {
      for (final text in [
        p.name,
        p.description,
        for (final s in p.slides) ...[s.name, s.description],
      ]) {
        final list = clinic[text];
        expect(list, isNotNull, reason: text);
        // The same players in every language.
        Set<String> who(String s) => {
          for (final m in numbers.allMatches(s))
            if (m[0]!.startsWith('X')) m[0]!,
        };
        for (final t in list!) {
          expect(who(t), who(text), reason: t);
        }
      }
    }
  });
  test('a translated copy is the same play', () async {
    for (final language in Language.values) {
      for (final (i, p) in (await Coaching.load(language)).indexed) {
        final plain = originals[i];
        expect(p.name, language.tr(plain.name));
        final a = jsonDecode(jsonEncode(p)), b = jsonDecode(jsonEncode(plain));
        for (final j in [a, b]) {
          for (final x in [j, ...j['slides'] as List]) {
            x
              ..remove('name')
              ..remove('description');
          }
        }
        expect(a, b);
      }
    }
  });
  for (final size in const [
    Size(320, 640),
    Size(393, 873),
    Size(873, 393),
    Size(1280, 800),
  ]) {
    testWidgets('watched without saving, then added once $size', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final lib = Library(dir)..read('[]');
      // Assets load on a real clock, which a widget test lacks.
      await t.runAsync(() => Coaching.load(Language.english));
      await t.pumpWidget(Playmaker(lib));
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f.first);
        await t.pumpAndSettle();
        await t.tap(f.first);
        await t.pumpAndSettle();
      }

      await tap(find.text('See the coaching plays'));
      expect(lib.plays, isEmpty);
      await tap(find.text('Dribble At · Backdoor'));
      expect(find.text('3D'), findsOneWidget);
      // Another speed while watching stores nothing.
      await tap(find.byTooltip('Playback speed'));
      await tap(find.text('2.0×'));
      expect(lib.plays, isEmpty);
      expect(dir.listSync().where((f) => f.path.endsWith('.json')), isEmpty);
      await tap(find.text('Add'));
      expect(find.text('Add'), findsNothing);
      await tap(find.byTooltip('Close'));
      expect(lib.plays.single.id, 'clinic-01-backdoor');
      expect(find.text('Added'), findsOneWidget);
      await tap(find.text('Add the other 9'));
      expect(lib.plays.length, 10);
      expect((Library(dir)..read('[]')).plays.length, 10);
      expect(find.text('Add'), findsNothing);
      await tap(find.text('Added'));
      expect(find.byTooltip('Playbook'), findsOneWidget);
    });
  }
}
