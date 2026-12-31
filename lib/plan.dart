import 'dart:convert';
import 'footwork.dart';
import 'model.dart';

/// What an activity of a practice shows.
enum Topic {
  play('Play'),
  footwork('Footwork'),
  handling('Ball Handling'),
  other('Activity');

  final String label;
  const Topic(this.label);
}

/// One part of a practice. It points at a play or a move of the library, so
/// that changes there show here, and keeps the name in case that one goes.
class Activity {
  static const longest = 180;
  Topic topic;

  /// The identity of what it points at. A ready-made move has none that
  /// lasts, so that one is known by its English name.
  String link;
  bool ready;
  String name, note, gear, group;
  int minutes;

  /// Runs at the same time as the one before, for groups at other baskets.
  bool along;
  Activity(
    this.name, {
    this.topic = Topic.other,
    this.link = '',
    this.ready = false,
    this.minutes = 10,
    this.note = '',
    this.gear = '',
    this.group = '',
    this.along = false,
  });

  Json toJson() => {
    'topic': topic.name,
    if (link.isNotEmpty) 'link': link,
    if (ready) 'ready': true,
    'name': name,
    'minutes': minutes,
    if (note.isNotEmpty) 'note': note,
    if (gear.isNotEmpty) 'gear': gear,
    if (group.isNotEmpty) 'group': group,
    if (along) 'along': true,
  };

  factory Activity.parse(Json j) {
    final minutes = j['minutes'];
    if (minutes is! int || minutes < 1 || minutes > longest)
      throw const FormatException('Invalid minutes');
    // An activity of a later version is still one with a name and a time.
    final topic = Topic.values.where((t) => t.name == j['topic']).firstOrNull;
    return Activity(
      j['name'] as String,
      topic: topic ?? Topic.other,
      link: j['link'] as String? ?? '',
      ready: j['ready'] == true,
      minutes: minutes,
      note: j['note'] as String? ?? '',
      gear: j['gear'] as String? ?? '',
      group: j['group'] as String? ?? '',
      along: j['along'] == true,
    );
  }
  Activity copy() => Activity.parse(toJson());
}

/// Activities that run at the same time, and when.
class Round {
  /// Minutes from the start of the practice.
  final int start;
  final List<Activity> activities;
  const Round(this.start, this.activities);

  /// The longest one decides when all go on.
  int get minutes =>
      activities.fold(0, (m, a) => a.minutes > m ? a.minutes : m);
  int get end => start + minutes;
}

/// A practice: activities in the order they are run.
class Plan extends Item {
  static const most = 100;
  String note;
  List<Activity> activities;

  /// A pattern to start new practices from.
  bool template;
  Plan(
    super.name, {
    this.note = '',
    List<Activity>? activities,
    this.template = false,
  }) : activities = activities ?? [];

  List<Round> get rounds {
    final all = <Round>[];
    for (final a in activities) {
      if (a.along && all.isNotEmpty) {
        all.last.activities.add(a);
      } else {
        all.add(Round(all.isEmpty ? 0 : all.last.end, [a]));
      }
    }
    return all;
  }

  int get minutes => rounds.lastOrNull?.end ?? 0;

  /// Everything to bring, each thing once.
  List<String> get gear {
    final seen = <String>{};
    return [
      for (final a in activities)
        for (final g in a.gear.split(RegExp(r'[,;\n，；、]')))
          if (g.trim().isNotEmpty && seen.add(g.trim().toLowerCase())) g.trim(),
    ];
  }

  /// Moves an activity. The first one never runs along with nothing.
  void move(int from, int to) {
    activities.insert(to, activities.removeAt(from));
    settle();
  }

  void settle() {
    if (activities.isNotEmpty) activities.first.along = false;
  }

  @override
  Iterable<String> get notes => [
    note,
    for (final a in activities) ...[a.name, a.note, a.gear, a.group],
  ].where((t) => t.isNotEmpty);

  @override
  Json toJson() => {
    'practice': 1,
    'id': id,
    'name': name,
    if (note.isNotEmpty) 'note': note,
    if (template) 'template': true,
    ...filing,
    'activities': [for (final a in activities) a.toJson()],
  };

  factory Plan.decode(String text) {
    try {
      final j = jsonDecode(text) as Json;
      if (j['practice'] != 1 || (j['name'] as String).trim().isEmpty)
        throw const FormatException('Not a practice');
      final list = j['activities'] as List;
      if (list.length > most) throw const FormatException('Too many');
      if (!Exercise.validId(j['id']))
        throw const FormatException('Invalid identifier');
      return Plan(
          j['name'],
          note: j['note'] as String? ?? '',
          activities: [for (final a in list) Activity.parse(a)],
          template: j['template'] == true,
        )
        ..id = j['id']
        ..readFiling(j)
        ..settle();
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Incomplete practice');
    }
  }

  /// A new practice with the same activities.
  Plan copy() => Plan.decode(jsonEncode(this))..id = uid();
}
