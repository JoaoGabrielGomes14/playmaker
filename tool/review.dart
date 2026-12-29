import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart' show PerspectiveCamera;
import 'package:material_ui/material_ui.dart' show MaterialApp;
import 'package:vector_math/vector_math.dart' show Vector3;
import 'package:playmaker/arena.dart';
import 'package:playmaker/floors.dart';
import 'package:playmaker/main.dart' show Playback, skin;
import 'package:playmaker/model.dart';
import 'package:playmaker/storage.dart' show Library;
import 'package:playmaker/video.dart';

// flutter build linux --debug -t tool/review.dart
// Run that bundle with an output directory, drill name and optional "film".
Play drill(String name) {
  final play = Play(name);
  final s = play.slides.first;
  void add(double x, double y, [bool defense = false]) {
    s.items.add(
      Piece(
        defense ? 'Defense' : 'Attack',
        Offset(x, y),
        key: 'p${s.items.length}',
        number: '${s.items.length + 1}',
        angle: defense ? 180 : 0,
      ),
    );
  }

  void line(String kind, int i, double x, double y, {int? to}) {
    s.lines.add(
      Line(
        kind,
        [s.items[i].pos, Offset(x, y)],
        from: 'p$i',
        to: to == null ? null : 'p$to',
      ),
    );
  }

  switch (name) {
    case 'screen':
      add(5, 9);
      add(8.13, 6.65, true);
      line('Screen', 0, 7.5, 7);
      play.slides.add(
        TransitionPlan(s).advance()
          ..lines.add(
            Line('Move', [s.items[1].pos, const Offset(8.8, 7.7)], from: 'p1'),
          )
          ..rate = 2,
      );
    case 'left':
    case 'layup':
      add(name == 'left' ? 4.5 : 10.5, 5.5);
      s.owner = 'p0';
      line('Shot', 0, 7.5, 1.575);
      s.lines.last.layup = true;
      play.slides.add(TransitionPlan(s).advance());
    case 'net':
    case 'shot':
      add(7.5, 7);
      s.owner = 'p0';
      line('Shot', 0, 7.5, 1.575);
    case 'pullup':
      add(6, 10);
      add(11, 7);
      s.owner = 'p0';
      line('Move', 1, 8.5, 5);
      line('Pass', 0, 11, 7, to: 1);
      line('Shot', 1, 7.5, 1.575);
    case 'bounce':
    case 'pass':
    case 'catch':
      add(6, 10);
      add(9, 4);
      s.owner = 'p0';
      line('Move', 1, 5, 4);
      line('Pass', 0, 9, 4, to: 1);
      s.lines.last.bounce = name == 'bounce';
    case 'handoff':
      add(7, 7);
      add(7.98, 9);
      s.owner = 'p0';
      line('Move', 1, 7.98, 5);
      line('Handoff', 0, 7.98, 9, to: 1);
    case 'paces':
      play.full = true;
      for (final (i, d) in [2.4, 5.5, 10.5, 16.0].indexed) {
        add(3.0 + 3 * i, 21);
        line('Move', i, 3.0 + 3 * i, 21 - d);
      }
      s.owner = 'p3';
      play.slides.add(
        TransitionPlan(s).advance()
          ..lines.add(
            Line(
              'Pass',
              [const Offset(12, 5), const Offset(9, 10.5)],
              from: 'p3',
              to: 'p2',
            ),
          ),
      );
    case 'walk':
    case 'sprint':
    case 'brake':
    case 'jumpstop':
      play.full = true;
      add(6, 23);
      if (name == 'jumpstop') s.owner = 'p0';
      line('Move', 0, 6, name == 'walk' ? 20.4 : 6);
      play.slides.add(
        TransitionPlan(s).advance()
          ..lines.add(
            Line('Move', [
              s.lines.first.points.last,
              s.lines.first.points.last,
            ], from: 'p0'),
          ),
      );
    case 'run':
      add(6, 12);
      s.lines.add(
        Line('Move', [
          s.items.first.pos,
          const Offset(6, 6),
          const Offset(8, 4.2),
          const Offset(11, 5),
        ], from: 'p0'),
      );
    case 'cross':
      add(7, 11);
      add(8, 7, true);
      s.owner = 'p0';
      line('Dribble', 0, 7, 3);
    case 'guard':
      add(7, 5, true);
      add(8, 7);
      s.owner = 'p1';
      s.items.first.activeArms = true;
      line('Move', 0, 7, 2);
      line('Dribble', 1, 6.6, 3);
    case 'defense':
      add(10, 6, true);
      s.items.first.activeArms = true;
      line('Move', 0, 5, 6);
    case 'crowded':
      play.full = true;
      for (int i = 0; i < 14; i++) {
        add(3.0 + i % 7 * 1.35, 13 + (i ~/ 7) * 1.24, i >= 7);
        line('Move', i, i.isEven ? 11 : 3, i < 7 ? 5 : 21);
      }
      s.owner = 'p0';
    case 'five':
      return Play.parse(
        jsonDecode(File('assets/plays.json').readAsStringSync())[1],
      )..look.floor = 'fiba';
    default:
      // The sample plays, by number.
      final plays = jsonDecode(File('assets/plays.json').readAsStringSync());
      return Play.parse(plays[int.parse(name)]);
  }
  return play;
}

