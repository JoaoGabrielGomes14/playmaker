import 'dart:convert';
import 'filing.dart';
import 'footwork.dart';
import 'model.dart';
import 'names.dart';
import 'storage.dart';
import 'trash.dart';

/// Someone in a team.
class Mate {
  /// In the order of the numbers 1 to 5.
  static const positions = [
    'Point guard',
    'Shooting guard',
    'Small forward',
    'Power forward',
    'Center',
  ];
  static const longest = 40;
  String id, name, number, position;
  Mate(this.name, {this.number = '', this.position = '', String? id})
    : id = id ?? uid();

  static String tidyName(Object? text) {
    final line = Filed.clean(text);
    return String.fromCharCodes(line.runes.take(longest)).trim();
  }

  /// Up to three digits, so that 0 and 00 stay different.
  static String tidyNumber(Object? text) {
    final digits = '${text ?? ''}'.replaceAll(RegExp(r'\D'), '');
    return digits.length > 3 ? digits.substring(0, 3) : digits;
  }

  factory Mate.parse(Json j) {
    final name = tidyName(j['name']);
    if (name.isEmpty) throw const FormatException('A player without a name');
    return Mate(
      name,
      number: tidyNumber(j['num']),
      position: positions.contains(j['position']) ? j['position'] : '',
      id: j['id'] is String && (j['id'] as String).isNotEmpty ? j['id'] : null,
    );
  }

  /// "12 Miguel", "Miguel 12", "#12 Miguel" or only "Miguel".
  static Mate? typed(String text) {
    final line = text.replaceAll(RegExp(r'[\t;,]+'), ' ').trim();
    final m =
        RegExp(r'^#?(\d{1,3})[.):-]*\s+(\D.*)$').firstMatch(line) ??
        RegExp(r'^(\D.*?)\s+#?(\d{1,3})$').firstMatch(line);
    if (m == null) {
      final name = tidyName(line);
      return name.isEmpty || RegExp(r'^#?\d+$').hasMatch(name)
          ? null
          : Mate(name);
    }
    final first = RegExp(r'^\d+$').hasMatch(m[1]!);
    final name = tidyName(m[first ? 2 : 1]);
    return name.isEmpty ? null : Mate(name, number: m[first ? 1 : 2]!);
  }

  Json toJson() => {
    'id': id,
    'name': name,
    if (number.isNotEmpty) 'num': number,
    if (position.isNotEmpty) 'position': position,
  };
}

/// The players of one team, in the order the coach gave them.
class Team extends Item {
  static const most = 60;
  List<Mate> mates;
  Team(super.name, [List<Mate>? mates]) : mates = mates ?? [];

  factory Team.parse(Json j) {
    if (j['team'] != 1) throw const FormatException('Unknown team');
    final name = Filed.clean(j['name']);
    if (name.isEmpty) throw const FormatException('A team without a name');
    final team = Team(name, [
      for (final m in (j['players'] as List).take(most)) Mate.parse(m),
    ])..readFiling(j);
    if (j['id'] case final String id when Exercise.validId(id)) team.id = id;
    return team;
  }
  factory Team.decode(String text) => Team.parse(jsonDecode(text));

  @override
  Iterable<String> get notes => [
    for (final m in mates) ...[m.name, if (m.number.isNotEmpty) m.number],
  ];

  @override
  Json toJson() => {
    'team': 1,
    'id': id,
    'name': name,
    ...filing,
    'players': mates,
  };

  /// Someone for each of [numbers] that is still free: by position first,
  /// then in the order of the team.
  Map<String, String> suggest(Iterable<String> numbers, [Set<String>? busy]) {
    final free = [
      for (final m in mates)
        if (!(busy?.contains(m.id) ?? false)) m,
    ];
    final found = <String, String>{};
    for (final n in numbers) {
      final i = int.tryParse(n) ?? 0;
      if (i < 1 || i > Mate.positions.length) continue;
      final fit = free
          .where((m) => m.position == Mate.positions[i - 1])
          .firstOrNull;
      if (fit == null) continue;
      free.remove(fit);
      found[n] = fit.id;
    }
    for (final n in numbers) {
      if (free.isEmpty) break;
      if (!found.containsKey(n)) found[n] = free.removeAt(0).id;
    }
    return found;
  }
}

/// Who plays a number: someone of a team, or a name that came with a play.
class Who {
  final String mate, name, number;
  const Who.mate(this.mate) : name = '', number = '';
  const Who.called(this.name, [this.number = '']) : mate = '';
  static Who? parse(Object? j) {
    if (j is String && j.isNotEmpty) return Who.mate(j);
    if (j is! Map) return null;
    final name = Mate.tidyName(j['name']);
    return name.isEmpty ? null : Who.called(name, Mate.tidyNumber(j['num']));
  }

  Object toJson() => mate.isNotEmpty
      ? mate
      : {'name': name, if (number.isNotEmpty) 'num': number};
}

/// Who plays what in one play.
class Cast {
  static final _label = RegExp(r'^x?\d{1,9}$');

  /// The team last chosen for it.
  String team;

