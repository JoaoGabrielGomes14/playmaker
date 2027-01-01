import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/services.dart';
import 'model.dart';
import 'storage.dart';
import 'version.dart';

/// The longest part of a video that is kept, in seconds.
const reach = 20.0;
const _side = 960;

/// A moment of the video and the moment of the move that belongs to it.
typedef Mark = ({double clip, double move});

/// A video of a real player next to one move. Its pictures are kept small in
/// the library, in the folder footage. Nothing of it is in the move itself,
/// so sharing or backing up the move never takes the video along.
class Footage {
  String name;
  List<Mark> marks;
  bool mirrored;
  Footage(this.name, {List<Mark>? marks, this.mirrored = false})
    : marks = marks ?? [];
  Json toJson() => {
    'footage': 1,
    'name': name,
    if (mirrored) 'mirrored': true,
    'marks': [
      for (final m in marks) [m.clip, m.move],
    ],
  };
  factory Footage.parse(Json j) {
    if (j['footage'] != 1) throw const FormatException('Unknown footage');
    final f = Footage(j['name'] as String, mirrored: j['mirrored'] == true);
    for (final m in j['marks'] as List) {
      f.match((m[0] as num).toDouble(), (m[1] as num).toDouble());
    }
    return f;
  }

  /// These two moments belong together. Others that would make either run
  /// backwards, or stand almost on top of it, give way.
  void match(double clip, double move) {
    if (!clip.isFinite || !move.isFinite || clip < 0 || move < 0) return;
    marks
      ..removeWhere(
        (m) =>
            (m.clip - clip) * (m.move - move) <= 0 ||
            (m.clip - clip).abs() < .05 ||
            (m.move - move).abs() < .05,
      )
      ..add((clip: clip, move: move))
      ..sort((a, b) => a.clip.compareTo(b.clip));
  }
}

/// Both on one clock, which runs at the pace of the video.
class Pairing {
  final List<Mark> marks;
  final double clip, move;
  Pairing(Footage f, this.clip, this.move)
    : marks = f.marks.isEmpty ? [(clip: 0, move: 0)] : f.marks;

  /// Both begin as early as they can while keeping together.
  late final double _lead = min(marks.first.clip, marks.first.move);
  double get start => marks.first.clip - _lead;
  double get length =>
      marks.last.clip -
      start +
      max(clip - marks.last.clip, move - marks.last.move);

  /// Where the video is at [t]. It waits on its last picture.
  double inClip(double t) => min(clip, start + t);

  /// Where the move is at [t]. Between two marks it goes slower or faster,
  /// so that both reach the next one together.
  double inMove(double t) {
    final now = start + t;
    var at = marks.first.move + now - marks.first.clip;
    for (int i = 0; i < marks.length; i++) {
      final a = marks[i];
      if (now < a.clip) break;
      if (i == marks.length - 1) {
        at = a.move + now - a.clip;
      } else {
        final b = marks[i + 1];
        at = a.move + (now - a.clip) / (b.clip - a.clip) * (b.move - a.move);
      }
    }
    return at.clamp(0.0, move);
  }
}

/// The pictures of a video, one after the other in a single file: a line
/// that names it, then the time, the size and the JPEG of each.
class Reel {
  static final _title = ascii.encode('PLAYMAKER REEL 1');
  final RandomAccessFile _file;
  final List<double> times;
  final List<(int, int)> _places;
  final _shown = LinkedHashMap<int, ui.Image>();

  /// Tells the page that another picture is ready.
  final arrived = ValueNotifier(0);
  final _loading = <int, Future<ui.Image?>>{};
  bool _closed = false;
  Reel._(this._file, this.times, this._places);

  static Reel open(File file) {
    final f = file.openSync();
    try {
      final end = f.lengthSync(), title = f.readSync(_title.length);
      if (String.fromCharCodes(title) != String.fromCharCodes(_title)) {
        throw const FormatException('Not a reel');
      }
      final times = <double>[], places = <(int, int)>[];
      var at = _title.length;
      while (at + 12 <= end) {
        final head = ByteData.sublistView(f.readSync(12));
        final size = head.getUint32(8, Endian.little);
        final t = head.getFloat64(0, Endian.little);
        if (at + 12 + size > end || !t.isFinite) break;
        times.add(t);
        places.add((at + 12, size));
        at += 12 + size;
        f.setPositionSync(at);
      }
      if (times.isEmpty) throw const FormatException('Empty reel');
      return Reel._(f, times, places);
    } catch (_) {
      f.closeSync();
      rethrow;
    }
  }

  int get count => times.length;

  /// A picture lasts until the next, and the last as long as the others.
  double get length =>
      count < 2 ? .04 : times.last + (times.last - times.first) / (count - 1);

