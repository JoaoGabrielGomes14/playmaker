import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'caption.dart';
import 'court.dart';
import 'floors.dart';
import 'model.dart';
import 'poster.dart';
import 'version.dart';
export 'poster.dart' show Shape;

const _fps = 30;

/// One moving picture: its shape, its length and what it shows at any time.
abstract class Scenes {
  /// Loads what the pictures need, before anything else is asked.
  Future<void> prepare() async {}

  /// The shape the coach chose, or null for the one that suits the scene.
  Shape? shape;
  ui.Size get natural;
  ui.Size get size => shape?.size ?? natural;
  double get seconds;

  /// Whether it could be prepared on this device.
  bool get prepared => true;

  /// The picture at [t], from 0 at the start to 1 at the end.
  Future<ui.Image> draw(double t, int width, int height);
  void dispose() {}
}

/// The ordinary animation, painted by the same board as on screen.
class Diagram extends Scenes {
  final Play play;
  final Movie movie;
  ui.Image? _floor;
  Diagram(this.play) : movie = Movie(play);

  /// Whoever throws the ball in is never cut off.
  late final air = airOf(play);
  @override
  ui.Size get natural =>
      play.full ? const ui.Size(1920, 1080) : const ui.Size(1152, 1080);
  @override
  double get seconds => movie.total / play.rate / 1000;
  @override
  Future<ui.Image> draw(double t, int width, int height) async {
    final area = ui.Size(width.toDouble(), height.toDouble());
    ui.Image still(void Function(ui.Canvas) paint) {
      final r = ui.PictureRecorder();
      paint(ui.Canvas(r));
      final p = r.endRecording(), image = p.toImageSync(width, height);
      p.dispose();
      return image;
    }

    await Floors.all.load(play.look.floor);
    _floor ??= still(
      (c) => Floor(play.look, play.full, false, false, air: air).paint(c, area),
    );
    final (i, now) = movie.sample(movie.total * t);
    final r = ui.PictureRecorder();
    final c = ui.Canvas(r)..drawImage(_floor!, ui.Offset.zero, ui.Paint());
    Board(
      play,
      movie.plans[i],
      time: now,
      playing: true,
      air: air,
    ).paint(c, area);
    paintNames(c, area, play, play.slides[i]);
    final p = r.endRecording(), image = await p.toImage(width, height);
    p.dispose();
    return image;
  }

  @override
  void dispose() => _floor?.dispose();
}

/// Any of the animations with the captions of its slides on top, and the
/// holds the coach chose. [captions] is asked once [inner] is ready, since a
/// 3D animation only knows its length then. [top] places automatic captions.
class Captioned extends Scenes {
  final Scenes inner;
  final Captions Function() captions;
  final bool Function(int slide, ui.Size size) top;
  late Captions _track;
  Captioned(this.inner, this.captions, this.top);
  @override
  Future<void> prepare() async {
    await inner.prepare();
    _track = captions();
  }

  @override
  Shape? get shape => inner.shape;
  @override
  set shape(Shape? value) => inner.shape = value;
  @override
  bool get prepared => inner.prepared;
  @override
  ui.Size get natural => inner.natural;
  @override
  double get seconds => _track.total;
  @override
  Future<ui.Image> draw(double t, int width, int height) async {
    final real = t * _track.total;
    final content = _track.content(real);
    final image = await inner.draw(
      _track.length <= 0 ? 0 : (content / _track.length).clamp(0.0, 1.0),
      width,
      height,
    );
    final now = _track.at(real);
    if (now == null) return image;
    final (c, show, slide) = now;
    final area = ui.Size(width.toDouble(), height.toDouble());
    final r = ui.PictureRecorder();
    final canvas = ui.Canvas(r)..drawImage(image, ui.Offset.zero, ui.Paint());
    paintCaption(
      canvas,
      area,
      c,
      show,
      top: placeOf(c, () => top(slide, area)),
    );
    image.dispose();
    final p = r.endRecording(), out = await p.toImage(width, height);
    p.dispose();
    return out;
  }

