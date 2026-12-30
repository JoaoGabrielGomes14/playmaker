import 'dart:convert';
import 'dart:io';
import 'dart:ui' show FrameTiming, FramePhase;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:playmaker/arena.dart';
import 'package:playmaker/main.dart' show ArenaView, CloseupView;
import 'package:playmaker/studio.dart';
import 'package:playmaker/drills.dart';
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
    final data = jsonDecode(await rootBundle.loadString('assets/plays.json'));
    final play = Play.parse(data[1]);
    const section = String.fromEnvironment('SECTION', defaultValue: 'plays');
    for (final (style, second, level) in [
      ('', false, 0),
      ('', true, 0),
      for (int i = 0; i < (section == 'plays' ? 4 : 1); i++)
        (Look.cinema, true, i),
      (Look.cinema, false, 0),
    ]) {
      final String mode;
      if (section == 'plays') {
        mode = 'fans=$second';
        play.look
          ..style = style
          ..uniforms = true
          ..fans = second
          ..floor = 'fiba';
        final ready = await Arena.open(play, dark: false);
        if (ready is Cinema) {
          for (int i = 0; i < level; i++) {
            ready.simplify();
          }
        }
        final previous = arena;
        setState(() => arena = ready);
        clock.repeat(
          period: Duration(milliseconds: (ready.acting.total * 1000).round()),
        );
        await WidgetsBinding.instance.endOfFrame;
        previous?.dispose();
      } else {
        // Footwork: the whole body and the feet.
        mode = second ? 'feet' : 'body';
        final lens = Orbit(defender: true, style: style);
        if (second) lens.preset('Feet');
        final ready = Studio(
          footworkLessons().singleWhere((m) => m.name == 'Dream Shake'),
          lens,
        );
        await ready.prepare(live: true);
        final previous = studio;
        setState(() => studio = ready);
        clock.repeat(
          period: Duration(milliseconds: (ready.seconds * 1000).round()),
        );
        await WidgetsBinding.instance.endOfFrame;
        previous?.dispose();
      }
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

      report(
        'PlaymakerBench $section style=${style.isEmpty ? 'classic' : style} $mode level=$level to ${switch (studio?.arena(studio!.view) ?? arena) {
          final Cinema c => c.simplified,
          _ => 0,
        }} frames=${times.length} fps=${(times.length - 1) * 1000000 / duration} build=${stats((f) => f.buildDuration)} raster=${stats((f) => f.rasterDuration)} total=${stats((f) => f.totalSpan)} rssMB=${ProcessInfo.currentRss >> 20} maxRssMB=${ProcessInfo.maxRss >> 20}',
      );
    }
    clock.stop();
    report('PlaymakerBench done');
  }

  // A release app on Windows has no console, so the numbers also go to a file.
  void report(String line) {
    debugPrint(line);
    File(
      '${Directory.systemTemp.path}/playmaker_bench.txt',
    ).writeAsStringSync('$line\n', mode: FileMode.append);
  }

  @override
  Widget build(BuildContext context) => studio != null
      ? CloseupView(studio!, clock)
      : arena == null
      ? const SizedBox()
      : ArenaView(arena!, clock, Seat.all(false)[7]);
}
