import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image/image.dart' as jpeg;
import 'footwork.dart';
import 'studio.dart';

/// The time, yaw, elevation, magnification and second player for each lesson.
/// For an authored move select the strongest change of base or ball position.
typedef CoverShot = (double, double, double, double, bool);
const lessonShots = <CoverShot>[
  (.493, 1.14, .28, 1.08, true),
  (.179, .28, .39, 1.19, false),
  (.424, -1.03, .22, 1.04, true),
  (.347, -.59, .18, 1.08, false),
  (.458, 1.07, .23, 1.05, true),
  (.57, -.94, .36, 1.01, true),
  (.305, -.62, .52, 2.43, false),
  (.37, -2.12, .53, 1.18, false),
  (.207, -.66, .25, 1.16, true),
  (.548, -.47, .38, 1.23, false),
  (.101, .94, .33, 1.08, false),
  (.165, .62, .53, 2.33, false),
  (.395, .95, .18, 1.04, false),
  (.184, -.3, .32, 1.11, false),
  (.676, 2.42, 1.12, 2.21, false),
  (.28, .95, .19, 1.14, true),
  (.16, -.73, .32, 1.18, false),
  (.59, -.84, .46, 1.22, false),
  (.43, -1.21, .26, 1.04, true),
  (.49, .84, .19, 1.06, true),
  (.407, .04, .32, 1.17, false),
  (.58, -1.39, .58, 1.17, false),
];
String lessonArt(int i) => 'assets/footwork/$i.jpg';

(double, Orbit) suggestedCover(Exercise move) {
  if (move.example case final i?) {
    final (fraction, yaw, tilt, zoom, mark) = lessonShots[i];
    return (
      move.duration * fraction,
      Orbit(
        angle: yaw,
        tilt: tilt,
        zoom: zoom,
        defender: mark,
        mirrored: move.view.mirrored,
      ),
    );
  }
  double best = -1, at = 0, angle = -.53;
  for (final (i, m) in move.steps.indexed) {
    final score =
        (m.feet[0].toe - m.feet[1].toe).distance +
        m.twist.abs() / 100 +
        m.bend * .35 +
        (m.feet.any((f) => f.lifted) ? .28 : 0) +
        switch (m.hold) {
          Hold.fake || Hold.hook || Hold.layup => .55,
          Hold.empty => 0,
          _ => .16,
        };
    if (score > best) {
      best = score;
      at = move.at(i);
      angle = (m.yaw + m.twist) * degree - .63;
    }
  }
  return (
    at,
    Orbit(
      angle: angle * (move.view.mirrored ? -1 : 1),
      tilt: .29,
      zoom: 1.04,
      mirrored: move.view.mirrored,
      defender: move.view.defender,
    ),
  );
}

Uint8List _encode(Uint8List bytes) => jpeg.encodeJpg(
  jpeg.Image.fromBytes(
    width: 640,
    height: 360,
    bytes: bytes.buffer,
    bytesOffset: bytes.offsetInBytes,
    numChannels: 4,
  ),
  quality: 90,
);

Future<Uint8List> renderCover(
  Studio studio, {
  double? time,
  Orbit? camera,
}) async {
  final (t, view) = suggestedCover(studio.move);
  final preview = (camera ?? view).copy()
    ..guides = false
    ..footprints = false;
  final recorder = ui.PictureRecorder();
  studio.paint(
    ui.Canvas(recorder),
    const ui.Size(640, 360),
    time ?? t,
    1,
    preview: preview,
  );
  final picture = recorder.endRecording();
  final frame = await picture.toImage(640, 360);
  picture.dispose();
  try {
    final bytes = await frame.toByteData(format: ui.ImageByteFormat.rawRgba);
    return await compute(_encode, bytes!.buffer.asUint8List());
  } finally {
    frame.dispose();
  }
}

Future<Uint8List?> chooseCover() async {
  final pick = await FilePicker.platform.pickFiles(
    type: FileType.image,
    withData: true,
  );
  if (pick == null) return null;
  final file = pick.files.single;
  final data = file.bytes ?? await File(file.path!).readAsBytes();
  return compute(cropCover, data);
}

Uint8List cropCover(Uint8List bytes) {
  if (bytes.length < 40 || bytes.length > 32 * 1024 * 1024) {
    throw const FormatException('Unsupported image');
  }
  try {
    return _crop(bytes);
  } catch (_) {
    throw const FormatException('Unsupported image');
  }
}

Uint8List _crop(Uint8List bytes) {
  final decoder = jpeg.findDecoderForData(bytes);
  final meta = decoder?.startDecode(bytes);
  if (meta == null || meta.width * meta.height > 50000000)
    throw const FormatException('Unsupported image');
  final image = jpeg.bakeOrientation(decoder!.decodeFrame(0)!);
  final width = min(image.width, (image.height * 16 / 9).round());
  final height = min(image.height, (image.width * 9 / 16).round());
  final crop = jpeg.copyCrop(
    image,
    x: (image.width - width) ~/ 2,
    y: (image.height - height) ~/ 2,
    width: width,
    height: height,
  );
  final scaled = jpeg.copyResize(
    crop,
    width: 640,
    height: 360,
    interpolation: jpeg.Interpolation.linear,
  );
  // Rebuild from pixels so camera and location metadata never travel.
  return _encode(scaled.getBytes(order: jpeg.ChannelOrder.rgba));
}

/// Verify compressed data before an incoming file can replace a saved move.
void validateCover(Uint8List bytes) {
  try {
    final image = jpeg.decodeJpg(bytes);
    if (image?.width == 640 && image?.height == 360) return;
  } catch (_) {
    // Normalize failures from the image codecs.
  }
  throw const FormatException('Invalid thumbnail');
}
