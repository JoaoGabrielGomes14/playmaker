part of 'main.dart';

/// The day of [time] as this language writes it.
String _day(BuildContext c, DateTime time) =>
    MaterialLocalizations.of(c).formatShortDate(time);

/// Asks where, and writes everything into one file there.
Future<void> _backUp(BuildContext c, Library lib) async {
  var names = true;
  if (lib.teams.read().isNotEmpty || lib.readCasts().isNotEmpty) {
    final answer = await _ask(c, c.tr('The names of your players'), const [
      ('with', I.shirt, 'With names', 'To get everything back as it is now'),
      (
        'without',
        I.eyeOff,
        'Without names',
        'For a file that someone else will open',
      ),
    ]);
    if (answer == null || !c.mounted) return;
    names = answer == 'with';
  }
  final now = DateTime.now();
  final day = now.toIso8601String().substring(0, 10);
  final name =
      '${Library.fileName('$appName ${c.tr('Backup')} $day')}.$extension';
  try {
    final bytes = utf8.encode(Backup.write(lib, now: now, names: names));
    // Android writes the file itself, wherever the coach points to.
    var path = await FilePicker.platform.saveFile(
      dialogTitle: c.tr('Save the backup'),
      fileName: name,
      bytes: Platform.isAndroid ? bytes : null,
    );
    if (path == null) return;
    if (!Platform.isAndroid) {
      if (!path.endsWith('.$extension')) path += '.$extension';
      final file = File(path);
      await file.writeAsBytes(bytes, flush: true);
      if (await file.length() != bytes.length)
        throw FileSystemException('Incomplete', path);
    }
    lib.markBackup(now: now);
  } catch (_) {
    if (c.mounted)
      c.message('The backup could not be saved. Try another place.');
    return;
  }
  if (c.mounted) c.message('Backup saved. Keep a copy on another device too.');
}

/// What a backup is, when the last one was made, and the two things to do.
Future<void> backups(
  BuildContext c,
  Library lib,
  Future<void> Function() restore,
) async {
  final last = lib.backedUp;
  final choice = await _ask(
    c,
    last == null
        ? c.tr('No backup yet')
        : c.tr('Last backup: {0}', _day(c, last)),
    const [
      (
        'save',
        I.shield,
        'Back up now',
        'One file with everything you made, your pictures and settings',
      ),
      (
        'restore',
        I.folderOpen,
        'Restore a backup',
        'You see what will happen before anything changes',
      ),
    ],
  );
  if (!c.mounted) return;
  if (choice == 'save') await _backUp(c, lib);
  if (choice == 'restore') await restore();
}

/// A quiet line over the plays, with one thing to do and a way to dismiss it.
class NoteLine extends StatelessWidget {
  final IconData glyph;
  final String text, action;
  final VoidCallback act, later;
  const NoteLine(
    this.glyph,
    this.text,
    this.action,
    this.act,
    this.later, {
    super.key,
  });
  @override
  Widget build(BuildContext c) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
    decoration: BoxDecoration(
      color: c.colors.surfaceContainer,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: c.colors.outlineVariant),
    ),
    child: Row(
      children: [
        Icon(glyph, size: 18, color: c.colors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text, maxLines: 3, overflow: TextOverflow.ellipsis),
        ),
        gap,
        TextButton(onPressed: act, child: Text(c.tr(action))),
        icon(I.x, 'Later', later),
      ],
    ),
  );
}

/// Shows what a backup would change here, and does it when asked.
/// Gives true once something was restored.
Future<bool> restoreBackup(BuildContext c, Library lib, Object? data) async {
  final Restoring plan;
  try {
    plan = Restoring(lib, Backup.parse(data));
  } catch (_) {
    c.message('This backup could not be read.');
    return false;
  }
  var clash = Clash.both, settings = false;
  final go = await showDialog<bool>(
    context: c,
    builder: (d) => StatefulBuilder(
      builder: (d, update) {
        final busy =
            plan.added.isNotEmpty ||
            plan.different.isNotEmpty && clash != Clash.mine ||
            plan.casting ||
            settings;
        Widget line(IconData glyph, String text, [List<Kept> list = const []]) {
          final names = [
            for (final k in list.take(6)) k.name,
            if (list.length > 6) '+${list.length - 6}',
          ];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(glyph, size: 18, color: d.colors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        text,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (names.isNotEmpty)
                        Text(
                          names.join(', '),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: d.colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        return AlertDialog(
          title: heading(d.tr('Restore this backup?'), 20, 3),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(d.tr('Made on {0}', _day(d, plan.backup.made))),
                  const SizedBox(height: 16),
                  if (plan.added.isNotEmpty)
                    line(
                      I.plus,
                      d.tr('Will be added: {0}', plan.added.length),
                      plan.added,
                    ),
                  if (plan.same > 0)
                    line(I.check, d.tr('Already here: {0}', plan.same)),
                  if (plan.damaged > 0)
                    line(
                      I.triangleAlert,
                      d.tr('Could not be read: {0}', plan.damaged),
                    ),
                  if (plan.different.isNotEmpty) ...[
                    line(
                      I.pencil,
                      d.tr('Different here: {0}', plan.different.length),
                      plan.different,
                    ),
                    RadioGroup<Clash>(
                      groupValue: clash,
                      onChanged: (v) => update(() => clash = v!),
                      child: Column(
                        children: [
                          for (final (value, name, info) in const [
                            (
                              Clash.both,
                              'Keep both',
                              'The ones from the backup are added beside yours',
                            ),
                            (
                              Clash.backup,
                              'Use the backup',
                              'What you have now goes to the trash for 30 days',
                            ),
                            (
                              Clash.mine,
                              'Keep what is here',
                              'The versions from the backup are not used',
                            ),
                          ])
                            RadioListTile(
                              value: value,
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(d.tr(name)),
                              subtitle: Text(d.tr(info)),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (plan.settings)
                    CheckboxListTile(
                      value: settings,
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(d.tr('Also use its settings')),
                      subtitle: Text(
                        d.tr('Language, theme and defaults for new plays'),
                      ),
                      onChanged: (v) => update(() => settings = v!),
                    ),
                  if (plan.nothing && !plan.casting)
                    Text(d.tr('Everything in it is already here.')),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d),
              child: Text(d.tr('Cancel')),
            ),
            FilledButton(
              onPressed: busy ? () => Navigator.pop(d, true) : null,
              child: Text(d.tr('Restore')),
            ),
          ],
        );
      },
    ),
  );
  if (go != true || !c.mounted) return false;
  try {
    plan.apply(clash, settings: settings);
  } catch (_) {
    lib.changes.value++;
    c.message(
      'Not everything could be restored. Free some space and open the backup again.',
    );
    return true;
  }
  c.message('The backup is restored.');
  return true;
}
