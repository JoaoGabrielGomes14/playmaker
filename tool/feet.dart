import 'dart:io';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/widgets.dart';
import 'package:playmaker/lessons.dart';
import 'package:playmaker/studio.dart';
import 'package:playmaker/video.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final out = Directory(args.first)..createSync(recursive: true);
    final lessons = curriculum();
    for (final (n, lesson) in lessons.indexed) {
      final picks = args.skip(1).map(int.tryParse).whereType<int>();
      if (picks.isNotEmpty && !picks.contains(n)) continue;
      stdout.writeln('Reviewing ${lesson.name}');
      final move = args.contains('mirror') ? lesson.copy(mirror: true) : lesson;
      if (args.contains('file')) {
        File(
          '${out.path}/${move.name}.playmaker',
        ).writeAsStringSync(jsonEncode(move));
      }
      final studio = Studio(
        move,
        Orbit(defender: args.contains('mark')),
        speed: args.contains('slow') ? .5 : 1,
      );
      if (args.contains('close')) studio.orbit.preset('Feet');
      if (args.contains('film')) {
        final file = await film(studio, (_) => true);
        await file.copy('${out.path}/${lesson.name}.mp4');
      } else {
        await studio.prepare();
        final detail = args.contains('detail');
        for (final view
            in detail
                ? ['Front', 'Side', 'Behind']
                : ['Front', 'Side', 'Feet', 'Above', 'Behind']) {
          studio.orbit.preset(view);
          if (args.contains('wide')) studio.orbit.zoom = .65;
          studio.orbit.defender = view == 'Side' || view == 'Behind';
          for (int i = 0; i < 32; i++) {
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
