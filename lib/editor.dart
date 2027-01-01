part of 'main.dart';

Widget rates(
  double current,
  ValueChanged<double> change, {
  String tip = 'Playback speed',
  List<double> speeds = const [.25, .5, .75, 1, 1.25, 1.5, 2, 3],
}) => Builder(
  builder: (c) => PopupMenuButton<double>(
    tooltip: c.tr(tip),
    initialValue: current,
    onSelected: change,
    itemBuilder: (_) => [
      for (final speed in speeds)
        PopupMenuItem(value: speed, child: Text('$speed×')),
    ],
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${current.toString().replaceAll(RegExp(r'\.0$'), '')}×'),
          const Icon(I.chevronDown, size: 15),
        ],
      ),
    ),
  ),
);

class Glyph extends CustomPainter {
  final String kind;
  final Color color;
  final bool arms;
  Glyph(this.kind, this.color, this.arms);
  @override
  void paint(Canvas c, Size size) {
    c.translate(size.width / 2, size.height / 2);
    if (actions.contains(kind)) {
      c.scale(13);
      drawAction(
        c,
        kind,
        Track([const Offset(-1.25, 0), const Offset(1.25, 0)]),
        color,
      );
    } else {
      c.scale(16);
      if (kind == 'Highlight') {
        highlight(
          c,
          Highlight('Zone', const Offset(-.95, -.55), const Offset(.95, .55)),
        );
      } else if (kind == 'Ball') {
        c.scale(1.85);
        ball(c, Offset.zero);
      } else {
        token(
          c,
          Piece(kind, Offset.zero, key: 'icon'),
          Offset.zero,
          arms: arms,
        );
      }
    }
  }

  @override
  bool shouldRepaint(Glyph old) =>
      old.color != color || old.kind != kind || old.arms != arms;
}

class Editor extends StatefulWidget {
  final Play play;
  final Library library;

  /// Shows a new coach how to make a first play.
  final bool guided;
  const Editor(this.play, this.library, {this.guided = false, super.key});
  @override
  State<Editor> createState() => _Editor();
}

typedef Snapshot = (String, int, int);

class _Editor extends State<Editor> with WidgetsBindingObserver {
  late Play p = widget.play;
  final history = <Snapshot>[], future = <Snapshot>[];
  final strip = ScrollController();
  final keys = FocusNode(debugLabel: 'court');
  final moved = ValueNotifier(0);
  int index = 0, handle = -1;
  int? finger;
  String tool = 'Select';
  bool straight = false, turning = false, dragging = false;
  Object? selected;
  Snapshot? beforeDrag;

  /// Several things chosen together. While [several] is on, a tap adds or
  /// takes one away; with a mouse Ctrl or Shift does the same.
  final group = <Object>{};
  bool several = false;
  bool get grouping => several || group.isNotEmpty;
  Offset? bandFrom;
  Rect? band;
  Bunch? bunch;
  Object? tapped;

  /// The kind of highlight that is drawn next, and how the last one of each
  /// kind looked: the next one starts with that.
  String mark = 'Zone';
  static final looks = <String, Highlight>{};
  Highlight newMark(Offset a, Offset b) =>
      (looks[mark]?.copy() ??
            Highlight(
              mark,
              a,
              b,
              strength: mark == 'Zone' ? .3 : 1,
              color: mark == 'Text' ? navy.toARGB32() : 0xff0b9a79,
            ))
        ..text = ''
        ..a = a
        ..b = b;

  /// The highlight on top at [q]. Players and lines come before it.
  Highlight? markAt(Offset q) =>
      s.highlights.where((h) => touches(h, q)).lastOrNull;

  Future<void> write(Offset q) async {
    final h = await editHighlight(context, newMark(q, q), p.look, fresh: true);
    if (h == null || !mounted) return;
    edit(() {
      s.highlights.add(h);
      looks[h.kind] = h.copy();
      tool = 'Select';
      selected = h;
    });
  }

  Future<void> restyle(Highlight h) async {
    final v = await editHighlight(context, h, p.look);
    if (v == null || !mounted) return;
    final at = s.highlights.indexOf(h);
    if (at < 0) return;
    edit(() {
      looks[v.kind] = v.copy();
      selected = s.highlights[at] = v;
    });
  }

  void carryOn(Highlight h) {
    final text = jsonEncode(h);
    edit(() {
      for (final next in path.skip(index + 1)) {
        if (next.highlights.every((x) => jsonEncode(x) != text)) {
          next.highlights.add(h.copy());
        }
      }
    });
    context.message('It now shows on the following slides too.');
  }

  /// Kept while the app is open, so that it can be pasted into another play.
  static Copied? copied;
  // The formations offered on an empty court were waved away.
  bool hushed = false;
  bool get offering => p.blank && !hushed;
  late bool guided = widget.guided;
  bool watched = false;

  /// The control that the guide points at.
  String get target =>
      guided ? Guide.now(Guide.step(p, watched), tool, s.draft).$2 : '';
  Future<void> watch() async {
    await showMovie(context, p, widget.library, way: way);
    if (mounted) setState(() => watched = true);
  }

  Offset? origin, grab;

