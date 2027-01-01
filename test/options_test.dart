import '../tool/review.dart' show drill;
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/court.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/storage.dart';
import 'fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  for (final (size, language) in const [
    (Size(320, 640), Language.russian),
    (Size(393, 873), Language.english),
    (Size(873, 393), Language.german),
    (Size(1280, 800), Language.english),
  ]) {
    testWidgets('how to shoot, pass and guard is in sight $size', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final p = drill('shot'), first = p.slides.first;
      first.items.add(Piece('Defense', const Offset(12, 9)));
      first.items.add(Piece('Attack', const Offset(2, 7)));
      first.lines.add(
        Line(
          'Pass',
          [first.items.first.pos, first.items.last.pos],
          from: 'p0',
          to: first.items.last.id,
        ),
      );
      p.slides.add(first.copy());
      final lib = Library(dir)
        ..read('[]')
        ..setLanguage(language)
        ..add(p);
      await t.pumpWidget(Playmaker(lib));
      await t.pumpAndSettle();
      await t.tap(find.text('shot'));
      await t.pumpAndSettle();
      Stage s() => lib.plays.single.slides.first;
      Future<void> tapCourt(Offset pos) async {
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
        );
        await t.pumpAndSettle();
      }

      Future<void> choose(String now, String next) async {
        // Narrow windows show the current one on a button with a list.
        final open = find.byTooltip(language.tr('Choose how'));
        if (open.evaluate().isNotEmpty) {
          expect(find.text(language.tr(now)), findsOneWidget);
          await t.tap(open);
          await t.pumpAndSettle();
        }
        await t.tap(find.text(language.tr(next)));
        await t.pumpAndSettle();
      }

      await tapCourt(TransitionPlan(s()).paths[s().lines.first]!.at(.5));
      await choose('Jump shot', 'Layup');
      expect(s().lines.first.layup, isTrue);
      await t.tap(find.byTooltip(language.tr('Undo')));
      await t.pumpAndSettle();
      expect(s().lines.first.layup, isFalse);
      await tapCourt(TransitionPlan(s()).paths[s().lines.last]!.at(.5));
      await choose('Normal pass', 'Bounce pass');
      expect(s().lines.last.bounce, isTrue);
      await tapCourt(const Offset(12, 9));
      await choose('Steady arms', 'Active arms');
      // A defender keeps working on every slide.
      expect(
        lib.plays.single.slides.every(
          (s) => s.items.any((p) => p.kind == 'Defense' && p.activeArms),
        ),
        isTrue,
      );
      // An attacker has no such choice.
      await tapCourt(const Offset(2, 7));
      expect(find.text(language.tr('Active arms')), findsNothing);
      expect(find.text(language.tr('Steady arms')), findsNothing);
    });
  }
}
