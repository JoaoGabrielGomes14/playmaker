import 'dart:convert';
import 'dart:io';
import 'footwork.dart';
import 'formations.dart';
import 'handling.dart';
import 'model.dart';
import 'plan.dart';
import 'roster.dart';
import 'storage.dart';

/// What the trash can hold, in the words shown for it.
enum Scrap {
  play('Play'),
  move('Footwork'),
  routine('Ball Handling'),
  part('My moves'),
  formation('Formation'),
  plan('Practice'),
  team('Team');

  final String label;
  const Scrap(this.label);
}

/// Something deleted. Its file is moved here as it was, and its new name
/// says when it was deleted, what it is and what it was called:
/// trash/1767139200000.play.k3j2h1
class Scrapped {
  static const days = 30;
  static final _name = RegExp(r'^(\d+)\.([a-z]+)\.([a-zA-Z0-9_-]+)$');
  final Library library;
  final File file;
  final DateTime when;
  final Scrap kind;
  final String id;
  Scrapped._(this.library, this.file, this.when, this.kind, this.id);

  static Scrapped? read(Library library, File file) {
    final m = _name.firstMatch(file.uri.pathSegments.last);
    final kind = Scrap.values.where((k) => k.name == m?[2]).firstOrNull;
    final at = int.tryParse(m?[1] ?? '');
    if (m == null || kind == null || at == null || at > 8640000000000000)
      return null;
    return Scrapped._(
      library,
      file,
      DateTime.fromMillisecondsSinceEpoch(at),
      kind,
      m[3]!,
    );
  }

  /// The play, move, movement or formation itself; null if it is damaged.
  late final Object? content = () {
    try {
      final text = file.readAsStringSync();
      return switch (kind) {
        Scrap.play => Play.decode(text),
        Scrap.move => Exercise.decode(text)..id = id,
        Scrap.routine => Routine.decode(text)..id = id,
        Scrap.part => Part.parse(jsonDecode(text)),
        Scrap.formation => Formation.parse(jsonDecode(text)),
        Scrap.plan => Plan.decode(text)..id = id,
        Scrap.team => Team.decode(text)..id = id,
      };
    } catch (_) {
      return null;
    }
  }();

  String get name => switch (content) {
    final Play p => p.name,
    final Item w => w.name,
    final Part p => p.name.isEmpty ? p.kind.name : p.name,
    final Formation f => f.name,
    _ => '',
  };

  bool expired(DateTime now) => now.difference(when).inDays >= days;

  /// Whole days until it goes for good, at least one while it is here.
  int left(DateTime now) =>
      (days - now.difference(when).inHours / 24).ceil().clamp(1, days);
}

extension Trash on Library {
  Directory get _bin => Directory('${directory.path}/trash');

  /// Everything in the trash, last deleted first.
  List<Scrapped> trash() {
    if (!_bin.existsSync()) return [];
    return [
      for (final f in _bin.listSync(followLinks: false).whereType<File>())
        ?Scrapped.read(this, f),
    ]..sort((a, b) => b.when.compareTo(a.when));
  }

  File _place(Scrap kind, String id, DateTime? now) {
    // Looser than for moves: the coaching plays have readable names.
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(id))
      throw const FormatException('Bad identifier');
    _bin.createSync(recursive: true);
    var at = (now ?? DateTime.now()).millisecondsSinceEpoch;
    while (file('trash/$at.${kind.name}.$id').existsSync()) {
      at++;
    }
    return file('trash/$at.${kind.name}.$id');
  }

  Scrapped _move(String from, Scrap kind, String id, DateTime? now) {
    final to = _place(kind, id, now);
    file(from).renameSync(to.path);
    return Scrapped.read(this, to)!;
  }

  Scrapped _keep(Object json, Scrap kind, String id) {
    final to = _place(kind, id, null);
    write('trash/${to.uri.pathSegments.last}', jsonEncode(json));
    return Scrapped.read(this, to)!;
  }

  Scrapped discard(Play p, {DateTime? now}) {
    final s = _move('${p.id}.json', Scrap.play, p.id, now);
    plays.remove(p);
    return s;
  }

  Scrapped discardWork(Item w) => switch (w) {
    Exercise() => _move('footwork/${w.id}.move', Scrap.move, w.id, null),
    Plan() => _move('practice/${w.id}.plan', Scrap.plan, w.id, null),
    Team() => _move('teams/${w.id}.team', Scrap.team, w.id, null),
    _ => _move('handling/${w.id}.routine', Scrap.routine, w.id, null),
  };

  // These two live together in one file. Each is safe in the trash before
  // that file is written without it.
  Scrapped discardPart(Part p, List<Part> rest) {
    final s = _keep(p, Scrap.part, uid());
    try {
      saveParts(rest);
    } catch (_) {
      s.file.deleteSync();
      rethrow;
    }
    return s;
  }

  Scrapped discardFormation(Formation f) {
    final s = _keep(f, Scrap.formation, f.id);
    try {
      saveFormations([
        for (final o in formations)
          if (o.id != f.id) o,
      ]);
    } catch (_) {
      s.file.deleteSync();
      rethrow;
    }
    return s;
  }

  /// Puts it back. If its place is taken by now, both are kept.
  void restore(Scrapped s) => restoreAll([s]);

  /// Puts several back, and tells the pages once.
  void restoreAll(Iterable<Scrapped> list) {
    try {
      list.forEach(_return);
    } finally {
      changes.value++;
    }
  }

  void _return(Scrapped s) {
    final content = s.content;
    if (content == null) throw const FormatException('Damaged file');
    switch (content) {
      case final Play p:
        if (twin(p) == null && !file('${p.id}.json').existsSync()) {
          s.file.renameSync(file('${p.id}.json').path);
        } else {
          p.id = uid();
          save(p, touch: false);
          s.file.deleteSync();
        }
        plays.add(p);
      case Item():
        final (folder, suffix) = switch (s.kind) {
          Scrap.move => ('footwork', 'move'),
          Scrap.plan => ('practice', 'plan'),
          Scrap.team => ('teams', 'team'),
          _ => ('handling', 'routine'),
        };
        final taken = file('$folder/${s.id}.$suffix').existsSync();
        final id = taken ? uid() : s.id;
        Directory('${directory.path}/$folder').createSync(recursive: true);
        s.file.renameSync(file('$folder/$id.$suffix').path);
        if (s.kind == Scrap.team) nameAll();
      case final Part p:
        saveParts([p, ...readParts()]);
        s.file.deleteSync();
      case final Formation f:
        saveFormations([
          f,
          for (final o in formations)
            if (o.id != f.id) o,
        ]);
        s.file.deleteSync();
    }
  }

  /// Gone for good.
  void erase(Scrapped s) => s.file.deleteSync();

  /// Lets go of what has been here for 30 days.
  void sweep({DateTime? now}) {
    for (final s in trash()) {
      if (!s.expired(now ?? DateTime.now())) continue;
      try {
        erase(s);
      } on FileSystemException {
        // It goes another time.
      }
    }
  }
}
