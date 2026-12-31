import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/paper.dart';
import 'package:playmaker/plan.dart';
import 'package:playmaker/storage.dart';

import 'fonts.dart';

void main() {
  setUpAll(loadFonts);
  String tr(String k, [Object? a]) => Language.english.tr(k, a);
  final plays = [
    for (final f in Directory('plays').listSync().whereType<File>())
      if (f.path.endsWith('.playmaker')) Play.decode(f.readAsStringSync()),
  ];

  test('every coaching play fits its page, on both papers', () {
    for (final paper in Paper.values) {
      for (final p in plays) {
        expect(
          (Press(paper, tr)..play(p)).sheets,
          hasLength(1),
          reason: p.name,
        );
      }
      expect((Press(paper, tr)..cards(plays, 'x')).sheets, hasLength(2));
      // A list of them comes first.
      expect((Press(paper, tr)..book(plays, 'x', '')).sheets, hasLength(11));
      expect((Press(paper, tr)..book([plays.first], 'x', '')).sheets.length, 1);
    }
    expect(Paper.of('US'), Paper.letter);
    expect(Paper.of('PT'), Paper.a4);
    expect(Paper.of(null), Paper.a4);
  });

  test('long notes and many slides go on to more pages', () {
    final p = Play.decode(jsonEncode(plays.first));
    final one = p.slides.first;
    p.slides = [for (var i = 0; i < 30; i++) one.copy()];
    final many = (Press(Paper.a4, tr)..play(p)).sheets.length;
    expect(many, greaterThan(3));
    p.slides[1].description = List.filled(3000, 'word').join(' ');
    p.description = List.filled(2000, 'word').join(' ');
    expect((Press(Paper.a4, tr)..play(p)).sheets.length, greaterThan(many + 2));
    final plan = Plan(
      'Long',
      activities: [
        for (var i = 0; i < 60; i++)
          Activity('Drill $i', note: 'A note\nof two lines', gear: 'Cones'),
      ],
    );
    final press = Press(Paper.letter, tr)
      ..practice(plan, (a) => a.name, (_) => plays.first);
    expect(press.sheets.length, greaterThan(4));
  });

  testWidgets('the PDF is whole, and can be stopped', (t) async {
    await t.runAsync(() async {
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/a.pdf');
      final press = Press(Paper.a4, tr, mono: true)..play(plays.first);
      final told = <double>[];
      expect(
        await Pdf.write(
          file,
          press.sheets,
          Paper.a4,
          title: 'Jogada № 1',
          mono: true,
          progress: (v) {
            told.add(v);
            return true;
          },
        ),
        isTrue,
      );
      expect(told, [0, 1]);
      final bytes = file.readAsBytesSync(), text = latin1.decode(bytes);
      expect(text, startsWith('%PDF-1.5'));
      expect(text, endsWith('%%EOF\n'));
      // Every object is where the table says.
      final start = int.parse(
        RegExp(r'startxref\n(\d+)').firstMatch(text)!.group(1)!,
      );
      expect(text.substring(start), startsWith('xref'));
      final places = RegExp(
        r'(\d{10}) 00000 n',
      ).allMatches(text.substring(start)).toList();
      expect(places, hasLength(6));
      for (final (i, m) in places.indexed) {
        final at = int.parse(m.group(1)!);
        expect(text.substring(at), startsWith('${i + 1} 0 obj'));
      }
      expect(
        await Pdf.write(
          file,
          press.sheets,
          Paper.a4,
          title: 'x',
          progress: (_) => false,
        ),
        isFalse,
      );
      expect(file.existsSync(), isFalse);
    });
    // Rows are stored as the difference to the one above.
    final packed = Pdf.pack(
      Uint8List.fromList([10, 20, 30, 255, 10, 20, 31, 255]),
      1,
      2,
      false,
    );
    expect(zlib.decode(packed), [2, 10, 20, 30, 2, 0, 0, 1]);
  });

  for (final (size, language) in const [
    (Size(320, 640), Language.russian),
    (Size(393, 873), Language.german),
    (Size(873, 393), Language.portuguese),
    (Size(1280, 800), Language.english),
  ]) {
    testWidgets('the pages are shown first at $size', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final lib = Library(dir)
        ..read('[]')
        ..language = language;
      Widget page(Widget home) => MaterialApp(
        theme: skin(false),
        locale: language.locale,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: [for (final l in Language.values) l.locale],
        home: home,
      );
      await t.pumpWidget(page(PrintPage(lib, 'All', plays: plays)));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      for (final s in ['Small cards', 'Letter', 'Black and white']) {
        await t.ensureVisible(find.text(language.tr(s)));
        await t.tap(find.text(language.tr(s)));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }
      // The next time it is still the same printer.
      expect(jsonDecode(lib.file('printer').readAsStringSync()), {
        'paper': 'letter',
        'mono': true,
      });
      lib.plays.add(plays.first);
      await t.pumpWidget(
        page(
          PrintPage(
            lib,
            'Plan',
            key: const ValueKey(2),
            plan: Plan(
              'Plan',
              activities: [
                Activity('a', topic: Topic.play, link: plays.first.id),
              ],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.ensureVisible(find.text(language.tr('Add its plays')));
      await t.tap(find.text(language.tr('Add its plays')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}
