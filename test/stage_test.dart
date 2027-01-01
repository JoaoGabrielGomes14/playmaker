import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/storage.dart';

import 'fonts.dart';

void main() {
  setUpAll(loadFonts);
  for (final size in const [
    Size(320, 640),
    Size(393, 873),
    Size(873, 393),
    Size(1280, 800),
  ]) {
    testWidgets('a play is presented step by step at $size', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final dir = Directory.systemTemp.createTempSync('stage');
      addTearDown(() => dir.deleteSync(recursive: true));
      final play = Play.decode(
        File('plays/01-backdoor.playmaker').readAsStringSync(),
      );
      final lib = Library(dir)..read('[]');
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) => Row(
              children: [
                for (final staged in [true, false])
                  Expanded(
                    child: TextButton(
                      onPressed: () => showMovie(c, play, lib, staged: staged),
                      child: Text('$staged'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      Future<void> open(bool staged) async {
        await t.tap(find.text('$staged'));
        await t.pump();
        await t.pump(const Duration(seconds: 1));
      }

      await open(true);
      Finder tip(String s) => find.byTooltip(s);
      Finder count(int i) => find.textContaining(RegExp('^$i/'));
      // The coach says when it begins.
      expect(count(1), findsOneWidget);
      expect(tip('Play'), findsOneWidget);
      await t.tap(tip('Next step'));
      await t.pump();
      expect(tip('Pause'), findsOneWidget);
      await t.pump(const Duration(seconds: 30));
      await t.pump();
      // It waits at the end of the step.
      expect(tip('Play'), findsOneWidget);
      expect(count(1), findsOneWidget);
      // A clicker goes on.
      await t.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(count(2), findsOneWidget);
      await t.pump(const Duration(seconds: 30));
      expect(count(2), findsOneWidget);
      // Back where the first step ended.
      await t.sendKeyEvent(LogicalKeyboardKey.pageUp);
      await t.pump();
      expect(count(1), findsOneWidget);

      // Lines on top, undone and cleared.
      await t.tap(tip('Draw on the picture'));
      await t.pump();
      expect(t.takeException(), isNull);
      final area = t.getCenter(find.byType(InkLayer));
      final ink = t.widget<InkLayer>(find.byType(InkLayer)).ink;
      for (final d in const [Offset(40, 20), Offset(-30, 25)]) {
        await t.dragFrom(area, d);
        await t.pump();
      }
      expect(ink.strokes, hasLength(2));
      expect(t.takeException(), isNull);
      await t.tap(tip('Undo'));
      await t.pump();
      expect(ink.strokes, hasLength(1));
      await t.tap(tip('Clear the drawing'));
      await t.pump();
      expect(ink.strokes, isEmpty);

      // Opened to present, it closes. From a playback, it goes back to that.
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(Playback), findsNothing);
      await open(false);
      for (final leave in [
        () => t.sendKeyEvent(LogicalKeyboardKey.escape),
        () => t.sendKeyEvent(LogicalKeyboardKey.f11),
        () => t.binding.handlePopRoute(),
      ]) {
        await t.sendKeyEvent(LogicalKeyboardKey.f11);
        await t.pump();
        expect(tip('Leave full screen'), findsOneWidget);
        await leave();
        await t.pump();
        await t.pump(const Duration(seconds: 1));
        expect(tip('Leave full screen'), findsNothing);
        expect(tip('Present'), findsOneWidget);
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
