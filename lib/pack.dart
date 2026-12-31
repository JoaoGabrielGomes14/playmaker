import 'dart:convert';
import 'dart:io';
import 'filing.dart';
import 'footwork.dart';
import 'handling.dart';
import 'merge.dart';
import 'model.dart';
import 'plan.dart';
import 'roster.dart';
import 'storage.dart';
import 'trash.dart';

/// What a coach puts together for others: whole folders, which bring what is
/// added to them later, and single things.
class Recipe {
  String id, name, note;

  /// The version that was last shared, 0 before the first one.
  int version;
  final Set<String> folders, things;

  /// Whether the teams and the names in the plays go along.
  bool names;

  /// The content that was last shared, to know whether anything is new.
  String sent;
  Recipe(
    this.name, {
    String? id,
    this.note = '',
    this.version = 0,
    this.names = false,
    this.sent = '',
    Set<String>? folders,
    Set<String>? things,
  }) : id = id ?? uid(),
       folders = folders ?? {},
       things = things ?? {};

  factory Recipe.parse(Json j) {
    if (!Exercise.validId(j['id'])) throw const FormatException('Bad pack');
    final name = Filed.clean(j['name']);
    if (name.isEmpty) throw const FormatException('A pack without a name');
    return Recipe(
      name,
      id: j['id'],
      note: j['note'] as String? ?? '',
      version: j['version'] as int? ?? 0,
      names: j['names'] == true,
      sent: j['sent'] as String? ?? '',
      folders: {...(j['folders'] as List? ?? const []).cast<String>()},
      things: {...(j['things'] as List? ?? const []).cast<String>()},
    );
  }
  Json toJson() => {
    'id': id,
    'name': name,
    if (note.isNotEmpty) 'note': note,
    'version': version,
    if (names) 'names': true,
    if (sent.isNotEmpty) 'sent': sent,
    'folders': [...folders],
    'things': [...things],
  };

  /// What goes in: the chosen things, everything in the chosen folders, and
  /// what the practice plans among them point at.
  List<Object> pick(Library lib, [Map<String, Object>? known]) {
    final all = known ?? lib.things(), chosen = <String>{};
    for (final e in all.entries) {
      if (e.value is Team) {
        if (names) chosen.add(e.key);
        continue;
      }
      final folder = (e.value as Filed).folder;
      if (things.contains(e.key) || folder != '' && folders.contains(folder))
        chosen.add(e.key);
    }
    for (final key in [...chosen]) {
      if (all[key] case final Plan plan) {
        for (final a in plan.activities) {
          if (a.ready || a.link.isEmpty) continue;
          final kind = switch (a.topic) {
            Topic.play => 'play',
            Topic.footwork => 'move',
            Topic.handling => 'routine',
            Topic.other => '',
          };
          if (all.containsKey('$kind/${a.link}')) {
            chosen.add('$kind/${a.link}');
          }
        }
      }
    }
    return [
      for (final key in all.keys)
        if (chosen.contains(key)) all[key]!,
    ];
  }
}

/// A pack as it travels: one file with everything in it.
class Pack {
  final String id, name, note;
  final int version;
  final DateTime made;
  final Map<String, Object> things;

  /// Who plays in its plays, by the identity of the play.
  final Map<String, Cast> casts;

  /// How many things in it could not be read.
  final int damaged;

  /// The file itself, kept to know later what was changed here since.
  final Json raw;
  Pack._(
    this.id,
    this.name,
    this.note,
    this.version,
    this.made,
    this.things,
    this.casts,
    this.damaged,
    this.raw,
  );

  static bool recognizes(Object? data) =>
      data is Map && data.containsKey('pack');

  factory Pack.parse(Object? data) {
    if (data is! Json ||
        data['pack'] != 1 ||
        data['id'] is! String ||
        !Exercise.validId(data['id']) ||
        data['version'] is! int) {
      throw const FormatException('Unknown pack');
    }
    final things = <String, Object>{};
    var damaged = 0;
    for (final kind in travels) {
      for (final j in data[kind.name] as List? ?? const []) {
        try {
          final thing = readThing(kind, j);
          things[keyOf(thing)] = thing;
        } catch (_) {
          damaged++;
        }
      }
    }
    final casts = <String, Cast>{};
    if (data['casts'] case final Map all) {
      for (final e in all.entries) {
        try {
          casts['${e.key}'] = Cast.parse(e.value);
        } catch (_) {
          damaged++;
        }
      }
    }
    if (things.isEmpty) throw const FormatException('Empty pack');
    final name = Filed.clean(data['name']);
    return Pack._(
      data['id'],
      name.isEmpty ? '?' : name,
      data['note'] is String ? data['note'] : '',
      data['version'],
      DateTime.fromMillisecondsSinceEpoch(
        data['made'] is int ? data['made'] : 0,
      ),
      things,
      casts,
      damaged,
      data,
    );
  }

