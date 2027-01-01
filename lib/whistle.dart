import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'storage.dart';
import 'version.dart';

/// Sounds for the sideline, made here, so they need no files and no plugin.
abstract final class Whistle {
  static const rate = 44100;

  /// Tests listen here instead of making noise.
  static void Function(bool long)? heard;

  /// A referee's whistle: two close high tones and the pea that chops them.
  static final Int16List blow = _tone(.95, (t) {
    final pea = .62 + .38 * math.sin(2 * math.pi * 34 * t);
    final bend = 60 * math.sin(2 * math.pi * 34 * t) / (2 * math.pi * 34);
    return pea *
        (.55 * math.sin(2 * math.pi * (2750 * t + bend)) +
            .35 * math.sin(2 * math.pi * (3130 * t + bend)) +
            .10 * math.sin(2 * math.pi * 5500 * t));
  });

  /// A short beep before the time is up.
  static final Int16List beep = _tone(
    .16,
    (t) => .7 * math.sin(2 * math.pi * 1050 * t),
  );

  static Int16List _tone(double seconds, double Function(double) wave) {
    final n = (seconds * rate).round(), out = Int16List(n);
    for (var i = 0; i < n; i++) {
      final t = i / rate;
      // Soft edges, or it would click.
      final edge = math.min(1.0, math.min(t, seconds - t) / .012);
      out[i] = (wave(t) * edge * 30000).round().clamp(-32767, 32767);
    }
    return out;
  }

  /// As a WAV file, which Windows plays from memory.
  static Uint8List wav(Int16List sound) {
    final data = sound.buffer.asUint8List(), head = ByteData(44);
    void word(int at, String s) {
      for (var i = 0; i < 4; i++) {
        head.setUint8(at + i, s.codeUnitAt(i));
      }
    }

    word(0, 'RIFF');
    head.setUint32(4, 36 + data.length, Endian.little);
    word(8, 'WAVE');
    word(12, 'fmt ');
    head
      ..setUint32(16, 16, Endian.little)
      ..setUint16(20, 1, Endian.little)
      ..setUint16(22, 1, Endian.little)
      ..setUint32(24, rate, Endian.little)
      ..setUint32(28, rate * 2, Endian.little)
      ..setUint16(32, 2, Endian.little)
      ..setUint16(34, 16, Endian.little);
    word(36, 'data');
    head.setUint32(40, data.length, Endian.little);
    return Uint8List.fromList([...head.buffer.asUint8List(), ...data]);
  }

  /// Plays without waiting. A device that cannot stays silent.
  static Future<void> play({bool long = true}) async {
    if (heard case final listen?) return listen(long);
    final sound = long ? blow : beep;
    try {
      if (handheld) {
        await files.invokeMethod(
          'sound',
          Platform.isIOS ? wav(sound) : sound.buffer.asUint8List(),
        );
      } else if (Platform.isWindows) {
        _windows(wav(sound));
      } else if (Platform.isLinux) {
        await Isolate.run(() => _linux(sound));
      }
    } catch (_) {
      // The timer still shows it.
    }
  }

  static final _kept = <int, Pointer<Uint8>>{};
  static void _windows(Uint8List wav) {
    // It plays on after this returns, so the memory has to stay.
    final data = _kept[wav.length] ??= calloc<Uint8>(wav.length)
      ..asTypedList(wav.length).setAll(0, wav);
    final play = DynamicLibrary.open('winmm.dll')
        .lookupFunction<
          Int32 Function(Pointer<Uint8>, Pointer<Void>, Uint32),
          int Function(Pointer<Uint8>, Pointer<Void>, int)
        >('PlaySoundW');
    const memory = 4, async = 1, silent = 2;
    play(data, nullptr, memory | async | silent);
  }

  /// Through PulseAudio's simple interface, which PipeWire also answers.
  static void _linux(Int16List sound) {
    final lib = DynamicLibrary.open('libpulse-simple.so.0');
    final open = lib
        .lookupFunction<
          Pointer<Void> Function(
            Pointer<Utf8>,
            Pointer<Utf8>,
            Int32,
            Pointer<Utf8>,
            Pointer<Utf8>,
            Pointer<_Spec>,
            Pointer<Void>,
            Pointer<Void>,
            Pointer<Int32>,
          ),
          Pointer<Void> Function(
            Pointer<Utf8>,
            Pointer<Utf8>,
            int,
            Pointer<Utf8>,
            Pointer<Utf8>,
            Pointer<_Spec>,
            Pointer<Void>,
            Pointer<Void>,
            Pointer<Int32>,
          )
        >('pa_simple_new');
    final write = lib
        .lookupFunction<
          Int32 Function(Pointer<Void>, Pointer<Void>, Size, Pointer<Int32>),
          int Function(Pointer<Void>, Pointer<Void>, int, Pointer<Int32>)
        >('pa_simple_write');
    final drain = lib
        .lookupFunction<
          Int32 Function(Pointer<Void>, Pointer<Int32>),
          int Function(Pointer<Void>, Pointer<Int32>)
        >('pa_simple_drain');
    final free = lib
        .lookupFunction<
          Void Function(Pointer<Void>),
          void Function(Pointer<Void>)
        >('pa_simple_free');
    using((a) {
      final spec = a<_Spec>();
      spec.ref
        ..format = 3
        ..rate = rate
        ..channels = 1;
      final name = 'Playmaker'.toNativeUtf8(allocator: a);
      final to = open(
        nullptr,
        name,
        1,
        nullptr,
        name,
        spec,
        nullptr,
        nullptr,
        nullptr,
      );
      if (to == nullptr) return;
      final data = a<Int16>(sound.length)
        ..asTypedList(sound.length).setAll(0, sound);
      write(to, data.cast(), sound.length * 2, nullptr);
      drain(to, nullptr);
      free(to);
    });
  }
}

final class _Spec extends Struct {
  @Int32()
  external int format;
  @Uint32()
  external int rate;
  @Uint8()
  external int channels;
}

/// Keeps the screen on while something runs that is looked at from afar.
abstract final class Awake {
  static Process? _holder;
  static int _wanted = 0;
  static Future<void> hold() async {
    _wanted++;
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      if (handheld) {
        await files.invokeMethod('awake', true);
      } else if (Platform.isWindows) {
        _windows(0x80000003);
      } else if (Platform.isLinux && _holder == null) {
        // It ends by itself when the app does.
        final p = await Process.start('systemd-inhibit', [
          '--what=idle',
          '--who=Playmaker',
          '--why=Practice',
          'tail',
          '--pid=$pid',
          '-f',
          '/dev/null',
        ]);
        unawaited(p.stdout.drain<void>());
        unawaited(p.stderr.drain<void>());
        if (_wanted == 0 || _holder != null) {
          p.kill();
        } else {
          _holder = p;
        }
      }
    } catch (_) {
      // The screen turns off as it always does.
    }
  }

  static Future<void> release() async {
    if (_wanted > 0) _wanted--;
    if (_wanted > 0 || Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      if (handheld) {
        await files.invokeMethod('awake', false);
      } else if (Platform.isWindows) {
        _windows(0x80000000);
      }
      _holder?.kill();
      _holder = null;
    } catch (_) {
      // It ends with the app.
    }
  }

  static void _windows(int state) => DynamicLibrary.open('kernel32.dll')
      .lookupFunction<Uint32 Function(Uint32), int Function(int)>(
        'SetThreadExecutionState',
      )(state);
}
