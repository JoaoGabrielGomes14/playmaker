import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/beam.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/scanner.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/trash.dart';
import 'fake_camera.dart';
import 'fonts.dart';

/// From the library of one coach to that of another, as they would do it.
void main() {
  setUpAll(loadFonts);
  tearDown(() => Scanner.substitute = null);
  final seed = File('assets/plays.json').readAsStringSync();
  final folders = <Directory>[];
  tearDownAll(() {
    for (final d in folders) {
      d.deleteSync(recursive: true);
    }
  });
  Library library() {
    final dir = Directory.systemTemp.createTempSync('handoff');
    folders.add(dir);
    return Library(dir)
      ..read(seed)
      ..language = Language.english;
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 120));
      // Pictures are made outside of the clock of the test.
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 8)));
    }
  }

  void screen(WidgetTester t, Size size) {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  Future<void> tap(WidgetTester t, String text) async {
    final it = find.text(text).hitTestable();
    await t.tap(it.first);
    await settle(t);
  }

  Beam shown(WidgetTester t) =>
      (t.state(find.byType(CodePage)) as dynamic).beam as Beam;

  Future<void> leave(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  }

  for (final size in const [Size(360, 640), Size(1280, 800)]) {
    testWidgets('everything in three taps each way at $size', (t) async {
      screen(t, size);
      final from = mine(library()), to = library();
      await t.pumpWidget(Playmaker(from));
      await settle(t);
      await tap(t, 'Share with QR code');
      await tap(t, 'Everything');
      expect(find.byKey(const ValueKey('code')), findsOneWidget);
      final beam = shown(t);
      expect(beam.count, greaterThan(1));
      await leave(t);

      // It begins somewhere, and every third one is missed.
      final camera = FakeCamera();
      Scanner.substitute = () => camera;
      await t.pumpWidget(Playmaker(to));
      await settle(t);
      await tap(t, 'Scan QR code');
      expect(camera.started, 1);
      final before = {for (final p in to.plays) p.id};
      for (var i = 7; find.text('Add all').evaluate().isEmpty; i++) {
        expect(i, lessThan(beam.count * 4 + 60));
        if (i % 3 != 0) camera.see(beam.frame(i));
        await t.pump(const Duration(milliseconds: 20));
      }
      expect(camera.on, isFalse);
      expect({for (final p in to.plays) p.id}, before, reason: 'not asked yet');
      await tap(t, 'Add all');
      Map<String, Object?> all(Library l) => {
        for (final p in l.plays)
          if (p.name.startsWith('Mine'))
            p.id: jsonEncode(p.toJson()..remove('changed')),
        for (final m in l.moves.read()) m.id: jsonEncode(m),
        for (final m in l.movements.read()) m.id: jsonEncode(m),
      };
      expect(all(to), all(from));
      // They are there to see, without starting the app again.
      expect(find.textContaining('Mine: '), findsWidgets);
      await leave(t);
    });
  }

  testWidgets('one play goes straight from its Share menu', (t) async {
    screen(t, const Size(1280, 800));
    final lib = library();
    await t.pumpWidget(
      MaterialApp(
        theme: skin(false),
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () => share(c, lib, lib.plays.first),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await tap(t, 'go');
    await tap(t, 'Share with QR code');
    expect(find.text(lib.plays.first.name), findsOneWidget);
    expect(shown(t).count, lessThan(3));
    await leave(t);
  });

  testWidgets('any mix is chosen, searched and counted', (t) async {
    screen(t, const Size(393, 873));
    final lib = mine(library());
    await t.pumpWidget(Playmaker(lib));
    await settle(t);
    await tap(t, 'Share with QR code');
    await tap(t, 'Choose what to share');
    await t.enterText(find.byType(TextField).last, 'my pivot');
    await settle(t);
    await tap(t, 'My pivot');
    await t.enterText(find.byType(TextField).last, 'mine');
    await settle(t);
    await tap(t, 'Select all');
    final plays = lib.plays.where((p) => p.name.startsWith('Mine')).length;
    await tap(t, 'Show the code  ${plays + 1}');
    expect(find.text('Plays $plays · Footwork 1'), findsOneWidget);
    await leave(t);
  });

  /// A scan page with [camera] in front of a page that keeps its answer.
  Future<void> scan(WidgetTester t, Library lib, FakeCamera camera) async {
    Scanner.substitute = () => camera;
    await t.pumpWidget(Playmaker(lib));
    await settle(t);
    await tap(t, 'Scan QR code');
  }

  Map<String, String> plays(Library l) => {
    for (final p in l.plays) p.id: jsonEncode(p),
  };

  for (final answer in const ['Keep both', 'Update']) {
    testWidgets('$answer is asked once for all', (t) async {
      screen(t, const Size(360, 640));
      final lib = library();
      final old = plays(lib), n = old.length;
      await scan(t, lib, FakeCamera(codes: clashing(lib)));
      expect(find.textContaining('You already have $n of these'), findsOne);
      expect(plays(lib), old);
      await t.ensureVisible(find.text(answer));
      await tap(t, answer);
      final now = plays(lib);
      if (answer == 'Keep both') {
        expect(now.length, n * 2);
        old.forEach((id, text) => expect(now[id], text));
      } else {
        expect(now.length, n);
        expect(
          lib.plays.every((p) => p.description == 'Changed elsewhere'),
          isTrue,
        );
        expect(lib.trash().length, n, reason: 'the old ones can come back');
      }
      await leave(t);
    });
  }

  testWidgets('going back adds nothing', (t) async {
    screen(t, const Size(360, 640));
    final lib = library(), old = plays(lib);
    await scan(t, lib, FakeCamera(codes: clashing(lib)));
    await t.pageBack();
    await settle(t);
    expect(plays(lib), old);
    await leave(t);
  });

  testWidgets('codes that do not fit say so and change nothing', (t) async {
    screen(t, const Size(360, 640));
    final lib = library(), old = plays(lib), camera = FakeCamera();
    await scan(t, lib, camera);
    camera.see(utf8.encode('https://example.com'));
    await t.pump();
    expect(find.text('This is not a Playmaker code.'), findsOne);
    final code = clashing(lib).first;
    camera.see(Uint8List.fromList(code)..[3] = Beam.format + 1);
    await t.pump();
    expect(find.textContaining('newer Playmaker'), findsOne);
    // Right as a transfer, and not ours inside.
    final random = Random(1);
    final beam = Beam(
      Uint8List.fromList([for (var i = 0; i < 90; i++) random.nextInt(256)]),
    );
    camera.see(beam.frame(0));
    await t.pump();
    expect(find.textContaining('Nothing was changed'), findsOne);
    expect(find.text('0%'), findsOne);
    expect(plays(lib), old);
    await leave(t);
  });

  testWidgets('a covered camera says so, until it sees again', (t) async {
    final camera = FakeCamera();
    await t.pumpWidget(MaterialApp(home: scanPage(library(), camera)));
    await settle(t);
    void see(int grey) => camera.show(
      Uint8List(160 * 90 * 4)..fillRange(0, 160 * 90 * 4, grey),
      160,
      90,
    );
    final text = find.textContaining('shows only black');
    see(3);
    await settle(t);
    expect(text, findsNothing);
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 1600)));
    see(3);
    await settle(t);
    expect(text, findsOneWidget);
    see(120);
    await settle(t);
    expect(text, findsNothing);
  });

  testWidgets('a refusal is explained, and a file is the other way', (t) async {
    screen(t, const Size(360, 640));
    await scan(t, library(), FakeCamera(trouble: Hitch.refused));
    expect(find.textContaining('No picture is kept or sent'), findsOne);
    expect(find.text('Open a file'), findsWidgets);
    // Asked again, and this time it may.
    Scanner.substitute = FakeCamera.new;
    await tap(t, 'Allow the camera');
    expect(find.text('0%'), findsOne);
    await leave(t);
  });

  for (final language in Language.values) {
    testWidgets('fits every screen in ${language.name}', (t) async {
      addTearDown(t.view.reset);
      final lib = library()..language = language;
      final codes = clashing(lib);
      mine(lib);
      final pages = <String, Widget Function()>{
        'share': () => HandoffPage(lib),
        'choose': () => ChoosePage(lib, lib.plays),
        'code': () => CodePage(lib, lib.plays),
        'scan': () => scanPage(lib, FakeCamera()),
        'arrived': () => scanPage(lib, FakeCamera(codes: codes)),
        for (final h in Hitch.values)
          h.name: () => scanPage(lib, FakeCamera(trouble: h)),
      };
      for (final dark in [false, true]) {
        for (final size in const [
          Size(320, 568),
          Size(667, 375),
          Size(1920, 1080),
        ]) {
          t.view
            ..physicalSize = size
            ..devicePixelRatio = 1;
          for (final MapEntry(key: name, value: page) in pages.entries) {
            await t.pumpWidget(
              KeyedSubtree(
                key: UniqueKey(),
                child: MaterialApp(
                  theme: skin(dark),
                  locale: language.locale,
                  supportedLocales: [for (final l in Language.values) l.locale],
                  localizationsDelegates: GlobalMaterialLocalizations.delegates,
                  home: page(),
                ),
              ),
            );
            await settle(t);
            expect(t.takeException(), isNull, reason: '$name $size $dark');
          }
        }
      }
      await leave(t);
    });
  }
}
