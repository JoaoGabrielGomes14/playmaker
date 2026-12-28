import 'dart:convert';
import 'dart:ui' show FrameTiming, FramePhase;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:playmaker/arena.dart';
import 'package:playmaker/main.dart' show ArenaView, StudyLens;
import 'package:playmaker/studio.dart';
import 'package:playmaker/lessons.dart';
import 'package:playmaker/model.dart';

void main() => runApp(const _Bench());

class _Bench extends StatefulWidget {
  const _Bench();
  @override
  State<_Bench> createState() => _BenchState();
}

class _BenchState extends State<_Bench> with SingleTickerProviderStateMixin {
  late final clock = AnimationController(vsync: this);
  Arena? arena;
  Studio? studio;
  final times = <FrameTiming>[];
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addTimingsCallback(times.addAll);
    measure();
  }

  Future<void> measure() async {
    const footwork = bool.fromEnvironment('FOOTWORK');
    for (final second in [false, true]) {
      final String mode;
      if (footwork) {
        final lens = Orbit(defender: true);
        if (second) lens.preset('Feet');
        mode = second ? 'feet' : 'body';
        final scene = Studio(
          curriculum().singleWhere((m) => m.name == 'Dream Shake'),
          lens,
        );
        await scene.prepare(live: true);
        final previous = studio;
        setState(() => studio = scene);
        clock.repeat(
          period: Duration(milliseconds: (scene.seconds * 1000).round()),
        );
        await WidgetsBinding.instance.endOfFrame;
        previous?.dispose();
      } else {
        mode = 'fans=$second';
        final data = jsonDecode(
          await rootBundle.loadString('assets/plays.json'),
        );
        final play = Play.parse(data[1]);
        play.look
          ..uniforms = true
          ..fans = second
          ..floor = 'fiba';
        final scene = await Arena.open(play, dark: false);
        final previous = arena;
        setState(() => arena = scene);
        clock.repeat(
          period: Duration(milliseconds: (scene.acting.total * 1000).round()),
        );
        await WidgetsBinding.instance.endOfFrame;
        previous?.dispose();
      }
      await Future<void>.delayed(const Duration(seconds: 3));
      times.clear();
      await Future<void>.delayed(const Duration(seconds: 12));
      final duration =
          times.last.timestampInMicroseconds(FramePhase.vsyncStart) -
          times.first.timestampInMicroseconds(FramePhase.vsyncStart);
      String stats(Duration Function(FrameTiming) read) {
        final sorted = times.map((f) => read(f).inMicroseconds).toList()
          ..sort();
        return [
          for (final p in [.5, .95]) sorted[(sorted.length * p).floor()] / 1000,
        ].join('/');
      }

      debugPrint(
        'PlaymakerBench $mode frames=${times.length} fps=${(times.length - 1) * 1000000 / duration} build=${stats((f) => f.buildDuration)} raster=${stats((f) => f.rasterDuration)}',
      );
    }
    clock.stop();
  }

  @override
  Widget build(BuildContext context) => studio != null
      ? CustomPaint(painter: StudyLens(studio!, clock, 2))
      : arena == null
      ? const SizedBox()
      : ArenaView(arena!, clock, Seat.all(false)[7]);
}
