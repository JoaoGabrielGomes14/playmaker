part of 'main.dart';

/// Opens a move or a movement that came from a file.
Future<T?> _receive<T extends Work>(
  BuildContext context,
  Files<T> files,
  String text,
  String question,
) async {
  final work = files.decode(text);
  if (work.cover case final bytes?) validateCover(bytes);
  if (files.has(work)) {
    final replace = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: heading(d.tr(question), 20),
        content: Text(
          d.tr(
            '“{0}” is already on this device. Updating replaces it with the version you just opened.',
            work.name,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(d.tr('Cancel')),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(d, false),
            child: Text(d.tr('Keep both')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(d.tr('Update')),
          ),
        ],
      ),
    );
    if (!context.mounted || replace == null) return null;
    if (!replace) work.id = uid();
  }
  files.save(work);
  return work;
}

/// A picture for the card: this very view, a file, or what the app picks.
Future<void> _chooseCover(
  BuildContext context,
  Work work,
  Closeup? stage, {
  required double time,
  required Orbit Function() camera,
  required void Function(VoidCallback) change,
}) async {
  final picked = await _ask(context, context.tr('Thumbnail'), const [
    ('pose', I.camera, 'Use current view', 'Save this moment and camera'),
    ('file', I.image, 'Choose image', 'Crop a picture from this device'),
    ('auto', I.sparkles, 'Automatic', 'Select a frame as the move changes'),
  ]);
  if (!context.mounted || picked == null) return;
  try {
    if (picked == 'auto') {
      change(() => work.setCover(null));
    } else {
      if (picked == 'pose' && stage == null)
        return context.message('The 3D view is not ready.');
      final data = picked == 'pose'
          ? await renderCover(stage!, time: time, camera: camera())
          : await chooseCover();
      if (data == null || !context.mounted) return;
      change(() => work.setCover(data));
    }
    if (context.mounted) context.message(context.tr('Thumbnail updated'));
  } catch (_) {
    if (context.mounted)
      context.message(context.tr('Could not use that image.'));
  }
}

