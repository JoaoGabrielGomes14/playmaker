import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/arena.dart';
import 'package:playmaker/caption.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/poster.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/video.dart';

import 'fonts.dart';

void main() {
  setUpAll(loadFonts);
  Play load(String f) =>
      Play.decode(File('plays/$f.playmaker').readAsStringSync());

  test('a video takes the shape that was chosen, or its own', () {
    final half = Diagram(load('01-backdoor'));
    expect(half.size, const Size(1152, 1080));
    for (final s in Shape.values) {
      expect((Diagram(half.play)..shape = s).size, s.size);
      expect((Stadium(half.play, Seat.first(false))..shape = s).size, s.size);
      final over = Captioned(
        Diagram(half.play),
        () => Captions.none(1),
        (_, _) => true,
      )..shape = s;
      expect(over.size, s.size);
      expect(over.inner.size, s.size);
      // The encoders want even numbers.
      expect(s.size.width % 4, 0);
      expect(s.size.height % 4, 0);
    }
  });

  testWidgets('pictures are PNG files of the right size', (t) async {
    await t.runAsync(() async {
      for (final s in Shape.values) {
        for (final f in ['01-backdoor', '05-three-lanes']) {
          final play = load(f);
          final bytes = await png(s.size, (c) => paintPlay(c, s.size, play));
          expect(bytes.take(4), [0x89, 0x50, 0x4e, 0x47]);
          final image = await decodeImageFromList(bytes as dynamic);
          expect(Size(image.width + .0, image.height + .0), s.size);
          image.dispose();
          final one = await png(s.size, (c) => paintSlide(c, s.size, play, 1));
          expect(one, isNot(bytes));
          // The players are on it, not only the floor.
          Future<int> blue(void Function(Canvas) paint) async {
            final r = ui.PictureRecorder();
            paint(Canvas(r));
            final image = await r.endRecording().toImage(
              s.size.width.round(),
              s.size.height.round(),
            );
            final data = (await image.toByteData())!.buffer.asUint8List();
            var n = 0;
            for (var i = 0; i < data.length; i += 4) {
              if (data[i] < 60 && data[i + 1] < 120 && data[i + 2] > 170) n++;
            }
            return n;
          }

          expect(
            await blue((c) => paintPlay(c, s.size, play)),
            greaterThan(900),
          );
          expect(
            await blue((c) => paintSlide(c, s.size, play, 1)),
            greaterThan(900),
          );
        }
      }
      // One slide alone, and very many.
      final play = load('01-backdoor');
      play.slides = [play.slides.first];
      final r = ui.PictureRecorder();
      paintPlay(Canvas(r), Shape.tall.size, play);
      play.slides = [for (var i = 0; i < 60; i++) play.slides.first];
      paintPlay(Canvas(ui.PictureRecorder()), Shape.wide.size, play);
      r.endRecording().dispose();
    });
  });

  for (final (size, language) in const [
    (Size(320, 640), Language.russian),
    (Size(873, 393), Language.german),
    (Size(1280, 800), Language.english),
  ]) {
    testWidgets('a picture is shown before it is shared at $size', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final lib = Library(dir)
        ..read('[]')
        ..language = language;
      await t.pumpWidget(
        MaterialApp(
          theme: skin(false),
          locale: language.locale,
          supportedLocales: [for (final l in Language.values) l.locale],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () => share(c, lib, load('10-x-out'), slide: 2),
              child: const Text('go'),
            ),
          ),
        ),
      );
      Future<void> tap(String s) async {
        await t.ensureVisible(find.text(s));
        await t.tap(find.text(s));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }

      await tap('go');
      await tap(language.tr('Share picture'));
      bool on(String s) => t
          .widget<ChoiceChip>(
            find.ancestor(of: find.text(s), matching: find.byType(ChoiceChip)),
          )
          .selected;
      // The slide that was open.
      expect(on('3'), isTrue);
      await tap(language.tr('Whole play'));
      expect(on('3'), isFalse);
      await tap(language.tr('Vertical'));
      final shown = t.getSize(find.byKey(const ValueKey('picture')));
      expect(shown.aspectRatio, closeTo(9 / 16, .01));
      await tap(language.tr('Cancel'));
      expect(find.byKey(const ValueKey('picture')), findsNothing);
    });
  }
}
