import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as codec;

/// A picture laid under the court lines, with the inks that stay readable on it.
class Ground {
  final ui.Image image;
  final ui.Color average;
  Ground(this.image, this.average);
  double get light => average.computeLuminance();
  // White tape on wood and darker, dark tape on pale floors.
  bool get pale => light > .5;
  bool get deep => light < .16;
}

/// Pictures by name. The court repaints when one finishes loading.
class Floors extends ChangeNotifier {
  Floors._();
  static final all = Floors._();
  static const wood = 'wood', fiba = 'fiba';
  // The floors that come with the app, and their boards.
  static const boards = {wood: 'assets/wood.jpg', fiba: 'assets/maple.jpg'};
  static final valid = RegExp(r'^[a-zA-Z0-9_-]{1,64}$');

  /// Whether every device has it: none, or one that comes with the app.
  static bool stock(String name) => name.isEmpty || boards.containsKey(name);
  Directory? directory;
  final _ready = <String, Ground>{}, _waiting = <String, Future<Ground?>>{};

  File file(String name) => File('${directory!.path}/$name.jpg');
  Ground? operator [](String name) {
    if (name.isEmpty) return null;
    if (!_ready.containsKey(name)) load(name);
    return _ready[name];
  }

  Future<Ground?> load(String name) => _waiting[name] ??= _load(name);
  Future<Ground?> _load(String name) async {
    try {
      final asset = boards[name];
      final bytes = asset != null
          ? (await rootBundle.load(asset)).buffer.asUint8List()
          : await file(name).readAsBytes();
      final image = await _decode(bytes);
      _ready[name] = Ground(image, await _average(image));
      notifyListeners();
      return _ready[name];
    } catch (_) {
      // A missing picture leaves the play on its plain court color.
      return null;
    }
  }

  /// Fits a chosen picture for the court and stores it. Returns its name.
  Future<String> add(Uint8List bytes, String name) async {
    final image = await _decode(bytes, 2048);
    final data = await image.toByteData();
    final (w, h) = (image.width, image.height);
    image.dispose();
    final small = await compute(_compress, (data!.buffer.asUint8List(), w, h));
    store(name, small);
    return name;
  }

  /// Keeps a picture that arrived with a shared play.
  void store(String name, Uint8List jpeg) {
    if (!valid.hasMatch(name) || boards.containsKey(name))
      throw const FormatException('Bad floor');
    if (file(name).existsSync()) return;
    directory!.createSync(recursive: true);
    final temp = File('${file(name).path}.tmp')
      ..writeAsBytesSync(jpeg, flush: true);
    temp.renameSync(file(name).path);
    _waiting.remove(name);
  }

  Uint8List? bytes(String name) {
    if (name.isEmpty || boards.containsKey(name) || !valid.hasMatch(name))
      return null;
    final f = file(name);
    return f.existsSync() ? f.readAsBytesSync() : null;
  }

  /// Drops pictures that no play uses any more.
  void prune(Set<String> used) {
    if (directory?.existsSync() != true) return;
    for (final f in directory!.listSync().whereType<File>()) {
      final name = f.uri.pathSegments.last.split('.').first;
      if (!used.contains(name)) f.deleteSync();
    }
  }
}

Future<ui.Image> _decode(Uint8List bytes, [int? limit]) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final codec = await ui.instantiateImageCodecWithSize(
    buffer,
    getTargetSize: (w, h) {
      final k = limit == null ? 1.0 : math.min(1, limit / math.max(w, h));
      return ui.TargetImageSize(
        width: math.max(1, (w * k).round()),
        height: math.max(1, (h * k).round()),
      );
    },
  );
  return (await codec.getNextFrame()).image;
}

Future<ui.Color> _average(ui.Image image) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    ..drawColor(const ui.Color(0xffffffff), ui.BlendMode.src)
    ..drawImageRect(
      image,
      ui.Offset.zero & ui.Size(image.width * 1.0, image.height * 1.0),
      const ui.Rect.fromLTWH(0, 0, 16, 16),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
  final small = await recorder.endRecording().toImage(16, 16);
  final data = (await small.toByteData())!.buffer.asUint8List();
  small.dispose();
  final sum = [0, 0, 0];
  for (int i = 0; i < data.length; i += 4) {
    for (int k = 0; k < 3; k++) {
      sum[k] += data[i + k];
    }
  }
  int mean(int k) => (sum[k] / 256).round();
  return ui.Color.fromARGB(255, mean(0), mean(1), mean(2));
}

// Transparent parts of a picture become white.
Uint8List _compress((Uint8List, int, int) raw) {
  final (data, w, h) = raw;
  final out = codec.Image(width: w, height: h);
  for (int y = 0, i = 0; y < h; y++) {
    for (int x = 0; x < w; x++, i += 4) {
      final rest = 255 - data[i + 3];
      out.setPixelRgb(
        x,
        y,
        math.min(255, data[i] + rest),
        math.min(255, data[i + 1] + rest),
        math.min(255, data[i + 2] + rest),
      );
    }
  }
  return codec.encodeJpg(out, quality: 86);
}
