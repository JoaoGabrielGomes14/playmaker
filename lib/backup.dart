import 'dart:convert';
import 'dart:io';
import 'floors.dart';
import 'footwork.dart';
import 'formations.dart';
import 'handling.dart';
import 'language.dart';
import 'model.dart';
import 'pack.dart';
import 'plan.dart';
import 'roster.dart';
import 'storage.dart';
import 'trash.dart';
import 'version.dart';

/// Something in a backup, beside what this device has of it.
class Kept {
  final Scrap kind;

  /// A [Play], a [Work], a [Part] or a [Formation].
  final Object saved;

  /// The one here with the same identity but other content.
  final Object? here;

  /// When a move was last edited, for the order in the library.
  final DateTime? edited;
  Kept(this.kind, this.saved, {this.here, this.edited});
  String get name => switch (saved) {
    final Play p => p.name,
    final Item w => w.name,
    final Part p => p.name.isEmpty ? p.kind.name : p.name,
    final Formation f => f.name,
    _ => '',
  };
}

/// What to do with things that are different here and in the backup.
enum Clash { both, backup, mine }

/// One file with everything a coach made: the files of the library as they
/// are, and the pictures of the floors that the plays use.
class Backup {
  static const _plays = r'^[a-zA-Z0-9_-]+\.json$';
  static const _settings = ['language', 'appearance', 'defaults'];
  final DateTime made;
  final String app;
  final Map<String, (String, int)> _files;
  final Map<String, String> _pictures;
  Backup._(this.made, this.app, this._files, this._pictures);

  static bool recognizes(Object? data) =>
      data is Map && data.containsKey('backup');

  /// The whole library as the text of one file. Without [names] it leaves
  /// out the teams and who plays what.
  static String write(Library lib, {DateTime? now, bool names = true}) {
    final kept = <String, Object>{};
    void keep(File f, String name) {
      try {
        kept[name] = [
          f.readAsStringSync(),
          f.lastModifiedSync().millisecondsSinceEpoch,
        ];
      } on FormatException {
        // Not a text: a damaged file cannot be restored anyway.
      }
    }

    void folder(String path, String pattern) {
      final d = Directory('${lib.directory.path}/$path');
      if (!d.existsSync()) return;
      for (final f in d.listSync(followLinks: false).whereType<File>()) {
        final name = f.uri.pathSegments.last;
        if (RegExp(pattern).hasMatch(name)) keep(f, '$path$name');
      }
    }

    folder('', _plays);
    folder('footwork/', r'\.move$');
    folder('handling/', r'\.routine$');
    folder('practice/', r'\.plan$');
    if (names) folder('teams/', r'\.team$');
    folder('packs/', names ? r'^mine$|\.pack$' : r'^mine$');
    for (final name in [
      'handling/moves',
      'formations',
      'folders',
      if (names) 'lineups',
      ..._settings,
    ]) {
      if (lib.file(name).existsSync()) keep(lib.file(name), name);
    }
    final floors = {lib.look.floor, for (final p in lib.plays) p.look.floor};
    return jsonEncode({
      'backup': 1,
      'made': (now ?? DateTime.now()).millisecondsSinceEpoch,
      'app': version,
      'files': kept,
      'pictures': {
        for (final name in floors)
          if (Floors.all.bytes(name) case final bytes?)
            name: base64Encode(bytes),
      },
    });
  }

  factory Backup.parse(Object? data) {
    if (data is! Map || data['backup'] != 1 || data['files'] is! Map)
      throw const FormatException('Unknown backup');
    return Backup._(
      DateTime.fromMillisecondsSinceEpoch(data['made'] as int),
      '${data['app']}',
      {
        for (final e in (data['files'] as Map).entries)
          e.key as String: (e.value[0] as String, e.value[1] as int),
      },
      Map<String, String>.from(data['pictures'] as Map? ?? {}),
    );
  }
}

/// What restoring a backup would do here. Nothing happens before [apply].
class Restoring {
  final Library library;
  final Backup backup;

  /// Not on this device.
  final added = <Kept>[];

  /// Here too, with other content.
  final different = <Kept>[];

  /// How many are here just as they were saved.
  int same = 0;

  /// How many could not be read.
  int damaged = 0;
  var _folders = const <Object?>[];
  final _casts = <String, Cast>{};
  final _recipes = <Recipe>[];
  final _packs = <String, String>{};
  Look? _look;
  int? _theme;
  Language? _language;
  bool get settings => _look != null || _theme != null || _language != null;
  bool get nothing => added.isEmpty && different.isEmpty;

  /// The content alone: not when it was edited or its automatic picture.
  static String _content(Object o) {
    final j = jsonDecode(jsonEncode(o)) as Map<String, dynamic>;
    j.remove('changed');
    if (j['cover'] case {'custom': false}) j.remove('cover');
    return jsonEncode(j);
  }

