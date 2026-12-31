import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/court.dart';
import 'package:playmaker/drills.dart';
import 'package:playmaker/footwork.dart';
import 'package:playmaker/handling.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/plan.dart';
import 'package:playmaker/skills.dart';
import 'package:playmaker/storage.dart';
import 'fonts.dart';

/// One thing in [data], changed the way damage or another program might.
Object? harm(Object? data, Random r) {
  final spots = <(dynamic, Object)>[];
  void walk(Object? v) {
    if (v is Map) {
      for (final k in v.keys) {
        spots.add((v, k as Object));
        walk(v[k]);
      }
    } else if (v is List) {
      for (int i = 0; i < v.length; i++) {
        spots.add((v, i));
        walk(v[i]);
      }
    }
  }

  walk(data);
  final (at, key) = spots[r.nextInt(spots.length)];
  switch (r.nextInt(10)) {
    case 0:
      at is Map ? at.remove(key) : (at as List).removeAt(key as int);
    case 1:
      at[key] = null;
    case 2:
      at[key] = 'odd';
    case 3:
      at[key] = -1;
    case 4:
      at[key] = 1e308;
    case 5:
      at[key] = <Object?>[];
    case 6:
      at[key] = <String, Object?>{};
    case 7:
      at[key] = 999999;
    case 8:
      at[key] = '';
    case 9:
      at[key] = 0;
  }
  return data;
}

/// Another number tries other damage.
const seedling = int.fromEnvironment('SEED', defaultValue: 7);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  final seed = File('assets/plays.json').readAsStringSync();

  test('a damaged play is refused or can be drawn, moved and saved', () {
    final r = Random(seedling);
    final whole = jsonDecode(seed) as List;
    int refused = 0, opened = 0;
    final wrong = <String, String>{};
    for (int i = 0; i < 4000; i++) {
      final text = jsonEncode(whole[i % whole.length]);
      final data = harm(jsonDecode(text), r);
      final Play play;
      try {
        play = Play.parse(data as Map<String, dynamic>);
      } catch (_) {
        refused++;
        continue;
      }
      opened++;
      final said = jsonEncode(data);
      try {
        final movie = Movie(play);
        expect(movie.total.isFinite, isTrue);
        for (final t in const [0.0, .4, 1.0]) {
          final recorder = ui.PictureRecorder();
          final (i, now) = movie.sample(movie.total * t);
          Board(
            play,
            movie.plans[i],
            time: now,
            playing: true,
          ).paint(ui.Canvas(recorder), const Size(640, 480));
          recorder.endRecording().dispose();
        }
        Play.parse(jsonDecode(jsonEncode(play)));
      } catch (e, s) {
        final at = '$s'
            .split('\n')
            .where((l) => l.contains('playmaker/'))
            .take(3);
        wrong['$e ${at.join(' < ')}'] = said;
      }
    }
    expect(wrong.keys, isEmpty);
    expect(opened, greaterThan(500));
    expect(refused, greaterThan(100));
  });

  test('damaged moves, movements and practices are refused or saved', () {
    final r = Random(seedling);
    final sources = <(String, Object Function(String))>[
      for (final m in footworkLessons().take(6))
        (jsonEncode(m), Exercise.decode),
      for (final m in starters()) (jsonEncode(m), Routine.decode),
      for (final p in patterns()) (jsonEncode(p), Plan.decode),
    ];
    int opened = 0;
    final wrong = <String, String>{};
    for (int i = 0; i < 6000; i++) {
      final (text, read) = sources[i % sources.length];
      final said = jsonEncode(harm(jsonDecode(text), r));
      final Object work;
      try {
        work = read(said);
      } catch (_) {
        continue;
      }
      opened++;
      try {
        read(jsonEncode(work));
        if (work is Routine && work.parts.isNotEmpty)
          expect(Motion(work).total.isFinite, isTrue);
        if (work is Plan) work.rounds;
      } catch (e, s) {
        final at = '$s'
            .split('\n')
            .where((l) => l.contains('playmaker/'))
            .take(3);
        wrong['$e ${at.join(' < ')}'] = said;
      }
    }
    expect(wrong.keys, isEmpty);
    expect(opened, greaterThan(500));
  });

  testWidgets('a play of 150 crowded slides opens and plays', (t) async {
    t.view
      ..physicalSize = const Size(1280, 800)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final dir = Directory.systemTemp.createTempSync('huge');
    addTearDown(() => dir.deleteSync(recursive: true));
    final lib = Library(dir)..read('[]');
    final one = Play.parse(
      (jsonDecode(seed) as List)[1] as Map<String, dynamic>,
    );
    final data = jsonDecode(jsonEncode(one)) as Map<String, dynamic>;
    final slides = data['slides'] as List;
    data['slides'] = [
      for (int i = 0; i < 150; i++)
        jsonDecode(jsonEncode(slides[i % slides.length])),
    ];
    data['name'] = 'Long ' * 60;
    final play = Play.parse(data);
    for (final s in play.slides) {
      for (int k = 0; k < 40; k++)
        s.items.add(Piece('Cone', Offset(1.0 + k % 13, 1.0 + k % 11)));
      s.description = 'A long note. ' * 200;
    }
    lib.add(play);
    final watch = Stopwatch()..start();
    await t.pumpWidget(MaterialApp(home: Editor(play, lib)));
    await t.pump(const Duration(milliseconds: 300));
    expect(t.takeException(), isNull);
    await t.pumpWidget(MaterialApp(home: Playback(play, lib)));
    for (int i = 0; i < 20; i++)
      await t.pump(const Duration(milliseconds: 100));
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    expect(watch.elapsed.inSeconds, lessThan(20));
  });
}
