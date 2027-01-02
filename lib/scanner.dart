import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui' as ui;
import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'codes.dart';
import 'version.dart';

/// Why there is no picture.
enum Hitch {
  /// There is no camera.
  missing,

  /// The coach said no, and can be asked again.
  refused,

  /// The coach said no, and only the settings of the device can change it.
  barred,

  /// Another program has it, or it was taken out.
  busy,

  /// This kind of device cannot do it yet.
  unable,
}

/// The camera while a code is looked for. Its pictures are only shown and
/// read, never kept.
abstract class Scanner extends ChangeNotifier {
  /// What a code said.
  ValueChanged<Uint8List>? onCode;
  ui.Image? picture;
  Hitch? trouble;
  bool _closed = false;

  /// Whether there is another camera to change to.
  bool get several => false;
  Scanner();

  /// Another one for tests.
  @visibleForTesting
  static Scanner Function()? substitute;
  factory Scanner.here() =>
      substitute?.call() ??
      (Platform.isAndroid
          ? _PhoneScanner()
          : Platform.isLinux || Platform.isWindows
          ? _DeskScanner()
          : _NoScanner());

  Future<void> start();
  void stop();
  void change() {}

  /// Opens the settings where a refusal can be taken back.
  Future<void> settings() async {}

  void fail(Hitch why) {
    if (_closed) return;
    stop();
    trouble = why;
    notifyListeners();
  }

  /// Since when every picture is black: a cover or a switch of the computer.
  DateTime? _dark;
  bool get covered =>
      _dark != null &&
      DateTime.now().difference(_dark!) > const Duration(milliseconds: 1500);

  static bool _black(Uint8List rgba) {
    for (int i = 0; i < rgba.length; i += 4 * 97) {
      if (rgba[i] > 20 || rgba[i + 1] > 20 || rgba[i + 2] > 20) return false;
    }
    return true;
  }

  bool _drawing = false;
  void show(Uint8List rgba, int width, int height) {
    // Better to miss one than to fall behind.
    if (_drawing || _closed) return;
    _drawing = true;
    _dark = _black(rgba) ? _dark ?? DateTime.now() : null;
    ui.decodeImageFromPixels(rgba, width, height, ui.PixelFormat.rgba8888, (
      image,
    ) {
      _drawing = false;
      if (_closed) return image.dispose();
      picture?.dispose();
      picture = image;
      trouble = null;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _closed = true;
    stop();
    picture?.dispose();
    picture = null;
    super.dispose();
  }
}

class _NoScanner extends Scanner {
  @override
  Future<void> start() async => fail(Hitch.unable);
  @override
  void stop() {}
}

/// Android, through Scanner.kt.
class _PhoneScanner extends Scanner {
  static const _camera = MethodChannel('playmaker/camera');
  bool _on = false;
  @override
  Future<void> start() async {
    _on = true;
    _camera.setMethodCallHandler((call) async {
      if (!_on) return;
      switch (call.method) {
        case 'code':
          onCode?.call(call.arguments as Uint8List);
        case 'view':
          final [int width, int height, Uint8List data] =
              call.arguments as List;
          show(data, width, height);
        case 'failed':
          fail(call.arguments == 'missing' ? Hitch.missing : Hitch.busy);
      }
    });
    try {
      final answer = await _camera.invokeMethod<String>('start');
      // It was closed while Android was asking.
      if (!_on) return stop();
      if (answer != 'open') {
        fail(answer == 'barred' ? Hitch.barred : Hitch.refused);
      }
    } catch (_) {
      fail(Hitch.busy);
    }
  }

  @override
  void stop() {
    _on = false;
    unawaited(_camera.invokeMethod<void>('stop').catchError((_) {}));
  }

  @override
  Future<void> settings() => _camera.invokeMethod<void>('settings');
}

@Native<Int32 Function()>(
  symbol: 'playmaker_camera_count',
  assetId: 'package:playmaker/codes.dart',
)
external int _count();
@Native<Pointer<Void> Function(Int32)>(
  symbol: 'playmaker_camera_open',
  assetId: 'package:playmaker/codes.dart',
)
external Pointer<Void> _open(int which);
@Native<Int32 Function(Pointer<Void>)>(
  symbol: 'playmaker_camera_state',
  assetId: 'package:playmaker/codes.dart',
)
external int _state(Pointer<Void> camera);
@Native<Int32 Function(Pointer<Void>, Pointer<Uint8>, Int32)>(
  symbol: 'playmaker_camera_code',
  assetId: 'package:playmaker/codes.dart',
)
external int _code(Pointer<Void> camera, Pointer<Uint8> out, int room);
@Native<Int32 Function(Pointer<Void>, Pointer<Uint8>)>(
  symbol: 'playmaker_camera_view',
  assetId: 'package:playmaker/codes.dart',
)
external int _view(Pointer<Void> camera, Pointer<Uint8> out);
@Native<Void Function(Pointer<Void>)>(
  symbol: 'playmaker_camera_close',
  assetId: 'package:playmaker/codes.dart',
)
external void _close(Pointer<Void> camera);

/// The webcam of a computer, which works on a thread of its own.
class _DeskScanner extends Scanner {
  static int _which = 0;
  int _all = 0;
  Pointer<Void>? _camera;
  Timer? _timer;
  @override
  bool get several => _all > 1;
  @override
  Future<void> start() async {
    _all = await Isolate.run(_count);
    if (_closed || _camera != null) return;
    if (_all == 0) return fail(Hitch.missing);
    _camera = _open(_which);
    _timer = Timer.periodic(const Duration(milliseconds: 15), (_) => _look());
  }

  // Kept for the next time.
  static final _rgba = malloc<Uint8>(640 * 640 * 4);
  void _look() => using((a) {
    final code = a<Uint8>(Code.most);
    while (_camera != null) {
      final size = _code(_camera!, code, Code.most);
      if (size == 0) break;
      onCode?.call(Uint8List.fromList(code.asTypedList(size)));
    }
    if (_camera == null) return;
    final state = _state(_camera!);
    if (state < 0)
      return fail(switch (state) {
        -1 => Hitch.missing,
        -3 => Hitch.barred,
        _ => Hitch.busy,
      });
    final size = _view(_camera!, _rgba);
    if (size == 0) return;
    final width = size >> 16, height = size & 0xffff;
    show(
      Uint8List.fromList(_rgba.asTypedList(width * height * 4)),
      width,
      height,
    );
  });

  @override
  void change() {
    _which++;
    stop();
    start();
  }

  @override
  void stop() {
    _timer?.cancel();
    if (_camera case final camera?) _close(camera);
    _camera = null;
  }
}

/// Makes this window as bright as it goes, where that is possible.
Future<void> brighten(bool on) async {
  if (!handheld || Platform.environment.containsKey('FLUTTER_TEST')) return;
  try {
    await const MethodChannel('playmaker/files').invokeMethod('bright', on);
  } catch (_) {
    // It stays as bright as it was.
  }
}
