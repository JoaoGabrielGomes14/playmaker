import 'dart:convert';
import 'dart:ui' show FrameTiming, FramePhase;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:playmaker/arena.dart';
import 'package:playmaker/main.dart' show ArenaView;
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
  final times = <FrameTiming>[];
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addTimingsCallback(times.addAll);
    measure();
  }

  Future<void> measure() async {
    final data = jsonDecode(await rootBundle.loadString('assets/plays.json'));
    final play = Play.parse(data[1]);
    for (final (style, crowd, level) in [
      ('', false, 0),
      ('', true, 0),
      for (int i = 0; i < 4; i++) (Look.cinema, true, i),
      (Look.cinema, false, 0),
    ]) {
      play.look
        ..style = style
        ..uniforms = true
        ..fans = crowd
        ..floor = 'fiba';
      final scene = await Arena.open(play, dark: false);
      if (scene is Cinema) {
        for (int i = 0; i < level; i++) {
          scene.simplify();
        }
      }
      final previous = arena;
      setState(() => arena = scene);
      clock.repeat(
        period: Duration(milliseconds: (scene.acting.total * 1000).round()),
      );
      await WidgetsBinding.instance.endOfFrame;
      previous?.dispose();
      await Future<void>.delayed(const Duration(seconds: 3));
      times.clear();
      await Future<void>.delayed(const Duration(seconds: 6));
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
        'PlaymakerBench style=${style.isEmpty ? 'classic' : style} fans=$crowd level=$level to ${scene is Cinema ? scene.simplified : 0} frames=${times.length} fps=${(times.length - 1) * 1000000 / duration} build=${stats((f) => f.buildDuration)} raster=${stats((f) => f.rasterDuration)}',
      );
    }
    clock.stop();
  }

  @override
  Widget build(BuildContext context) => arena == null
      ? const SizedBox()
      : ArenaView(arena!, clock, Seat.all(false)[7]);
}