/// The library page of Footwork and Ball Handling: ready-made ones and the
/// coach's own, as pictures in a grid.
abstract class _Shelf<W extends StatefulWidget, T extends Work>
    extends State<W> {
  Library get lib;
  String get query;
  Widget? get title;
  Files<T> get files;

  /// What this section calls its things.
  ({
    String options,
    String rename,
    String none,
    String missing,
    String start,
    IconData glyph,
  })
  get words;
  String filter = 'All';
  late List<T> mine = files.read();
  late List<T> ready;
  List<T> stock();

  /// The ready-made and own ones that the filter lets through.
  List<T> get shown;
  Widget filters(BuildContext c);
  Widget editor(T w, bool own);
  Closeup stage(T w);

  /// The drawing in place of a picture.
  Widget sketch(T w);
  String summary(BuildContext c, T w, bool own);
  String about(T w);
  void describe(T w, String note);
  T copy(T w);
  bool drawable(T w) => true;
  int _wave = 0;

  @override
  void initState() {
    super.initState();
    lib.changes.addListener(returned);
  }

  @override
  void dispose() {
    _unpick = null;
    lib.changes.removeListener(returned);
    super.dispose();
  }

  void returned() => setState(() => mine = files.read());

  /// Only what is in this folder and has these tags.
  String folder = '';
  final tagged = <String>{};

  /// The own ones being selected, or null when that is not going on.
  Set<T>? picked;
  void pick(T w) => setState(() {
    final set = picked ??= {};
    if (!set.remove(w)) set.add(w);
  });

  Future<void> file(List<T> list) async {
    if (!await fileAway(
      context,
      lib,
      list,
      TagRow.used([...lib.plays, ...mine]),
    ))
      return;
    if (!mounted) return;
    // The edited order stays, and what was selected is done with.
    setState(() {
      picked = null;
      mine = files.read();
    });
  }

  /// Something of the coach's own that the open folder does not have yet.
  bool get fillable => folder.isNotEmpty && mine.any((w) => w.folder != folder);
  Future<void> fill() async {
    final changed = await fillFolder(context, lib, folder, mine);
    if (mounted && changed) setState(() => mine = files.read());
  }

  /// The folders in front of the other filters, once there are any.
  Widget filing(BuildContext c) {
    final names = Filed.tidy([
      ...lib.folders,
      for (final w in mine) w.folder,
    ], limit: false)..sort(byName);
    if (folder.isNotEmpty && !names.contains(folder)) folder = '';
    return Row(
      children: [
        if (names.isNotEmpty) ...[
          PopupMenuButton<String>(
            tooltip: c.tr('Folder'),
            position: PopupMenuPosition.under,
            initialValue: folder,
            onSelected: (f) => setState(() => folder = f),
            itemBuilder: (_) => [
              for (final f in ['', ...names])
                PopupMenuItem(
                  value: f,
                  child: Text(f.isEmpty ? c.tr('All folders') : f),
                ),
            ],
            child: Container(
              height: c.touch ? 42 : 36,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: folder.isEmpty ? null : c.colors.primaryContainer,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.colors.outlineVariant),
              ),
              child: Row(
                children: [
                  const Icon(I.folder, size: 16),
                  gap,
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 160),
                    child: Text(
                      folder.isEmpty ? c.tr('All folders') : folder,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  gap,
                  const Icon(I.chevronDown, size: 15),
                ],
              ),
            ),
          ),
          if (fillable) icon(I.plus, 'Add to this folder', fill),
          gap,
        ],
        filters(c),
        gap,
        TagRow(mine, tagged, () => setState(() {})),
      ],
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // They open in the look the coach chose for the app.
    ready = [for (final w in stock()) w..view.style = lib.look.style];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) pictures();
    });
  }

  // Serialize uncached renders. Navigation invalidates pending writes so
  // a background picture can never overwrite a later edit or deletion.
  Future<void> pictures() async {
    final token = ++_wave;
    for (final w in mine.where((w) => w.cover == null && drawable(w))) {
      if (!mounted ||
          token != _wave ||
          ModalRoute.of(context)?.isCurrent != true)
        return;
      final before = jsonEncode(w);
      final scene = stage(w);
      bool loaded = false;
      try {
        await scene.prepare();
        loaded = true;
        final bytes = await renderCover(scene);
        if (!mounted || token != _wave || !mine.contains(w)) return;
        if (!files.cacheCover(w, before, bytes)) continue;
        setState(() {});
      } catch (_) {
        // Keep the drawing when the platform cannot render 3D.
        return;
      } finally {
        if (loaded) scene.dispose();
      }
    }
  }

  Future<void> open(T w, bool edit) async {
    _wave++;
    FocusManager.instance.primaryFocus?.unfocus();
    await Navigator.push(
      context,
      MaterialPageRoute(
        // A player watches and changes nothing.
        builder: (_) => lib.player ? Watching(w) : editor(w, edit),
      ),
    );
    if (mounted) {
      setState(() => mine = files.read());
      pictures();
    }
  }

  void keep(T w) {
    try {
      files.save(w);
    } catch (_) {
      return context.message('Could not save. Check available storage.');
    }
    open(w, true);
  }

  Future<void> _act(String action, T w) async {
    if (action == words.rename) {
      final data = await _writeMove(context, words.rename, w.name, about(w));
      if (data == null || !mounted) return;
      setState(() {
        if (data.$1.isNotEmpty) w.name = data.$1;
        describe(w, data.$2);
      });
      files.save(w);
    } else if (action == 'Folder and tags') {
      await file([w]);
    } else if (action != 'Delete') {
      keep(copy(w)..name = '${w.name} ${context.tr('copy')}');
    } else {
      _discard(context, lib, [() => lib.discardWork(w)]);
      setState(() => mine = files.read());
    }
  }

  Widget _card(T w, bool own) {
    final c = context;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => picked == null
            ? open(w, own)
            : own
            ? pick(w)
            : null,
        // The way to select several that every phone knows.
        onLongPress: own ? () => pick(w) : null,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: ColoredBox(
                    color: c.colors.surfaceContainerHigh,
                    child: SizedBox.expand(
                      child: w.example != null && !own
                          ? Image.asset(
                              packagedCover(w)!,
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.medium,
                              errorBuilder: (_, _, _) => sketch(w),
                            )
                          : w.cover != null
                          ? Image.memory(
                              w.cover!,
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.medium,
                              errorBuilder: (_, _, _) => sketch(w),
                            )
                          : sketch(w),
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 14 + 40 * c.letters,
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              w.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 1),
                            quiet(c, summary(c, w, own)),
                          ],
                        ),
                      ),
                      if (!lib.player)
                        choiceMenu(words.options, I.ellipsis, {
                          own ? 'Duplicate' : 'Copy & edit': I.copy,
                          if (own) words.rename: I.pencil,
                          if (own) 'Folder and tags': I.folder,
                          if (own) 'Delete': I.trash2,
                        }, (action) => _act(action, w)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final terms = Filed.terms(query);
    final data = [
      for (final w in shown)
        if ((folder.isEmpty || w.folder == folder) &&
            TagRow.passes(w, tagged) &&
            w.matches(terms))
          w,
    ];
    final own = data.where(mine.contains).toList();
    // What went away meanwhile cannot stay selected.
    picked?.retainAll(own.toSet());
    _unpick = picked == null ? null : () => setState(() => picked = null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (picked case final some?) ...[
          SelectBar(
            count: some.length,
            all: own.length,
            close: () => setState(() => picked = null),
            every: () => setState(
              () => some.length == own.length ? some.clear() : some.addAll(own),
            ),
            file: () => file(own.where(some.contains).toList()),
            delete: () {
              _discard(context, lib, [
                for (final w in own.where(some.contains))
                  () => lib.discardWork(w),
              ]);
              setState(() {
                picked = null;
                mine = files.read();
              });
            },
          ),
          const SizedBox(height: 10),
        ] else if (title case final title?) ...[
          Row(
            children: [
              Flexible(child: title),
              gap,
              quiet(c, '${data.length}'),
              if (own.length > 1 && !lib.player) ...[
                const Spacer(),
                icon(
                  I.listChecks,
                  'Select several',
                  () => setState(() => picked = {}),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
        ],
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: filing(c),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: data.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        query.isEmpty ? words.glyph : I.search,
                        size: 30,
                        color: c.colors.outline,
                      ),
                      gap,
                      heading(
                        c.tr(query.isEmpty ? words.none : words.missing),
                        19,
                      ),
                      const SizedBox(height: 4),
                      quiet(
                        c,
                        c.tr(query.isEmpty ? words.start : 'Try another name'),
                      ),
                      if (query.isEmpty && fillable) FillHint(fill),
                    ],
                  ),
                )
              : LayoutBuilder(
                  builder: (_, box) {
                    final columns = math.max(1, (box.maxWidth / 320).round());
                    final width =
                        (box.maxWidth - 16 * (columns - 1)) / columns - 12;
                    return GridView.builder(
                      padding: const EdgeInsets.only(bottom: 24),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisExtent: 26 + 40 * c.letters + width * 9 / 16,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 16,
                      ),
                      itemCount: data.length,
                      itemBuilder: (_, i) {
                        final w = data[i], own = mine.contains(w);
                        return _Picked(
                          own ? picked?.contains(w) : null,
                          _card(w, own),
                        );
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}
