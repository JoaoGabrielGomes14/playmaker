// Alternate AOT entry point. Use only a disposable AVD or isolated XDG dirs.
// Linux: pass the output directory, optionally followed by soak seconds.
// Android: output goes under external files/measure. See tool/measure.sh.
import 'dart:async';
import 'dart:convert';
import 'dart:developer' show Timeline;
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:playmaker/arena.dart';
import 'package:playmaker/court.dart';
import 'package:playmaker/court_side.dart';
import 'package:playmaker/drills.dart';
import 'package:playmaker/main.dart' as app;
import 'package:playmaker/model.dart';
import 'package:playmaker/skills.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/studio.dart';
import 'package:playmaker/video.dart';

final boundary = GlobalKey();
late Directory output;
late Library library;
final results = <String, Object>{};
final binding = WidgetsBinding.instance;
final timings = <ui.FrameTiming>[];
void record(String key, Object value) {
  results[key] = value;
  print('PM $key $value');
}

Future<void> main(List<String> args) async {
  final start = DateTime.now().microsecondsSinceEpoch;
  WidgetsFlutterBinding.ensureInitialized();
  if (!kReleaseMode) throw StateError('Use --release');
  try {
    binding.addTimingsCallback(timings.addAll);
    final folder = await getTemporaryDirectory();
    library = Library(await folder.createTemp('measure-'));
    final seeds = await rootBundle.loadString('assets/plays.json');
    library.read(seeds);
    final sw = Stopwatch()..start();
    library.read(seeds);
    record('library.us', sw.elapsedMicroseconds);
    runApp(RepaintBoundary(key: boundary, child: app.Playmaker(library)));
    await binding.waitUntilFirstFrameRasterized;
    record('firstRaster.epochUs', DateTime.now().microsecondsSinceEpoch);
    record('mainToRaster.us', DateTime.now().microsecondsSinceEpoch - start);
    output = Directory(
      Platform.isAndroid
          ? '${(await getExternalStorageDirectory())!.path}/measure'
          : args.first,
    )..createSync(recursive: true);
    await pause(500);
    record('idle.rss', ProcessInfo.currentRss);
    await screenshot('library');
    final p = library.plays.singleWhere((p) => p.name == 'Spain Pick & Roll');
    if (p.slides.first.items.length != 10)
      throw StateError('Unexpected roster');
    final screen = ValueNotifier<Widget>(app.Editor(p, library));
    sw.reset();
    runApp(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: app.skin(false),
          home: ValueListenableBuilder<Widget>(
            valueListenable: screen,
            builder: (_, w, _) => w,
          ),
        ),
      ),
    );
    await binding.endOfFrame;
    record('editor.us', sw.elapsedMicroseconds);
    await pause(500);
    record('editor.rss', ProcessInfo.currentRss);
    await screenshot('editor');
    p.look
      ..fans = true
      ..uniforms = true
      ..floor = 'fiba';
    void sample(String name, void Function() fn) {
      final values = <int>[];
      for (int i = 0; i < 41; i++) {
        sw.reset();
        fn();
        values.add(sw.elapsedMicroseconds);
      }
      record(name, stats(values));
    }

    sample('save.us', () => library.save(p, touch: false));
    final saved = library.file('${p.id}.json');
    record('saved.bytes', saved.lengthSync());
    sample('read.us', () => Play.decode(saved.readAsStringSync()));
    sample('share.us', () => Library.bundle([p]));
    final move = footworkLessons()[4];
    final routine = starters().first;
    library.moves.save(move);
    library.movements.save(routine);
    record('move.bytes', library.file('footwork/${move.id}.move').lengthSync());
    record(
      'routine.bytes',
      library.file('handling/${routine.id}.routine').lengthSync(),
    );
    final clock = AnimationController(vsync: const _Ticker());
    final movie = Movie(p), stage = p.slides.first, piece = stage.items.first;
    final at = piece.pos;
    for (final edit in [true, false]) {
      final plan = TransitionPlan(stage);
      screen.value = Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(painter: Floor(p.look, p.full, false, false)),
          ),
          CustomPaint(
            painter: Board(
              p,
              plan,
              playing: !edit,
              selection: edit ? piece : null,
              repaint: clock,
              live: () {
                if (edit) {
                  piece.pos = at + Offset(clock.value, 0);
                  return (TransitionPlan(stage), 0.0);
                }
                final (i, now) = movie.sample(movie.total * clock.value);
                return (movie.plans[i], now);
              },
            ),
          ),
        ],
      );
      await frames(edit ? 'drag' : '2d', clock, movie.total / 1000);
      piece.pos = at;
    }
    final seconds = args.length > 1
        ? int.parse(args[1])
        : const int.fromEnvironment('SOAK');
    final soak = Stopwatch()..start();
    int cycle = 0;
    do {
      for (final section in ['play', 'feet', 'ball']) {
        Arena? other;
        Closeup? close;
        for (final (name, style) in app.styles) {
          final key = '$section.$name';
          sw.reset();
          Arena arena;
          if (section == 'play') {
            arena = await Arena.open(p, dark: false, style: style);
            record('$key.open.us', sw.elapsedMicroseconds);
            await arena.rehearse();
            screen.value = app.ArenaView(arena, clock, Seat.all(false)[7]);
          } else {
            if (close == null) {
              final v = Orbit(defender: true);
              close = section == 'feet'
                  ? Studio(move, v)
                  : Courtside(routine, view: v);
              await close.prepare(live: true);
            } else {
              await close.warm();
              close.view.style = style;
            }
            if (!close.ready(style)) throw StateError(key);
            record('$key.open.us', sw.elapsedMicroseconds);
            arena = close.arena(close.view);
            screen.value = app.CloseupView(close, clock);
          }
          await binding.endOfFrame;
          record('$key.ready.us', sw.elapsedMicroseconds);
          await frames(
            key,
            clock,
            close?.length ?? arena.acting.total,
            soak: seconds > 0,
          );
          if (close == null) {
            if (other == null) {
              other = arena;
            } else {
              screen.value = const SizedBox();
              await binding.endOfFrame;
              arena.dispose();
            }
          }
        }
        screen.value = const SizedBox();
        await binding.endOfFrame;
        close?.dispose();
        other?.dispose();
      }
      record('cycle${cycle++}', [
        soak.elapsed.inSeconds,
        ProcessInfo.currentRss,
      ]);
    } while (soak.elapsed.inSeconds < seconds);
    clock.dispose();
    if (seconds == 0) await references(p);
    record('peak.rss', ProcessInfo.maxRss);
    File(
      '${output.path}/metrics.json',
    ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(results));
    library.directory.deleteSync(recursive: true);
    print('PM complete');
    exit(0);
  } catch (e, s) {
    print('PM failure: $e $s');
    exit(1);
  }
}

