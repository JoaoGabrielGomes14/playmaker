// Diagnostic only. Sample full-detail film rendering at multiple output
// sizes to distinguish pixel costs from fixed per-frame work. Never use
// these timings for comparisons with the production benchmark.
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:playmaker/arena.dart';
import 'package:playmaker/model.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kReleaseMode) throw StateError('Use --release');
  try {
    final p = Play.decodeAll(
      await rootBundle.loadString('assets/plays.json'),
    )[1];
    p.look
      ..uniforms = true
      ..floor = 'fiba';
    for (final fans in [true, false]) {
      p.look.fans = fans;
      for (final style in ['', Look.cinema]) {
        final stage = Stadium(p, Seat.all(false)[7], style);
        await stage.prepare();
        for (final width in [1920, 1280, 640]) {
          final height = width * 9 ~/ 16;
          final draw = <int>[], read = <int>[], copy = <int>[];
          for (int i = -4; i < 24; i++) {
            final watch = Stopwatch()..start();
            final image = await stage.draw(.3 + i / 200, width, height);
            final submitted = watch.elapsedMicroseconds;
            await image.toByteData();
            final ready = watch.elapsedMicroseconds;
            if (i >= 0) {
              draw.add(submitted);
              read.add(ready - submitted);
              // Read again with the same pixels already rendered.
              await image.toByteData();
              copy.add(watch.elapsedMicroseconds - ready);
            }
            image.dispose();
          }
          int median(List<int> a) => (a..sort())[a.length ~/ 2];
          print(
            'PM ${style.isEmpty ? 'classic' : style} fans=$fans ${width}x$height submit=${median(draw)} firstRead=${median(read)} secondRead=${median(copy)} us',
          );
        }
        stage.dispose();
      }
    }
    exit(0);
  } catch (e, s) {
    stderr.writeln('$e $s');
    exit(1);
  }
}