/// Plays the real playback page and keeps changing the 3D style.
Future<void> _switching(String path, Play play) async {
  final library = Library(Directory('$path/library')..createSync())..read('[]');
  library.add(play);
  final sheet = GlobalKey();
  runApp(
    MaterialApp(
      theme: skin(false),
      home: RepaintBoundary(
        key: sheet,
        child: Playback(play, library, solid: true),
      ),
    ),
  );
  Future<void> wait(int ms) => Future.delayed(Duration(milliseconds: ms));
  dynamic page() {
    State? found;
    void look(Element e) {
      if (e is StatefulElement && e.widget is Playback) found = e.state;
      e.visitChildren(look);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(look);
    return found;
  }

  while (page() == null || page().arenas.length < 2) {
    await wait(50);
  }
  final p = page();
  p.clock.value = 0.0;
  p.start();
  for (int i = 0; i < 8; i++) {
    await wait(330);
    final from = p.style as String, before = p.length * p.clock.value;
    final watch = Stopwatch()..start();
    p.restyle(from.isEmpty ? Look.cinema : '');
    final after = p.length * p.clock.value;
    await WidgetsBinding.instance.endOfFrame;
    final running = p.clock.isAnimating as bool;
    final saved = (Library(
      Directory('$path/library'),
    )..read('[]')).plays.single;
    stdout.writeln(
      'Switch to "${p.style}" at ${before.toStringAsFixed(0)} ms, now '
      '${after.toStringAsFixed(0)} ms, first frame after '
      '${watch.elapsedMilliseconds} ms, running $running, saved '
      '"${saved.look.style}", seat ${p.view.name}',
    );
    await wait(40);
    final box =
        sheet.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final im = await box.toImage();
    File('$path/switch-$i.png').writeAsBytesSync(
      (await im.toByteData(format: ImageByteFormat.png))!.buffer.asUint8List(),
    );
  }
  exit(0);
}

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final path = args.first, name = args[1], play = drill(name);
    play.look.uniforms = args.contains('uniform');
    play.look.fans = args.contains('fans');
    for (final floor in [Floors.wood, Floors.fiba]) {
      if (args.contains(floor)) play.look.floor = floor;
    }
    if (args.contains('cinema')) play.look.style = Look.cinema;
    if (args.contains('switch')) return await _switching(path, play);
    if (args.last == 'matrix') {
      for (final uniform in [false, true]) {
        for (final fans in [false, true]) {
          play.look
            ..uniforms = uniform
            ..fans = fans;
          final a = await Arena.open(play, dark: false, film: true);
          for (final (i, seat) in Seat.all(play.full).indexed) {
            // Every seat with every look, each at another moment.
            for (final j in [(i + (uniform ? 2 : 0) + (fans ? 1 : 0)) % 4]) {
              final r = PictureRecorder();
              a.paint(
                Canvas(r),
                const Size(720, 405),
                a.acting.total * (j + .6) / 4,
                seat.angles(play.full),
                pixelRatio: 1,
              );
              final p = r.endRecording(), im = await p.toImage(720, 405);
              File(
                '$path/$name-${uniform ? 1 : 0}${fans ? 1 : 0}-$i$j.png',
              ).writeAsBytesSync(
                (await im.toByteData(
                  format: ImageByteFormat.png,
                ))!.buffer.asUint8List(),
              );
              im.dispose();
              p.dispose();
            }
          }
          a.dispose();
        }
      }
      exit(0);
    }
    if (args.length > 2 &&
        ![
          'uniform',
          'fans',
          'still',
          'cinema',
          'match',
          'wide',
        ].contains(args.last)) {
      final scenes = args.last == '2d'
          ? Diagram(play)
          : Stadium(play, Seat.all(play.full)[7]);
      final file = await film(scenes, (_) => true);
      await file.copy('$path/$name-${args.last}.mp4');
      scenes.dispose();
      exit(0);
    }
    final arena = await Arena.open(play, dark: false, film: true);
    if (args.contains('wide')) {
      // The whole picture, as the app shows it.
      for (final seat in play.full ? [4, 7] : [6, 7, 3]) {
        for (int j = 0; j < 4; j++) {
          final r = PictureRecorder();
          arena.paint(
            Canvas(r),
            const Size(1280, 720),
            arena.acting.total * (j + .55) / 4,
            Seat.all(play.full)[seat].angles(play.full),
            pixelRatio: 1,
          );
          final p = r.endRecording(), im = await p.toImage(1280, 720);
          File('$path/wide-$seat$j.png').writeAsBytesSync(
            (await im.toByteData(
              format: ImageByteFormat.png,
            ))!.buffer.asUint8List(),
          );
          im.dispose();
          p.dispose();
        }
      }
      exit(0);
    }
    if (args.contains('match')) {
      // Upright and high behind the shooter, like the reference videos.
      final shooter = arena.acting.actors[name == 'pullup' ? 1 : 0];
      final transfer = arena.acting.movie.plans.first.transfers.last;
      final from = transfer.start * 2.4 - 1.6;
      for (int i = 0; i < 18; i++) {
        final t = max(0.0, from) + i / 6, at = shooter.place(t);
        final target = Vector3(at.dx, 1.3, at.dy - 1);
        final r = PictureRecorder();
        arena.paint(
          Canvas(r),
          const Size(360, 640),
          t,
          (0, .6),
          pixelRatio: 1,
          lens: PerspectiveCamera(
            position: target + Vector3(-1.6, 4.1, 7.4),
            target: target,
            fovRadiansY: .82,
            fovNear: .1,
            fovFar: 100,
          ),
        );
        final p = r.endRecording(), im = await p.toImage(360, 640);
        File(
          '$path/match-${i.toString().padLeft(2, '0')}.png',
        ).writeAsBytesSync(
          (await im.toByteData(
            format: ImageByteFormat.png,
          ))!.buffer.asUint8List(),
        );
        im.dispose();
        p.dispose();
      }
      exit(0);
    }
    final acting = arena.acting,
        a = name == "catch" || name == "pullup"
            ? acting.actors.last
            : acting.actors.first;
    final start = switch (name) {
      'screen' => 1.96,
      'net' => 2.27,
      'cross' => .48,
      'jumpstop' || 'brake' => 2.03,
      'walk' || 'sprint' || 'run' => .79,
      'defense' => .32,
      'handoff' => .8,
      'bounce' => .864,
      'pass' => .464,
      'catch' => acting.movie.plans.first.transfers.first.end * 2.4 - .4,
      'layup' || 'left' => 1.29,
      'shot' ||
      'pullup' => acting.movie.plans.first.transfers.last.start * 2.4 - .4,
      _ => .0,
    };
    for (final (j, turn)
        in (name == 'net'
                ? [2.67, 1.58]
                : name == 'defense' || name == 'guard'
                ? [3.13, 1.98]
                : name == 'handoff'
                ? [.18, 2.85]
                : name == 'bounce'
                ? [1.44, -1.34]
                : name == 'screen'
                ? [.18, 2.12]
                : name == 'catch'
                ? [2.78, 1.3]
                : [-.45, 1.58])
            .indexed) {
      for (int i = 0; i < 9; i++) {
        final t =
                start +
                i *
                    (name == 'net'
                        ? .05
                        : name == 'run'
                        ? .079
                        : name == 'layup' || name == 'left'
                        ? .125
                        : .1),
            at = a.place(t);
        final target = name == 'net'
            ? Vector3(7.5, 3, 1.575)
            : name == 'handoff'
            ? Vector3(7.49, 1.08, 7)
            : name == 'bounce'
            ? Vector3(6.6, 1, 7)
            : Vector3(at.dx, 1.23, at.dy);
        final range = name == 'net'
            ? 2.65
            : name == 'bounce'
            ? 15.5
            : 4.6;
        final r = PictureRecorder();
        arena.paint(
          Canvas(r),
          const Size(320, 400),
          t,
          (turn, .15),
          pixelRatio: 1,
          lens: PerspectiveCamera(
            position:
                target + Vector3(sin(turn) * range, .69, -cos(turn) * range),
            target: target,
            fovRadiansY: .58,
            fovNear: .1,
            fovFar: 100,
          ),
        );
        final picture = r.endRecording();
        final image = await picture.toImage(320, 400);
        final data = await image.toByteData(format: ImageByteFormat.png);
        File(
          '$path/$name-$j$i.png',
        ).writeAsBytesSync(data!.buffer.asUint8List());
        image.dispose();
        picture.dispose();
      }
    }
    arena.dispose();
    exit(0);
  } catch (e, s) {
    stderr.writeln('$e\n$s');
    exit(1);
  }
}