  @override
  void dispose() => inner.dispose();
}

/// Several animations in one film. Each begins with its name over its first
/// picture, and starts at a moment of its own: an option of a play goes on
/// from the slide where it leaves the main line.
class Medley extends Scenes {
  final List<({String name, Scenes scene, double Function() from})> parts;
  Medley(this.parts);
  static const title = 1.4;
  final _starts = <double>[], _ends = <double>[];
  int _open = -1;
  bool _ready = false;
  @override
  bool get prepared => _ready;
  @override
  set shape(Shape? value) {
    super.shape = value;
    for (final p in parts) {
      p.scene.shape = value;
    }
  }

  @override
  ui.Size get natural => parts.first.scene.natural;
  @override
  double get seconds => _ends.last;

  double _held(int i) => parts[i].name.isEmpty ? 0 : title;

  /// Only one is open at a time, since a 3D scene takes much memory.
  Future<void> _enter(int i) async {
    if (_open == i) return;
    if (_open >= 0) parts[_open].scene.dispose();
    _open = -1;
    await parts[i].scene.prepare();
    _open = i;
  }

  @override
  Future<void> prepare() async {
    _starts.clear();
    _ends.clear();
    for (var i = parts.length - 1; i >= 0; i--) {
      await _enter(i);
      _ready = true;
      final from = parts[i].from();
      _starts.insert(0, from);
      _ends.insert(0, parts[i].scene.seconds - from + _held(i));
    }
    for (var i = 1; i < _ends.length; i++) {
      _ends[i] += _ends[i - 1];
    }
  }

  @override
  Future<ui.Image> draw(double t, int width, int height) async {
    final now = t * seconds;
    var i = 0;
    while (i < parts.length - 1 && now >= _ends[i]) {
      i++;
    }
    await _enter(i);
    final scene = parts[i].scene, held = _held(i);
    final here = now - (i == 0 ? 0 : _ends[i - 1]);
    final at = _starts[i] + math.max(0, here - held);
    final image = await scene.draw(
      scene.seconds <= 0 ? 0 : (at / scene.seconds).clamp(0.0, 1.0),
      width,
      height,
    );
    if (here >= held) return image;
    final area = ui.Size(width.toDouble(), height.toDouble());
    final r = ui.PictureRecorder();
    final canvas = ui.Canvas(r)..drawImage(image, ui.Offset.zero, ui.Paint());
    // It clears away just before the play moves on.
    paintTitle(
      canvas,
      area,
      parts[i].name,
      ((held - here) / .25).clamp(0.0, 1.0),
    );
    image.dispose();
    final p = r.endRecording(), out = await p.toImage(width, height);
    p.dispose();
    return out;
  }

  @override
  void dispose() {
    if (_open >= 0) parts[_open].scene.dispose();
    _open = -1;
  }
}

class Cancelled implements Exception {}

/// Draws every frame at its exact time, however long that takes, and returns
/// the finished file. [progress] gives false to stop.
Future<File> film(Scenes scenes, bool Function(double done) progress) async {
  await scenes.prepare();
  final folder = Directory('${(await getTemporaryDirectory()).path}/film');
  await folder.create(recursive: true);
  final file = File('${folder.path}/animation-$pid.mp4');
  var width = scenes.size.width.round(), height = scenes.size.height.round();
  final writer = handheld ? _Phone() : _Desk();
  try {
    await writer.open(file.path, width, height);
  } catch (_) {
    // Some older phones only encode smaller pictures.
    if (!handheld) rethrow;
    width = (width / 24).round() * 16;
    height = (height / 24).round() * 16;
    await writer.open(file.path, width, height);
  }
  Future<void> busy = Future.value();
  try {
    // The last frame shows where everyone ends.
    final count = math.max(1, (scenes.seconds * _fps).round());
    // Encoding one frame overlaps with drawing the next.
    for (int i = 0; i <= count; i++) {
      if (!progress(i / (count + 1))) throw Cancelled();
      final image = await scenes.draw(i / count, width, height);
      final data = await image.toByteData();
      image.dispose();
      await busy;
      busy = writer.add(data!.buffer.asUint8List());
      // Reported through the await above, never as a stray error.
      busy.ignore();
    }
    await busy;
    await writer.close(true);
    progress(1);
    return file;
  } catch (_) {
    await busy.catchError((_) {});
    await writer.close(false).catchError((_) {});
    if (await file.exists()) await file.delete();
    rethrow;
  }
}