class _Ticker implements TickerProvider {
  const _Ticker();
  @override
  Ticker createTicker(TickerCallback onTick) => Ticker(onTick);
}

Future<void> pause(int ms) => Future.delayed(Duration(milliseconds: ms));
List<int> stats(List<int> a) {
  a.sort();
  return [a[a.length ~/ 2], a[(a.length * .95).floor()], a.last];
}

Future<void> frames(
  String key,
  AnimationController clock,
  double length, {
  bool soak = false,
}) async {
  clock.repeat(period: Duration(microseconds: (length * 1e6).round()));
  await pause(800);
  timings.clear();
  final start = Timeline.now;
  await pause(soak ? 8000 : 2400);
  final end = Timeline.now;
  clock.stop();
  await pause(1100); // Flutter batches timing callbacks in release.
  final sample = timings.where((f) {
    final t = f.timestampInMicroseconds(ui.FramePhase.buildStart);
    return t >= start && t < end;
  }).toList();
  record('$key.frames', sample.length);
  record(
    '$key.build.us',
    stats([for (final f in sample) f.buildDuration.inMicroseconds]),
  );
  record(
    '$key.raster.us',
    stats([for (final f in sample) f.rasterDuration.inMicroseconds]),
  );
  record('$key.rss', ProcessInfo.currentRss);
  clock.reset();
}

Future<void> screenshot(String name) async {
  final r =
      boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await save(
    name,
    await r.toImage(
      pixelRatio: View.of(boundary.currentContext!).devicePixelRatio,
    ),
  );
}

Future<void> save(String name, ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  await File(
    '${output.path}/$name.png',
  ).writeAsBytes(data!.buffer.asUint8List());
  image.dispose();
}

Future<void> references(Play p) async {
  for (final (name, style) in app.styles) {
    final arena = await Arena.open(p, dark: false, style: style, film: true);
    for (final i in [0, 4, 7]) {
      for (final t in [.24, .25, .26]) {
        final recorder = ui.PictureRecorder();
        arena.paint(
          Canvas(recorder),
          const Size(1280, 720),
          arena.acting.total * t,
          Seat.all(false)[i].angles(false),
          pixelRatio: 1,
        );
        final picture = recorder.endRecording();
        await save('$name-$i-$t', await picture.toImage(1280, 720));
        picture.dispose();
      }
    }
    arena.dispose();
    for (final close in <Closeup>[
      Studio(footworkLessons()[4], Orbit(style: style, defender: true)),
      Courtside(starters().first, view: Orbit(style: style)),
    ]) {
      await close.prepare();
      for (final angle in ['Front', 'Feet']) {
        close.view.preset(angle);
        await save(
          '${close is Studio ? 'move' : 'routine'}-$name-$angle',
          await close.draw(.46, 1280, 720),
        );
      }
      close.dispose();
    }
  }
  // Fixed playback rate for all revisions. Export the entire timeline.
  p.rate = 3;
  for (final (name, scene) in <(String, Scenes)>[
    ('2d', Diagram(p)),
    for (final (name, style) in app.styles)
      (name, Stadium(p, Seat.all(false)[4], style)),
  ]) {
    final sw = Stopwatch()..start();
    final video = await film(scene, (_) => true);
    record('$name.mp4.us', sw.elapsedMicroseconds);
    await video.copy('${output.path}/$name.mp4');
    await video.delete();
    scene.dispose();
  }
}
