import 'dart:convert';
import 'floors.dart';
import 'footwork.dart';
import 'handling.dart';
import 'model.dart';
import 'plan.dart';
import 'roster.dart';
import 'storage.dart';
import 'trash.dart';

/// How a thing of this library stands to the one that comes from elsewhere.
/// What both sides last had in common tells who changed it since.
enum Meet {
  /// Not here yet.
  fresh,

  /// As it is here, or nothing new for what the coach changed here.
  same,

  /// Newer there, and untouched here.
  newer,

  /// Changed here, and not there.
  mine,

  /// Changed on both sides, or never had in common.
  clash,

  /// Deleted here since. There it still is.
  dropped,

  /// No longer there.
  gone,
}

/// What can travel between libraries.
const travels = [Scrap.play, Scrap.move, Scrap.routine, Scrap.plan, Scrap.team];

/// Known by what it is and its identity: play/3f2a…
String keyOf(Object thing) => switch (thing) {
  final Play p => 'play/${p.id}',
  final Exercise w => 'move/${w.id}',
  final Routine w => 'routine/${w.id}',
  final Plan w => 'plan/${w.id}',
  final Team w => 'team/${w.id}',
  _ => throw ArgumentError.value(thing),
};
Scrap kindOf(String key) =>
    Scrap.values.byName(key.substring(0, key.indexOf('/')));
String idOf(String key) => key.substring(key.indexOf('/') + 1);

String nameOf(Object thing) => switch (thing) {
  final Play p => p.name,
  final Item w => w.name,
  _ => '',
};

/// Reads a thing from elsewhere, or throws.
Object readThing(Scrap kind, Object? json) {
  final text = jsonEncode(json);
  final Object thing = switch (kind) {
    Scrap.play => Play.decode(text),
    Scrap.move => Exercise.decode(text),
    Scrap.routine => Routine.decode(text),
    Scrap.plan => Plan.decode(text),
    Scrap.team => Team.decode(text),
    _ => throw const FormatException('Cannot travel'),
  };
  final fine = thing is Play
      ? RegExp(r'^[a-zA-Z0-9_-]{1,80}$').hasMatch(thing.id)
      : Exercise.validId((thing as Item).id);
  if (!fine) throw const FormatException('Bad identifier');
  return thing;
}

/// The work itself: not where a coach keeps it, whether it is starred, when
/// it was edited, or its automatic picture.
String contentOf(Object thing) {
  final j = jsonDecode(jsonEncode(thing)) as Json;
  for (final k in const ['id', 'changed', 'star', 'folder', 'tags']) {
    j.remove(k);
  }
  if (j['cover'] case {'custom': false}) j.remove('cover');
  return jsonEncode(j);
}

/// Compares what is [here], what both had in [common] and what is [there].
Meet meet(Object? here, Object? common, Object? there) {
  if (there == null) return Meet.gone;
  final now = contentOf(there);
  final before = common == null ? null : contentOf(common);
  if (here == null) return common == null ? Meet.fresh : Meet.dropped;
  final own = contentOf(here);
  if (own == now) return Meet.same;
  // A sample nobody touched is not the coach's work.
  if (own == before || common == null && here is Play && here.changed == 0)
    return Meet.newer;
  return now == before ? Meet.mine : Meet.clash;
}

/// What changed from [old] to [now], in words to translate and their values.
List<(String, List<Object>)> differences(Object old, Object now) {
  final found = <(String, List<Object>)>[];
  if (nameOf(old) != nameOf(now)) {
    found.add(('New name: {0}', [nameOf(now)]));
  }
  void count(String text, int a, int b) {
    if (a != b) found.add((text, [a, b]));
  }

  switch ((old, now)) {
    case (final Play a, final Play b):
      count('Slides: {0} → {1}', a.slides.length, b.slides.length);
      final other = [
        for (var i = 0; i < a.slides.length && i < b.slides.length; i++)
          if (jsonEncode(a.slides[i].toJson()) !=
              jsonEncode(b.slides[i].toJson()))
            i + 1,
      ];
      if (other.isNotEmpty)
        found.add(('Changed slides: {0}', [other.join(', ')]));
      if (a.description != b.description) found.add(('Other notes', []));
      if (jsonEncode([for (final o in a.options) o.toJson()]) !=
          jsonEncode([for (final o in b.options) o.toJson()])) {
        found.add(('Other options', []));
      }
      if (jsonEncode(a.look.toJson()) != jsonEncode(b.look.toJson()))
        found.add(('Other court or colors', []));
    case (final Plan a, final Plan b):
      count('Activities: {0} → {1}', a.activities.length, b.activities.length);
      count('Minutes: {0} → {1}', a.minutes, b.minutes);
    case (final Team a, final Team b):
      count('Players: {0} → {1}', a.mates.length, b.mates.length);
    case _:
  }
  return found;
}

extension Things on Library {
  /// Everything here that can travel.
  Map<String, Object> things() => {
    for (final p in plays) keyOf(p): p,
    for (final w in moves.read()) keyOf(w): w,
    for (final w in movements.read()) keyOf(w): w,
    for (final w in plans.read()) keyOf(w): w,
    for (final w in teams.read()) keyOf(w): w,
  };

  /// Keeps [thing] under its identity. The one it replaces goes to the trash,
  /// and says where it was kept.
  void take(Object thing, {Object? instead}) {
    final gone = switch (instead) {
      null => null,
      final Play p => discard(p),
      _ => discardWork(instead as Item),
    };
    try {
      switch (thing) {
        case final Play p:
          if (p.picture case final picture?) {
            Floors.all.store(p.look.floor, picture);
          }
          p
            ..picture = null
            ..cast = null;
          if (instead is Play) {
            p
              ..star = instead.star
              ..folder = instead.folder
              ..tags = [...instead.tags];
          } else {
            p.star = false;
          }
          save(p);
          plays.insert(0, p);
        case final Item w:
          if (instead is Item) {
            w
              ..folder = instead.folder
              ..tags = [...instead.tags];
          }
          switch (w) {
            case final Exercise x:
              moves.save(x);
            case final Routine x:
              movements.save(x);
            case final Plan x:
              plans.save(x);
            case final Team x:
              teams.save(x);
          }
      }
    } catch (_) {
      if (gone != null) restore(gone);
      rethrow;
    }
  }
}

/// Points the activities of [plan] at where things are kept here.
void relink(Plan plan, Map<String, String> ids) {
  for (final a in plan.activities) {
    if (a.ready) continue;
    final kind = switch (a.topic) {
      Topic.play => Scrap.play,
      Topic.footwork => Scrap.move,
      Topic.handling => Scrap.routine,
      Topic.other => null,
    };
    if (kind == null) continue;
    a.link = ids['${kind.name}/${a.link}'] ?? a.link;
  }
}
