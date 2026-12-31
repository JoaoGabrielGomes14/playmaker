// A library that several coaches share through a folder they already sync.
//
// Every version of a play or move is a file of its own that never changes, so
// two coaches never write the same file, whatever the sync service does. A
// version names all the ones it follows. If two follow the same one, both
// coaches changed it, and somebody decides.
import 'dart:convert';
import 'dart:io';

import 'filing.dart';
import 'merge.dart';
import 'model.dart';
import 'pack.dart';
import 'roster.dart';
import 'storage.dart';
import 'version.dart';

/// The folder, wherever it is.
abstract class Depot {
  /// Shown to the coach.
  String get name;
  Json toJson();
  Future<List<String>> names();
  Future<String> read(String name);
  Future<void> write(String name, String text);
  Future<void> drop(String name);

  static Depot parse(Json j) => switch (j) {
    {'path': final String path} => FolderDepot(path),
    {'tree': final String tree, 'name': final String name} => TreeDepot(
      tree,
      name,
    ),
    _ => throw const FormatException('Unknown folder'),
  };

  /// Lets the coach choose one. Null when they do not.
  static Future<Depot?> choose(Future<String?> Function() ask) async {
    if (handheld) {
      final found = await files.invokeMapMethod<String, String>('folder');
      return found == null ? null : TreeDepot(found['tree']!, found['name']!);
    }
    final path = await ask();
    return path == null ? null : FolderDepot(path);
  }
}

/// More than any play or move needs, floor picture included.
const _most = 24 * 1024 * 1024;

class FolderDepot extends Depot {
  final String path;
  FolderDepot(this.path);
  @override
  String get name => path;
  @override
  Json toJson() => {'path': path};
  File _file(String name) => File('$path${Platform.pathSeparator}$name');
  @override
  Future<List<String>> names() async => [
    await for (final f in Directory(path).list(followLinks: false))
      if (f is File) f.uri.pathSegments.last,
  ];
  @override
  Future<String> read(String name) async {
    final file = _file(name);
    if (await file.length() > _most) throw const FormatException('Too large');
    return file.readAsString();
  }

  @override
  Future<void> write(String name, String text) async {
    // Under its name only once it is whole.
    final part = _file('$name.part');
    await part.writeAsString(text, flush: true);
    await part.rename(_file(name).path);
  }

  @override
  Future<void> drop(String name) => _file(name).delete();
}

/// A folder Android gave access to.
class TreeDepot extends Depot {
  final String tree;
  @override
  final String name;
  TreeDepot(this.tree, this.name);
  @override
  Json toJson() => {'tree': tree, 'name': name};
  @override
  Future<List<String>> names() async =>
      await files.invokeListMethod<String>('list', {'tree': tree}) ?? const [];
  @override
  Future<String> read(String name) async => (await files.invokeMethod<String>(
    'get',
    {'tree': tree, 'name': name, 'most': _most},
  ))!;
  @override
  Future<void> write(String name, String text) =>
      files.invokeMethod('put', {'tree': tree, 'name': name, 'text': text});
  @override
  Future<void> drop(String name) =>
      files.invokeMethod('drop', {'tree': tree, 'name': name});
}

/// One version of one thing. Without a [thing], it was taken out.
class Revision {
  final String key, mark, by;
  final Set<String> before;
  final DateTime at;
  final Object? thing;
  final Json raw;
  Revision._(
    this.key,
    this.mark,
    this.by,
    this.before,
    this.at,
    this.thing,
    this.raw,
  );

  static final _name = RegExp(
    r'^(play|move|routine|plan|team)-([a-zA-Z0-9_-]{1,80})\.([0-9a-f]{1,8}-[0-9a-f]{1,16})\.club$',
  );
  static bool fits(String name) => _name.hasMatch(name);
  String get file => '${key.replaceFirst('/', '-')}.$mark.club';

  /// Reads a file of the folder. One that is still arriving does not match
  /// the mark in its name and is refused.
  factory Revision.parse(String name, String text) {
    final m = _name.firstMatch(name);
    if (m == null || digest(text) != m[3])
      throw const FormatException('Not complete');
    final j = jsonDecode(text) as Json, key = '${m[1]}/${m[2]}';
    if (j['club'] != 1 || j['key'] != key)
      throw const FormatException('Unknown version');
    final thing = j['thing'] == null
        ? null
        : readThing(kindOf(key), j['thing']);
    if (thing != null && keyOf(thing) != key)
      throw const FormatException('Another thing');
    return Revision._(
      key,
      m[3]!,
      Filed.clean(j['by'] is String ? j['by'] : ''),
      {...(j['before'] as List).cast<String>()},
      DateTime.fromMillisecondsSinceEpoch(j['at'] as int),
      thing,
      j,
    );
  }