  Restoring(this.library, this.backup) {
    void compare(Scrap kind, Object saved, Object? here, [int? time]) {
      final edited = time == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(time);
      if (here != null && _content(here) == _content(saved)) {
        same++;
      } else if (here == null || here is Play && here.changed == 0) {
        // A sample nobody touched is not the coach's work.
        added.add(Kept(kind, saved, here: here, edited: edited));
      } else {
        different.add(Kept(kind, saved, here: here, edited: edited));
      }
    }

    final moves = {for (final w in library.moves.read()) w.id: w};
    final movements = {for (final w in library.movements.read()) w.id: w};
    final plans = {for (final w in library.plans.read()) w.id: w};
    final teams = {for (final w in library.teams.read()) w.id: w};
    final casts = library.readCasts();
    final parts = {for (final p in library.readParts()) _content(p)};
    for (final MapEntry(key: name, value: (text, time))
        in backup._files.entries) {
      try {
        final id = name.split('/').last.split('.').first;
        if (RegExp(Backup._plays).hasMatch(name)) {
          final p = Play.decode(text);
          if (name != '${p.id}.json') throw const FormatException('Bad name');
          compare(Scrap.play, p, library.twin(p));
        } else if (name.startsWith('footwork/')) {
          if (!Exercise.validId(id)) throw const FormatException('Bad name');
          compare(Scrap.move, Exercise.decode(text)..id = id, moves[id], time);
        } else if (name.startsWith('handling/') && name.endsWith('.routine')) {
          if (!Exercise.validId(id)) throw const FormatException('Bad name');
          compare(
            Scrap.routine,
            Routine.decode(text)..id = id,
            movements[id],
            time,
          );
        } else if (name.startsWith('practice/')) {
          if (!Exercise.validId(id)) throw const FormatException('Bad name');
          compare(Scrap.plan, Plan.decode(text)..id = id, plans[id], time);
        } else if (name.startsWith('teams/')) {
          if (!Exercise.validId(id)) throw const FormatException('Bad name');
          compare(Scrap.team, Team.decode(text)..id = id, teams[id], time);
        } else if (name == 'lineups') {
          // Who plays goes along with the plays, where nothing is chosen here.
          for (final e in (jsonDecode(text) as Map).entries) {
            if (!casts.containsKey(e.key))
              _casts['${e.key}'] = Cast.parse(e.value);
          }
        } else if (name == 'packs/mine') {
          final own = {for (final r in library.readRecipes()) r.id};
          for (final j in jsonDecode(text)) {
            final r = Recipe.parse(j);
            if (!own.contains(r.id)) _recipes.add(r);
          }
        } else if (name.startsWith('packs/')) {
          if (!Exercise.validId(id)) throw const FormatException('Bad name');
          final j = jsonDecode(text) as Json;
          Pack.parse(j['file']);
          if (library.readPack(id) == null) _packs[id] = text;
        } else if (name == 'handling/moves') {
          for (final j in jsonDecode(text)) {
            final p = Part.parse(j);
            if (parts.contains(_content(p))) {
              same++;
            } else {
              added.add(Kept(Scrap.part, p));
            }
          }
        } else if (name == 'formations') {
          for (final j in jsonDecode(text)) {
            final f = Formation.parse(j);
            compare(
              Scrap.formation,
              f,
              library.formations.where((o) => o.id == f.id).firstOrNull,
            );
          }
        } else if (name == 'folders') {
          _folders = jsonDecode(text) as List;
        } else if (name == 'language') {
          final value = Language.fromCode(text.trim());
          if (value != library.language) _language = value;
        } else if (name == 'appearance') {
          final value = int.parse(text).clamp(0, 2);
          if (value != library.theme) _theme = value;
        } else if (name == 'defaults') {
          final value = Look.parse(jsonDecode(text));
          if (jsonEncode(value) != jsonEncode(library.look)) _look = value;
        }
      } catch (_) {
        damaged++;
      }
    }
    // The library shows the last edited first.
    int time(Kept k) => switch (k.saved) {
      final Play p => p.changed,
      _ => k.edited?.millisecondsSinceEpoch ?? 0,
    };
    added.sort((a, b) => time(b).compareTo(time(a)));
    different.sort((a, b) => time(b).compareTo(time(a)));
  }

  void _picture(String name) {
    final data = backup._pictures[name];
    if (data == null) return;
    try {
      Floors.all.store(name, base64Decode(data));
    } on FormatException {
      // The play keeps its plain court color.
    }
  }

