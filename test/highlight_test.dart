import 'dart:convert';
import 'dart:io';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/court.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/several.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/video.dart';
import 'fonts.dart';

Highlight zone() =>
    Highlight('Zone', const Offset(2, 3), const Offset(6, 7), text: 'Lane');

Play three() => Play('Three')
  ..slides = [
    for (var i = 0; i < 3; i++)
      Stage()..items = [Piece('Attack', const Offset(12, 11), key: 'a')],
  ];

void main() {
  setUpAll(loadFonts);

  test('highlights are saved, and plays without them stay as they were', () {
    final p = three();
    expect(jsonEncode(p), isNot(contains('highlights')));
    p.slides[1].highlights = [
      zone()..oval = true,
      Highlight('Arrow', const Offset(1, 1), const Offset(4, 9), size: 2),
      Highlight('Text', const Offset(7, 7), const Offset(7, 7), text: 'Go'),
    ];
    final q = Play.decode(jsonEncode(p));
    expect(jsonEncode(q), jsonEncode(p));
    expect(q.slides[1].highlights.first.oval, isTrue);
    expect(q.slides[0].highlights, isEmpty);
    expect(TransitionPlan(q.slides[1]).advance().highlights, isEmpty);
  });

  test('they fade in and out, unless the slide beside shows the same', () {
    final p = three();
    p.slides[0].highlights = [zone()];
    p.slides[1].highlights = [zone(), zone()..color = 0xff0000ff];
    final m = Movie(p), a = m.plans[0], b = m.plans[1];
    final stay = p.slides[0].highlights.single;
    for (final t in [0.0, .5, 1.0]) {
      expect(a.shows(stay, t), 1);
    }
    final [again, blue] = p.slides[1].highlights;
    expect(b.shows(again, 0), 1);
    expect(b.shows(again, 1), 0);
    expect(b.shows(blue, 0), 0);
    expect(b.shows(blue, .5), 1);
    expect(b.shows(blue, 1), 0);
  });

  test('moved, mirrored, copied and pasted like everything else', () {
    final p = three(), s = p.slides[0], h = zone();
    s.highlights.add(h);
    expect(inside(s, TransitionPlan(s), const Rect.fromLTRB(1, 2, 7, 8)), {h});
    Bunch(s, [h]).move(const Offset(-9, 1), false);
    expect(h.area, const Rect.fromLTRB(0, 4, 4, 8));
    mirror(s);
    expect(h.area, const Rect.fromLTRB(11, 4, 15, 8));
    final copied = Copied(s, [h]);
    expect(copied.length, 1);
    copied.paste(p, 0);
    expect(s.highlights, hasLength(2));
    expect(s.highlights[1].area, isNot(h.area));
    copied.paste(p, 2);
    expect(p.slides[2].highlights.single.area, h.area);
  });

  testWidgets('a video shows them on their own slide only', (t) async {
    final p = three();
    for (final s in p.slides) {
      s.lines.add(
        Line('Move', [const Offset(12, 11), const Offset(12, 10)], from: 'a'),
      );
    }
    p.slides[1].highlights = [
      Highlight(
        'Zone',
        const Offset(2, 3),
        const Offset(6, 7),
        color: 0xff0000ff,
        strength: 1,
      ),
    ];
    await t.runAsync(() async {
      final film = Diagram(p);
      await film.prepare();
      Future<bool> blue(double at) async {
        const w = 384, h = 360;
        final image = await film.draw(at, w, h);
        final bytes = (await image.toByteData())!;
        image.dispose();
        final view = CourtView(const Size(384, 360), false, air: film.air);
        final o = view.screen(const Offset(4, 5));
        final k = (o.dy.round() * w + o.dx.round()) * 4;
        return bytes.getUint8(k + 2) > 240 && bytes.getUint8(k) < 20;
      }

      expect(await blue(1 / 6), isFalse);
      expect(await blue(.5), isTrue);
      expect(await blue(5 / 6), isFalse);
      film.dispose();
    });
  });

  for (final size in const [
    Size(320, 640),
    Size(393, 873),
    Size(873, 393),
    Size(1280, 800),
  ]) {
    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      testWidgets('drawn and changed with ${kind.name} at $size', (t) async {
        t.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final dir = Directory.systemTemp.createTempSync('playmaker-mark');
        addTearDown(() => dir.deleteSync(recursive: true));
        final lib = Library(dir)..read('[]');
        final play = three()..full = size.width > 1000;
        lib.plays.add(play);
        await t.pumpWidget(
          MaterialApp(
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Editor(play, lib),
          ),
        );
        await t.pumpAndSettle();
        List<Highlight> marks([int i = 0]) =>
            lib.plays.single.slides[i].highlights;
        final board = find
            .byWidgetPredicate(
              (w) =>
                  w is CustomPaint &&
                  w.painter is Board &&
                  !(w.painter as Board).preview &&
                  w.size.isEmpty,
            )
            .last;
        Object? selection() =>
            (t.widget<CustomPaint>(board).painter as Board).selection;
        Offset at(double x, double y) {
          final box = t.getRect(board);
          return box.topLeft +
              CourtView(box.size, play.full).screen(Offset(x, y));
        }

        Future<void> drag(Offset a, Offset b) async {
          final g = await t.startGesture(a, kind: kind);
          for (var i = 1; i <= 8; i++) {
            await g.moveTo(Offset.lerp(a, b, i / 8)!);
            await t.pump(const Duration(milliseconds: 16));
          }
          await g.up();
          await t.pumpAndSettle();
        }

        Future<void> press(Finder f) async {
          await t.ensureVisible(f);
          await t.pumpAndSettle();
          await t.tap(f);
          await t.pumpAndSettle();
        }

        // A zone, chosen as soon as it is drawn; then moved and reshaped.
        await press(find.text('Highlight'));
        await drag(at(2, 3), at(6, 7));
        final h = marks().single;
        expect((h.a - const Offset(2, 3)).distance, lessThan(.1));
        expect((h.b - const Offset(6, 7)).distance, lessThan(.1));
        expect(selection(), h);
        await drag(at(4, 5), at(5, 6));
        expect((h.a - const Offset(3, 4)).distance, lessThan(.2));
        await drag(at(7, 8), at(9, 9));
        expect((h.b - const Offset(9, 9)).distance, lessThan(.3));
        await press(find.text('Oval'));
        expect(h.oval, isTrue);

        // Its look, and the slides after it.
        await press(find.byTooltip('Color, size and text'));
        await t.enterText(find.byType(TextField).last, 'Help side');
        await t.pump();
        await press(find.text('Apply'));
        expect(marks().single.text, 'Help side');
        await press(find.byTooltip('Show on the following slides too'));
        expect(marks(1).single.text, 'Help side');
        expect(marks(2), hasLength(1));
        await t.pump(const Duration(seconds: 5));
        await t.pumpAndSettle();

        // Not chosen, a zone lets a box be drawn from inside it.
        await press(find.byTooltip('Done'));
        final before = marks().single.a;
        await drag(at(6, 6), at(7, 7));
        expect(marks().single.a, before);
        expect(selection(), isNull);
        await t.tapAt(at(6, 6), kind: kind);
        await t.pumpAndSettle();
        expect(selection(), marks().single);
        await press(find.byTooltip('Delete selection'));
        expect(marks(), isEmpty);

        // An arrow and a text; a tap is enough.
        await press(find.text('Highlight'));
        await press(find.text('Arrow'));
        await t.tapAt(at(4, 9), kind: kind);
        await t.pumpAndSettle();
        expect(marks().single.kind, 'Arrow');
        expect((marks().single.b - marks().single.a).distance, greaterThan(2));
        await press(find.text('Highlight'));
        await press(find.text('Text'));
        await t.tapAt(at(9, 4), kind: kind);
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextField).last, 'Go');
        await t.pump();
        await press(find.text('Apply'));
        expect(marks().last.text, 'Go');
        await press(find.byTooltip('Undo'));
        expect(marks(), hasLength(1));
        expect(t.takeException(), isNull);
      });
    }
  }
}