  static (String, String) write(
    String key,
    Object? thing,
    Iterable<Revision> follows,
    String by,
    DateTime at,
  ) {
    final text = jsonEncode({
      'club': 1,
      'key': key,
      'by': by,
      'at': at.millisecondsSinceEpoch,
      'before': {
        for (final r in follows) ...[r.mark, ...r.before],
      }.take(300).toList(),
      'thing': switch (thing) {
        null => null,
        final Play p => jsonDecode(Library.bundle([p])),
        _ => thing,
      },
    });
    return ('${key.replaceFirst('/', '-')}.${digest(text)}.club', text);
  }
}

/// One thing of the club beside what is here.
class Shared extends Arrival {
  /// All the versions nobody has followed yet, the newest first.
  final List<Revision> heads;
  final Revision? from;
  Shared(
    super.key,
    super.meet,
    super.here,
    super.there,
    this.heads, [
    this.from,
  ]);
}

/// How the library of a coach stands to the one of the club.
class Club {
  final Library library;
  final Depot depot;

  /// How the others see who changed something. May be empty.
  String me;

  /// What this library and the club last had in common.
  final Map<String, Json> _base;
  final _known = <String, Revision>{};
  List<Shared> all = [];

  /// Files that are not complete yet or cannot be read, and things that were
  /// in the folder and are not there now.
  int arriving = 0, missing = 0;
  Club(this.library, this.depot, {this.me = ''}) : _base = {};
  Club._(this.library, this.depot, this.me, this._base);

  /// The one this device belongs to, if any.
  static Club? joined(Library lib) {
    try {
      final j = jsonDecode(lib.file('club').readAsStringSync()) as Json;
      return Club._(
        lib,
        Depot.parse(j['place'] as Json),
        j['me'] as String? ?? '',
        (j['base'] as Map).cast<String, Json>(),
      );
    } catch (_) {
      return null;
    }
  }

  void keep() => library.write(
    'club',
    jsonEncode({'place': depot.toJson(), 'me': me, 'base': _base}),
  );

  /// This device goes on alone. Everything stays, here and in the folder.
  void leave() => library.file('club').deleteSync();

  Object? _common(String key) {
    try {
      final j = _base[key];
      return j == null ? null : readThing(kindOf(key), j['thing']);
    } catch (_) {
      return null;
    }
  }

  void _agree(String key, String mark, Object thing) {
    final json = jsonDecode(jsonEncode(thing)) as Json;
    // The pictures of the floors are kept with the floors.
    _base[key] = {'mark': mark, 'thing': json..remove('picture')};
  }

  /// Reads the folder and compares. Changes nothing the coach made.
  Future<void> look() async {
    final names = (await depot.names()).where(Revision.fits).toSet();
    _known.removeWhere((name, _) => !names.contains(name));
    arriving = 0;
    for (final name in names) {
      if (_known.containsKey(name)) continue;
      try {
        _known[name] = Revision.parse(name, await depot.read(name));
      } catch (_) {
        arriving++;
      }
    }
    _compare();
  }

  void _compare() {
    final versions = <String, List<Revision>>{};
    for (final r in _known.values) {
      (versions[r.key] ??= []).add(r);
    }
    final here = library.things();
    missing = _base.keys.where((k) => !versions.containsKey(k)).length;
    all = [
      for (final MapEntry(:key, value: list) in versions.entries)
        ?_stand(key, here[key], _heads(list)),
    ]..sort((a, b) => byName(a.name, b.name));
  }

  static List<Revision> _heads(List<Revision> list) {
    final old = {for (final r in list) ...r.before};
    return [
      for (final r in list)
        if (!old.contains(r.mark)) r,
    ]..sort((a, b) {
      final by = b.at.compareTo(a.at);
      return by != 0 ? by : a.mark.compareTo(b.mark);
    });
  }

  Shared? _stand(String key, Object? here, List<Revision> heads) {
    final live = heads.where((r) => r.thing != null).toList();
    final common = _common(key);
    if (live.isEmpty) {
      if (common == null || here == null) return null;
      return Shared(key, Meet.gone, here, null, heads, heads.firstOrNull);
    }
    if (here == null) {
      return Shared(
        key,
        common == null ? Meet.fresh : Meet.dropped,
        null,
        live.first.thing,
        heads,
        live.first,
      );
    }
    final own = contentOf(here);
    final was = common == null ? null : contentOf(common);
    final others = [
      for (final r in live)
        if (contentOf(r.thing!) case final c when c != own && c != was) r,
    ];
    if (others.isEmpty) {
      final match = live.where((r) => contentOf(r.thing!) == own).firstOrNull;
      return match != null
          ? Shared(key, Meet.same, here, match.thing, heads, match)
          : Shared(key, Meet.mine, here, live.first.thing, heads, live.first);
    }
    final there = others.first;
    // Someone followed what was in common, and nobody else did.
    final alone =
        common != null &&
        own == was &&
        live.every((r) => contentOf(r.thing!) != was);
    final sample = common == null && here is Play && here.changed == 0;
    return Shared(
      key,
      alone || sample ? Meet.newer : Meet.clash,
      here,
      there.thing,
      heads,
      there,
    );
  }

