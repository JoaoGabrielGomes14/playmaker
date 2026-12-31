part of 'main.dart';

/// The reports of what went wrong: to read, to share by hand, or to delete.
class ReportsPage extends StatefulWidget {
  final Library library;
  final Reports reports;
  const ReportsPage(this.library, this.reports, {super.key});
  @override
  State<ReportsPage> createState() => _ReportsPage();
}

class _ReportsPage extends State<ReportsPage> {
  late List<Report> all = widget.reports.read();

  Future<void> send(Report r) async {
    try {
      final path = await widget.library.exportText(
        'Playmaker report ${r.when.toIso8601String().substring(0, 10)}',
        r.text,
        suffix: 'txt',
      );
      if (path != null && mounted)
        context.message(context.tr('Saved to {0}', path));
    } catch (_) {
      if (mounted)
        context.message('Could not share. Try saving somewhere else.');
    }
  }

  void remove(List<Report> list) {
    try {
      widget.reports.remove(list);
    } catch (_) {
      context.message('Could not delete. Try again.');
    }
    setState(() => all = widget.reports.read());
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      title: Text(c.tr('Error reports')),
      actions: [
        if (all.isNotEmpty)
          TextButton(
            onPressed: () => remove(all),
            child: Text(c.tr('Delete all')),
          ),
        const SizedBox(width: 8),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              Text(
                c.tr(
                  'When something fails, a short text about it is kept here. It goes nowhere unless you share it, and you can read all of it first.',
                ),
                style: TextStyle(color: c.colors.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              if (all.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 40),
                  child: Center(child: heading(c.tr('No reports'), 18, 2)),
                ),
              for (final (i, r) in all.indexed)
                Card(
                  elevation: 0,
                  color: c.colors.surfaceContainer,
                  clipBehavior: Clip.antiAlias,
                  child: ExpansionTile(
                    key: ValueKey(r.file.path),
                    initiallyExpanded: i == 0,
                    shape: const Border(),
                    title: Text(
                      '${_day(c, r.when)}, ${TimeOfDay.fromDateTime(r.when).format(c)}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    expandedAlignment: Alignment.topLeft,
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        r.text.trim(),
                        style: const TextStyle(fontSize: 12.5, height: 1.35),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => send(r),
                            icon: const Icon(I.share2, size: 16),
                            label: Text(c.tr('Share')),
                          ),
                          TextButton.icon(
                            onPressed: () => remove([r]),
                            icon: const Icon(I.trash2, size: 16),
                            label: Text(c.tr('Delete')),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
