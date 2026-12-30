import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:playmaker/arena.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/video.dart';

// Draws still 3D frames of a play, to compare looks and motion by eye.
// flutter build windows --release -t tool/still.dart, then run the exe with
// jobs in %TEMP%/playmaker_still.json:
// [{"play": 1 or "file.playmaker", "style": "cinema", "wall": true,
//   "fans": false, "uniforms": true, "seat": 7, "times": [0.5, 1.2],
//   "width": 960, "height": 540, "out": "C:/folder/name"}]
// Frames go to out-<seconds>.png, and a line per job to playmaker_still.txt.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox());
  _run().whenComplete(() => exit(0));
}

Future<void> _run() async {
  final temp = Directory.systemTemp.path;
  final log = File('$temp/playmaker_still.txt')..writeAsStringSync('');
  try {
    final jobs = jsonDecode(
      File('$temp/playmaker_still.json').readAsStringSync(),
    );
    final bundled = jsonDecode(
      await rootBundle.loadString('assets/plays.json'),
    );
    for (final Map job in jobs) {
      final source = job['play'];
      final play = source is int
          ? Play.parse(bundled[source])
          : Play.decodeAll(File(source).readAsStringSync()).first;
      play.look
        ..wall = job['wall'] == true
        ..fans = job['fans'] == true
        ..uniforms = job['uniforms'] ?? play.look.uniforms;
      if (job['floor'] is String) play.look.floor = job['floor'];
      // Captions by slide, and frames of the finished video at fractions of
      // its length, captions and holds included.
      final captions = job['captions'] as List?;
      if (captions != null) {
        for (final (i, text) in captions.indexed) {
          if (text is String && i < play.slides.length)
            play.slides[i].caption = Caption(
              text,
              hold: (job['hold'] ?? 0).toDouble(),
            );
        }
        final movie = Movie(play);
        final Scenes inner = job['style'] == '2d'
            ? Diagram(play)
            : Stadium(
                play,
                Seat.all(play.full)[job['seat'] ?? 6],
                job['style'],
              );
        final film = Captioned(
          inner,
          () => movie.captions(
            play,
            inner is Stadium ? inner.arena!.acting.total * 1000 : null,
          ),
          (i, size) => true,
        );
        await film.prepare();
        final size = film.size;
        for (final num f in job['times']) {
          final image = await film.draw(
            f.toDouble(),
            size.width.round(),
            size.height.round(),
          );
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File(
            '${job['out']}-${f.toStringAsFixed(2)}.png',
          ).writeAsBytesSync(png!.buffer.asUint8List());
          image.dispose();
        }
        log.writeAsStringSync(
          '${play.name} film ${film.seconds}s\n',
          mode: FileMode.append,
        );
        film.dispose();
        continue;
      }
      final arena = await Arena.open(
        play,
        dark: false,
        film: true,
        style: job['style'] ?? '',
      );
      final width = job['width'] ?? 960, height = job['height'] ?? 540;
      final seat = Seat.all(play.full)[job['seat'] ?? 6];
      for (final num time in job['times']) {
        final r = ui.PictureRecorder();
        arena.paint(
          ui.Canvas(r),
          ui.Size(width.toDouble(), height.toDouble()),
          time.toDouble(),
          seat.angles(play.full),
          pixelRatio: 1,
        );
        final picture = r.endRecording();
        final image = await picture.toImage(width, height);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          '${job['out']}-${time.toStringAsFixed(2)}.png',
        ).writeAsBytesSync(png!.buffer.asUint8List());
        image.dispose();
        picture.dispose();
      }
      log.writeAsStringSync(
        '${play.name} ${job['style']} total=${arena.acting.total}\n',
        mode: FileMode.append,
      );
      arena.dispose();
    }
    log.writeAsStringSync('done\n', mode: FileMode.append);
  } catch (e, s) {
    log.writeAsStringSync('error $e\n$s\n', mode: FileMode.append);
  }
}
