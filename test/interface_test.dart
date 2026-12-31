import '../tool/review.dart' show drill;
import 'dart:ui' show PointerDeviceKind;
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/arena.dart';
import 'package:playmaker/court.dart';
import 'package:playmaker/model.dart';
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

  test('unknown language and plural forms', () {
    expect(Language.fromCode('unknown'), Language.english);
    expect(Language.russian.count(21, slides: true), '21 слайд');
    expect(Language.russian.count(12, slides: true), '12 слайдов');
    expect(Language.russian.count(22, slides: true), '22 слайда');
    expect(
      Language.german.tr('Share “{0}”', 'Attack {1}'),
      contains('Attack {1}'),
    );
  });
  for (final lang in Language.values.skip(1)) {
    testWidgets('language and credits in ${lang.label}', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1280, 800);
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final lib = Library(dir)..read(seed);
      await t.pumpWidget(Playmaker(lib));
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f.first);
        await t.pumpAndSettle();
        await t.tap(f.first);
        await t.pumpAndSettle();
      }

      await tap(find.text('Options'));
      await tap(find.text('Language'));
      for (final v in Language.values) {
        expect(find.text(v.label), findsOneWidget);
      }
      await tap(find.text(lang.label));
      expect((Library(dir)..read(seed)).language, lang);
      expect(find.text(lang.tr('All plays')), findsWidgets);
      await tap(find.text(lang.tr('Options')));
      await tap(find.text(lang.tr('About')));
      expect(find.text('João Gabriel Bexiga Gomes'), findsOneWidget);
      expect(find.text('GitHub: JoaoGabrielGomes14'), findsOneWidget);
      await tap(find.text(lang.tr('Done')));
      for (final size in [
        const Size(320, 640),
        const Size(393, 873),
        const Size(800, 1100),
        const Size(873, 393),
      ]) {
        t.view.physicalSize = size;
        await t.pumpAndSettle();
        // The grid keeps its place from the size before.
        await t.drag(find.byType(GridView), const Offset(0, 3000));
        await t.pumpAndSettle();
        await tap(find.text('Horns Flare'));
        // In sight on wider screens, in the slide menu on the smallest.
        if (find.byTooltip(lang.tr('Transition speed')).evaluate().isEmpty) {
          await tap(find.byTooltip(lang.tr('Slide options')));
          await tap(find.text(lang.tr('Transition speed')));
        } else {
          await tap(find.byTooltip(lang.tr('Transition speed')));
        }
        await tap(find.text('1.5×'));
        await tap(find.byTooltip(lang.tr('Playbook')));
        await tap(find.text(lang.tr('New play')));
        await tap(find.text(lang.tr('Show all')));
        await tap(find.text(lang.tr('Cancel')));
        await tap(find.byTooltip(lang.tr('Playbook')));
      }
    });
  }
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
      if (size.width < 400) {
        await tap(find.byTooltip('Slide options'));
        await tap(find.text('Transition speed'));
      } else {
        expect(find.text('Transition speed'), findsNothing);
        await tap(find.byTooltip('Transition speed'));
      }
      await tap(find.text('1.5×'));
      expect(lib.plays.first.slides.first.rate, 1.5);
      await tap(find.text('Attack'));
      await tap(find.byTooltip('Done'));
      await tap(find.text('Play'));
      await tap(find.byTooltip('Close'));
      await tap(find.byTooltip('Playbook'));
      await tap(find.text('New play'));
      await tap(find.text('Untitled'));
      await t.enterText(find.byType(TextFormField).first, 'Flex');
      await t.pumpAndSettle();
      await tap(find.text('Save'));
      expect(lib.plays.first.name, 'Flex');
    });
  }
  for (final pointer in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
    testWidgets('technique menus with $pointer', (t) async {
      t.view.physicalSize = pointer == PointerDeviceKind.touch
          ? const Size(393, 873)
          : const Size(1280, 800);
      t.view.devicePixelRatio = 1;
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final p = drill('shot');
      final stage = p.slides.first;
      stage.items.add(Piece('Defense', const Offset(12, 9)));
      stage.items.add(Piece('Attack', const Offset(2, 7)));
      stage.lines.add(
        Line(
          'Pass',
          [stage.items.first.pos, stage.items.last.pos],
          from: 'p0',
          to: stage.items.last.id,
        ),
      );
      final lib = Library(dir)
        ..read('[]')
        ..add(p);
      await t.pumpWidget(Playmaker(lib));
      await t.pumpAndSettle();
      await t.tap(find.text('shot'));
      await t.pumpAndSettle();
      final board = find.byWidgetPredicate(
        (w) =>
            w is CustomPaint &&
            w.painter is Board &&
            !(w.painter as Board).preview,
      );
      Future<void> choose(Offset pos, String option) async {
        final rect = t.getRect(board);
        final where =
            rect.center + (pos - const Offset(7.5, 7)) * (rect.width / 16.4);
        if (pointer == PointerDeviceKind.touch) {
          await t.longPressAt(where);
        } else {
          await t.tapAt(where, kind: pointer, buttons: 2);
        }
        await t.pumpAndSettle();
        await t.tapAt(t.getCenter(find.text(option)));
        await t.pumpAndSettle();
      }

      final s = p.slides.first;
      await choose(TransitionPlan(s).paths[s.lines.first]!.at(.5), 'Layup');
      expect(s.lines.first.layup, true);
      await choose(TransitionPlan(s).paths[s.lines.first]!.at(.5), 'Jump shot');
      expect(s.lines.first.layup, false);
      await choose(
        TransitionPlan(s).paths[s.lines.last]!.at(.5),
        'Bounce pass',
      );
      expect(s.lines.last.bounce, true);
      await choose(
        TransitionPlan(s).paths[s.lines.last]!.at(.5),
        'Normal pass',
      );
      expect(s.lines.last.bounce, false);
      await choose(const Offset(12, 9), 'Active arms');
      expect(s.items[1].activeArms, true);
      await choose(const Offset(12, 9), 'Steady arms');
      expect(s.items[1].activeArms, false);
    });
    testWidgets('pass, then run, drawn with $pointer', (t) async {
      t.view.physicalSize = pointer == PointerDeviceKind.touch
          ? const Size(393, 873)
          : const Size(1280, 800);
      t.view.devicePixelRatio = 1;
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      const home = Offset(7.7, 9.6), mate = Offset(13.9, 5.6);
      final p = Play('order');
      p.slides.first
        ..items = [
          Piece('Attack', home, key: 'a', number: '1'),
          Piece('Attack', mate, key: 'b', number: '2'),
        ]
        ..owner = 'a';
      final lib = Library(dir)
        ..read('[]')
        ..add(p);
      await t.pumpWidget(Playmaker(lib));
      await t.pumpAndSettle();
      await t.tap(find.text('order'));
      await t.pumpAndSettle();
      Board board() => t
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => w.painter)
          .whereType<Board>()
          .firstWhere((b) => !b.preview);
      Future<void> draw(String tool, List<Offset> points) async {
        await t.tap(find.text(tool).first, kind: pointer);
        await t.pumpAndSettle();
        for (final pos in points) {
          final rect = t.getRect(
            find.byWidgetPredicate(
              (w) =>
                  w is CustomPaint &&
                  w.painter is Board &&
                  !(w.painter as Board).preview,
            ),
          );
          await t.tapAt(
            rect.center + (pos - const Offset(7.5, 7)) * (rect.width / 16.4),
            kind: pointer,
          );
          await t.pumpAndSettle();
        }
        await t.tap(find.text('Finish'), kind: pointer);
        await t.pumpAndSettle();
      }

      List<Offset> pass() {
        final plan = board().plan;
        final path =
            plan.paths[plan.stage.lines.firstWhere((l) => l.kind == 'Pass')]!;
        return [for (int i = 0; i <= 10; i++) path.at(i / 10)];
      }

      await draw('Pass', [home, mate]);
      final drawn = pass();
      await draw('Move', [
        home,
        const Offset(8.6, 4.6),
        const Offset(6.8, 1.7),
        const Offset(2, 1.2),
      ]);
      expect(board().plan.stage.lines.map((l) => l.kind), ['Pass', 'Move']);
      expect(pass(), drawn);
      await t.tap(find.byTooltip('Undo').first);
      await t.pumpAndSettle();
      expect(pass(), drawn);
      await t.tap(find.byTooltip('Redo').first);
      await t.pumpAndSettle();
      expect(board().plan.stage.lines.length, 2);
      expect(pass(), drawn);
    });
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
      await text('Untitled');
      await field('Test motion');
      await text('Save');
      await button('Close');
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
      // Defenders start with their back to the basket.
      expect(d.angle, 210);
      await field('20');
      expect(d.number, '20');
      await button('Player style');
      await text('Italic');
      await text('Diamond');
      await text('Apply');
      expect(d.shape, 'Diamond');
      expect(d.style, 'Italic');
      // Turn the defender by its handle, from facing 210° to facing right.
      final a = 210 * math.pi / 180;
      await drag(8 + 1.2 * math.sin(a), 7 - 1.2 * math.cos(a), 10, 7);
      expect(d.angle, 90);
      expect(d.pos.dx, closeTo(8, .01));
      // Typing in the number field must not reach the court's shortcuts.
      await t.showKeyboard(find.byType(TextFormField).first);
      await t.sendKeyEvent(LogicalKeyboardKey.delete);
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pumpAndSettle();
      expect(s.items.length, 16);
      expect(find.byTooltip('Restart'), findsNothing);
      await button('Delete selection');
      expect(s.items.length, 15);
      await button('Undo');
      expect(lib.plays.first.slides.first.items.length, 16);
      await button('Redo');
      await put(1, 3);
      await button('Give ball');
      await text('Move');
      await put(14, 12);
      expect(find.text('Start on a player.'), findsOneWidget);
      expect(lib.plays.first.slides.first.draft, isNull);
      await text('Dribble');
      await put(2, 3);
      expect(find.text('Start from the player with the ball.'), findsOneWidget);
      await put(1, 3);
      await put(2, 7);
      await put(5, 8);
      await text('Finish');
      await put(2, 7);
      await drag(2, 7, 3, 7);
      final slide = lib.plays.first.slides.first;
      expect(slide.lines.single.points[1].dx, closeTo(3, .01));
      await text('Straight');
      expect(slide.lines.single.straight, isTrue);
      await text('Curve');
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
      // A second finger never disturbs the one that is dragging.
      final hold = await t.startGesture(xy(5, 8), kind: pointer);
      if (pointer == PointerDeviceKind.touch) {
        final other = await t.startGesture(xy(12, 3), pointer: 77);
        await other.moveTo(xy(12, 12));
        await other.up();
      }
      await hold.moveTo(xy(6, 9));
      await hold.up();
      await t.pumpAndSettle();
      expect(next.items.first.pos.dx, closeTo(6, .01));
      expect(next.items.length, lib.plays.first.slides.first.items.length);
      await button('Undo');
      expect(lib.plays.first.slides.last.items.first.pos.dx, closeTo(5, .01));
      await button('Slide notes');
      await field('Cut');
      await text('Save');
      expect(lib.plays.first.slides.last.name, 'Cut');
      await button('Slide options');
      await text('Duplicate');
      await button('Slide options');
      await text('Move earlier');
      await button('Slide options');
      await text('Delete slide');
      await text('Delete');
      expect(lib.plays.first.slides.length, 2);
      if (pointer == PointerDeviceKind.touch) await button('More');
      await text('Full court');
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
      expect(lib.plays.length, 6);
      await text('Undo');
      expect(lib.plays.length, 7);
      await button('Play options');
      await text('Delete');
      expect(lib.plays.length, 6);
      await button('Options');
      await text('Dark');
      expect(lib.theme, 2);
    });
  }
  testWidgets('a received play updates the copy already here', (t) async {
    t.view.physicalSize = const Size(393, 873);
    t.view.devicePixelRatio = 1;
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final lib = Library(dir)..read(seed);
    final sent = Play.decode(jsonEncode(lib.plays[2]))..name = 'Newer version';
    await t.pumpWidget(Playmaker(lib, incoming: jsonEncode(sent)));
    await t.pumpAndSettle();
    await t.tap(find.text('Update'));
    await t.pumpAndSettle();
    expect(lib.plays.length, 6);
    expect(lib.plays.first.name, 'Newer version');
    expect(find.byTooltip('Undo'), findsOneWidget);
  });
  testWidgets('slides reorder by dragging', (t) async {
    t.view.physicalSize = const Size(1280, 800);
    t.view.devicePixelRatio = 1;
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final lib = Library(dir)..read(seed);
    await t.pumpWidget(Playmaker(lib));
    await t.pumpAndSettle();
    await t.tap(find.text('Horns Flare'));
    await t.pumpAndSettle();
    final play = lib.plays.first, first = play.slides.first;
    final thumb = find.byWidgetPredicate(
      (w) =>
          w is CustomPaint &&
          w.painter is Board &&
          (w.painter as Board).preview,
    );
    final g = await t.startGesture(t.getCenter(thumb.first));
    for (int i = 0; i < 12; i++) {
      await g.moveBy(const Offset(10, 0));
      await t.pump(const Duration(milliseconds: 30));
    }
    await g.up();
    await t.pumpAndSettle();
    expect(play.slides.indexOf(first), 1);
    debugDefaultTargetPlatformOverride = null;
  });
  testWidgets('new play stays usable above a sideways keyboard', (t) async {
    t.view.physicalSize = const Size(873, 393);
    t.view.devicePixelRatio = 1;
    t.view.viewInsets = const FakeViewPadding(bottom: 210);
    addTearDown(t.view.reset);
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final lib = Library(dir)..read(seed);
    await t.pumpWidget(Playmaker(lib));
    await t.pumpAndSettle();
    await t.tap(find.text('New play'));
    await t.pumpAndSettle();
    await t.tap(find.text('Untitled'));
    await t.pumpAndSettle();
    final field = t.getRect(find.byType(TextFormField).first);
    final scroll = t.getRect(find.byType(SingleChildScrollView).last);
    expect(scroll.contains(field.topLeft), isTrue);
    expect(field.bottom, lessThanOrEqualTo(scroll.bottom));
    await t.enterText(find.byType(TextFormField).first, 'Sideways');
    await t.pump();
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(lib.plays.first.name, 'Sideways');
  });
  testWidgets('a tap on the turning handle picks who stands there', (t) async {
    t.view.physicalSize = const Size(1280, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final lib = Library(dir)..read(seed);
    final p = Play('Crowded');
    p.place(0, Piece('Defense', const Offset(7, 7), number: '4', angle: 180));
    p.place(0, Piece('Attack', const Offset(7, 8.2), number: '9'));
    lib.add(p);
    await t.pumpWidget(Playmaker(lib));
    await t.pumpAndSettle();
    await t.tap(find.text('Crowded'));
    await t.pumpAndSettle();
    final box = t.getRect(
      find.byWidgetPredicate(
        (w) =>
            w is CustomPaint &&
            w.painter is Board &&
            !(w.painter as Board).preview,
      ),
    );
    Future<void> tap(double y) async {
      await t.tapAt(box.center + Offset(-.5, y - 7) * (box.width / 16.4));
      await t.pumpAndSettle();
    }

    await tap(7);
    expect(find.byTooltip('Rotate defender'), findsOneWidget);
    await tap(8.2);
    expect(find.byTooltip('Rotate defender'), findsNothing);
    expect(find.widgetWithText(TextFormField, '9'), findsOneWidget);
    expect(p.slides.first.items.first.angle, 180);
  });
  testWidgets('arms turn and switch off, by default and per play', (t) async {
    t.view.physicalSize = const Size(1280, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final lib = Library(dir)..read(seed);
    await t.pumpWidget(Playmaker(lib));
    await t.pumpAndSettle();
    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await tap(find.text('Options'));
    await tap(find.text('Defaults for new plays'));
    await tap(find.text('FIBA'));
    await tap(find.text('Wood'));
    await tap(find.byType(Switch).first);
    await tap(find.text('Save'));
    expect(lib.look.attackArms, isFalse);
    expect(lib.plays.every((p) => p.look.attackArms), isTrue);
    expect(lib.plays.every((p) => p.look.floor.isEmpty), isTrue);
    await tap(find.text('New play'));
    await tap(find.text('Untitled'));
    await t.enterText(find.byType(TextFormField).first, 'Armless');
    await t.pump();
    await tap(find.text('Save'));
    final p = lib.plays.first;
    expect(p.look.attackArms, isFalse);
    expect(p.look.floor, 'wood');
    expect(p.look.defenseArms, isTrue);
    await tap(find.byTooltip('Playbook'));
    await tap(find.text('Horns Flare'));
    final play = lib.plays.firstWhere((p) => p.name == 'Horns Flare');
    final who = play.slides.first.items.firstWhere((p) => p.kind == 'Attack');
    final box = t.getRect(
      find.byWidgetPredicate(
        (w) =>
            w is CustomPaint &&
            w.painter is Board &&
            !(w.painter as Board).preview,
      ),
    );
    Offset at(Offset p) =>
        box.center + (p - const Offset(7.5, 7)) * (box.width / 16.4);
    await t.tapAt(at(who.pos));
    await t.pumpAndSettle();
    final g = await t.startGesture(at(facing(who)));
    await g.moveTo(at(who.pos + const Offset(1.2, 0)));
    await g.up();
    await t.pumpAndSettle();
    expect(who.angle, 90);
    await t.tap(find.byTooltip('Rotate attacker'));
    await t.pumpAndSettle();
    expect(who.angle, 120);

    // Someone who throws the ball in stands behind the line, and a second
    // small drag moves them from there instead of snapping them back.
    Future<void> carry(Offset from, Offset to) async {
      final hold = await t.startGesture(at(from));
      await hold.moveTo(at(to));
      await hold.up();
      await t.pumpAndSettle();
    }

    await carry(who.pos, const Offset(-3, 6));
    expect(who.pos.dx, closeTo(-.45, .001));
    expect(who.pos.dy, closeTo(6, .01));
    await carry(who.pos, who.pos + const Offset(.1, 1));
    expect(who.pos.dx, closeTo(-.35, .01));
    expect(who.pos.dy, closeTo(7, .01));
    // The halfway line is not an edge to stand behind.
    await carry(who.pos, const Offset(4, 17));
    expect(who.pos.dy, 14);
  });

  testWidgets('without 3D the app says so and offers 2D', (t) async {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final lib = Library(dir)..read(seed);
    await t.pumpWidget(Playmaker(lib));
    await t.pumpAndSettle();
    await t.tap(find.text('Horns Flare').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Animate'));
    // The test machine has no GPU, just like a device that cannot show 3D.
    for (int i = 0; i < 40 && find.text('Play in 2D').evaluate().isEmpty; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('This device cannot show 3D'), findsOneWidget);
    await t.tap(find.text('Play in 2D'));
    await t.pumpAndSettle();
    expect(find.byTooltip('Restart'), findsOneWidget);
    await t.tap(find.byTooltip('Close'));
    await t.pumpAndSettle();
    expect(find.text('Animate'), findsOneWidget);
  });
  for (final full in [false, true]) {
    testWidgets('a camera on every side, full court $full', (t) async {
      final picked = <String>[];
      await t.pumpWidget(
        MaterialApp(
          home: Material(
            child: Center(
              child: Seats(full, Seat.first(full), (s) => picked.add(s.name)),
            ),
          ),
        ),
      );
      for (final s in Seat.all(full)) {
        await t.tap(find.byTooltip(s.name));
      }
      expect(picked.toSet().length, 8);
      expect(picked, [for (final s in Seat.all(full)) s.name]);
    });
  }
}
