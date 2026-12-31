part of 'main.dart';

/// A move next to a video of a real player, which stays on this device.
class Beside extends StatefulWidget {
  final Library library;
  final Exercise move;

  /// The name under which the video is kept.
  final String keep;
  final Studio? host;
  const Beside(this.library, this.move, this.keep, {this.host, super.key});
  @override
  State<Beside> createState() => _Beside();
}

class _Beside extends State<Beside>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const speeds = <double>[.1, .25, .5, .75, 1];
  late final clock = AnimationController(vsync: this)..addListener(advance);
  late final Orbit orbit = widget.move.view.copy()
    ..defender = false
    ..loop = false;
  late final stage =
      widget.host ?? Studio(widget.move, orbit, dark: context.dark);
  Screening? screen;
  bool ready = false, failed = false, playing = false, loop = false;

  /// How much of a new video is read, or null when none is.
  double? reading;
  bool stop = false, onVideo = false;
  double scaleStart = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ready = widget.host != null;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      open();
      if (ready) return;
      try {
        await stage.prepare(live: true);
        if (!mounted) return stage.dispose();
        setState(() => ready = true);
        await stage.warm();
        if (mounted) setState(() {});
      } catch (_) {
        if (mounted) setState(() => failed = true);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && playing) pause();
  }

  @override
  void dispose() {
    stop = true;
    WidgetsBinding.instance.removeObserver(this);
    clock.dispose();
    screen?.reel.close();
    if (ready && widget.host == null) stage.dispose();
    super.dispose();
  }

  void open() {
    final footage = widget.library.footage(widget.keep);
    if (footage == null) return;
    try {
      final reel = Reel.open(widget.library.reelOf(widget.keep));
      setState(() {
        screen = Screening(
          widget.move,
          footage,
          reel,
          orbit,
          host: stage,
          language: context.language,
          dark: context.dark,
        );
        // A new video is lined up first.
        if (footage.marks.isEmpty) screen!.apart = (0, 0);
        clock.value = 0;
      });
    } catch (_) {
      context.message('This video is damaged. Choose it again.');
    }
  }

  void close() {
    pause();
    final reel = screen?.reel;
    setState(() => screen = null);
    reel?.close();
  }

  void keep() {
    try {
      widget.library.saveFootage(widget.keep, screen!.footage);
    } on FileSystemException {
      context.message('Could not save this move.');
    }
  }

  Future<void> choose() async {
    pause();
    final FilePickerResult? pick;
    try {
      pick = await FilePicker.platform.pickFiles(type: FileType.video);
    } catch (_) {
      if (mounted) context.message('Could not open the file window.');
      return;
    }
    final path = pick?.files.single.path;
    if (path == null || !mounted) return;
    setState(() {
      reading = 0;
      stop = false;
    });
    try {
      final length = await develop(path, null);
      if (!mounted) return;
      var from = 0.0;
      if (length > reach + .5) {
        final chosen = await showDialog<double>(
          context: context,
          builder: (_) => _Beginning(path, length),
        );
        if (chosen == null || !mounted) return;
        from = chosen;
      }
      close();
      await develop(
        path,
        widget.library.reelOf(widget.keep),
        from: from,
        progress: (done) {
          if (mounted) setState(() => reading = done);
          return !stop;
        },
      );
      widget.library.saveFootage(widget.keep, Footage(pick!.files.single.name));
    } on Stopped {
      // The one before, if any, is still there.
    } on Unreadable catch (e) {
      debugPrint('Video: $e');
      if (mounted) {
        context.message(
          'This device cannot read that video. Save it as MP4 with H.264 and try again.',
        );
      }
    } on FileSystemException {
      if (mounted) context.message('There is no room to keep this video.');
    } finally {
      if (Platform.isAndroid) {
        // Only the copy the file window made.
        await FilePicker.platform.clearTemporaryFiles();
      }
      if (mounted) {
        setState(() => reading = null);
        if (screen == null) open();
      }
    }
  }

  Future<void> remove() async {
    pause();
    final yes = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: heading(d.tr('Remove the video?'), 20, 3),
        content: Text(d.tr('The move stays, and so does your original video.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(d.tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(d.tr('Remove')),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    close();
    try {
      widget.library.dropFootage(widget.keep);
    } on FileSystemException {
      context.message('The video could not be removed.');
    }
  }

  void advance() {
    if (!playing || clock.value < 1 - 1e-6) return;
    if (loop) {
      clock.value = 0;
      play();
    } else {
      setState(() => playing = false);
    }
  }

  void play() {
    if (clock.value >= 1) clock.value = 0;
    setState(() => playing = true);
    clock.animateTo(
      1,
      duration: Duration(
        microseconds: ((1 - clock.value) * screen!.length * 1e6 / orbit.speed)
            .round(),
      ),
    );
  }

  void pause() {
    clock.stop();
    if (playing) setState(() => playing = false);
  }

  void seek(double value) {
    pause();
    clock.value = value.clamp(0, 1);
  }

  /// One picture of the video on or back, and the move with it. Where the
  /// video has none, a thirtieth of a second.
  void nudge(int by) {
    final s = screen!, p = s.pairing, now = clock.value * s.length;
    final i = s.reel.index(p.inClip(now)) + by;
    final beyond = now > s.reel.times.last - p.start + 1e-3;
    final to = i < 0 || i >= s.reel.count || beyond
        ? now + by / 30
        : s.reel.times[i] - p.start;
    seek(s.length <= 0 ? 0 : to / s.length);
  }

  void adjust(bool on) {
    pause();
    final s = screen!, t = clock.value * s.length;
    setState(() {
      if (on) {
        s.apart = (s.pairing.inClip(t), s.pairing.inMove(t));
      } else {
        // Stays at the picture the coach was looking at.
        final at = s.apart!.$1 - s.pairing.start;
        s.apart = null;
        clock.value = (at / s.length).clamp(0, 1);
      }
    });
  }

  void place({double? clip, double? move}) {
    final s = screen!;
    final (a, b) = s.apart!;
    setState(
      () => s.apart = (
        (clip ?? a).clamp(0, s.reel.times.last),
        (move ?? b).clamp(0, s.move.duration),
      ),
    );
  }

  void match() {
    final s = screen!;
    final (a, b) = s.apart!;
    setState(() => s.footage.match(s.reel.times[s.reel.index(a)], b));
    keep();
  }

  Future<void> send() async {
    pause();
    final s = screen!;
    if (!ready) return context.message('The 3D view is not ready.');
    if (s.apart != null) adjust(false);
    final yes = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: heading(d.tr('Share with the real video?'), 20, 3),
        content: Text(
          d.tr(
            'Whoever gets it sees the person in your video. Ask them first, and their parents if they are a minor.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(d.tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(d.tr('Continue')),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final settings = await showDialog<(Orbit, double, Shape)>(
      context: context,
      builder: (_) => FilmDialog(
        (canvas, size, at, ratio, view) =>
            s.paint(canvas, size, at * s.length, ratio, preview: view),
        s.length,
        orbit.copy(),
        clock.value,
        orbit.speed,
        ready: s.ready,
      ),
    );
    if (!mounted || settings == null) return;
    final language = context.language;
    await shareFilm(
      context,
      widget.library,
      s.move.name,
      shape: settings.$3,
      () => Screening(
        s.move,
        s.footage,
        s.reel,
        settings.$1,
        speed: settings.$2,
        zoom: s.zoom,
        shift: s.shift,
        language: language,
      ),
    );
  }

  void zoomed(double to) {
    if (onVideo) {
      screen!.zoom = to.clamp(1.0, 5.0);
      screen!.push(Offset.zero, const Size(1, 1));
    } else {
      orbit.zoom = to.clamp(.65, 3.6);
    }
  }

  Widget lens(BuildContext c, Screening s) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: ColoredBox(
      color: c.colors.surfaceContainerHigh,
      child: LayoutBuilder(
        builder: (_, box) {
          final [video, model] = Duel.split(box.biggest);
          return Stack(
            fit: StackFit.expand,
            children: [
              Listener(
                onPointerSignal: (e) {
                  if (e is! PointerScrollEvent) return;
                  onVideo = video.contains(e.localPosition);
                  final by = math.exp(-e.scrollDelta.dy * .0019);
                  setState(() => zoomed((onVideo ? s.zoom : orbit.zoom) * by));
                },
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onScaleStart: (d) {
                    onVideo = video.contains(d.localFocalPoint);
                    scaleStart = onVideo ? s.zoom : orbit.zoom;
                  },
                  onScaleUpdate: (d) => setState(() {
                    if (d.pointerCount > 1) zoomed(scaleStart * d.scale);
                    if (onVideo) {
                      s.push(d.focalPointDelta, video.size);
                    } else {
                      orbit.angle -= d.focalPointDelta.dx * .012;
                      orbit.tilt = (orbit.tilt + d.focalPointDelta.dy * .009)
                          .clamp(.06, 1.55);
                    }
                  }),
                  child: ready
                      ? CloseupView(s, clock)
                      : Center(
                          child: failed
                              ? label('This device cannot show 3D')
                              : const CircularProgressIndicator(),
                        ),
                ),
              ),
              // Over its own half, or over both where that is too narrow.
              if (model.width >= 270 || s.apart == null)
                Positioned(
                  left: model.width >= 270 ? model.left + 8 : 8,
                  right: 8,
                  top: model.top + 8,
                  child: ViewBar(
                    s,
                    change: setState,
                    look: (name) => setState(() => orbit.preset(name)),
                    restyle: (style) => setState(() => orbit.style = style),
                    cameras: const {
                      'Front': I.user,
                      'Side': I.moveRight,
                      'Behind': I.rotateCw,
                      'Above': I.scan,
                      'Feet': I.footprints,
                    },
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );

  Widget settings(BuildContext c, Screening s) => SizedBox(
    height: 42,
    child: ListView(
      scrollDirection: Axis.horizontal,
      children: [
        for (final (name, glyph, on, tap)
            in <(String, IconData, bool, VoidCallback)>[
              (
                'Line up',
                I.slidersHorizontal,
                s.apart != null,
                () => adjust(s.apart == null),
              ),
              (
                'Mirror the video',
                I.flipHorizontal2,
                s.footage.mirrored,
                () {
                  setState(() => s.footage.mirrored = !s.footage.mirrored);
                  keep();
                },
              ),
              (
                'Mirror the move',
                I.flipHorizontal2,
                orbit.mirrored,
                () => setState(() => orbit.mirrored = !orbit.mirrored),
              ),
              (
                'Guides',
                I.compass,
                orbit.guides,
                () => setState(() => orbit.guides = !orbit.guides),
              ),
              ('Another video', I.video, false, choose),
              ('Remove', I.trash2, false, remove),
            ])
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: chip(c, name, glyph, on, tap),
          ),
      ],
    ),
  );

  Widget transport(BuildContext c) => Row(
    children: [
      icon(I.skipBack, 'Previous picture', () => nudge(-1)),
      IconButton.filled(
        style: IconButton.styleFrom(foregroundColor: c.colors.onPrimary),
        tooltip: c.tr(playing ? 'Pause' : 'Play'),
        onPressed: playing ? pause : play,
        icon: Icon(playing ? I.pause : I.play, size: 18),
      ),
      icon(I.skipForward, 'Next picture', () => nudge(1)),
      Expanded(
        child: AnimatedBuilder(
          animation: clock,
          builder: (_, _) => Slider(value: clock.value, onChanged: seek),
        ),
      ),
      repeatButton(c, loop, () => setState(() => loop = !loop)),
      rates(orbit.speed, (v) {
        setState(() => orbit.speed = v);
        if (playing) play();
      }, speeds: speeds),
    ],
  );

  /// Both on their own, until the coach says that they match.
  Widget lineUp(BuildContext c, Screening s) {
    final (clip, move) = s.apart!;
    final reel = s.reel, i = reel.index(clip);
    Widget line(
      IconData glyph,
      String name,
      double value,
      double most,
      ValueChanged<double> change,
      void Function(int) step,
    ) => Row(
      children: [
        Tooltip(message: c.tr(name), child: Icon(glyph, size: 18)),
        icon(I.chevronLeft, 'Previous picture', () => step(-1)),
        Expanded(
          child: Slider(
            value: value.clamp(0, most),
            max: math.max(most, .01),
            onChanged: change,
          ),
        ),
        icon(I.chevronRight, 'Next picture', () => step(1)),
        SizedBox(width: 46, child: label('${value.toStringAsFixed(2)} s')),
      ],
    );
    final count = s.footage.marks.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        line(
          I.video,
          'Real video',
          clip,
          reel.times.last,
          (v) => place(clip: v),
          (by) => place(clip: reel.times[(i + by).clamp(0, reel.count - 1)]),
        ),
        line(
          I.footprints,
          'Move',
          move,
          s.move.duration,
          (v) => place(move: v),
          (by) => place(move: move + by / 30),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.icon(
              onPressed: match,
              icon: const Icon(I.check, size: 16),
              label: Text(c.tr('They match here')),
            ),
            if (count > 0) ...[
              OutlinedButton(
                onPressed: () => adjust(false),
                child: Text(c.tr('Done')),
              ),
              TextButton(
                onPressed: () {
                  setState(s.footage.marks.clear);
                  keep();
                },
                child: Text(c.tr('Start over')),
              ),
              quiet(c, c.tr('Matched moments: {0}', count)),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Text(
          c.tr(
            'Bring both to the same moment, such as the first step. A second one, such as the release, keeps them together all the way.',
          ),
          style: TextStyle(fontSize: 13, color: c.colors.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget empty(BuildContext c) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(I.video, size: 34, color: c.colors.primary),
            gap,
            Text(
              c.tr(
                'Put a video of a real player next to this move and watch both together, as slowly as you like.',
              ),
              textAlign: TextAlign.center,
            ),
            gap,
            if (reading case final done?) ...[
              LinearProgressIndicator(value: done == 0 ? null : done),
              gap,
              TextButton(
                onPressed: () => stop = true,
                child: Text(c.tr('Cancel')),
              ),
            ] else ...[
              FilledButton.icon(
                onPressed: choose,
                icon: const Icon(I.folderOpen, size: 17),
                label: Text(c.tr('Choose a video')),
              ),
              gap,
              Text(
                c.tr(
                  'It stays on this device. Sharing the move or making a backup never includes it.',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: c.colors.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext c) {
    final s = screen;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Material(
              color: c.colors.surfaceContainer,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                child: Row(
                  children: [
                    icon(I.arrowLeft, 'Back', () => Navigator.maybePop(c)),
                    Expanded(child: heading(widget.move.name, 18)),
                    if (s != null) icon(I.share2, 'Share animation', send),
                  ],
                ),
              ),
            ),
            const Divider(),
            Expanded(
              child: s == null || reading != null
                  ? empty(c)
                  : LayoutBuilder(
                      builder: (_, box) {
                        final low = box.maxHeight < 430;
                        final below = Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            settings(c, s),
                            s.apart == null ? transport(c) : lineUp(c, s),
                          ],
                        );
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                          child: low
                              ? Row(
                                  children: [
                                    Expanded(child: lens(c, s)),
                                    const SizedBox(width: 8),
                                    SizedBox(
                                      width: math.min(box.maxWidth * .44, 350),
                                      child: SingleChildScrollView(
                                        child: below,
                                      ),
                                    ),
                                  ],
                                )
                              : Column(
                                  children: [
                                    Expanded(child: lens(c, s)),
                                    gap,
                                    below,
                                  ],
                                ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Where in a long video the move is.
class _Beginning extends StatefulWidget {
  final String path;
  final double length;
  const _Beginning(this.path, this.length);
  @override
  State<_Beginning> createState() => _BeginningState();
}

class _BeginningState extends State<_Beginning> {
  double at = 0;
  double? wanted = 0;
  bool busy = false;
  Uint8List? picture;
  @override
  void initState() {
    super.initState();
    look();
  }

  /// One at a time, and always the latest place in the end.
  Future<void> look() async {
    if (busy) return;
    busy = true;
    while (wanted != null && mounted) {
      final from = wanted!;
      wanted = null;
      final got = await glimpse(widget.path, from);
      if (mounted && got != null) setState(() => picture = got);
    }
    if (mounted) setState(() => busy = false);
  }

  String clock(double s) =>
      '${s ~/ 60}:${(s % 60).floor().toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext c) => AlertDialog(
    title: heading(c.tr('Where does the move begin?'), 20, 3),
    content: SizedBox(
      width: 460,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                height: math.min(260, MediaQuery.sizeOf(c).height * .36),
                width: double.infinity,
                color: const Color(0xff101514),
                child: picture == null
                    ? null
                    : Image.memory(picture!, gaplessPlayback: true),
              ),
            ),
            Slider(
              value: at,
              max: math.max(.1, widget.length - 1),
              onChanged: (v) {
                setState(() => at = v);
                wanted = v;
                look();
              },
            ),
            quiet(
              c,
              '${clock(at)} – ${clock(math.min(widget.length, at + reach))}',
            ),
            const SizedBox(height: 4),
            quiet(c, c.tr('{0} seconds from there are kept.', reach.round())),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(c),
        child: Text(c.tr('Cancel')),
      ),
      FilledButton(
        // Two readers at once would get in each other's way.
        onPressed: busy ? null : () => Navigator.pop(c, at),
        child: Text(c.tr('Choose')),
      ),
    ],
  );
}
