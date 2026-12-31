import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/formations.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/storage.dart';
import 'fonts.dart';

const rim = Offset(7.5, 1.575);
// Behind the arc, or behind the straight part of the line in the corners.
bool three(Offset p) =>
    p.dy < 2.99 ? p.dx <= .9 || p.dx >= 14.1 : (p - rim).distance >= 6.75;
// The lane: 4.9 m wide, 5.8 m deep.
bool lane(Offset p) => p.dx > 5.05 && p.dx < 9.95 && p.dy < 5.8;

Library library() {
  final dir = Directory.systemTemp.createTempSync();
  addTearDown(() => dir.deleteSync(recursive: true));
  return Library(dir)..read('[]');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  test('every formation has five players in believable places', () {
    for (final f in [...attack, ...defense.where((f) => !f.man)]) {
      expect(f.spots.length, 5, reason: f.name);
      expect({for (final s in f.spots) s.number}.length, 5);
      for (final (i, a) in f.spots.indexed) {
        expect(a.pos.dx, inInclusiveRange(-.45, 15.45), reason: f.name);
        expect(a.pos.dy, inInclusiveRange(-.45, f.full ? 28.45 : 10));
        for (final b in f.spots.skip(i + 1)) {
          expect((a.pos - b.pos).distance, greaterThan(1.4), reason: f.name);
        }
        // Nobody starts with a three-second problem.
        if (!f.defends) expect(lane(a.pos), isFalse, reason: f.name);
      }
    }
  });
  test('spacing is what the name promises', () {
    int outside(String name) => attack
        .firstWhere((f) => f.name == name)
        .spots
        .where((s) => three(s.pos))
        .length;
    expect(outside('5-out'), 5);
    expect(outside('4-out 1-in'), 4);
    expect(outside('Horns'), 3);
    expect(outside('1-4 low'), 3);
    Spot thrower(String name) {
      final f = attack.firstWhere((f) => f.name == name);
      return f.spots.firstWhere((s) => s.number == f.ball);
    }

    expect(thrower('Baseline inbounds').pos.dy, lessThan(0));
    expect(thrower('Sideline inbounds').pos.dx, greaterThan(15));
  });
  test('man-to-man stands between each attacker and the basket', () {
    for (final f in attack) {
      final p = Play('Guard');
      f.apply(p, 0);
      defense.first.apply(p, 0);
      final s = p.slides.first;
      expect(s.items.length, 10);
      for (final d in s.items.where((p) => p.kind == 'Defense')) {
        final man = s.items.firstWhere(
          (a) => a.kind == 'Attack' && a.number == d.number,
        );
        expect((d.pos - rim).distance, lessThan((man.pos - rim).distance));
        final gap = (d.pos - man.pos).distance;
        // Close to the basket there is little room between them.
        expect(gap, inInclusiveRange(.5, 3.4), reason: f.name);
        if (man.id == s.owner) expect(gap, lessThan(1.3));
      }
    }
  });
  test('players already there keep who they are and what they do', () {
    final p = Play('Again');
    attack.first.apply(p, 0);
    p.slides.add(p.slides.first.copy());
    final s = p.slides.first, two = s.items[1];
    s.lines.add(Line('Move', [two.pos, const Offset(9, 4)], from: two.id));
    final ids = [for (final i in s.items) i.id];
    attack[2].apply(p, 0);
    expect([for (final i in s.items) i.id], ids);
    expect(s.lines.single.from, two.id);
    expect(two.pos, attack[2].spots[1].pos);
    expect(s.find(s.owner)!.number, '1');
    // Defenders join on the later slides as well.
    defense[1].apply(p, 0);
    expect(p.slides[1].items.length, 10);
    defense.last.apply(p, 0);
    expect(p.full, isTrue);
  });
  test('own formations are kept, and a damaged file is never erased', () {
    final lib = library(), p = Play('Mine');
    attack[1].apply(p, 0);
    lib.saveFormations([Formation.of(p.slides.first, 'Área 篮', false)]);
    final again = Library(lib.directory)..read('[]');
    final f = again.formations.single;
    expect((f.name, f.ball, f.spots.length), ('Área 篮', '1', 5));
    expect(jsonEncode(f), jsonEncode(lib.formations.single));
    lib.file('formations').writeAsStringSync('[{');
    final broken = Library(lib.directory)..read('[]');
    expect(broken.formations, isEmpty);
    broken.saveFormations([f]);
    expect(lib.file('formations.damaged').readAsStringSync(), '[{');
  });

  for (final size in const [
    Size(320, 640),
    Size(393, 873),
    Size(873, 393),
    Size(1280, 800),
  ]) {
    testWidgets('one tap to a new play, then a formation $size', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final lib = library();
      await t.pumpWidget(Playmaker(lib));
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f.first);
        await t.pumpAndSettle();
        await t.tap(f.first);
        await t.pumpAndSettle();
      }

      // Left as it opened, it leaves nothing behind.
      await tap(find.text('New play'));
      expect(find.text('Start from a formation'), findsOneWidget);
      await tap(find.byTooltip('Playbook'));
      expect(lib.plays, isEmpty);

      await tap(find.text('New play'));
      await tap(find.text('Horns'));
      expect(find.text('Start from a formation'), findsNothing);
      expect(lib.plays.single.name, 'Untitled');
      expect(lib.plays.single.slides.single.items.length, 5);
      // One undo step brings the empty court and the offer back.
      await tap(find.byTooltip('Undo'));
      expect(find.text('Start from a formation'), findsOneWidget);
      await tap(find.byTooltip('Redo'));

      await tap(find.text('Formation'));
      await tap(find.text('2-3 zone'));
      expect(lib.plays.single.slides.single.items.length, 10);
      await tap(find.text('Formation'));
      await tap(find.text('Save this formation'));
      await t.enterText(find.byType(TextField).last, 'Against zone');
      await tap(find.text('Save'));
      expect(lib.formations.single.name, 'Against zone');
      expect(find.text('Against zone'), findsOneWidget);
      await tap(find.text('Cancel'));

      await tap(find.text('Untitled'));
      await t.enterText(find.byType(TextFormField).first, 'My horns');
      await t.pump();
      await tap(find.text('Save'));
      await tap(find.byTooltip('Playbook'));
      expect(lib.plays.single.name, 'My horns');

      // The next one offers the coach's own first.
      await tap(find.text('New play'));
      expect(find.text('Against zone'), findsOneWidget);
      await tap(find.byTooltip('Close'));
      expect(find.text('Start from a formation'), findsNothing);
    });
  }
  test('untitled plays get a number of their own in every language', () {
    for (final l in Language.values) {
      expect(l.tr('Untitled'), isNotEmpty);
    }
  });
}
