import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'version.dart';

/// One thing that went wrong, as a text on this device.
class Report {
  final File file;
  final DateTime when;
  const Report(this.file, this.when);
  String get text {
    try {
      return file.readAsStringSync();
    } on FileSystemException {
      return '';
    }
  }
}

/// Keeps what went wrong as small texts beside the library. They never leave
/// the device by themselves.
class Reports {
  static const most = 20, longest = 12000;
  final Directory directory;

  /// Says that a new one was kept.
  final fresh = ValueNotifier<Report?>(null);
  final _known = <String>{};
  Reports(this.directory);

  static Reports? all;

  /// From here on, whatever goes wrong in the app is kept. It is also still
  /// printed, as before.
  static void watch(Reports reports) {
    all = reports;
    final show = FlutterError.onError;
    FlutterError.onError = (details) {
      show?.call(details);
      // A picture that could not be read and the like is no failure.
      if (!details.silent)
        reports.add(
          details.exception,
          details.stack,
          details.context?.toDescription(),
        );
    };
    final before = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (error, stack) {
      reports.add(error, stack);
      final handled = before?.call(error, stack) ?? false;
      if (!handled) debugPrint('$error\n$stack');
      return true;
    };
  }

  /// Takes the user's own folders and name out of a text.
  static String clean(String text, [Map<String, String>? environment]) {
    final env = environment ?? Platform.environment;
    var out = text;
    for (final key in ['HOME', 'USERPROFILE']) {
      final home = env[key];
      if (home != null && home.length > 3) {
        out = out
            .replaceAll(home, '~')
            .replaceAll(home.replaceAll(r'\', '/'), '~')
            .replaceAll(Uri.file(home, windows: home.contains(r'\')).path, '~');
      }
    }
    // Any other home folder, whoever's it is.
    out = out.replaceAllMapped(
      RegExp(r'(/home/|/Users/|[A-Za-z]:[\\/]Users[\\/])[^/\\\s]+'),
      (m) => '~',
    );
    for (final key in ['USER', 'USERNAME', 'LOGNAME']) {
      final name = env[key];
      if (name != null && name.length > 2)
        out = out.replaceAll(
          RegExp('\\b${RegExp.escape(name)}\\b', caseSensitive: false),
          '(user)',
        );
    }
    return out;
  }

  /// These quote the file they failed on, which may hold a play or its name.
  static String describe(Object error) => switch (error) {
    FormatException(:final message, :final offset) =>
      'FormatException: ${message.split('\n').first}'
          '${offset == null ? '' : ' (at $offset)'}',
    FileSystemException(:final message, :final osError) =>
      '${error.runtimeType}: $message'
          '${osError == null ? '' : ' (${osError.message}, ${osError.errorCode})'}',
    _ => '$error',
  };

  /// Never fails itself: with a full disk there is just no report.
  void add(Object error, StackTrace? stack, [String? during, DateTime? now]) {
    try {
      final time = now ?? DateTime.now();
      final trace = '${stack ?? ''}'.trim().split('\n').take(60).join('\n');
      // The same trouble on every frame is one report.
      final first = trace.split('\n').take(6).join('\n');
      if (!_known.add('${error.runtimeType}\n$first') || _known.length > most)
        return;
      var text = clean(
        [
          '$appName $version',
          '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
          time.toIso8601String().substring(0, 19),
          if (during != null) 'While $during',
          '',
          describe(error),
          '',
          trace,
          '',
        ].join('\n'),
      );
      if (text.length > longest) text = '${text.substring(0, longest)}\n...';
      directory.createSync(recursive: true);
      // Always after the ones kept, or it would be the first to go.
      final last = read().firstOrNull?.when.millisecondsSinceEpoch ?? 0;
      final at = max(time.millisecondsSinceEpoch, last + 1);
      final file = File('${directory.path}/$at.txt')
        ..writeAsStringSync(text, flush: true);
      for (final old in read().skip(most)) {
        old.file.deleteSync();
      }
      fresh.value = Report(file, time);
    } catch (_) {
      // Nothing more to do.
    }
  }

  /// The kept ones, last first.
  List<Report> read() {
    try {
      return [
        for (final f in directory.listSync().whereType<File>())
          if (RegExp(r'(\d{1,15})\.txt$').firstMatch(f.path) case final m?)
            Report(f, DateTime.fromMillisecondsSinceEpoch(int.parse(m[1]!))),
      ]..sort((a, b) => b.when.compareTo(a.when));
    } on FileSystemException {
      return [];
    }
  }

  void remove(Iterable<Report> list) {
    for (final r in list) {
      if (r.file.existsSync()) r.file.deleteSync();
    }
  }
}
