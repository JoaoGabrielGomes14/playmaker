import 'dart:io';
import 'dart:ui' show FramePhase;
import 'package:flutter/scheduler.dart';

/// Opt-in measurements of the installed app, for finding what makes a frame
/// slow. Nothing happens unless the environment asks for it:
///   PLAYMAKER_FRAMES=<file>   writes every frame's timing to the file
///   PLAYMAKER_OFF=a,b         leaves one part out, to see what it costs:
///                             shadows, bloom, msaa, grade, light, fans, wall,
///                             guides, adapt (the automatic detail steps)
/// tool/frames.py turns the file into frame rates and costs.
abstract final class Bench {
  static final String? _file = _read('PLAYMAKER_FRAMES');
  static final Set<String> off = {
    ...?_read('PLAYMAKER_OFF')?.split(',').map((s) => s.trim()),
  };
  static bool get on => _file != null;
  static bool without(String part) => off.contains(part);

  /// Time spent on the UI thread in each part since the last line.
  static final pose = Stopwatch(), fans = Stopwatch(), scene = Stopwatch();
  static final guides = Stopwatch(), view = Stopwatch();

  /// 3D paints and UI frames since the last line. More paints than frames
  /// means a view paints itself again while it paints.
  static int painted = 0, drawn = 0;

  static IOSink? _sink;

  /// Writes a moment worth knowing, such as a step down in detail.
  static void mark(String what) => _sink?.writeln('# $what');

  static String? _read(String name) {
    try {
      final v = Platform.environment[name];
      return v == null || v.isEmpty ? null : v;
    } catch (_) {
      return null;
    }
  }

  /// Starts the log, if the environment asks for one.
  static void start() {
    final file = _file;
    if (file == null) return;
    final sink = _sink = File(file).openWrite();
    sink.writeln('# off=${off.join('+')}');
    SchedulerBinding.instance.addPersistentFrameCallback((_) => drawn++);
    SchedulerBinding.instance.addTimingsCallback((frames) {
      for (final f in frames) {
        sink.writeln(
          'f,${f.timestampInMicroseconds(FramePhase.vsyncStart)},'
          '${f.buildDuration.inMicroseconds},'
          '${f.rasterDuration.inMicroseconds},'
          '${f.timestampInMicroseconds(FramePhase.rasterFinish)}',
        );
      }
      if (frames.isEmpty) return;
      sink.writeln(
        'p,${frames.last.timestampInMicroseconds(FramePhase.rasterFinish)},'
        '$painted,$drawn,${pose.elapsedMicroseconds},'
        '${fans.elapsedMicroseconds},${scene.elapsedMicroseconds},'
        '${guides.elapsedMicroseconds},${view.elapsedMicroseconds}',
      );
      for (final s in [pose, fans, scene, guides, view]) {
        s.reset();
      }
      painted = drawn = 0;
    });
  }
}
