import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'model.dart';
import 'storage.dart';
import 'version.dart';

/// A version that can be downloaded.
class Release {
  final String version, page;
  const Release(this.version, this.page);

  static const home = 'https://github.com/JoaoGabrielGomes14/playmaker/';
  static final feed = Uri.parse(
    'https://api.github.com/repos/JoaoGabrielGomes14/playmaker/releases?per_page=20',
  );

  /// The parts of 3.1.0-beta.2 as 3, 1, 0, 2. A finished version comes after
  /// all of its betas. Null for anything else.
  static List<int>? parts(String version) {
    final m = RegExp(
      r'^v?(\d{1,4})\.(\d{1,4})\.(\d{1,4})(?:-beta\.(\d{1,4}))?$',
    ).firstMatch(version);
    if (m == null) return null;
    return [
      for (var i = 1; i < 4; i++) int.parse(m[i]!),
      m[4] == null ? 1 << 20 : int.parse(m[4]!),
    ];
  }

  static int compare(List<int> a, List<int> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return a[i].compareTo(b[i]);
    }
    return 0;
  }

  /// The newest one after [current] in GitHub's list. The normal app never
  /// hears of betas.
  static Release? newest(Object? list, String current) {
    final own = parts(current);
    if (list is! List || own == null) return null;
    final betas = current.contains('-beta');
    Release? best;
    var top = own;
    for (final r in list) {
      if (r is! Map || r['draft'] == true) continue;
      final tag = r['tag_name'], page = r['html_url'];
      if (tag is! String || page is! String || !page.startsWith(home)) continue;
      if (!betas && (r['prerelease'] == true || tag.contains('-'))) continue;
      final found = parts(tag);
      if (found == null || compare(found, top) <= 0) continue;
      top = found;
      best = Release(tag.replaceFirst('v', ''), page);
    }
    return best;
  }
}

/// Asks GitHub for its list of releases. Nothing about the coach or the
/// device goes along.
Future<String> askGitHub() async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
  try {
    final request = await client.getUrl(Release.feed);
    // GitHub answers only programs that give a name.
    request.headers
      ..set(HttpHeaders.userAgentHeader, 'Playmaker')
      ..set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
    final answer = await request.close();
    if (answer.statusCode != 200)
      throw HttpException('${answer.statusCode}', uri: Release.feed);
    final text = StringBuffer();
    await for (final part in answer.transform(utf8.decoder)) {
      text.write(part);
      if (text.length > 2000000) throw const FormatException('Too long');
    }
    return text.toString();
  } finally {
    client.close(force: true);
  }
}

extension Updates on Library {
  Json get _state {
    try {
      return jsonDecode(file('updates').readAsStringSync()) as Json;
    } catch (_) {
      return {};
    }
  }

  void _put(String key, Object value) =>
      write('updates', jsonEncode({..._state, key: value}));

  bool get checksUpdates => _state['off'] != true;
  set checksUpdates(bool on) => _put('off', !on);

  /// This version is known and not wanted: not a word about it again.
  void skipUpdate(Release r) => _put('skip', r.version);

  /// Looks once a day. Without internet, or with any trouble, there is
  /// simply no news.
  Future<Release?> update({
    Future<String> Function() ask = askGitHub,
    String current = version,
    DateTime? now,
  }) async {
    try {
      if (!checksUpdates) return null;
      final time = (now ?? DateTime.now()).millisecondsSinceEpoch;
      final last = _state['asked'];
      final early =
          last is int && time >= last && time - last < 24 * 3600 * 1000;
      if (!early) {
        final list = jsonDecode(
          await ask().timeout(const Duration(seconds: 15)),
        );
        // Turned off while it was looking.
        if (!checksUpdates) return null;
        // Such as a refusal: what was found before stays.
        if (list is! List) return null;
        final found = Release.newest(list, current);
        write(
          'updates',
          jsonEncode({
            ..._state,
            'asked': time,
            'found': found == null ? null : [found.version, found.page],
          }),
        );
      }
      // What was found stays known, but not after it was installed.
      if (_state['found'] case [final String v, final String page]) {
        final a = Release.parts(v), b = Release.parts(current);
        if (a != null &&
            b != null &&
            Release.compare(a, b) > 0 &&
            page.startsWith(Release.home) &&
            _state['skip'] != v)
          return Release(v, page);
      }
    } catch (_) {
      // It looks again next time.
    }
    return null;
  }
}

/// Opens a page in the browser of the device.
Future<bool> browse(String page) async {
  if (!page.startsWith('https://')) return false;
  try {
    if (Platform.isAndroid) {
      await files.invokeMethod('browse', page);
      return true;
    }
    final (program, words) = Platform.isWindows
        ? ('rundll32', ['url.dll,FileProtocolHandler', page])
        : ('xdg-open', [page]);
    await Process.start(program, words, mode: ProcessStartMode.detached);
    return true;
  } catch (_) {
    return false;
  }
}