abstract class _Writer {
  Future<void> open(String path, int width, int height);
  Future<void> add(Uint8List rgba);
  Future<void> close(bool keep);
}

/// Android's own encoder, through MediaCodec.
class _Phone extends _Writer {
  static const channel = MethodChannel('playmaker/video');
  @override
  Future<void> open(String path, int width, int height) => channel.invokeMethod(
    'open',
    {'path': path, 'width': width, 'height': height, 'fps': _fps},
  );
  @override
  Future<void> add(Uint8List rgba) => channel.invokeMethod('add', rgba);
  @override
  Future<void> close(bool keep) => channel.invokeMethod('close', keep);
}

/// OpenH264 on Linux and Media Foundation on Windows, on their own isolate.
class _Desk extends _Writer {
  late final SendPort _to;
  final _from = ReceivePort();
  late final _answers = StreamIterator(_from);
  bool _open = false;
  Future<Object?> _next() async {
    await _answers.moveNext();
    final answer = _answers.current;
    if (answer is String) throw FileSystemException(answer);
    return answer;
  }

  @override
  Future<void> open(String path, int width, int height) async {
    final home = File(Platform.resolvedExecutable).parent.path;
    final library = Platform.isWindows
        ? '$home\\playmaker_video.dll'
        : '$home/lib/libplaymaker_video.so';
    await Isolate.spawn(_work, (_from.sendPort, library, path, width, height));
    try {
      _to = await _next() as SendPort;
      _open = true;
    } catch (_) {
      _from.close();
      rethrow;
    }
  }

  @override
  Future<void> add(Uint8List rgba) async {
    _to.send(TransferableTypedData.fromList([rgba]));
    await _next();
  }

  @override
  Future<void> close(bool keep) async {
    if (!_open) return;
    _open = false;
    _to.send(keep);
    try {
      await _next();
    } finally {
      _from.close();
    }
  }
}

typedef _Open = Pointer<Void> Function(Pointer<Utf8>, int, int, int);
Future<void> _work((SendPort, String, String, int, int) job) async {
  final (out, library, path, width, height) = job;
  try {
    final api = DynamicLibrary.open(library);
    final open = api
        .lookupFunction<
          Pointer<Void> Function(Pointer<Utf8>, Int32, Int32, Int32),
          _Open
        >('playmaker_video_open');
    final add = api
        .lookupFunction<
          Int32 Function(Pointer<Void>, Pointer<Uint8>),
          int Function(Pointer<Void>, Pointer<Uint8>)
        >('playmaker_video_add');
    final close = api
        .lookupFunction<
          Int32 Function(Pointer<Void>, Int32),
          int Function(Pointer<Void>, int)
        >('playmaker_video_close');
    final error = api
        .lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>(
          'playmaker_video_error',
        );
    final name = path.toNativeUtf8();
    final handle = open(name, width, height, _fps);
    malloc.free(name);
    if (handle == nullptr) {
      out.send(error().toDartString());
      return;
    }
    final inbox = ReceivePort(), size = width * height * 4;
    final frame = malloc<Uint8>(size), view = frame.asTypedList(size);
    out.send(inbox.sendPort);
    await for (final message in inbox) {
      if (message is bool) {
        out.send(
          close(handle, message ? 1 : 0) == 1 ? true : error().toDartString(),
        );
        inbox.close();
      } else {
        view.setAll(
          0,
          (message as TransferableTypedData).materialize().asUint8List(),
        );
        out.send(add(handle, frame) == 1 ? true : error().toDartString());
      }
    }
    malloc.free(frame);
  } catch (e) {
    out.send('$e');
  }
}