  /// [recipe] as a file, its version one further.
  static Json write(
    Library lib,
    Recipe recipe, {
    List<Object>? things,
    DateTime? now,
  }) {
    final all = things ?? recipe.pick(lib);
    final plays = all.whereType<Play>().toList();
    final some = plays.isEmpty ? null : jsonDecode(Library.bundle(plays));
    List<Object?> of<T extends Item>() => [
      for (final w in all.whereType<T>()) jsonDecode(jsonEncode(w)),
    ];
    final casts = recipe.names ? lib.readCasts() : const <String, Cast>{};
    return {
      'pack': 1,
      'id': recipe.id,
      'name': recipe.name,
      'version': recipe.version + 1,
      if (recipe.note.trim().isNotEmpty) 'note': recipe.note.trim(),
      'made': (now ?? DateTime.now()).millisecondsSinceEpoch,
      if (some != null) 'play': some is List ? some : [some],
      'move': of<Exercise>(),
      'routine': of<Routine>(),
      'plan': of<Plan>(),
      if (recipe.names) 'team': of<Team>(),
      if (recipe.names)
        'casts': {
          for (final p in plays)
            if (casts[p.id] case final cast?) p.id: cast.toJson(),
        },
    };
  }

  /// The content alone, to see whether anything is new since the last time.
  static String essence(Json pack) {
    final parts = <String>[];
    for (final kind in travels) {
      for (final j in pack[kind.name] as List? ?? const []) {
        parts.add(contentOf(readThing(kind, j)));
      }
    }
    return digest(jsonEncode([pack['name'], parts, pack['casts']]));
  }
}

/// A short mark of a text. Not a secret, only to see whether it changed.
String digest(String text) {
  var h = 0xcbf29ce484222325;
  for (final b in utf8.encode(text)) {
    h = (h ^ b) * 0x100000001b3;
  }
  return '${text.length.toRadixString(16)}-'
      '${(h >> 32 & 0xffffffff).toRadixString(16)}'
      '${(h & 0xffffffff).toRadixString(16)}';
}

/// What to do with something changed on both sides.
enum Pick { both, theirs, mine }

/// One thing of a pack beside what is here.
class Arrival {
  final String key;
  final Meet meet;
  final Object? here, there;

  /// What to do with a [Meet.clash], and whether to bring back a
  /// [Meet.dropped].
  Pick pick = Pick.both;
  bool again = false;
  Arrival(this.key, this.meet, this.here, this.there);

  /// The one to show: what was changed here, or what arrives.
  Object get shown => meet == Meet.mine ? here! : there ?? here!;
  String get name => nameOf(shown);
}

/// What opening a pack would do here. Nothing happens before [apply].
class Receiving {
  final Library library;
  final Pack pack;

  /// The version that is here already, if any.
  final Pack? known;
  final List<Arrival> all;

  /// Where things of the pack are kept here, when it is not under their own
  /// identity.
  final Map<String, String> _ids;
  Receiving._(this.library, this.pack, this.known, this.all, this._ids);

  factory Receiving(Library lib, Pack pack) {
    Pack? known;
    var ids = <String, String>{};
    if (lib.readPack(pack.id) case (final old, final kept)?) {
      known = old;
      ids = kept;
    }
    final here = lib.things();
    Object? own(String key) =>
        here['${kindOf(key).name}/${ids[key] ?? idOf(key)}'];
    Object? common(String key) {
      final old = known?.things[key];
      // The plan here points at where things are kept here.
      if (old is Plan) relink(old, ids);
      return old;
    }

    final arrivals = <Arrival>[];
    for (final e in pack.things.entries) {
      if (e.value case final Plan plan) relink(plan, ids);
      final mine = own(e.key);
      arrivals.add(
        Arrival(e.key, meet(mine, common(e.key), e.value), mine, e.value),
      );
    }
    for (final key in known?.things.keys ?? const <String>[]) {
      if (pack.things.containsKey(key)) continue;
      if (own(key) case final mine?)
        arrivals.add(Arrival(key, Meet.gone, mine, null));
    }
    return Receiving._(lib, pack, known, arrivals, ids);
  }

