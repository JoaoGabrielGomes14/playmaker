import 'dart:io';
import 'dart:ui';
import 'package:flutter/widgets.dart';
import 'package:playmaker/footwork.dart';
import 'package:playmaker/studio.dart';
import 'package:playmaker/video.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final out = Directory(args.first)..createSync(recursive: true);
    final lessons = [upUnder()];
    for (final (n, lesson) in lessons.indexed) {
      final studio = Studio(lesson, Orbit());
      if (args.contains('film')) {
        final file = await film(studio, (_) => true);
        await file.copy('${out.path}/${lesson.name}.mp4');
      } else {
        await studio.prepare();
        for (final view in ['Front', 'Side', 'Feet', 'Above']) {
          studio.orbit.preset(view);
          studio.orbit.defender = view == 'Side';
          for (int i = 0; i < 32; i++) {
            final im = await studio.draw(i / 32, 480, 360);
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
