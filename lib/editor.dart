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
      padding: const EdgeInsets.all(9),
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
      if (kind == 'Ball') {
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
  const Editor(this.play, this.library, {super.key});
  @override
  State<Editor> createState() => _Editor();
}

typedef Snapshot = (String, int);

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
  Offset? origin, grab;
  Stage get s => p.slides[index];
  Snapshot snapshot() => (jsonEncode(p), index);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    index = math.max(p.slides.indexWhere((s) => s.draft != null), 0);
    resume();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    strip.dispose();
    keys.dispose();
    moved.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && beforeDrag != null) endDrag();
  }

  void save() {
    try {
      widget.library.save(p);
    } catch (e) {
      context.message('Save failed. Export your play before leaving.');
    }
  }

  void resume() {
    selected = null;
    tool = s.draft?.kind ?? 'Select';
    straight = s.draft?.straight ?? false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (strip.hasClients)
        strip.animateTo(
          (index * 100 - strip.position.viewportDimension / 2 + 50)
              .clamp(0, strip.position.maxScrollExtent)
              .toDouble(),
          duration: const Duration(milliseconds: 135),
          curve: Curves.easeOut,
        );
    });
  }

  void record(Snapshot before) {
    history.add(before);
    future.clear();
    if (history.length > 80) history.removeAt(0);
    save();
    setState(() {});
  }

  void edit(VoidCallback fn, {bool sync = false}) {
    final before = snapshot();
    fn();
    if (sync) p.propagate(index);
    record(before);
  }

  void restore(List<Snapshot> from, List<Snapshot> to) {
    if (from.isEmpty) return;
    to.add(snapshot());
    final (data, idx) = from.removeLast();
    final slot = widget.library.plays.indexOf(p);
    p = Play.decode(data);
    widget.library.plays[slot] = p;
    index = idx;
    resume();
    save();
    setState(() {});
  }

  void choose(String kind) {
    if (s.draft != null) edit(() => s.draft = null);
    setState(() {
      selected = null;
      tool = kind;
      straight = false;
    });
  }

  void remove() {
    final obj = selected;
    if (obj == null) return;
    edit(() {
      if (obj is Piece) {
        p.remove(index, obj.id);
      } else if (obj is Line) {
        s.lines.remove(obj);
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

  Offset clamp(Offset q) => Offset(
    q.dx.clamp(0, 15).toDouble(),
    q.dy.clamp(0, p.full ? 28 : 14).toDouble(),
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

  Future<void> actionMenu(Offset local, Offset global, CourtView v) async {
    if (tool != 'Select' || (finger != null && (dragging || turning))) return;
    final q = v.local(local), plan = TransitionPlan(s);
    final hit = near(q);
    final defender = hit?.kind == 'Defense' ? hit : null;
    final l = lineAt(q, v, plan);
    if (defender == null &&
        (l == null || (!plan.inside.contains(l) && l.kind != 'Pass')))
      return;
    final pass = l?.kind == 'Pass';
    final current = defender?.activeArms ?? (pass ? l!.bounce : l!.layup);
    if (finger != null) lift(finger!);
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final chosen = await showMenu<bool>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(global.dx, global.dy, 1, 1),
        Offset.zero & overlay.size,
      ),
      items: [
        CheckedPopupMenuItem(
          value: false,
          checked: !current,
          child: Text(
            defender != null
                ? context.tr('Steady arms')
                : pass
                ? context.tr('Normal pass')
                : context.tr('Jump shot'),
          ),
        ),
        CheckedPopupMenuItem(
          value: true,
          checked: current,
          child: Text(
            defender != null
                ? context.tr('Active arms')
                : pass
                ? context.tr('Bounce pass')
                : context.tr('Layup'),
          ),
        ),
      ],
    );
    if (!mounted || chosen == null || chosen == current) return;
    edit(() {
      if (defender != null) {
        for (final slide in p.slides) {
          slide.find(defender.id)?.activeArms = chosen;
        }
      } else if (pass) {
        l!.bounce = chosen;
      } else {
        l!.layup = chosen;
      }
    }, sync: defender == null);
  }

  void down(Offset q, CourtView v) {
    keys.requestFocus();
    q = clamp(q);
    final radius = math.max(.68, math.min(1.1, 17 / v.scale));
    final hit = near(q, radius: radius);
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
    if (tool != 'Select') {
      edit(() {
        if (tool == 'Ball') {
          s.owner = hit != null && player(hit.kind) ? hit.id : null;
          s.loose = s.owner == null ? q : null;
          s.manualBall = true;
        } else {
          final used = p.slides
              .skip(index)
              .expand((s) => s.items)
              .where((p) => p.kind == tool)
              .map((p) => p.number)
              .toSet();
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
          );
        }
      }, sync: true);
      return;
    }
    final plan = TransitionPlan(s);
    handle = -1;
    turning = dragging = false;
    origin = null;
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
    if (handle < 0) {
      selected = s.loose != null && (s.loose! - q).distance < .5 ? 'ball' : hit;
      origin = selected == 'ball' ? s.loose : hit?.pos;
      if (selected == null) {
        selected = lineAt(q, v, plan);
      }
    }
    if (origin != null) {
      beforeDrag = snapshot();
      grab = q;
    }
    setState(() {});
  }

  void move(Offset q, double slop) {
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
    final pos = clamp(origin! + (q - grab!));
    final obj = selected;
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
    final before = beforeDrag;
    if (before == null) return;
    beforeDrag = null;
    finger = null;
    if (snapshot() == before) {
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
    p.propagate(index);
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
    if (op == 'Delete slide' &&
        !await confirm(
          context,
          'Delete slide?',
          context.tr('Remove slide {0} from this play?', index + 1),
        ))
      return;
    if (op == 'Add slide' && s.draft != null) {
      finish();
      if (s.draft != null) {
        context.message(context.tr('Finish the line first.'));
        return;
      }
    }
    edit(() {
      if (op == 'Duplicate' || op == 'Add slide') {
        final next = op == 'Duplicate' ? s.copy() : TransitionPlan(s).advance();
        p.slides.insert(++index, next);
      } else if (op == 'Delete slide') {
        p.slides.removeAt(index);
        index = math.min(index, p.slides.length - 1);
      } else {
        final old = p.slides.removeAt(index);
        index += op == 'Move earlier' ? -1 : 1;
        p.slides.insert(index, old);
      }
      resume();
    });
  }

  void reorder(int from, int to) {
    if (from == to) return;
    edit(() {
      final open = s;
      p.slides.insert(to, p.slides.removeAt(from));
      index = p.slides.indexOf(open);
      resume();
    });
  }

  void court() {
    if (p.full &&
        p.slides.any(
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
        for (final stage in p.slides) {
          stage.find(obj.id)
            ?..fill = copy.fill
            ..ink = copy.ink
            ..shape = copy.shape
            ..style = copy.style;
        }
      });
  }

  Widget options() {
    final obj = selected;
    final controls = <Widget>[];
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
                    for (final st in p.slides) {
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
      if (turns(obj))
        controls.add(
          icon(
            I.rotateCw,
            obj.kind == 'Defense' ? 'Rotate defender' : 'Rotate attacker',
            () => edit(() => obj.angle = (obj.angle + 30) % 360),
          ),
        );
      controls.add(icon(I.palette, 'Player style', () => appearance(obj)));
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
            FilledButton(onPressed: finish, child: Text(context.tr('Finish'))),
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
      ],
    );
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        group(
          ['Select', 'Attack', 'Defense', 'Ball', 'Cone', 'Coach', 'Marker'],
          tight
              ? 3
              : dock
              ? 2
              : 7,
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
                  child: Text(
                    [
                      s.name,
                      s.description,
                    ].where((e) => e.isNotEmpty).join('  ·  '),
                  ),
                ),
              ),
            ),
          Expanded(
            child: LayoutBuilder(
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
                        return MouseRegion(
                          cursor: tool == 'Select'
                              ? SystemMouseCursors.basic
                              : SystemMouseCursors.precise,
                          child: GestureDetector(
                            onSecondaryTapUp: (e) => actionMenu(
                              e.localPosition,
                              e.globalPosition,
                              v,
                            ),
                            onLongPressStart: (e) => actionMenu(
                              e.localPosition,
                              e.globalPosition,
                              v,
                            ),
                            child: Listener(
                              onPointerDown: (e) {
                                // One finger or the main button draws.
                                if (finger != null ||
                                    e.kind == PointerDeviceKind.mouse &&
                                        e.buttons != kPrimaryButton)
                                  return;
                                finger = e.pointer;
                                down(v.local(e.localPosition), v);
                              },
                              onPointerMove: (e) {
                                if (e.pointer == finger)
                                  move(
                                    v.local(e.localPosition),
                                    (e.kind == PointerDeviceKind.touch
                                            ? 7
                                            : 3) /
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
                                    dark: c.dark,
                                    live: () => (TransitionPlan(s), 0),
                                    repaint: moved,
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
            ),
          ),
          gap,
        ],
      ),
    );
  }

  Widget timeline(bool narrow, bool side) {
    final small = narrow && MediaQuery.sizeOf(context).width < 400;
    final tight = small
        ? const ButtonStyle(
            padding: WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 10),
            ),
          )
        : null;
    final controls = [
      FilledButton.icon(
        onPressed: () => showMovie(context, p, widget.library),
        icon: small ? null : const Icon(I.play, size: 16),
        label: Text(context.tr('Play')),
        style: tight,
      ),
      const SizedBox(width: 6),
      OutlinedButton.icon(
        onPressed: () => showMovie(context, p, widget.library, solid: true),
        icon: small ? null : const Icon(I.box, size: 16),
        label: Text(context.tr('Animate')),
        style: tight,
      ),
      // The smallest phones set the speed while watching instead.
      if (!narrow || MediaQuery.sizeOf(context).width >= 350)
        rates(p.rate, (v) => edit(() => p.rate = v)),
      if (!side) const Spacer(),
      if (!narrow)
        quiet(
          context,
          context.tr('Slide {0} of {1}', index + 1, p.slides.length),
        ),
      icon(I.stickyNote, 'Slide notes', () => changeDetails(true)),
      choiceMenu('Slide options', I.ellipsis, {
        'Transition speed': I.timer,
        'Duplicate': I.copy,
        if (index > 0) 'Move earlier': I.arrowLeft,
        if (index < p.slides.length - 1) 'Move later': I.arrowRight,
        if (p.slides.length > 1) 'Delete slide': I.trash2,
      }, slideOp),
      if (!narrow)
        OutlinedButton.icon(
          onPressed: () => slideOp('Add slide'),
          icon: const Icon(I.plus, size: 17),
          label: Text(context.tr('Add slide')),
        )
      else
        icon(
          I.plus,
          'Add slide',
          () => slideOp('Add slide'),
          color: context.colors.primary,
        ),
    ];
    final touch = context.touch;
    final slides = ReorderableListView.builder(
      scrollController: strip,
      buildDefaultDragHandles: false,
      onReorderItem: reorder,
      proxyDecorator: (child, _, _) =>
          Material(color: Colors.transparent, child: child),
      itemCount: p.slides.length,
      scrollDirection: side ? Axis.vertical : Axis.horizontal,
      itemExtent: side ? 74 : 100,
      itemBuilder: (c, i) {
        final stage = p.slides[i];
        final drag = touch
            ? ReorderableDelayedDragStartListener.new
            : ReorderableDragStartListener.new;
        return drag(
          key: ObjectKey(stage),
          index: i,
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: InkWell(
              borderRadius: BorderRadius.circular(9),
              onTap: () => setState(() {
                index = i;
                resume();
              }),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    width: 2,
                    color: index == i ? c.colors.primary : Colors.transparent,
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    diagram(
                      Board(
                        p,
                        TransitionPlan(stage),
                        preview: true,
                        dark: c.dark,
                      ),
                    ),
                    Positioned(
                      bottom: 2,
                      left: 2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        decoration: BoxDecoration(
                          color: navy.withValues(alpha: .77),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(color: white, fontSize: 11),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
    return Container(
      width: side ? 160 : null,
      padding: EdgeInsets.symmetric(horizontal: narrow ? 5 : 18, vertical: 4),
      color: context.colors.surfaceContainer,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          side ? Wrap(children: controls) : Row(children: controls),
          if (side)
            Expanded(child: slides)
          else
            SizedBox(height: narrow ? 56 : 72, child: slides),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final size = MediaQuery.sizeOf(c),
        side = size.height < 525 && size.width > 590,
        narrow = side || size.width < 780,
        dock = side || size.width >= 860;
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
        const SingleActivator(LogicalKeyboardKey.delete): remove,
        const SingleActivator(LogicalKeyboardKey.backspace): remove,
        const SingleActivator(LogicalKeyboardKey.enter): finish,
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            choose('Select'),
        const SingleActivator(LogicalKeyboardKey.space): () =>
            showMovie(c, p, widget.library),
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
                          child: Row(
                            children: [
                              Flexible(
                                child: heading(p.name, narrow ? 16 : 20),
                              ),
                              gap,
                              if (!narrow) const Icon(I.pencil, size: 16),
                            ],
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
                          },
                          (v) {
                            if (v == 'Edit play') {
                              changeDetails(false);
                            } else if (v == 'Share') {
                              share(c, widget.library, p);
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
                        OutlinedButton.icon(
                          onPressed: () => share(c, widget.library, p),
                          icon: const Icon(I.share2, size: 16),
                          label: Text(context.tr('Share')),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const Divider(),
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

void showMovie(BuildContext c, Play p, Library lib, {bool solid = false}) =>
    Navigator.push(
      c,
      MaterialPageRoute(builder: (_) => Playback(p, lib, solid: solid)),
    );

class Playback extends StatefulWidget {
  final Play play;
  final Library library;
  // Acted out in 3D instead of drawn from above.
  final bool solid;
  const Playback(this.play, this.library, {this.solid = false, super.key});
  @override
  State<Playback> createState() => _Playback();
}

class _Playback extends State<Playback>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Movie movie = Movie(widget.play);
  late final AnimationController clock = AnimationController(vsync: this);
  final keys = FocusNode(debugLabel: 'playback');
  // The styles that are ready. Both follow the same clock.
  final arenas = <String, Arena>{};
  late String style = widget.play.look.style;
  Arena? get arena => arenas[style];
  bool failed = false, seats = true, closed = false;
  late Seat view = Seat.first(widget.play.full);
  // Milliseconds. In 3D a last shot also drops through the net.
  double get length => (arena?.acting.total ?? movie.total / 1000) * 1000;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.solid ? enter() : start();
  }

  /// Counts how often the scenes were asked for, so that a slow one of an
  /// earlier look is thrown away.
  int wave = 0;
  Future<void> enter() async {
    // Let the page slide in first, since loading takes a moment.
    await Future.delayed(const Duration(milliseconds: 320));
    if (!mounted) return;
    if (await load()) start();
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
    final ready = await Arena.open(
      widget.play,
      dark: context.dark,
      style: wanted,
    );
    await ready.rehearse();
    if (closed || mine != wave) return ready.dispose();
    setState(() => arenas[wanted] = ready);
  }

  void keep() {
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
    if (running) start();
    widget.play.look.style = wanted;
    keep();
  }

  // The same settings as in the look of the play, tried on the spot.
  Future<void> dress(String name) async {
    final look = widget.play.look;
    if (name == 'Stands and fans') {
      look.fans = !look.fans;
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

  void start() {
    clock.duration = Duration(
      microseconds: (length * 1000 / widget.play.rate).round(),
    );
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
              quiet(c, c.tr('Everything else in the app still works.')),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => Navigator.pushReplacement(
                  c,
                  MaterialPageRoute(
                    builder: (_) => Playback(widget.play, widget.library),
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
            child: ArenaView(ready, clock, view),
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
    (int, double) now() => movie.sample(length * clock.value);
    final c = context;
    return Shortcut(
      node: keys,
      bindings: {
        const SingleActivator(LogicalKeyboardKey.space): toggle,
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.pop(context),
      },
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: heading(p.name, 20)),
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
                                child: diagram(
                                  Board(
                                    p,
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
                            ),
                          ),
                  ),
                ),
                AnimatedBuilder(
                  animation: clock,
                  builder: (c, _) {
                    final i = now().$1, s = p.slides[i];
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
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        Row(
                          children: [
                            icon(I.skipBack, 'Restart', () {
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
                            if (widget.solid && arena != null)
                              choiceMenu(
                                'Appearance',
                                I.shirt,
                                const {
                                  'Players in uniform': I.shirt,
                                  'Stands and fans': I.users,
                                },
                                dress,
                                on: {
                                  if (p.look.uniforms) 'Players in uniform',
                                  if (p.look.fans) 'Stands and fans',
                                },
                              ),
                            Text('${i + 1}/${p.slides.length}'),
                            Expanded(
                              child: Slider(
                                value: clock.value,
                                onChanged: (v) => clock.value = v,
                              ),
                            ),
                            rates(p.rate, (v) {
                              final running = clock.isAnimating;
                              p.rate = v;
                              widget.library.save(p);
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
    );
  }
}
