// Device check. Run the same encoder and preview projection on Android and
// desktop. The three reference PNGs use the corresponding MP4 timestamps.
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:playmaker/lessons.dart';
import 'package:playmaker/studio.dart';
import 'package:playmaker/video.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ColoredBox(color: Color(0xff185b61)));
  try {
    final path = Platform.isAndroid
        ? (await getExternalStorageDirectory())!.path
        : args.first;
    final out = Directory('$path/exports')..createSync(recursive: true);
    final generated = <File>[];
    final move = curriculum().first;
    final abort = Studio(move, Orbit());
    try {
      await film(abort, (p) => p < .12);
      throw StateError('Cancellation ignored');
    } on Cancelled {
      final file = File(
        '${(await getTemporaryDirectory()).path}/film/animation-$pid.mp4',
      );
      if (file.existsSync()) throw StateError('Cancelled output still present');
      debugPrint('Footwork cancellation passed');
    } finally {
      abort.dispose();
    }
    for (final (name, view, speed) in [
      ('Side', Orbit(defender: true, footprints: false)..preset('Side'), 1.0),
      ('Feet', Orbit(mirrored: true)..preset('Feet'), .5),
      (
        'Custom',
        Orbit(
          angle: 2.48,
          tilt: .46,
          zoom: 1.28,
          guides: false,
          defender: true,
        ),
        1.5,
      ),
    ]) {
      final studio = Studio(move, view, speed: speed);
      final file = await film(studio, (_) => true);
      generated.add(await file.copy('${out.path}/$name.mp4'));
      final last = (studio.seconds * 30).round();
      for (final n in [0, last ~/ 2, last]) {
        generated.add(File('${out.path}/$name-$n.png'));
        final recorder = ui.PictureRecorder();
        studio.paint(
          Canvas(recorder),
          const Size(640, 360),
          move.duration * n / last,
          1.5,
          preview: view,
        );
        final picture = recorder.endRecording();
        final image = await picture.toImage(640, 360);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          '${out.path}/$name-$n.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
        picture.dispose();
      }
      studio.dispose();
      debugPrint('Footwork verified export $name in ${out.path}');
    }
    if (Platform.isAndroid) {
      // Publish just the generated QA media so adb can read them on scoped
      // storage devices without access to the app's private directory.
      for (final f in generated) {
        final dir = Directory(
          '/sdcard/${f.path.endsWith('.mp4') ? 'Movies' : 'Pictures'}/PlaymakerQA',
        )..createSync(recursive: true);
        await f.copy('${dir.path}/${f.uri.pathSegments.last}');
      }
      debugPrint('Published test files');
    }
    exit(0);
  } catch (e, s) {
    debugPrint('Footwork check failed $e $s');
    exit(1);
  }
}