  /// Whether the names show, and the numbers of the shirts instead of the
  /// ones of the play.
  bool names, shirts;
  final Map<String, Who> who;
  Cast({
    this.team = '',
    this.names = true,
    this.shirts = false,
    Map<String, Who>? who,
  }) : who = who ?? {};
  factory Cast.parse(Json j) => Cast(
    team: j['team'] is String ? j['team'] : '',
    names: j['names'] != false,
    shirts: j['shirts'] == true,
    who: {
      for (final e in (j['who'] as Map? ?? const {}).entries)
        if (_label.hasMatch('${e.key}'))
          if (Who.parse(e.value) case final w?) '${e.key}': w,
    },
  );
  Cast copy() => Cast.parse(jsonDecode(jsonEncode(this)));
  Json toJson() => {
    if (team.isNotEmpty) 'team': team,
    if (!names) 'names': false,
    if (shirts) 'shirts': true,
    'who': who,
  };
}

/// The names themselves, as they go into a file that is shared with them.
Cast sealed(Cast cast, Map<String, Mate> mates) => Cast(
  names: cast.names,
  shirts: cast.shirts,
  who: {
    for (final e in cast.who.entries)
      if (mates[e.value.mate] case final m?)
        e.key: Who.called(m.name, m.number)
      else if (e.value.name.isNotEmpty)
        e.key: e.value,
  },
);

/// Every number a play uses, attackers first, as the court shows them.
List<String> numbersIn(Play p) {
  int order(String s) => int.tryParse(s.replaceFirst('x', '')) ?? 0;
  final all = {
    for (final s in p.all)
      for (final x in s.items)
        if (turns(x)) numberOf(x),
  };
  return all.toList()..sort(
    (a, b) => a.startsWith('x') == b.startsWith('x')
        ? order(a) - order(b)
        : a.startsWith('x')
        ? 1
        : -1,
  );
}

extension Rosters on Library {
  Files<Team> get teams => Files(this, 'teams', 'team', Team.decode);

  /// The teams by name.
  List<Team> readTeams() =>
      teams.read()..sort((a, b) => byName(a.name, b.name));

  Json get _casts {
    try {
      return jsonDecode(file('lineups').readAsStringSync());
    } catch (_) {
      return {};
    }
  }

  Map<String, Cast> readCasts() {
    final found = <String, Cast>{};
    for (final e in _casts.entries) {
      try {
        found[e.key] = Cast.parse(e.value);
      } catch (_) {
        // One that cannot be read never hides the others.
      }
    }
    return found;
  }

  /// What a file shared with its names says, for the ones of [list] that
  /// show any.
  Map<String, Cast> casting(Iterable<Play> list) {
    final mates = {
      for (final t in teams.read())
        for (final m in t.mates) m.id: m,
    };
    final all = readCasts();
    return {
      for (final p in list)
        if (p.names.isNotEmpty)
          if (all[p.id] case final c?) p.id: sealed(c, mates),
    };
  }

  Cast? castOf(Play p) => readCasts()[p.id];

  void saveCasts(Map<String, Cast> all) {
    final now = file('lineups');
    if (now.existsSync()) {
      try {
        jsonDecode(now.readAsStringSync()) as Map;
      } catch (_) {
        // Kept under another name, so saving a new one never erases it.
        now.renameSync(file('lineups.damaged').path);
      }
    }
    write('lineups', jsonEncode(all));
    nameAll();
  }

  /// Keeps who plays in [p], or nothing when [cast] is null or empty.
  void cast(Play p, Cast? cast) {
    final all = readCasts();
    if (cast == null || cast.who.isEmpty) {
      if (all.remove(p.id) == null) return;
    } else {
      all[p.id] = cast;
    }
    saveCasts(all);
  }

  /// Tells the courts whom to show. A player who is no longer in a team is
  /// not shown any more anywhere.
  void nameAll([List<Team>? from]) {
    final mates = {
      for (final t in from ?? teams.read())
        for (final m in t.mates) m.id: m,
    };
    Names.all.show({
      for (final e in readCasts().entries) e.key: called(e.value, mates),
    });
  }

  static Map<String, Called> called(Cast cast, Map<String, Mate> mates) {
    final shown = <String, Called>{};
    for (final e in cast.who.entries) {
      final m = mates[e.value.mate];
      final name = m?.name ?? e.value.name;
      if (name.isEmpty) continue;
      final Called c = (
        name: cast.names ? name : '',
        number: cast.shirts ? m?.number ?? e.value.number : '',
      );
      if (c.name.isNotEmpty || c.number.isNotEmpty) shown[e.key] = c;
    }
    return shown;
  }

  /// Forgets who played in plays that are gone for good.
  void forgetCasts() {
    final all = readCasts(), before = all.length;
    if (before == 0) return;
    final kept = {
      for (final p in plays) p.id,
      for (final s in trash())
        if (s.kind == Scrap.play) s.id,
    };
    all.removeWhere((id, _) => !kept.contains(id));
    if (all.length != before) saveCasts(all);
  }
}