  /// The picture on show at [t].
  int index(double t) {
    var lo = 0, hi = count - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (times[mid] <= t + 1e-4) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  /// Whether picture [i] is there, on its way, or does not exist.
  bool holds(int i) =>
      _closed ||
      i < 0 ||
      i >= count ||
      _shown.containsKey(i) ||
      _loading.containsKey(i);

  /// The nearest picture that is ready, without waiting.
  ui.Image? peek(int i) {
    if (_shown.remove(i) case final now?) return _shown[i] = now;
    if (_shown.isEmpty) return null;
    return _shown[_shown.keys.reduce(
      (a, b) => (a - i).abs() <= (b - i).abs() ? a : b,
    )];
  }

  /// Loads picture [i]. It belongs to the reel, which lets old ones go.
  Future<ui.Image?> load(int i) {
    if (_closed || i < 0 || i >= count) return Future.value();
    if (_shown.remove(i) case final kept?) {
      _shown[i] = kept;
      return Future.value(kept);
    }
    return _loading[i] ??= _decode(i).whenComplete(() {
      // Returning it would make it wait for itself.
      _loading.remove(i);
    });
  }

  Future<ui.Image?> _decode(int i) async {
    final (at, size) = _places[i];
    _file.setPositionSync(at);
    final bytes = _file.readSync(size);
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final image = (await codec.getNextFrame()).image;
      codec.dispose();
      if (_closed) {
        image.dispose();
        return null;
      }
      _shown[i] = image;
      arrived.value++;
      while (_shown.length > 16) {
        _shown.remove(_shown.keys.first)!.dispose();
      }
      return image;
    } catch (_) {
      // One damaged picture is no reason to stop.
      return null;
    }
  }

  void close() {
    _closed = true;
    for (final i in _shown.values) {
      i.dispose();
    }
    _shown.clear();
    arrived.dispose();
    _file.closeSync();
  }
}

/// Why a video could not be used, in words for the coach.
class Unreadable implements Exception {
  final String detail;
  const Unreadable(this.detail);
  @override
  String toString() => detail;
}

/// Reads up to [reach] seconds of the video at [path] into [to]. [progress]
/// is told how far it is, and gives false to stop. Gives back the length of
/// the whole video. With no [to] nothing is kept but the length.
Future<double> develop(
  String path,
  File? to, {
  double from = 0,
  bool Function(double done)? progress,
}) async {
  final reader = handheld ? _Phone() : _Desk();
  double length;
  try {
    length = await reader.open(path, from, to == null ? 0 : reach);
  } on PlatformException catch (e) {
    throw Unreadable(e.message ?? '');
  }
  RandomAccessFile? out;
  final part = to == null ? null : File('${to.path}.part');
  var count = 0;
  try {
    if (part == null) return length;
    part.parent.createSync(recursive: true);
    out = part.openSync(mode: FileMode.write)..writeFromSync(Reel._title);
    final all = min(reach, length <= 0 ? reach : length - from);
    while (true) {
      final got = await reader.next();
      if (got == null) break;
      final (picture, time) = got;
      final head = ByteData(12)
        ..setFloat64(0, max(0, time), Endian.little)
        ..setUint32(8, picture.length, Endian.little);
      out
        ..writeFromSync(head.buffer.asUint8List())
        ..writeFromSync(picture);
      count++;
      if (!(progress?.call((time / max(.1, all)).clamp(0, 1)) ?? true)) {
        throw const Stopped();
      }
    }
    if (count == 0) throw const Unreadable('');
    out.closeSync();
    out = null;
    part.renameSync(to!.path);
    return length;
  } on PlatformException catch (e) {
    throw Unreadable(e.message ?? '');
  } finally {
    out?.closeSync();
    if (part != null && part.existsSync()) part.deleteSync();
    await reader.close();
  }
}

/// One picture of the video at [path], to choose where to begin.
Future<Uint8List?> glimpse(String path, double at) async {
  final reader = handheld ? _Phone() : _Desk();
  try {
    await reader.open(path, at, 1);
    final got = await reader.next();
    await reader.close();
    return got?.$1;
  } catch (_) {
    return null;
  }
}

class Stopped implements Exception {
  const Stopped();
}

abstract class _Reader {
  Future<double> open(String path, double from, double seconds);
  Future<(Uint8List, double)?> next();
  Future<void> close();
}

class _Phone extends _Reader {
  static const channel = MethodChannel('playmaker/video');
  @override
  Future<double> open(String path, double from, double seconds) async =>
      (await channel.invokeMethod<double>('read', {
        'path': path,
        'side': _side,
        'from': from,
        'seconds': seconds,
      }))!;
  @override
  Future<(Uint8List, double)?> next() async {
    final answer = await channel.invokeListMethod<Object>('next');
    return answer == null
        ? null
        : (answer[0] as Uint8List, answer[1] as double);
  }

  @override
  Future<void> close() => channel.invokeMethod('done');
}

/// Tests run without the app around them.
String? nativeVideoForTests;

/// Where the desktop keeps the library that reads and writes videos.
String nativeVideo() {
  final home = File(Platform.resolvedExecutable).parent.path;
  return nativeVideoForTests ??
      (Platform.isWindows
          ? '$home\\playmaker_video.dll'
          : '$home/lib/libplaymaker_video.so');
}