  /// The option on screen, or null for the main line.
  Branch? way;
  List<Stage> get path => p.path(way);
  Stage get s => path[index];
  bool own(int i) => Play.own(i, way);
  Snapshot snapshot() =>
      (jsonEncode(p), index, way == null ? -1 : p.options.indexOf(way!));
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    for (final w in [null, ...p.options]) {
      final at = p.path(w).indexWhere((s) => s.draft != null);
      if (at < 0) continue;
      way = w;
      index = at;
      break;
    }
    resume();
    think();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    thinking?.cancel();
    strip.dispose();
    keys.dispose();
    moved.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && beforeDrag != null) endDrag();
  }

  List<Hint> hints = const [];
  Timer? thinking;

  /// Looks at the play again, once the coach pauses.
  void think() {
    if (!widget.library.givesHints) return;
    thinking?.cancel();
    thinking = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => hints = hintsFor(p));
    });
  }

  Future<void> check() async {
    final h = await showHints(context, () => p, (quiet) {
      edit(() => p.quiet = {...quiet});
    });
    if (!mounted || h == null) return;
    setState(() {
      way = h.way;
      index = h.slide;
      resume();
      if (h.who.length == 1) selected = s.find(h.who.single.id);
      if (h.who.length > 1) {
        group.addAll([for (final x in h.who) ?s.find(x.id)]);
      }
    });
  }

  void save() {
    think();
    try {
      widget.library.save(p);
    } catch (e) {
      context.message('Save failed. Export your play before leaving.');
    }
  }

  void resume() {
    selected = null;
    ungroup();
    tool = s.draft?.kind ?? 'Select';
    straight = s.draft?.straight ?? false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      SlideStrip.follow(strip, index);
    });
  }

  void record(Snapshot before) {
    history.add(before);
    future.clear();
    if (history.length > 80) history.removeAt(0);
    save();
    setState(() {});
  }

  static bool suggested(Object x) =>
      x is Piece && x.suggested || x is Line && x.suggested;
  Future<void> guard() async {
    final option = way == null ? -1 : p.options.indexOf(way!);
    final pick = await chooseDefense(context, p, option);
    if (pick == null || !mounted) return;
    edit(() {
      selected = null;
      ungroup();
      suggestDefense(p, pick.$1, switches: pick.$2);
    });
  }

  void box(Line shot) {
    var went = 0;
    edit(() => went = boxOut(p, index, shot, way), sync: true);
    if (went > 0) return;
    history.removeLast();
    context.message('Every defender already has something to do here.');
  }

  void edit(VoidCallback fn, {bool sync = false}) {
    final before = snapshot();
    // What the defense suggested is the coach's own once it is changed.
    String told(Object x) => switch (x) {
      final Piece d => '${d.pos} ${d.angle}',
      _ => jsonEncode(x),
    };
    final was = {
      for (final x in chosen)
        if (suggested(x)) x: told(x),
    };
    fn();
    was.forEach((x, text) {
      if (told(x) != text) adopt(path, index, x);
    });
    if (sync) p.propagate(index, way);
    record(before);
  }

  void restore(List<Snapshot> from, List<Snapshot> to) {
    if (from.isEmpty) return;
    to.add(snapshot());
    final (data, idx, option) = from.removeLast();
    final slot = widget.library.plays.indexOf(p);
    p = Play.decode(data);
    widget.library.plays[slot] = p;
    index = idx;
    way = option < 0 ? null : p.options[option];
    resume();
    save();
    setState(() {});
  }

  void line(Formation f) => edit(() {
    f.apply(p, index, way);
    selected = null;
  }, sync: true);

  Future<void> formations() async {
    final f = await chooseFormation(context, p, s, widget.library);
    if (!mounted) return;
    if (f != null) return line(f);
    // One may have been saved or deleted.
    setState(() {});
  }

  void ungroup() {
    group.clear();
    several = false;
    bandFrom = band = bunch = tapped = null;
  }

  Iterable<Object> get chosen => grouping ? group : [?selected];
  void copy() {
    if (chosen.isEmpty) return;
    copied = Copied(s, chosen);
    context.message(
      'Copied. Paste it here, on another slide or in another play.',
    );
    setState(() {});
  }

  void paste() {
    final what = copied;
    if (what == null || s.draft != null) return;
    var out = <Object>{};
    edit(() {
      tool = 'Select';
      selected = null;
      ungroup();
      out = what.paste(p, index, way);
      if (out.length == 1) {
        selected = out.single;
      } else {
        group.addAll(out);
        several = out.isNotEmpty;
      }
    });
    if (out.isEmpty) {
      history.removeLast();
      context.message('Its players are not on this slide.');
    }
  }

  void everything() => setState(() {
    if (s.draft != null) return;
    tool = 'Select';
    selected = null;
    group
      ..clear()
      ..addAll([
        ...s.items,
        ...s.lines,
        ...s.highlights,
        if (s.loose != null) ballThing,
      ]);
    several = group.isNotEmpty;
  });

  /// A full court lies on its side on a wide screen.
  bool lying = false;
  Offset turned(Offset by) => lying ? Offset(-by.dy, by.dx) : by;

  /// The arrow keys move what is chosen by ten centimeters.
  void nudge(Offset by) {
    if (chosen.isEmpty || s.draft != null || beforeDrag != null) return;
    edit(() => Bunch(s, chosen).move(by, p.full), sync: true);
  }

  void choose(String kind) {
    if (s.draft != null) edit(() => s.draft = null);
    setState(() {
      selected = null;
      ungroup();
      tool = kind;
      straight = false;
    });
  }

  void remove() {
    if (group.isNotEmpty) {
      return edit(() {
        for (final x in [...group]) {
          if (x is Piece) p.remove(index, x.id, way);
          if (x is Line) s.lines.remove(x);
          if (x is Highlight) s.highlights.remove(x);
          if (x == ballThing) {
            s.loose = null;
            s.manualBall = true;
          }
        }
        ungroup();
      }, sync: true);
    }
    final obj = selected;
    if (obj == null) return;
    edit(() {
      if (obj is Piece) {
        p.remove(index, obj.id, way);
      } else if (obj is Line) {
        s.lines.remove(obj);
      } else if (obj is Highlight) {
        s.highlights.remove(obj);
      } else {
        s.loose = null;
        s.manualBall = true;
      }
      selected = null;
    }, sync: true);
  }

  Piece? near(Offset q, {bool playersOnly = false, double radius = .77}) {
    Piece? best;
    for (final item in s.items) {
      if (playersOnly && !player(item.kind)) continue;
      final d = (q - item.pos).distance;
      if (d < radius) {
        best = item;
        radius = d;
      }
    }
    return best;
  }

  /// Keeps a point on the court, or up to [room] metres outside its lines.
  /// The halfway line is no edge to stand behind.
  Offset clamp(Offset q, [double room = 0]) => Offset(
    q.dx.clamp(-room, 15 + room).toDouble(),
    q.dy.clamp(-room, p.full ? 28 + room : 14).toDouble(),
  );
  void finish() {
    final l = s.draft;
    if (l == null || l.points.length < 2) return;
    final plan = TransitionPlan(s);
    String? who(Offset q) {
      final at = near(q, playersOnly: true);
      if (at != null) return at.id;
      for (final item in s.items) {
        if (player(item.kind) &&
            (plan.tracks[item.id]!.at(1) - q).distance < .78)
          return item.id;
      }
      return null;
    }

    final source = l.from ?? who(l.points.first);
    edit(() {
      l.from = source;
      if (flight(l.kind)) {
        l.from = plan.finalOwner ?? source;
        if (l.kind == 'Shot') {
          l.points.last = Offset(7.5, l.points.last.dy > 14 ? 26.425 : 1.575);
        } else {
          final to = who(l.points.last);
          l.to = to == l.from ? null : to;
        }
      }
      if ((l.kind == 'Dribble' || flight(l.kind)) &&
          s.owner == null &&
          s.loose == null) {
        s.owner = l.from;
        s.manualBall = true;
      }
      s.lines.add(l);
      s.draft = null;
      resume();
    }, sync: true);
  }

  // Lines begin at a player, or where that player's earlier line ends.
  bool begin(Offset q, double radius) {
    final plan = TransitionPlan(s),
        needsBall = tool == 'Dribble' || flight(tool);
    final spot = plan.ball(1), free = plan.finalOwner == null && spot != null;
    if (flight(tool) && free && (spot - q).distance < radius) {
      s.draft = Line(tool, [spot], straight: straight);
      return true;
    }
    String? id;
    if (needsBall) {
      final o = s.find(plan.finalOwner);
      if (o != null &&
          ((o.pos - q).distance < radius ||
              (plan.tracks[o.id]!.at(1) - q).distance < radius))
        id = o.id;
    }
    id ??= near(q, playersOnly: true, radius: radius)?.id;
    if (id == null) {
      var best = radius;
      for (final item in s.items.where((p) => player(p.kind))) {
        final d = (plan.tracks[item.id]!.at(1) - q).distance;
        if (d < best) {
          best = d;
          id = item.id;
        }
      }
    }
    if (id == null) {
      context.message(context.tr('Start on a player.'));
      return false;
    }
    if (needsBall && (free || (plan.finalOwner ?? id) != id)) {
      context.message(context.tr('Start from the player with the ball.'));
      return false;
    }
    s.draft = Line(
      tool,
      [plan.tracks[id]!.at(1)],
      from: id,
      straight: straight,
    );
    return true;
  }

  Line? lineAt(Offset q, CourtView v, TransitionPlan plan) {
    Line? result;
    double best = math.max(.25, 10 / v.scale);
    for (final entry in plan.paths.entries) {
      final path = entry.value;
      final count = math.max(1, (path.length * 10).ceil());
      for (int i = 0; i <= count; i++) {
        final d = (q - path.at(i / count)).distance;
        if (d < best) {
          best = d;
          result = entry.key;
        }
      }
    }
    return result;
  }

  /// The two ways to do what is selected: a shot, a pass or a defender's
  /// arms. Null where there is no choice, such as a shot from far away.
  (List<String>, bool)? variants(Object? x, TransitionPlan plan) => switch (x) {
    Piece(kind: 'Defense', :final activeArms) => (
      const ['Steady arms', 'Active arms'],
      activeArms,
    ),
    Line(kind: 'Pass', :final bounce) => (
      const ['Normal pass', 'Bounce pass'],
      bounce,
    ),
    final Line l when plan.inside.contains(l) => (
      const ['Jump shot', 'Layup'],
      l.layup,
    ),
    _ => null,
  };

  void vary(Object x, bool second) => edit(() {
    if (x is Piece) {
      for (final slide in p.all) {
        slide.find(x.id)?.activeArms = second;
      }
    } else if (x is Line && x.kind == 'Pass') {
      x.bounce = second;
    } else if (x is Line) {
      x.layup = second;
    }
  }, sync: x is Line);

  /// The same choice where the pointer is, for those who know it is there.
  Future<void> actionMenu(Offset local, Offset global, CourtView v) async {
    if (tool != 'Select' || (finger != null && (dragging || turning))) return;
    final q = v.local(local), plan = TransitionPlan(s);
    final hit = near(q);
    final target = hit?.kind == 'Defense' ? hit : lineAt(q, v, plan);
    final choice = variants(target, plan);
    if (target == null || choice == null) return;
    final (names, current) = choice;
    if (finger != null) lift(finger!);
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final chosen = await showMenu<bool>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(global.dx, global.dy, 1, 1),
        Offset.zero & overlay.size,
      ),
      items: [
        for (final (i, name) in names.indexed)
          CheckedPopupMenuItem(
            value: i == 1,
            checked: current == (i == 1),
            child: Text(context.tr(name)),
          ),
      ],
    );
    if (!mounted || chosen == null || chosen == current) return;
    vary(target, chosen);
  }

  void down(Offset q, CourtView v, {bool mouse = false}) {
    keys.requestFocus();
    final press = q;
    q = clamp(q);
    final radius = math.max(.68, math.min(1.1, 17 / v.scale));
    final hit = near(press, radius: radius);
    if (actions.contains(tool)) {
      if (s.draft == null) {
        final before = snapshot();
        if (begin(q, radius)) record(before);
        return;
      }
      if ((s.draft!.points.last - q).distance < .15) return;
      edit(() => s.draft!.points.add(q));
      if (straight && s.draft!.points.length == 2) finish();
      return;
    }
    if (tool == 'Highlight') {
      if (mark == 'Text') {
        finger = null;
        write(q);
        return;
      }
      beforeDrag = snapshot();
      final h = newMark(q, q);
      grab = origin = q;
      dragging = turning = false;
      handle = mark == 'Zone' ? 2 : 1;
      return setState(() {
        s.highlights.add(h);
        selected = h;
      });
    }
    if (tool != 'Select') {
      edit(() {
        if (tool == 'Ball') {
          s.owner = hit != null && player(hit.kind) ? hit.id : null;
          s.loose = s.owner == null ? q : null;
          s.manualBall = true;
        } else {
          final used = p.numbers(index, tool, way);
          int n = 1;
          while (used.contains('$n')) {
            n++;
          }
          // Defenders start with their back to the basket.
          p.place(
            index,
            Piece(
              tool,
              q,
              number: '$n',
              angle: tool == 'Defense' && q.dy <= 14 ? 180 : 0,
            ),
            way,
          );
        }
      }, sync: true);
      return;
    }
    // What is already there may stand outside the lines.
    q = press;
    final plan = TransitionPlan(s);
    handle = -1;
    turning = dragging = false;
    origin = null;
    final held = HardwareKeyboard.instance;
    final add = several || held.isControlPressed || held.isShiftPressed;
    if (add || group.isNotEmpty) {
      final Object? target = s.loose != null && (s.loose! - q).distance < .5
          ? ballThing
          : hit ?? lineAt(q, v, plan) ?? markAt(q);
      if (target != null && (add || group.contains(target))) {
        if (group.isEmpty) {
          if (selected case final first?) group.add(first);
        }
        selected = null;
        // A tap on one of them takes it out, a drag moves them all.
        tapped = group.add(target) ? null : target;
        bunch = Bunch(s, group);
        beforeDrag = snapshot();
        grab = q;
        return setState(() {});
      }
      if (target == null) {
        selected = null;
        bandFrom = grab = q;
        return setState(() {});
      }
      ungroup();
    }
    if (selected case final Piece d
        when turns(d) &&
            (facing(d) - q).distance < radius * .7 &&
            (d.pos - q).distance > .6) {
      turning = true;
      grab = q;
      beforeDrag = snapshot();
      return;
    }
    if (selected case final Line l) {
      final route = plan.paths[l]!;
      var best = radius * .83;
      for (int i = 0; i < l.points.length; i++) {
        if (l.straight && i != 0 && i != l.points.length - 1) continue;
        final pt = i == 0
            ? route.at(0)
            : i == l.points.length - 1
            ? route.at(1)
            : l.points[i];
        if ((q - pt).distance < best) {
          best = (q - pt).distance;
          handle = i;
          origin = pt;
        }
      }
    }
    if (selected case final Highlight h) {
      var best = radius * .83;
      for (final (i, at) in h.handles.indexed) {
        if ((q - at).distance < best) {
          best = (q - at).distance;
          handle = i;
          origin = at;
        }
      }
    }
    if (handle < 0) {
      final held = selected;
      selected = s.loose != null && (s.loose! - q).distance < .5 ? 'ball' : hit;
      origin = selected == 'ball' ? s.loose : hit?.pos;
      if (selected == null) {
        selected = lineAt(q, v, plan);
      }
      // A zone lies under everything and can be large: it moves once it is
      // chosen, so that a box can still be drawn from inside it.
      if (selected == null) {
        final h = held is Highlight && touches(held, q) ? held : markAt(q);
        if (h != null && (h.kind != 'Zone' || h == held)) {
          selected = h;
          origin = q;
          bunch = Bunch(s, [h]);
        }
      }
      if (selected == null) {
        bandFrom = grab = q;
        // A finger can add to what it chose; a mouse has the keyboard.
        fingers = !mouse;
      }
    }
    if (origin != null) {
      beforeDrag = snapshot();
      grab = q;
    }
    setState(() {});
  }

  bool fingers = false;
  void move(Offset q, double slop) {
    if (bandFrom case final from?) {
      if (!dragging && (q - grab!).distance < slop) return;
      dragging = true;
      band = Rect.fromPoints(from, q);
      moved.value++;
      return;
    }
    if (beforeDrag == null) return;
    if (turning) {
      final d = q - (selected as Piece).pos;
      if (d.distance > .2) {
        final a = math.atan2(d.dx, -d.dy) * 180 / math.pi;
        (selected as Piece).angle = (a / 5).round() * 5 % 360;
        moved.value++;
      }
      return;
    }
    // A tap that trembles is still a tap.
    if (!dragging && (q - grab!).distance < slop) return;
    dragging = true;
    if (bunch case final all?) {
      all.move(q - grab!, p.full);
      moved.value++;
      return;
    }
    final obj = selected;
    if (obj is Highlight) {
      obj.pull(handle, clamp(origin! + (q - grab!)));
      moved.value++;
      return;
    }
    // A player may stand behind the line to throw the ball in.
    final out = obj is Piece && player(obj.kind) ? .45 : 0.0;
    final pos = clamp(origin! + (q - grab!), out);
    if (obj is Piece) {
      obj.pos = pos;
      obj.manual = true;
    }
    if (obj == 'ball') {
      s.loose = pos;
    }
    if (obj is Line && handle >= 0) {
      obj.points[handle] = pos;
      final dest = near(pos, playersOnly: true)?.id;
      if (handle == 0) obj.from = dest;
      if (handle == obj.points.length - 1 && flight(obj.kind)) obj.to = dest;
    }
    moved.value++;
  }

  void endDrag() {
    if (bandFrom != null) {
      final area = band;
      bandFrom = band = null;
      finger = null;
      return setState(() {
        if (area == null) {
          final keep = several, h = markAt(grab!);
          ungroup();
          if (!keep) selected = h;
          return;
        }
        group.addAll(inside(s, TransitionPlan(s), area));
        if (group.length == 1 && !several) {
          selected = group.single;
          ungroup();
        } else if (group.isNotEmpty) {
          several = several || fingers;
        }
      });
    }
    final before = beforeDrag;
    if (before == null) return;
    beforeDrag = null;
    finger = null;
    final together = bunch != null, out = tapped;
    bunch = tapped = null;
    if (tool == 'Highlight') {
      final h = selected as Highlight;
      // A tap makes one of a good size, a drag as large as it was drawn.
      if (h.kind == 'Zone' && h.area.shortestSide < .4) {
        h
          ..a = grab! - const Offset(1.8, 1.4)
          ..b = grab! + const Offset(1.8, 1.4);
      }
      if (h.kind == 'Arrow' && (h.b - h.a).distance < .5) {
        h
          ..a = grab! + const Offset(0, 1.2)
          ..b = grab! - const Offset(0, 1.2);
      }
      Bunch(s, [h]).move(Offset.zero, p.full);
      tool = 'Select';
      record(before);
      return;
    }
    if (snapshot() == before) {
      if (together) {
        return setState(() {
          if (out != null) group.remove(out);
        });
      }
      // A tap on the turning handle means whoever stands beneath it.
      if (turning) setState(() => selected = near(grab!) ?? selected);
      return;
    }
    if (selected == 'ball') {
      final hit = near(s.loose!, playersOnly: true);
      if (hit != null) {
        s.owner = hit.id;
        s.loose = null;
        selected = hit;
      }
    }
    for (final x in [...chosen]) {
      adopt(path, index, x);
    }
    p.propagate(index, way);
    record(before);
  }

  void lift(int pointer) {
    if (pointer != finger) return;
    finger = null;
    endDrag();
  }

  Future<void> changeDetails(bool slide) async {
    final data = await details(
      context,
      play: slide ? null : p,
      stage: slide ? s : null,
      library: widget.library,
    );
    if (data == null || !mounted) return;
    edit(() {
      if (slide) {
        s.name = data.name;
        s.description = data.notes;
      } else {
        p.name = data.name;
        p.description = data.notes;
        p.look = data.look;
      }
    });
  }

  Future<void> slideOp(String op) async {
    if (op == 'Transition speed') {
      final value = await showDialog<double>(
        context: context,
        builder: (c) => SimpleDialog(
          title: heading(context.tr('Transition speed'), 20, 3),
          children: [
            for (final v in [.25, .5, .75, 1.0, 1.25, 1.5, 2.0, 3.0])
              ListTile(
                title: Text('$v×'),
                trailing: s.rate == v ? const Icon(I.check) : null,
                onTap: () => Navigator.pop(c, v),
              ),
          ],
        ),
      );
      if (mounted && value != null) edit(() => s.rate = value);
      return;
    }
    if (op == 'Slide notes') {
      await changeDetails(true);
      return;
    }
    if (op == 'Caption') {
      final last = index == path.length - 1;
      // As long as Movie plays it: a last slide without actions only shows
      // where everyone ended.
      final plays = last && s.lines.isEmpty && index > 0;
      final value = await editCaption(
        context,
        s.caption,
        name: s.name,
        note: s.description,
        seconds: plays ? 0 : 2.4 / s.rate / p.rate,
      );
      if (mounted && value != null) {
        edit(() => s.caption = value.empty ? null : value);
      }
      return;
    }
    if (op == 'Mirror this slide') {
      return edit(() => mirrorSlide(p, index, way));
    }
    if (op == 'Check this play') return check();
    if (op == 'Mirror the whole play') return edit(() => mirrorPlay(p));
    if (op == 'Add an option') return branch();
    // An option goes with its last slide.
    if (op == 'Delete slide' && own(index) && way!.slides.length == 1) {
      return dropWay();
    }
    if (op == 'Delete slide' &&
        !await confirm(
          context,
          'Delete slide?',
          context.tr('Remove slide {0} from this play?', index + 1),
        ))
      return;
    if (op == 'Add slide' && !settled()) return;
    edit(() {
      if (op == 'Duplicate' || op == 'Add slide') {
        final next = op == 'Duplicate' ? s.copy() : TransitionPlan(s).advance();
        p.insert(++index, next, way);
      } else if (op == 'Clear the drawing') {
        s.ink = [];
      } else if (op == 'Delete slide') {
        p.drop(index, way);
        index = math.min(index, path.length - 1);
      } else {
        final to = index + (op == 'Move earlier' ? -1 : 1);
        p.shift(index, to, way);
        index = to;
      }
      resume();
    });
  }

  Future<void> casting() async {
    await castPlayers(context, widget.library, p);
    if (mounted) setState(() {});
  }

  void reorder(int from, int to) {
    if (way case final way? when !own(from)) {
      context.message(
        context.tr(
          '“{0}” shares this slide. Open the main line to move it.',
          way.name,
        ),
      );
      return setState(() {});
    }
    if (way case final way?) to = math.max(to, way.after + 1);
    if (from == to) return;
    edit(() {
      final open = s;
      p.shift(from, to, way);
      index = path.indexOf(open);
      resume();
    });
  }

  /// Finishes the open line first, since the next slide starts where it ends.
  bool settled() {
    if (s.draft != null) finish();
    if (s.draft == null) return true;
    context.message(context.tr('Finish the line first.'));
    return false;
  }

  /// Another way to go on after this slide. In an option, one beside it.
  Future<void> branch() async {
    final after = own(index) ? way!.after : index;
    final name = await askOption(context, after);
    if (name == null || !mounted || !settled()) return;
    edit(() {
      final o = Branch(name, after, [
        TransitionPlan(p.slides[after]).advance(),
      ]);
      p.options.add(o);
      way = o;
      index = after + 1;
      resume();
    });
  }

  void follow(Branch? to) => setState(() {
    // The slide where they part is where it gets interesting.
    index = to == null ? math.min(index, way?.after ?? index) : to.after + 1;
    way = to;
    resume();
  });

  Future<void> dropWay() async {
    final old = way!;
    if (!await confirm(
          context,
          'Delete this option?',
          context.tr('“{0}” and its slides will be removed.', old.name),
        ) ||
        !mounted) {
      return;
    }
    edit(() {
      p.options.remove(old);
      way = null;
      index = old.after;
      resume();
    });
  }

  Future<void> renameWay() async {
    final name = await _askName(context, 'Rename the option', way!.name);
    if (name != null && mounted) edit(() => way!.name = name);
  }

  void court() {
    if (p.full &&
        p.all.any(
          (s) => [
            ...s.items.map((p) => p.pos),
            ...s.lines.expand((l) => l.points),
            ...?s.draft?.points,
            ?s.loose,
          ].any((q) => q.dy > 14),
        )) {
      context.message(context.tr('Move everyone into the upper half first.'));
      return;
    }
    edit(() => p.full = !p.full);
  }

  Future<void> appearance(Piece obj) async {
    final copy = Piece.parse(obj.toJson());
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (c, update) {
          Widget colors(bool ink) {
            final active = ink
                ? copy.ink ?? white.toARGB32()
                : copy.fill ?? (obj.kind == 'Defense' ? red : blue).toARGB32();
            return Wrap(
              spacing: 5,
              runSpacing: 5,
              children: [
                for (final col in [
                  blue,
                  red,
                  pine,
                  orange,
                  navy,
                  white,
                  const Color(0xff754fbc),
                  const Color(0xfff5cc47),
                ])
                  InkWell(
                    onTap: () => update(() {
                      if (ink) {
                        copy.ink = col.toARGB32();
                      } else {
                        copy.fill = col.toARGB32();
                      }
                    }),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: col,
                        border: Border.all(color: c.colors.outlineVariant),
                        shape: BoxShape.circle,
                      ),
                      child: active == col.toARGB32()
                          ? Icon(
                              I.check,
                              color: col.computeLuminance() > .5 ? navy : white,
                              size: 17,
                            )
                          : null,
                    ),
                  ),
              ],
            );
          }

          Widget select(
            List<String> labels,
            String value,
            ValueChanged<String> fn,
          ) => FittedBox(
            fit: BoxFit.scaleDown,
            child: steps(c, labels, value, (v) => update(() => fn(v))),
          );
          return AlertDialog(
            title: heading(context.tr('Player style'), 20, 3),
            insetPadding: const EdgeInsets.all(14),
            content: SingleChildScrollView(
              child: SizedBox(
                width: 330,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('Marker'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    gap,
                    colors(false),
                    gap,
                    const SizedBox(height: 8),
                    Text(
                      context.tr('Number'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    gap,
                    colors(true),
                    gap,
                    select(
                      ['Regular', 'Bold', 'Italic'],
                      copy.style,
                      (v) => copy.style = v,
                    ),
                    gap,
                    select(
                      ['Circle', 'Square', 'Diamond'],
                      copy.shape,
                      (v) => copy.shape = v,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(d),
                child: Text(context.tr('Cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(d, true),
                child: Text(context.tr('Apply')),
              ),
            ],
          );
        },
      ),
    );
    if (ok == true)
      edit(() {
        for (final stage in p.all) {
          stage.find(obj.id)
            ?..fill = copy.fill
            ..ink = copy.ink
            ..shape = copy.shape
            ..style = copy.style;
        }
      });
  }

  /// What can be done with several things at once.
  List<Widget> together() {
    final pieces = group.whereType<Piece>().toList();
    return [
      gap,
      quiet(
        context,
        group.isEmpty
            ? context.tr('Tap what you need, or draw a box around it')
            : context.tr('{0} selected', group.length),
      ),
      gap,
      if (group.isNotEmpty) ...[
        icon(I.copy, 'Copy', copy),
        if (pieces.length > 1)
          choiceMenu(
            'Align',
            I.alignHorizontalDistributeCenter,
            {
              for (final a in Alignments.values)
                if (pieces.length >= a.least) a.label: null,
            },
            (v) => edit(
              () => align(pieces, switch (Alignments.values.firstWhere(
                (a) => a.label == v,
              )) {
                // As they look on the screen.
                Alignments.row when lying => Alignments.column,
                Alignments.column when lying => Alignments.row,
                final a => a,
              }),
              sync: true,
            ),
          ),
      ],
      if (copied != null) icon(I.clipboardPaste, 'Paste', paste),
      if (group.isNotEmpty)
        icon(I.trash2, 'Delete selection', remove, color: context.colors.error),
      icon(I.check, 'Done', () => choose('Select')),
    ];
  }

  Widget options() {
    final obj = selected;
    if (grouping) {
      return SizedBox(
        height: 48,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: together()),
        ),
      );
    }
    final controls = <Widget>[];
    if (obj != null) {
      if (variants(obj, TransitionPlan(s)) case (final names, final second)) {
        final now = names[second ? 1 : 0];
        void pick(String name) => vary(obj, name == names[1]);
        controls.addAll([
          context.compact
              ? picker(context, 'Choose how', names, now, pick)
              : steps(context, names, now, pick),
          gap,
        ]);
      }
    }
    if (obj is Line && obj.kind == 'Shot') {
      final names = {
        for (final x in s.items)
          if (x.kind == 'Attack' || x.kind == 'Defense')
            '${x.kind == 'Defense' ? 'x' : ''}${x.number}': x.id,
      };
      controls.addAll([
        steps(
          context,
          const ['Goes in', 'Missed'],
          obj.missed ? 'Missed' : 'Goes in',
          (v) => edit(() {
            final off = v == 'Missed';
            miss(
              p,
              index,
              obj,
              missed: off,
              by: off ? rebounder(s, obj) : null,
              way: way,
            );
          }, sync: true),
        ),
        gap,
        if (obj.missed) ...[
          quiet(context, context.tr('Rebound')),
          gap,
          picker(
            context,
            'Who gets the rebound',
            [...names.keys, 'Nobody'],
            names.entries
                    .where((e) => e.value == obj.rebound)
                    .firstOrNull
                    ?.key ??
                'Nobody',
            (v) => edit(
              () => miss(p, index, obj, missed: true, by: names[v], way: way),
              sync: true,
            ),
          ),
          if (s.items.any((x) => x.kind == 'Defense'))
            icon(I.shield, 'Box out', () => box(obj)),
          gap,
        ],
      ]);
    }
    if (obj is Piece && player(obj.kind)) {
      if (obj.kind != 'Coach') {
        controls.add(
          SizedBox(
            width: 64,
            child: TextFormField(
              key: ValueKey(obj.id),
              initialValue: obj.number,
              keyboardType: TextInputType.number,
              onTapOutside: (_) => keys.requestFocus(),
              onFieldSubmitted: (_) => keys.requestFocus(),
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                prefixText: '# ',
                contentPadding: EdgeInsets.all(8),
              ),
              onChanged: (v) {
                if (v.isNotEmpty)
                  edit(() {
                    for (final st in p.all) {
                      st.find(obj.id)?.number = v;
                    }
                  });
              },
            ),
          ),
        );
      }
      controls.add(
        icon(
          I.circleDot,
          s.owner == obj.id ? 'Drop ball' : 'Give ball',
          () => edit(() {
            s.owner = s.owner == obj.id ? null : obj.id;
            s.loose = s.owner == null ? grip(obj.pos, obj.bearing) : null;
            s.manualBall = true;
          }, sync: true),
          color: s.owner == obj.id ? orange : null,
        ),
      );
      if (turns(obj)) controls.add(icon(I.shirt, 'Who plays?', casting));
      if (turns(obj))
        controls.add(
          icon(
            I.rotateCw,
            obj.kind == 'Defense' ? 'Rotate defender' : 'Rotate attacker',
            () => edit(() => obj.angle = (obj.angle + 30) % 360),
          ),
        );
      controls.add(icon(I.palette, 'Player style', () => appearance(obj)));
    } else if (obj is Highlight) {
      if (obj.kind == 'Zone') {
        controls.addAll([
          steps(
            context,
            const ['Rectangle', 'Oval'],
            obj.oval ? 'Oval' : 'Rectangle',
            (v) => edit(() {
              obj.oval = v == 'Oval';
              looks['Zone'] = obj.copy();
            }),
          ),
          gap,
        ]);
      }
      controls.add(icon(I.palette, 'Color, size and text', () => restyle(obj)));
      if (index < path.length - 1) {
        controls.add(
          icon(I.arrowRight, 'Show on the following slides too', () {
            carryOn(obj);
          }),
        );
      }
    } else if (tool == 'Highlight') {
      controls.addAll([
        steps(context, Highlight.kinds, mark, (v) => setState(() => mark = v)),
        gap,
        quiet(
          context,
          context.tr(
            mark == 'Text'
                ? 'Tap where the text goes'
                : 'Drag on the court to draw it',
          ),
        ),
      ]);
    } else if (actions.contains(tool) || obj is Line) {
      final l = obj is Line ? obj : s.draft;
      void toggle(bool direct) => edit(() {
        straight = direct;
        if (l != null) l.straight = direct;
        if (!direct && obj is Line && obj.points.length == 2) {
          final a = obj.points.first, b = obj.points.last;
          obj.points.insert(
            1,
            clamp(
              (a + b) / 2 +
                  Offset.fromDirection(
                    (b - a).direction + math.pi / 2,
                    math.min(1, (b - a).distance * .22),
                  ),
            ),
          );
        }
      }, sync: true);
      controls.addAll([
        steps(
          context,
          const ['Curve', 'Straight'],
          (l?.straight ?? straight) ? 'Straight' : 'Curve',
          (v) => toggle(v == 'Straight'),
        ),
        gap,
      ]);
      if (obj is Line) {
        controls.add(
          icon(
            I.plus,
            'Add control point',
            () => edit(() {
              obj.straight = false;
              obj.points.insert(1, (obj.points[0] + obj.points[1]) / 2);
            }, sync: true),
          ),
        );
        if (obj.points.length > 2)
          controls.add(
            icon(
              I.minus,
              'Remove control point',
              () => edit(
                () => obj.points.removeAt(
                  handle > 0 && handle < obj.points.length - 1 ? handle : 1,
                ),
                sync: true,
              ),
            ),
          );
      } else {
        if (l != null)
          controls.add(
            icon(
              I.undo2,
              'Last point',
              () => edit(() {
                l.points.removeLast();
                if (l.points.isEmpty) s.draft = null;
              }),
            ),
          );
        if ((l?.points.length ?? 0) >= 2) {
          controls.add(
            _Glow(
              target == 'Finish',
              FilledButton(
                onPressed: finish,
                child: Text(context.tr('Finish')),
              ),
            ),
          );
        } else {
          controls.add(
            quiet(
              context,
              l != null
                  ? context.tr('Tap the next point')
                  : tool == 'Dribble' || flight(tool)
                  ? context.tr('Tap the player with the ball')
                  : context.tr('Tap the player who moves'),
            ),
          );
        }
      }
    } else if (obj == null) {
      if (tool == 'Select')
        controls.add(
          _Glow(
            target == 'Formation' && !offering,
            TextButton.icon(
              onPressed: formations,
              icon: const Icon(I.users, size: 17),
              label: Text(context.tr('Formation')),
            ),
          ),
        );
      if (tool == 'Select' && defendable(p))
        controls.add(icon(I.shield, 'Suggest a defense', guard));
      if (tool == 'Select' && s.items.any(turns))
        controls.add(icon(I.shirt, 'Who plays?', casting));
      if (tool == 'Select' && hints.isNotEmpty)
        controls.add(
          Tooltip(
            message: context.tr('Hints for this play'),
            child: TextButton.icon(
              onPressed: check,
              icon: const Icon(I.lightbulb, size: 17),
              label: Text('${hints.length}'),
            ),
          ),
        );
      if (tool == 'Select' && s.items.isNotEmpty)
        controls.add(
          icon(
            I.listChecks,
            'Select several',
            () => setState(() => several = true),
          ),
        );
      if (tool == 'Select' && copied != null)
        controls.add(icon(I.clipboardPaste, 'Paste', paste));
      controls.add(
        quiet(
          context,
          tool == 'Select'
              ? context.tr('Drag players, or tap a line to edit it')
              : context.tr(
                  'Tap to place {0}',
                  context.language == Language.english
                      ? tool.toLowerCase()
                      : context.tr(tool),
                ),
        ),
      );
    }
    if (obj != null) controls.add(icon(I.copy, 'Copy', copy));
    if (obj != null)
      controls.add(
        icon(I.trash2, 'Delete selection', remove, color: context.colors.error),
      );
    if (obj != null || tool != 'Select')
      controls.add(
        icon(
          s.draft == null ? I.check : I.x,
          s.draft == null ? 'Done' : 'Cancel',
          () => choose('Select'),
        ),
      );
    return SizedBox(
      height: 48,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: controls),
      ),
    );
  }

  // A sideways phone gets three tight columns, so nothing hides below.
  Widget tools(bool dock, {bool tight = false}) {
    Widget group(List<String> names, int cols) => GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: cols,
      mainAxisSpacing: 2,
      crossAxisSpacing: 2,
      mainAxisExtent: dock && !tight ? 55 : 48,
      children: [
        for (final k in names)
          _Glow(
            target == k,
            Material(
              borderRadius: BorderRadius.circular(9),
              color: tool == k
                  ? context.colors.primaryContainer
                  : Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(9),
                onTap: () => choose(k),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    k == 'Select'
                        ? const Icon(I.mousePointer2, size: 21)
                        : CustomPaint(
                            size: const Size(36, 21),
                            painter: Glyph(
                              k,
                              context.colors.onSurface,
                              p.look.arms(k),
                            ),
                          ),
                    FittedBox(
                      child: Text(
                        context.tr(k),
                        // The tools keep their place, whatever the letters.
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontSize: dock && !tight ? 13 : 11,
                          fontWeight: FontWeight.w600,
                          color: tool == k
                              ? context.colors.primary
                              : context.colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        group(
          [
            'Select',
            'Attack',
            'Defense',
            'Ball',
            'Cone',
            'Coach',
            'Marker',
            'Highlight',
          ],
          tight
              ? 3
              : dock
              ? 2
              : 8,
        ),
        Divider(height: dock && !tight ? 20 : 5),
        group(
          actions,
          tight
              ? 3
              : dock
              ? 2
              : 6,
        ),
      ],
    );
    return Container(
      color: context.colors.surfaceContainer,
      padding: EdgeInsets.all(
        tight
            ? 6
            : dock
            ? 12
            : 3,
      ),
      width: dock ? 168 : null,
      height: dock ? double.infinity : null,
      child: dock ? SingleChildScrollView(child: body) : body,
    );
  }

  Widget canvas() {
    return Expanded(
      child: Column(
        children: [
          options(),
          if (s.name.isNotEmpty || s.description.isNotEmpty)
            InkWell(
              onTap: () => changeDetails(true),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 58),
                child: SingleChildScrollView(
                  // Narrow windows and phones would put it against the edge.
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    [
                      s.name,
                      s.description,
                    ].where((e) => e.isNotEmpty).join('  ·  '),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(child: court2D()),
                if (offering)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 660),
                        child: _Glow(
                          target == 'Formation',
                          FormationStrip(
                            p,
                            widget.library,
                            pick: line,
                            all: formations,
                            close: () => setState(() => hushed = true),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          gap,
        ],
      ),
    );
  }

  Widget court2D() => LayoutBuilder(
    builder: (c, box) {
      final ratio = box.maxWidth / box.maxHeight;
      final aspect = p.full
          ? (ratio > 1 ? 29.4 / 16.4 : 16.4 / 29.4)
          : 16.4 / 15.4;
      return Center(
        child: AspectRatio(
          aspectRatio: aspect,
          child: LayoutBuilder(
            builder: (c, b) {
              final v = CourtView(b.biggest, p.full);
              lying = v.wide;
              return MouseRegion(
                cursor: tool == 'Select'
                    ? SystemMouseCursors.basic
                    : SystemMouseCursors.precise,
                child: Semantics(
                  label:
                      '${context.tr('Court')}, ${context.tr('Slide {0} of {1}', index + 1, path.length)}',
                  child: GestureDetector(
                    onSecondaryTapUp: (e) =>
                        actionMenu(e.localPosition, e.globalPosition, v),
                    onLongPressStart: (e) =>
                        actionMenu(e.localPosition, e.globalPosition, v),
                    child: Listener(
                      onPointerDown: (e) {
                        // One finger or the main button draws.
                        if (finger != null ||
                            e.kind == PointerDeviceKind.mouse &&
                                e.buttons != kPrimaryButton)
                          return;
                        finger = e.pointer;
                        down(
                          v.local(e.localPosition),
                          v,
                          mouse: e.kind == PointerDeviceKind.mouse,
                        );
                      },
                      onPointerMove: (e) {
                        if (e.pointer == finger)
                          move(
                            v.local(e.localPosition),
                            (e.kind == PointerDeviceKind.touch ? 7 : 3) /
                                v.scale,
                          );
                      },
                      onPointerUp: (e) => lift(e.pointer),
                      onPointerCancel: (e) => lift(e.pointer),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: diagram(
                          Board(
                            p,
                            TransitionPlan(s),
                            selection: selected,
                            group: group,
                            band: () => band,
                            dark: c.dark,
                            live: () => (TransitionPlan(s), 0),
                            repaint: moved,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
    },
  );

  Widget timeline(bool narrow, bool side) {
    final small = narrow && context.room < 400;
    // Beside the court, or with large letters, the controls take more rows.
    final wrap = side || context.letters > 1.2;
    final tight = small
        ? const ButtonStyle(
            padding: WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 10),
            ),
          )
        : null;
    // What an option shares with the main line is only moved or deleted there.
    final movable = way == null || own(index);
    final controls = [
      _Glow(
        target == 'Play',
        FilledButton.icon(
          onPressed: watch,
          icon: small ? null : const Icon(I.play, size: 16),
          label: Text(context.tr('Play')),
          style: tight,
        ),
      ),
      const SizedBox(width: 6),
      _Glow(
        target == 'Animate',
        OutlinedButton.icon(
          onPressed: () =>
              showMovie(context, p, widget.library, solid: true, way: way),
          icon: small ? null : const Icon(I.box, size: 16),
          label: Text(context.tr('Animate')),
          style: tight,
        ),
      ),
      // The smallest phones set the speed while watching instead.
      if (!narrow || context.room >= 350)
        rates(p.rate, (v) => edit(() => p.rate = v)),
      if (!wrap) const Spacer(),
      // The slide's own settings, in sight. They light up when set; the
      // smallest phones keep them in the menu.
      if (!small) ...[
        icon(
          I.timer,
          'Transition speed',
          () => slideOp('Transition speed'),
          color: s.rate != 1 ? context.colors.primary : null,
        ),
        icon(
          I.captions,
          'Caption',
          () => slideOp('Caption'),
          color: s.caption != null ? context.colors.primary : null,
        ),
      ],
      if (!narrow)
        quiet(context, context.tr('Slide {0} of {1}', index + 1, path.length)),
      icon(I.stickyNote, 'Slide notes', () => changeDetails(true)),
      choiceMenu('Slide options', I.ellipsis, {
        if (small) 'Transition speed': I.timer,
        if (small) 'Caption': I.captions,
        'Duplicate': I.copy,
        'Add an option': I.gitBranch,
        if (movable && index > (way == null ? 0 : way!.after + 1))
          'Move earlier': I.arrowLeft,
        if (movable && index < path.length - 1) 'Move later': I.arrowRight,
        if (s.items.isNotEmpty) 'Mirror this slide': I.flipHorizontal2,
        if (path.length > 1 || p.options.isNotEmpty)
          'Mirror the whole play': I.flipHorizontal2,
        if (s.items.isNotEmpty) 'Check this play': I.lightbulb,
        if (s.ink.isNotEmpty) 'Clear the drawing': I.eraser,
        if (movable && (way != null || p.slides.length > 1))
          'Delete slide': I.trash2,
      }, slideOp),
    ];
    final slides = SlideStrip(
      scroll: strip,
      count: path.length,
      index: index,
      id: (i) => path[i],
      apart: own,
      ways: (i) => p.options.where((o) => o.after == i && !own(i)).length,
      picture: (i) => Builder(
        builder: (c) => diagram(
          Board(p, TransitionPlan(path[i]), preview: true, dark: c.dark),
        ),
      ),
      pick: (i) => setState(() {
        index = i;
        resume();
      }),
      reorder: reorder,
      add: () => slideOp('Add slide'),
      glow: target == 'Add slide',
      height: narrow ? 62 : 76,
      upright: side,
    );
    return Container(
      width: side ? 160 : null,
      padding: EdgeInsets.symmetric(horizontal: narrow ? 5 : 18, vertical: 4),
      color: context.colors.surfaceContainer,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          wrap ? Wrap(children: controls) : Row(children: controls),
          if (p.options.isNotEmpty)
            Ways(
              p,
              way,
              follow,
              add: branch,
              menu: choiceMenu('Change this option', I.ellipsis, const {
                'Rename the option': I.pencil,
                'Delete the option': I.trash2,
              }, (v) => v == 'Rename the option' ? renameWay() : dropWay()),
            ),
          side ? Expanded(child: slides) : slides,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final size = MediaQuery.sizeOf(c),
        side = size.height < 525 && size.width > 590,
        narrow = side || c.room < 780,
        dock = side || c.room >= 860;
    return Shortcut(
      node: keys,
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () =>
            restore(history, future),
        const SingleActivator(
          LogicalKeyboardKey.keyZ,
          control: true,
          shift: true,
        ): () =>
            restore(future, history),
        const SingleActivator(LogicalKeyboardKey.keyY, control: true): () =>
            restore(future, history),
        const SingleActivator(LogicalKeyboardKey.keyA, control: true):
            everything,
        const SingleActivator(LogicalKeyboardKey.keyC, control: true): copy,
        const SingleActivator(LogicalKeyboardKey.keyV, control: true): paste,
        for (final (key, by) in const [
          (LogicalKeyboardKey.arrowLeft, Offset(-.1, 0)),
          (LogicalKeyboardKey.arrowRight, Offset(.1, 0)),
          (LogicalKeyboardKey.arrowUp, Offset(0, -.1)),
          (LogicalKeyboardKey.arrowDown, Offset(0, .1)),
        ])
          SingleActivator(key): () => nudge(turned(by)),
        const SingleActivator(LogicalKeyboardKey.delete): remove,
        const SingleActivator(LogicalKeyboardKey.backspace): remove,
        const SingleActivator(LogicalKeyboardKey.enter): finish,
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            choose('Select'),
        const SingleActivator(LogicalKeyboardKey.space): watch,
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: SafeArea(
          child: Column(
            children: [
              Material(
                color: c.colors.surfaceContainer,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: narrow ? 2 : 12,
                    vertical: 5,
                  ),
                  child: Row(
                    children: [
                      icon(I.arrowLeft, 'Playbook', () => Navigator.pop(c)),
                      Expanded(
                        child: InkWell(
                          onTap: () => changeDetails(false),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 44),
                            child: Row(
                              children: [
                                Flexible(
                                  child: heading(p.name, narrow ? 16 : 20),
                                ),
                                gap,
                                Icon(I.pencil, size: narrow ? 14 : 16),
                              ],
                            ),
                          ),
                        ),
                      ),
                      icon(
                        I.undo2,
                        'Undo',
                        history.isEmpty ? null : () => restore(history, future),
                      ),
                      icon(
                        I.redo2,
                        'Redo',
                        future.isEmpty ? null : () => restore(future, history),
                      ),
                      if (narrow)
                        choiceMenu(
                          'More',
                          I.ellipsis,
                          {
                            p.full ? 'Half court' : 'Full court': p.full
                                ? I.panelTop
                                : I.columns2,
                            'Edit play': I.pencil,
                            'Share': I.share2,
                            'Print': I.printer,
                          },
                          (v) {
                            if (v == 'Edit play') {
                              changeDetails(false);
                            } else if (v == 'Share') {
                              share(
                                c,
                                widget.library,
                                p,
                                slide: index,
                                way: way,
                              );
                            } else if (v == 'Print') {
                              printPlays(c, widget.library, [p], p.name);
                            } else {
                              court();
                            }
                          },
                        )
                      else ...[
                        gap,
                        steps(
                          c,
                          const ['Half court', 'Full court'],
                          p.full ? 'Full court' : 'Half court',
                          (_) => court(),
                        ),
                        gap,
                        icon(
                          I.printer,
                          'Print',
                          () => printPlays(c, widget.library, [p], p.name),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => share(
                            c,
                            widget.library,
                            p,
                            slide: index,
                            way: way,
                          ),
                          icon: const Icon(I.share2, size: 16),
                          label: Text(context.tr('Share')),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const Divider(),
              if (guided)
                Builder(
                  builder: (_) {
                    final step = Guide.step(p, watched);
                    return GuideBar(
                      step,
                      Guide.now(step, tool, s.draft).$1,
                      () => setState(() => guided = false),
                    );
                  },
                ),
              Expanded(
                child: Row(
                  children: [
                    if (dock) tools(true, tight: side),
                    if (dock) gap,
                    canvas(),
                    if (dock) gap,
                    if (side) timeline(true, true),
                  ],
                ),
              ),
              if (!dock) tools(false),
              if (!side) ...[const Divider(), timeline(narrow, false)],
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showMovie(
  BuildContext c,
  Play p,
  Library lib, {
  bool solid = false,
  bool staged = false,
  Branch? way,
}) => Navigator.push(
  c,
  MaterialPageRoute(
    builder: (_) => Playback(p, lib, solid: solid, staged: staged, way: way),
  ),
);

class Playback extends StatefulWidget {
  final Play play;
  final Library library;
  // Acted out in 3D instead of drawn from above.
  final bool solid;

  /// A play that is only being looked at: nothing about it is saved.
  final bool sample;

  /// Starts on the whole screen, one step at a time, for a team to watch.
  final bool staged;

  /// The option it opens with, or null for the main line.
  final Branch? way;

  /// Adds the sample to the coach's plays. Gone once it is there.
  final VoidCallback? add;
  const Playback(
    this.play,
    this.library, {
    this.solid = false,
    this.sample = false,
    this.staged = false,
    this.way,
    this.add,
    super.key,
  });
  @override
  State<Playback> createState() => _Playback();
}

class _Playback extends State<Playback>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  /// The way on screen, as a play of its own, and its animation.
  late Branch? way = widget.way;
  late Play line = widget.play.along(way);
  late Movie movie = Movie(line);

  /// Shows every way in turn, each from the slide where it begins.
  bool everything = false, changing = false;
  Branch? get upcoming => everything
      ? widget.play.options
            .skip(way == null ? 0 : widget.play.options.indexOf(way!) + 1)
            .firstOrNull
      : null;

  /// From where the two ways part. Asking for the main line again shows it
  /// from the start.
  void pick(Branch? to) {
    everything = false;
    unawaited(turn(to, to?.after ?? (way == null ? 0 : way!.after)));
  }

  void playAll() {
    everything = true;
    unawaited(turn(null, 0));
  }

  int turns = 0;
  Future<void> turn(Branch? to, int slide) async {
    final mine = ++turns;
    clock.stop();
    ink.clear();
    if (to != way) {
      final next = widget.play.along(to);
      Map<String, Arena>? fresh;
      if (widget.solid) {
        setState(() => changing = true);
        final wanted = ++wave, look = style;
        try {
          final ready = await Arena.open(next, dark: context.dark, style: look);
          await ready.rehearse();
          if (closed || mine != turns || wanted != wave) {
            ready.dispose();
            if (mounted && mine == turns) setState(() => changing = false);
            return;
          }
          fresh = {look: ready};
        } catch (e) {
          debugPrint('3D could not start: $e');
          if (mounted) setState(() => failed = true);
          return;
        }
      }
      final old = [...arenas.values];
      setState(() {
        changing = false;
        way = to;
        line = next;
        movie = Movie(next);
        if (fresh != null) {
          arenas
            ..clear()
            ..addAll(fresh);
        }
      });
      if (fresh != null) {
        for (final a in old) {
          a.dispose();
        }
        unawaited(warm(wave));
      }
    }
    final c = captions;
    if (slide == 0 || c.total <= 0) {
      clock.value = 0;
    } else {
      final at = c.slides.isEmpty
          ? movie.ends[slide - 1] / 1000 / line.rate
          : c.after(slide - 1);
      // Just inside the slide, or its number would come a frame late.
      clock.value = ((at + 5e-5) / c.total).clamp(0.0, 1.0);
    }
    staged ? forward() : start();
    setState(() {});
  }

  /// A breath between one way and the next.
  void _finished(AnimationStatus now) {
    if (now != AnimationStatus.completed || staged || upcoming == null) return;
    final mine = turns;
    Future.delayed(const Duration(milliseconds: 900), () {
      final next = upcoming;
      if (!mounted || mine != turns || !clock.isCompleted || staged) return;
      if (next != null) turn(next, next.after);
    });
  }

  late final AnimationController clock = AnimationController(vsync: this);
  final keys = FocusNode(debugLabel: 'playback');
  // The styles that are ready. Both follow the same clock.
  final arenas = <String, Arena>{};
  late String style = widget.play.look.style;
  Arena? get arena => arenas[style];
  bool failed = false, seats = true, closed = false;
  late bool addable = widget.add != null;
  late Seat view = Seat.first(widget.play.full);
  // Milliseconds. In 3D a last shot also drops through the net.
  double get length => (arena?.acting.total ?? movie.total / 1000) * 1000;

  /// Captions show unless the coach hides them, and then their holds go too.
  bool captioned = true;
  Captions get captions => captioned
      ? movie.captions(line, length)
      : Captions.none(length / 1000 / widget.play.rate);

  /// The animation's own clock, which stands still while a slide is held.
  Animation<double> get shown => Held(clock, captions);

  bool top3D(int i, Size size) => topFree(
    arena!.spots(
      movie.plans.isEmpty ? 0 : (i == 0 ? 0 : movie.ends[i - 1] / 1000),
      movie.ends[i] / 1000,
      view.angles(widget.play.full),
      size,
    ),
  );

  bool top2D(int i, Size size) {
    final v = CourtView(size, widget.play.full);
    return topFree(
      movie.spots(i).map((s) {
        final q = v.screen(s);
        return Offset(q.dx / size.width, q.dy / size.height);
      }),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    clock.addStatusListener(_finished);
    if (staged) {
      FullScreen.set(true);
      Awake.hold();
    }
    // In front of a team, the coach says when it begins.
    if (widget.solid) {
      enter();
    } else if (!staged) {
      start();
    }
  }

  /// Counts how often the scenes were asked for, so that a slow one of an
  /// earlier look is thrown away.
  int wave = 0;
  Future<void> enter() async {
    // Let the page slide in first, since loading takes a moment.
    await Future.delayed(const Duration(milliseconds: 320));
    if (!mounted) return;
    if (!await load() || !mounted) return;
    // The play waits until the first words about 3D are read.
    await introduce(context, widget.library, '3D');
    if (mounted && !staged) start();
  }

  /// Opens the chosen style, then the other one behind the scenes, so that
  /// switching is instant.
  Future<bool> load() async {
    final mine = ++wave;
    try {
      try {
        await prepare(style, mine);
      } catch (e) {
        // A device that cannot show the heavier style still has the first.
        if (style.isEmpty) rethrow;
        debugPrint('$style could not start: $e');
        style = '';
        await prepare(style, mine);
      }
    } catch (e) {
      debugPrint('3D could not start: $e');
      if (mounted) setState(() => failed = true);
      return false;
    }
    if (!mounted || mine != wave) return false;
    unawaited(warm(mine));
    return true;
  }

  Future<void> warm(int mine) async {
    try {
      await Future.delayed(const Duration(milliseconds: 600));
      for (final (_, other) in styles) {
        if (mounted && mine == wave && !arenas.containsKey(other))
          await prepare(other, mine);
      }
    } catch (e) {
      debugPrint('The other 3D style could not start: $e');
    }
  }

  Future<void> prepare(String wanted, int mine) async {
    final ready = await Arena.open(line, dark: context.dark, style: wanted);
    await ready.rehearse();
    if (closed || mine != wave) return ready.dispose();
    setState(() => arenas[wanted] = ready);
  }

  void keep() {
    if (widget.sample) return;
    try {
      widget.library.save(widget.play, touch: false);
    } catch (_) {
      context.message('Save failed. Check available storage.');
    }
  }

  /// Shows the same moment in another style, still running if it was.
  void restyle(String wanted) {
    if (wanted == style || !arenas.containsKey(wanted)) return;
    final moment = length * clock.value, running = clock.isAnimating;
    clock.stop();
    setState(() => style = wanted);
    clock.value = (moment / length).clamp(0.0, 1.0);
    if (running) staged ? forward() : start();
    widget.play.look.style = wanted;
    keep();
  }

  // The same settings as in the look of the play, tried on the spot.
  Future<void> dress(String name) async {
    final look = widget.play.look;
    if (name == 'Stands and fans') {
      look.fans = !look.fans;
    } else if (name == 'Energy wall on screens') {
      look.wall = !look.wall;
    } else {
      look.uniforms = !look.uniforms;
    }
    keep();
    final running = clock.isAnimating, old = [...arenas.values];
    clock.stop();
    setState(arenas.clear);
    final ready = await load();
    for (final a in old) {
      a.dispose();
    }
    if (ready && running) start();
  }

  late bool staged = widget.staged;
  final ink = Ink();
  bool drawing = false;

  void present(bool on) {
    if (on == staged) return;
    // Opened to present, so there is no playback page to go back to.
    if (!on && widget.staged) return Navigator.pop(context);
    if (on) {
      // It waits for the coach, from the start if it was over.
      clock.stop();
      if (clock.isCompleted) clock.reset();
    }
    setState(() {
      staged = on;
      if (!on) {
        drawing = false;
        ink.clear();
      }
    });
    FullScreen.set(on);
    on ? Awake.hold() : Awake.release();
  }

  /// Where on the clock every slide ends, from 0 to 1.
  List<double> get ends {
    final c = captions, all = <double>[];
    if (c.total <= 0) return const [1];
    for (var i = 0; i < movie.ends.length; i++) {
      final at = i == movie.ends.length - 1
          ? 1.0
          : (i < c.slides.length
                    ? c.after(i)
                    : movie.ends[i] / 1000 / widget.play.rate) /
                c.total;
      // A last slide without lines takes no time of its own.
      if (all.isEmpty || at > all.last + 1e-6) all.add(at.clamp(0.0, 1.0));
    }
    return all;
  }

  /// Which step is on: the one that ended is still on until the next begins.
  int get step {
    final at = clock.value - 1e-6;
    final i = ends.indexWhere((e) => at < e);
    return i < 0 ? ends.length - 1 : i;
  }

  /// Plays to the end of the next slide and waits there.
  void forward() {
    if (widget.solid && arena == null) return;
    final to = ends.where((e) => e > clock.value + 1e-6).firstOrNull;
    if (to == null) {
      if (upcoming case final next?) turn(next, next.after);
      return;
    }
    clock.duration = Duration(microseconds: (captions.total * 1000000).round());
    clock.stop();
    clock.animateTo(to, duration: clock.duration! * (to - clock.value));
    setState(() {});
  }

  /// Back to where this step began, or the one before when it just did.
  void back() {
    clock.stop();
    final before = [
      0.0,
      ...ends,
    ].lastWhere((e) => e < clock.value - .012, orElse: () => 0);
    setState(() => clock.value = before);
  }

  /// Everything a coach needs in front of a team, large.
  Widget desk(BuildContext c) => AnimatedBuilder(
    animation: Listenable.merge([clock, ink]),
    builder: (c, _) {
      final last = clock.value >= 1 - 1e-6 && upcoming == null;
      final steps = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BigButton(
            I.skipBack,
            'Previous step',
            clock.value <= 0 ? null : back,
          ),
          const SizedBox(width: 10),
          BigButton(
            clock.isAnimating ? I.pause : I.play,
            clock.isAnimating ? 'Pause' : 'Play',
            toggle,
            main: true,
          ),
          const SizedBox(width: 10),
          BigButton(I.skipForward, 'Next step', last ? null : forward),
          const SizedBox(width: 14),
          Text(
            '${step + 1}/${ends.length}',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      );
      final pen = BigButton(
        I.pencil,
        'Draw on the picture',
        () => setState(() => drawing = !drawing),
        on: drawing,
      );
      final palette = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (drawing)
            for (final (i, color) in Ink.colors.indexed)
              Semantics(
                button: true,
                selected: ink.color == color,
                label: '${c.tr('Color')} ${i + 1}',
                child: InkResponse(
                  radius: 26,
                  onTap: () => setState(() => ink.color = color),
                  child: Container(
                    width: 48,
                    height: 56,
                    alignment: Alignment.center,
                    child: Container(
                      width: ink.color == color ? 34 : 26,
                      height: ink.color == color ? 34 : 26,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: ink.color == color
                              ? c.colors.primary
                              : c.colors.outline,
                          width: ink.color == color ? 4 : 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          if (ink.strokes.isNotEmpty) ...[
            const SizedBox(width: 8),
            BigButton(I.undo2, 'Undo', ink.undo),
            const SizedBox(width: 8),
            BigButton(I.eraser, 'Clear the drawing', ink.clear),
          ],
        ],
      );
      final camera = widget.solid
          ? BigButton(
              I.video,
              'Camera',
              () => setState(() => seats = !seats),
              on: seats,
            )
          : null;
      final leave = BigButton(
        I.minimize,
        'Leave full screen',
        () => present(false),
      );
      const gap = SizedBox(width: 8);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: LayoutBuilder(
          builder: (_, box) => box.maxWidth >= 800
              ? Row(
                  children: [
                    steps,
                    const Spacer(),
                    pen,
                    palette,
                    const Spacer(),
                    if (camera != null) ...[camera, gap],
                    leave,
                  ],
                )
              : Column(
                  children: [
                    if (drawing || ink.strokes.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: FittedBox(fit: BoxFit.scaleDown, child: palette),
                      ),
                    if (box.maxWidth >= 500)
                      Row(
                        children: [
                          steps,
                          const Spacer(),
                          pen,
                          gap,
                          if (camera != null) ...[camera, gap],
                          leave,
                        ],
                      )
                    else ...[
                      steps,
                      const SizedBox(height: 8),
                      Row(children: [pen, gap, ?camera, const Spacer(), leave]),
                    ],
                  ],
                ),
        ),
      );
    },
  );

  void start() {
    clock.duration = Duration(microseconds: (captions.total * 1000000).round());
    if (clock.isCompleted) clock.reset();
    clock.forward();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      clock.stop();
      setState(() {});
    }
  }

  void toggle() => setState(() {
    if (widget.solid && arena == null) return;
    if (clock.isAnimating) {
      clock.stop();
    } else {
      start();
    }
  });
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (staged) {
      FullScreen.set(false);
      Awake.release();
    }
    ink.dispose();
    clock.dispose();
    keys.dispose();
    closed = true;
    for (final a in arenas.values) {
      a.dispose();
    }
    super.dispose();
  }

  Widget stadium(BuildContext c) {
    final ready = arena;
    if (failed) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(I.box, size: 34, color: c.colors.onSurfaceVariant),
              const SizedBox(height: 14),
              label('This device cannot show 3D'),
              const SizedBox(height: 4),
              quiet(
                c,
                c.tr('Everything else in the app still works.'),
                lines: null,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => Navigator.pushReplacement(
                  c,
                  MaterialPageRoute(
                    builder: (_) => Playback(
                      widget.play,
                      widget.library,
                      sample: widget.sample,
                      add: addable ? widget.add : null,
                    ),
                  ),
                ),
                icon: const Icon(I.play, size: 16),
                label: Text(c.tr('Play in 2D')),
              ),
            ],
          ),
        ),
      );
    }
    if (ready == null) return const Center(child: CircularProgressIndicator());
    return Stack(
      children: [
        Positioned.fill(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: ArenaView(ready, shown, view),
          ),
        ),
        Positioned.fill(child: InkLayer(ink, drawing)),
        Positioned.fill(
          // Clear of the style switch above.
          child: CaptionLayer(
            captions,
            clock,
            top3D,
            inset: const EdgeInsets.only(top: 52),
          ),
        ),
        Positioned(
          left: 8,
          top: 8,
          child: Material(
            color: c.colors.surface.withValues(alpha: .86),
            shape: const StadiumBorder(),
            child: Styles(style, restyle, ready: arenas.containsKey),
          ),
        ),
        if (seats)
          Positioned(
            right: 8,
            bottom: 8,
            child: Material(
              color: c.colors.surface.withValues(alpha: .86),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: c.colors.outlineVariant),
              ),
              child: Seats(
                widget.play.full,
                view,
                (v) => setState(() => view = v),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.play;
    final shown = this.shown;
    // A held end still belongs to its own slide.
    (int, double) now() =>
        movie.sample(math.max(0, length * shown.value - .01));
    final c = context;
    return Shortcut(
      node: keys,
      bindings: {
        const SingleActivator(LogicalKeyboardKey.space): toggle,
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            staged ? present(false) : Navigator.pop(context),
        const SingleActivator(LogicalKeyboardKey.f11): () => present(!staged),
        // What the clickers for presentations send.
        if (staged)
          for (final key in [
            LogicalKeyboardKey.arrowRight,
            LogicalKeyboardKey.pageDown,
          ])
            SingleActivator(key): forward,
        if (staged)
          for (final key in [
            LogicalKeyboardKey.arrowLeft,
            LogicalKeyboardKey.pageUp,
          ])
            SingleActivator(key): back,
      },
      child: PopScope(
        canPop: !staged || widget.staged,
        onPopInvokedWithResult: (gone, _) {
          if (!gone) present(false);
        },
        child: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                children: [
                  if (staged)
                    const SizedBox(height: 10)
                  else
                    Row(
                      children: [
                        Expanded(child: heading(p.name, 20)),
                        if (widget.sample) ...[
                          TextButton.icon(
                            onPressed: () => Navigator.pushReplacement(
                              c,
                              MaterialPageRoute(
                                builder: (_) => Playback(
                                  p,
                                  widget.library,
                                  solid: !widget.solid,
                                  sample: true,
                                  add: addable ? widget.add : null,
                                ),
                              ),
                            ),
                            icon: Icon(
                              widget.solid ? I.panelTop : I.box,
                              size: 16,
                            ),
                            label: Text(widget.solid ? '2D' : '3D'),
                          ),
                          if (addable)
                            FilledButton.icon(
                              onPressed: () {
                                widget.add!();
                                setState(() => addable = false);
                              },
                              icon: const Icon(I.plus, size: 16),
                              label: Text(c.tr('Add')),
                            ),
                        ],
                        icon(I.maximize, 'Present', () => present(true)),
                        icon(I.x, 'Close', () => Navigator.pop(c)),
                      ],
                    ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (_, box) => widget.solid
                          ? stadium(c)
                          : Center(
                              child: AspectRatio(
                                aspectRatio: p.full
                                    ? (box.maxWidth > box.maxHeight
                                          ? 29.4 / 16.4
                                          : 16.4 / 29.4)
                                    : 16.4 / 15.4,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Stack(
                                    children: [
                                      Positioned.fill(
                                        child: diagram(
                                          Board(
                                            line,
                                            movie.plans.first,
                                            playing: true,
                                            dark: c.dark,
                                            live: () {
                                              final (i, t) = now();
                                              return (movie.plans[i], t);
                                            },
                                            repaint: clock,
                                          ),
                                        ),
                                      ),
                                      Positioned.fill(
                                        child: CaptionLayer(
                                          captions,
                                          clock,
                                          top2D,
                                        ),
                                      ),
                                      Positioned.fill(
                                        child: InkLayer(ink, drawing),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                    ),
                  ),
                  AnimatedBuilder(
                    animation: clock,
                    builder: (c, _) {
                      final i = now().$1, s = line.slides[i];
                      final note = [
                        s.name,
                        s.description,
                      ].where((v) => v.isNotEmpty).join('  ·  ');
                      return Column(
                        children: [
                          if (note.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                note,
                                maxLines: staged ? 4 : 2,
                                overflow: TextOverflow.ellipsis,
                                style: staged
                                    ? const TextStyle(
                                        fontSize: 20,
                                        height: 1.25,
                                      )
                                    : null,
                              ),
                            ),
                          if (p.options.isNotEmpty)
                            Row(
                              children: [
                                Expanded(
                                  child: Ways(
                                    p,
                                    way,
                                    pick,
                                    all: playAll,
                                    everything: everything,
                                    large: staged,
                                  ),
                                ),
                                if (changing)
                                  const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: SizedBox.square(
                                      dimension: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          if (staged)
                            desk(c)
                          else
                            Row(
                              children: [
                                icon(I.skipBack, 'Restart', () {
                                  if (everything) return playAll();
                                  clock.reset();
                                  start();
                                }),
                                icon(
                                  clock.isAnimating ? I.pause : I.play,
                                  clock.isAnimating ? 'Pause' : 'Play',
                                  toggle,
                                  color: c.colors.primary,
                                ),
                                if (widget.solid)
                                  icon(
                                    I.video,
                                    'Camera',
                                    () => setState(() => seats = !seats),
                                    color: seats ? c.colors.primary : null,
                                  ),
                                if (line.slides.any((s) => s.caption != null))
                                  icon(
                                    I.captions,
                                    captioned
                                        ? 'Hide captions'
                                        : 'Show captions',
                                    () => setState(() {
                                      // The same moment of the play, now with or
                                      // without its holds.
                                      final moment = shown.value,
                                          running = clock.isAnimating;
                                      clock.stop();
                                      captioned = !captioned;
                                      final c = captions;
                                      clock.value = c.total <= 0
                                          ? 0
                                          : c.real(moment * c.length) / c.total;
                                      if (running) start();
                                    }),
                                    color: captioned ? c.colors.primary : null,
                                  ),
                                if (widget.solid && arena != null)
                                  choiceMenu(
                                    'Appearance',
                                    I.shirt,
                                    const {
                                      'Players in uniform': I.shirt,
                                      'Stands and fans': I.users,
                                      'Energy wall on screens':
                                          I.rectangleVertical,
                                    },
                                    dress,
                                    on: {
                                      if (p.look.uniforms) 'Players in uniform',
                                      if (p.look.fans) 'Stands and fans',
                                      if (p.look.wall) 'Energy wall on screens',
                                    },
                                  ),
                                Text('${i + 1}/${line.slides.length}'),
                                Expanded(
                                  child: Slider(
                                    value: clock.value,
                                    onChanged: (v) => clock.value = v,
                                  ),
                                ),
                                rates(p.rate, (v) {
                                  final running = clock.isAnimating;
                                  p.rate = line.rate = v;
                                  if (!widget.sample) widget.library.save(p);
                                  setState(() {
                                    if (running) start();
                                  });
                                }),
                              ],
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
