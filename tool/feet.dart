import 'dart:io';
import 'dart:ui';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:playmaker/cover.dart';
import 'package:playmaker/drills.dart';
import 'package:playmaker/studio.dart';
import 'package:playmaker/video.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final out = Directory(args.first)..createSync(recursive: true);
    final lessons = footworkLessons();
    for (final (n, lesson) in lessons.indexed) {
      final picks = args.skip(1).map(int.tryParse).whereType<int>();
      if (picks.isNotEmpty && !picks.contains(n)) continue;
      stdout.writeln('Reviewing ${lesson.name}');
      final move = args.contains('mirror') ? lesson.copy(mirror: true) : lesson;
      move.view
        ..style = args.contains('cinema') ? 'cinema' : ''
        ..defender = args.contains('mark')
        ..speed = args.contains('slow') ? .5 : 1;
      if (args.contains('close')) move.view.preset('Feet');
      if (args.contains('file')) {
        if (args.contains('mirror')) {
          final preview = Studio(move, move.view);
          await preview.prepare();
          try {
            move.setCover(await renderCover(preview), custom: false);
          } finally {
            preview.dispose();
          }
        } else {
          final art = await rootBundle.load(lessonArt(n));
          move.setCover(
            art.buffer.asUint8List(art.offsetInBytes, art.lengthInBytes),
            custom: false,
          );
        }
        File(
          '${out.path}/${move.name}.footwork',
        ).writeAsStringSync(move.bundle());
      }
      final studio = Studio(move, move.view, speed: move.view.speed);
      if (args.contains('film')) {
        final file = await film(studio, (_) => true);
        await file.copy('${out.path}/${lesson.name}.mp4');
      } else {
        await studio.prepare();
        final detail = args.contains('detail');
        // Single moments as @12 @20, out of 32.
        final only = [
          for (final a in args)
            if (a.startsWith('@')) int.parse(a.substring(1)),
        ];
        for (final view
            in detail
                ? ['Front', 'Side', 'Behind']
                : ['Front', 'Side', 'Feet', 'Above', 'Behind']) {
          studio.orbit.preset(view);
          if (args.contains('wide')) studio.orbit.zoom = .65;
          studio.orbit.defender = view == 'Side' || view == 'Behind';
          for (int i = 0; i < 32; i++) {
            if (only.isNotEmpty && !only.contains(i)) continue;
            final im = await studio.draw(
              i / 32,
              detail ? 1440 : 480,
              detail ? 1080 : 360,
            );
            final data = await im.toByteData(format: ImageByteFormat.png);
            File(
              '${out.path}/$n-$view-${i.toString().padLeft(2, '0')}.png',
            ).writeAsBytesSync(data!.buffer.asUint8List());
            im.dispose();
          }
        }
      }
      studio.dispose();
    }
    exit(0);
  } catch (e, s) {
    stderr.writeln('$e $s');
    exit(1);
  }
}