class _Desk extends _Reader {
  late SendPort _to;
  final _from = ReceivePort();
  late final _answers = StreamIterator(_from);
  bool _open = false;
  Future<Object?> _next() async {
    await _answers.moveNext();
    final answer = _answers.current;
    if (answer is String) throw Unreadable(answer);
    return answer;
  }

  @override
  Future<double> open(String path, double from, double seconds) async {
    await Isolate.spawn(_read, (
      _from.sendPort,
      nativeVideo(),
      path,
      from,
      seconds,
    ));
    try {
      final (port, length) = await _next() as (SendPort, double);
      _to = port;
      _open = true;
      return length;
    } catch (_) {
      _from.close();
      rethrow;
    }
  }

  @override
  Future<(Uint8List, double)?> next() async {
    _to.send(true);
    final answer = await _next();
    if (answer == null) return null;
    final (data, time) = answer as (TransferableTypedData, double);
    return (data.materialize().asUint8List(), time);
  }

  @override
  Future<void> close() async {
    if (!_open) return;
    _open = false;
    _to.send(false);
    await _next();
    _from.close();
  }
}

Future<void> _read((SendPort, String, String, double, double) job) async {
  final (out, library, path, from, seconds) = job;
  try {
    final api = DynamicLibrary.open(library);
    final open = api
        .lookupFunction<
          Pointer<Void> Function(Pointer<Utf8>, Int32, Double, Double),
          Pointer<Void> Function(Pointer<Utf8>, int, double, double)
        >('playmaker_read_open');
    final length = api
        .lookupFunction<
          Double Function(Pointer<Void>),
          double Function(Pointer<Void>)
        >('playmaker_read_length');
    final next = api
        .lookupFunction<
          Int32 Function(
            Pointer<Void>,
            Pointer<Pointer<Uint8>>,
            Pointer<Int32>,
            Pointer<Double>,
          ),
          int Function(
            Pointer<Void>,
            Pointer<Pointer<Uint8>>,
            Pointer<Int32>,
            Pointer<Double>,
          )
        >('playmaker_read_next');
    final close = api
        .lookupFunction<
          Void Function(Pointer<Void>),
          void Function(Pointer<Void>)
        >('playmaker_read_close');
    final error = api
        .lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>(
          'playmaker_video_error',
        );
    final name = path.toNativeUtf8();
    final clip = open(name, _side, from, seconds);
    malloc.free(name);
    if (clip == nullptr) {
      out.send(error().toDartString());
      return;
    }
    final inbox = ReceivePort();
    out.send((inbox.sendPort, length(clip)));
    final jpeg = malloc<Pointer<Uint8>>(), size = malloc<Int32>();
    final time = malloc<Double>();
    await for (final more in inbox) {
      if (more != true) break;
      final got = next(clip, jpeg, size, time);
      if (got < 0) {
        out.send(error().toDartString());
      } else if (got == 0) {
        out.send(null);
      } else {
        final picture = jpeg.value.asTypedList(size.value);
        out.send((TransferableTypedData.fromList([picture]), time.value));
      }
    }
    inbox.close();
    close(clip);
    malloc.free(jpeg);
    malloc.free(size);
    malloc.free(time);
    out.send(null);
  } catch (e) {
    out.send('$e');
  }
}

/// Which video belongs to which move.
extension Footages on Library {
  static final _keys = RegExp(r'^([a-f0-9]{32}|lesson-\d+)$');
  File reelOf(String key) {
    if (!_keys.hasMatch(key)) throw const FormatException('Bad identifier');
    return file('footage/$key.reel');
  }

  File _notes(String key) =>
      File(reelOf(key).path.replaceFirst(RegExp(r'\.reel$'), '.json'));

  /// What is known about the video of [key], or null when there is none.
  Footage? footage(String key) {
    if (!reelOf(key).existsSync()) return null;
    try {
      return Footage.parse(jsonDecode(_notes(key).readAsStringSync()));
    } catch (_) {
      return Footage('');
    }
  }

  void saveFootage(String key, Footage f) {
    reelOf(key).parent.createSync(recursive: true);
    write('footage/$key.json', jsonEncode(f));
  }

  void dropFootage(String key) {
    for (final f in [reelOf(key), _notes(key)]) {
      if (f.existsSync()) f.deleteSync();
    }
  }

  /// Lets videos go whose move left the trash for good. The original video
  /// of the coach is somewhere else and never touched.
  void sweepFootage() {
    final folder = Directory('${directory.path}/footage');
    if (!folder.existsSync()) return;
    final bin = Directory('${directory.path}/trash');
    final scrapped = [
      if (bin.existsSync())
        for (final f in bin.listSync()) f.uri.pathSegments.last,
    ];
    for (final f in folder.listSync(followLinks: false).whereType<File>()) {
      final key = f.uri.pathSegments.last.split('.').first;
      if (!RegExp(r'^[a-f0-9]{32}$').hasMatch(key)) continue;
      if (file('footwork/$key.move').existsSync()) continue;
      if (scrapped.any((name) => name.endsWith('.$key'))) continue;
      f.deleteSync();
    }
  }
}