  void _put(Kept k, {bool fresh = false}) {
    switch (k.saved) {
      case final Play p:
        if (fresh) p.id = uid();
        _picture(p.look.floor);
        library.save(p, touch: false);
        library.plays
          ..removeWhere((o) => o.id == p.id)
          ..add(p);
      case final Exercise w:
        if (fresh) w.id = uid();
        library.moves.save(w);
        _age('footwork/${w.id}.move', k);
      case final Routine w:
        if (fresh) w.id = uid();
        library.movements.save(w);
        _age('handling/${w.id}.routine', k);
      case final Plan w:
        if (fresh) w.id = uid();
        library.plans.save(w);
        _age('practice/${w.id}.plan', k);
      case final Team w:
        if (fresh) {
          // Its players become others, or both teams would share them.
          w.id = uid();
          for (final m in w.mates) {
            m.id = uid();
          }
        }
        library.teams.save(w);
        _age('teams/${w.id}.team', k);
      case final Part p:
        library.saveParts([...library.readParts(), p]);
      case final Formation f:
        library.saveFormations([
          ...library.formations,
          fresh ? Formation.parse({...f.toJson(), 'id': uid()}) : f,
        ]);
    }
  }

  void _age(String name, Kept k) {
    if (k.edited case final time?) library.file(name).setLastModifiedSync(time);
  }

  /// Whether it brings names or packs that are not here.
  bool get casting =>
      _casts.isNotEmpty || _recipes.isNotEmpty || _packs.isNotEmpty;

  /// Does it. What the backup replaces goes to the trash. Whatever is done
  /// when something fails stays done, and running it again does the rest.
  void apply(Clash clash, {bool settings = false}) {
    for (final name in _folders) {
      if (name is String) library.addFolder(name);
    }
    for (final k in added) {
      _put(k);
    }
    for (final k in different) {
      if (clash == Clash.mine) continue;
      if (clash == Clash.both) {
        _put(k, fresh: true);
        continue;
      }
      final gone = switch (k.here!) {
        final Play p => library.discard(p),
        final Item w => library.discardWork(w),
        final Formation f => library.discardFormation(f),
        _ => throw StateError('Nothing to replace'),
      };
      try {
        _put(k);
      } catch (_) {
        library.restore(gone);
        rethrow;
      }
    }
    if (_casts.isNotEmpty) {
      library.saveCasts({...library.readCasts(), ..._casts});
    } else {
      library.nameAll();
    }
    if (_recipes.isNotEmpty)
      library.saveRecipes([...library.readRecipes(), ..._recipes]);
    if (_packs.isNotEmpty) {
      Directory('${library.directory.path}/packs').createSync(recursive: true);
      for (final e in _packs.entries) {
        library.write('packs/${e.key}.pack', e.value);
      }
    }
    if (settings) {
      if (_look case final look?) {
        _picture(look.floor);
        library.prefer(look);
      }
      if (_theme case final value?) library.setTheme(value);
      if (_language case final value?) library.setLanguage(value);
    }
    library.changes.value++;
  }
}

/// When the last backup was made, and whether to remind of one.
extension Reminder on Library {
  Json get _notes {
    try {
      return jsonDecode(file('backup').readAsStringSync());
    } catch (_) {
      return {};
    }
  }

  void _note(String key, DateTime time) => write(
    'backup',
    jsonEncode({..._notes, key: time.millisecondsSinceEpoch}),
  );
  DateTime? _when(String key) => switch (_notes[key]) {
    final int value => DateTime.fromMillisecondsSinceEpoch(value),
    _ => null,
  };
  DateTime? get backedUp => _when('made');
  void markBackup({DateTime? now}) => _note('made', now ?? DateTime.now());
  void remindLater({DateTime? now}) => _note('later', now ?? DateTime.now());

  /// Whether the coach made or changed anything since [time].
  bool _worked(DateTime? time) {
    final at = time?.millisecondsSinceEpoch ?? 0;
    if (plays.any((p) => p.changed > at)) return true;
    return [
      moves.directory,
      movements.directory,
      plans.directory,
      teams.directory,
    ].any(
      (d) =>
          d.existsSync() &&
          d.listSync().whereType<File>().any(
            (f) => f.lastModifiedSync().millisecondsSinceEpoch > at,
          ),
    );
  }

  /// A month after the last backup, or a week after the start without one.
  /// Only when there is new work, and not again for two weeks after "Later".
  bool remind({DateTime? now}) {
    final time = now ?? DateTime.now();
    bool within(DateTime? past, int days) =>
        past != null && time.difference(past).inDays < days;
    final made = backedUp, since = _when('since');
    if (since == null) {
      _note('since', time);
      return false;
    }
    if (within(made, 30) || within(_when('later'), 14)) return false;
    if (made == null && within(since, 7)) return false;
    return _worked(made);
  }
}