  Iterable<Shared> of(Meet m) => all.where((a) => a.meet == m);

  /// What came from the others and waits for a decision here.
  int get news => all
      .where(
        (a) => const {
          Meet.fresh,
          Meet.newer,
          Meet.clash,
          Meet.gone,
        }.contains(a.meet),
      )
      .length;
  bool get nothing => news == 0 && of(Meet.mine).isEmpty;

  Future<Revision> _send(
    String key,
    Object? thing,
    Iterable<Revision> follows,
  ) async {
    final (name, text) = Revision.write(
      key,
      thing,
      follows,
      me,
      DateTime.now(),
    );
    await depot.write(name, text);
    return _known[name] = Revision.parse(name, text);
  }

  /// Puts [things] into the club library.
  Future<void> add(Iterable<Object> things) async {
    try {
      for (final t in things) {
        final key = keyOf(t);
        final old = all.where((a) => a.key == key).firstOrNull;
        if (old != null && old.meet != Meet.gone) continue;
        final heads = _heads([
          for (final r in _known.values)
            if (r.key == key) r,
        ]);
        final sent = await _send(key, t, heads);
        _agree(key, sent.mark, t);
      }
    } finally {
      keep();
      _compare();
    }
  }

  /// Takes one thing out for everybody. Those who have it keep it.
  Future<void> remove(Shared a) async {
    await _send(a.key, null, a.heads);
    _base.remove(a.key);
    keep();
    _compare();
  }

  /// Brings both sides together. What is replaced here goes to the trash. If
  /// something fails, what was done stays, and the next time does the rest.
  Future<void> apply() async {
    try {
      for (final a in all.reversed.toList()) {
        await _settle(a);
      }
    } finally {
      keep();
      library.nameAll();
      library.changes.value++;
      _compare();
    }
    await tidy();
  }

  Future<void> _settle(Shared a) async {
    final there = a.there, from = a.from;
    switch (a.meet) {
      case Meet.same:
        _agree(a.key, from!.mark, a.here!);
      case Meet.fresh || Meet.newer:
        _take(a);
      case Meet.dropped:
        if (a.again) _take(a);
      case Meet.gone:
        _base.remove(a.key);
      case Meet.mine:
        final sent = await _send(a.key, a.here, a.heads);
        _agree(a.key, sent.mark, a.here!);
      case Meet.clash:
        // Only what was decided about is followed. If there is a third
        // version, it comes up the next time.
        final other = contentOf(there!);
        final settled = [
          for (final r in a.heads)
            if (r.thing == null ||
                contentOf(r.thing!) == other ||
                contentOf(r.thing!) == contentOf(a.here!) ||
                r.mark == _base[a.key]?['mark'])
              r,
        ];
        if (a.pick == Pick.mine) {
          final sent = await _send(a.key, a.here, settled);
          return _agree(a.key, sent.mark, a.here!);
        }
        if (a.pick == Pick.both) {
          final copy = readThing(kindOf(a.key), jsonDecode(jsonEncode(a.here)));
          library.take(
            renamed(copy, library.language.tr('{0} (mine)', nameOf(copy))),
          );
        }
        if (settled.length > 1) await _send(a.key, there, settled);
        _take(a);
    }
  }

  void _take(Shared a) {
    // A fresh one, since what is kept here can change.
    final json = a.from!.raw['thing'];
    library.take(readThing(kindOf(a.key), json), instead: a.here);
    _agree(a.key, a.from!.mark, readThing(kindOf(a.key), json));
  }

  /// Old versions that were followed long ago are not needed any more.
  Future<void> tidy({DateTime? now}) async {
    final limit = (now ?? DateTime.now()).subtract(const Duration(days: 60));
    final old = {for (final r in _known.values) ...r.before};
    for (final MapEntry(key: name, value: r) in [..._known.entries]) {
      if (!old.contains(r.mark) || !r.at.isBefore(limit)) continue;
      try {
        await depot.drop(name);
        _known.remove(name);
      } catch (_) {
        // It does no harm.
      }
    }
  }
}
