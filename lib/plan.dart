import 'dart:convert';
import 'dose.dart';
import 'filing.dart';
import 'footwork.dart';
import 'handling.dart';
import 'model.dart';
import 'storage.dart';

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

  /// How much of a ball handling movement, when it is run as a drill.
  Dose? dose;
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
    this.dose,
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
    if (dose != null) 'drill': dose!.toJson(),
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
      dose: topic == Topic.handling ? Dose.parse(j['drill']) : null,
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

  /// The day it is for, without a time, and the name of the team.
  DateTime? day;
  String team;
  Plan(
    super.name, {
    this.note = '',
    List<Activity>? activities,
    this.template = false,
    this.day,
    this.team = '',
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
    team,
    for (final a in activities) ...[a.name, a.note, a.gear, a.group],
  ].where((t) => t.isNotEmpty);

  @override
  Json toJson() => {
    'practice': 1,
    'id': id,
    'name': name,
    if (note.isNotEmpty) 'note': note,
    if (template) 'template': true,
    if (day case final d?)
      'day':
          '${'${d.year}'.padLeft(4, '0')}-${'${d.month}'.padLeft(2, '0')}-'
          '${'${d.day}'.padLeft(2, '0')}',
    if (team.isNotEmpty) 'team': team,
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
          // A day from elsewhere that makes no sense is left out.
          day: switch (j['day']) {
            final String d when RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(d) =>
              DateTime.tryParse(d),
            _ => null,
          },
          team: Filed.clean(j['team']),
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

/// Ready-made patterns, in English.
List<Plan> patterns() {
  Activity move(String name, int minutes, {bool ball = false}) => Activity(
    name,
    topic: ball ? Topic.handling : Topic.footwork,
    ready: true,
    link: name,
    minutes: minutes,
  );
  Activity own(
    String name,
    int minutes, [
    String note = '',
    String gear = '',
  ]) => Activity(name, minutes: minutes, note: note, gear: gear);
  return [
    Plan(
      'Team practice',
      activities: [
        own('Warm-up', 10, 'Running, dynamic stretching and layups.'),
        move('Ball control on the spot', 8, ball: true),
        own('Form shooting', 10, 'Close to the basket first, then step back.'),
        move('Slide shuttle', 8),
        own('Shell drill', 12, 'Four against four. Move with every pass.'),
        own('Our plays, five on zero', 10, 'Add your plays here.'),
        own('Scrimmage', 22, 'Stop the game to teach, then play on.', 'Bibs'),
        own('Free throws', 5, 'When everyone is tired.'),
        own('Cool-down and talk', 5),
      ],
    ),
    Plan(
      'Individual skills',
      activities: [
        own('Warm-up', 8, 'Running, dynamic stretching and layups.'),
        move('Ball control on the spot', 10, ball: true),
        move('Pivot compass', 8),
        move('Jab and rise', 10),
        move('Crossover to a jump shot', 10, ball: true),
        own('Free throws', 6, 'When everyone is tired.'),
        own('Cool-down and talk', 8),
      ],
    ),
    Plan(
      'Day before a game',
      activities: [
        own('Warm-up', 8, 'Running, dynamic stretching and layups.'),
        own('Shooting in pairs', 8, 'Game spots, game speed.'),
        own('Walk through our plays', 12, 'Add your plays here.'),
        own('Inbounds plays', 7, 'Baseline and sideline.'),
        own('Free throws', 5),
        own('Cool-down and talk', 5, 'Who guards whom tomorrow.'),
      ],
    ),
  ];
}

/// What another device needs beside the plan itself.
extension PlanFiles on Library {
  String bundlePlan(Plan p) {
    Set<String> links(Topic t) => {
      for (final a in p.activities)
        if (a.topic == t && !a.ready) a.link,
    };
    final chosen = links(Topic.play);
    final some = [
      for (final x in plays)
        if (chosen.contains(x.id)) x,
    ];
    List<Json> works(Files<Work> from, Set<String> ids) => [
      if (ids.isNotEmpty)
        for (final w in from.read())
          if (ids.contains(w.id)) w.toJson(),
    ];
    return jsonEncode({
      ...p.toJson(),
      'with': {
        if (some.isNotEmpty) 'plays': jsonDecode(Library.bundle(some)),
        'moves': works(moves, links(Topic.footwork)),
        'movements': works(movements, links(Topic.handling)),
      },
    });
  }

  /// Opens a plan with what came along. Plays and moves that are already here
  /// stay as they are.
  Plan receivePlan(String text) {
    final data = jsonDecode(text) as Json;
    final p = Plan.decode(text);
    final more = data['with'];
    final List<Play> found;
    final List<Work> works;
    try {
      final list = more is Map ? more : const {};
      found = list['plays'] == null
          ? const []
          : Play.decodeAll(jsonEncode(list['plays']));
      works = [
        for (final j in list['moves'] as List? ?? const [])
          Exercise.decode(jsonEncode(j)),
        for (final j in list['movements'] as List? ?? const [])
          Routine.decode(jsonEncode(j)),
      ];
    } catch (_) {
      throw const FormatException('Incomplete practice');
    }
    // Everything is readable, so now it can be kept.
    for (final x in found) {
      if (twin(x) == null) receive(x);
    }
    for (final w in works) {
      if (w is Exercise && !moves.has(w)) moves.save(w);
      if (w is Routine && !movements.has(w)) movements.save(w);
    }
    if (plans.has(p)) {
      final here = plans.read().where((o) => o.id == p.id).firstOrNull;
      if (here != null && jsonEncode(here) == jsonEncode(p)) return here;
      p.id = uid();
    }
    plans.save(p);
    return p;
  }
}