  Iterable<Arrival> of(Meet m) => all.where((a) => a.meet == m);
  bool get older => known != null && known!.version > pack.version;
  bool get nothing => all.every(
    (a) => const {Meet.same, Meet.mine, Meet.gone}.contains(a.meet),
  );

  /// Does it. What is replaced goes to the trash. If something fails, what
  /// was done stays, and opening the pack again does the rest.
  void apply() {
    final ids = _ids;
    final late = <Arrival>[];
    void put(Arrival a) {
      final thing = a.there!;
      final kind = kindOf(a.key);
      if (thing is Plan) relink(thing, ids);
      final both = a.meet == Meet.clash && a.pick == Pick.both;
      if (both) {
        // Beside the one of the coach, under an identity of its own.
        renamed(thing);
        ids[a.key] = idOf(keyOf(thing));
      } else if (ids[a.key] case final id?) {
        thing is Play ? thing.id = id : (thing as Item).id = id;
      }
      if (a.here == null || both) {
        final filed = thing as Filed;
        // Loose things of a pack stay together.
        if (thing is! Team && filed.folder.isEmpty) filed.folder = pack.name;
      }
      library.take(thing, instead: both ? null : a.here);
      if (kind == Scrap.play && pack.casts[idOf(a.key)] != null) {
        final p = thing as Play;
        if (library.castOf(p) == null) library.cast(p, pack.casts[idOf(a.key)]);
      }
    }

    // Backwards, so the first one ends up on top. The plans come last, when
    // it is known where everything is.
    for (final a in all.reversed) {
      final wanted = switch (a.meet) {
        Meet.fresh || Meet.newer => true,
        Meet.clash => a.pick != Pick.mine,
        Meet.dropped => a.again,
        _ => false,
      };
      if (!wanted) continue;
      a.there is Plan ? late.add(a) : put(a);
    }
    late.forEach(put);
    library.keepPack(pack, ids);
    library.nameAll();
    library.changes.value++;
  }
}

/// Gives [thing] an identity of its own, and [name] if there is one.
Object renamed(Object thing, [String? name]) {
  switch (thing) {
    case final Play p:
      p
        ..id = uid()
        ..name = name ?? p.name;
    case final Item w:
      w
        ..id = uid()
        ..name = name ?? w.name;
      if (w is Team) {
        for (final m in w.mates) {
          m.id = uid();
        }
      }
  }
  return thing;
}

extension Packs on Library {
  Directory get _packs => Directory('${directory.path}/packs');

  /// The packs a coach makes, by name.
  List<Recipe> readRecipes() {
    try {
      return [
        for (final j in jsonDecode(file('packs/mine').readAsStringSync()))
          Recipe.parse(j),
      ]..sort((a, b) => byName(a.name, b.name));
    } on PathNotFoundException {
      return [];
    } catch (_) {
      // Kept under another name, so saving a new one never erases it.
      file('packs/mine').renameSync(file('packs/mine.damaged').path);
      return [];
    }
  }

  void saveRecipes(List<Recipe> all) {
    _packs.createSync(recursive: true);
    write('packs/mine', jsonEncode(all));
  }

  void saveRecipe(Recipe r) => saveRecipes([
    for (final o in readRecipes())
      if (o.id != r.id) o,
    r,
  ]);

  /// A pack that was opened here, as it was then, and where its things are.
  (Pack, Map<String, String>)? readPack(String id) {
    try {
      final j = jsonDecode(file('packs/$id.pack').readAsStringSync()) as Json;
      return (Pack.parse(j['file']), Map<String, String>.from(j['ids'] as Map));
    } catch (_) {
      return null;
    }
  }

  List<Pack> readPacks() {
    if (!_packs.existsSync()) return [];
    return [
      for (final f in _packs.listSync(followLinks: false).whereType<File>())
        if (f.path.endsWith('.pack'))
          ?readPack(f.uri.pathSegments.last.split('.').first)?.$1,
    ]..sort((a, b) => byName(a.name, b.name));
  }

  void keepPack(Pack p, Map<String, String> ids) {
    _packs.createSync(recursive: true);
    // The pictures of the floors are kept with the floors.
    final file = {
      ...p.raw,
      if (p.raw['play'] case final List all)
        'play': [
          for (final j in all) {...j as Json}..remove('picture'),
        ],
    };
    write('packs/${p.id}.pack', jsonEncode({'file': file, 'ids': ids}));
  }

  /// Forgets where it came from. Everything that came with it stays.
  void forgetPack(String id) => file('packs/$id.pack').deleteSync();
}
