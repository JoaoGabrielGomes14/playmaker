part of 'main.dart';

/// Marks the control that the guide speaks of.
class _Glow extends StatelessWidget {
  final bool on;
  final Widget child;
  const _Glow(this.on, this.child);
  @override
  Widget build(BuildContext c) => Container(
    foregroundDecoration: on
        ? BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: warm(c), width: 2.5),
          )
        : null,
    child: child,
  );
}

/// The first play, made by the coach. What to do next follows from the play
/// itself, so undoing, going ahead or doing something else is all fine.
class Guide {
  static const count = 5;

  /// Which of the steps is next, or [count] when all are done.
  static int step(Play p, bool watched) {
    bool drawn(String kind) =>
        p.slides.any((s) => s.lines.any((l) => l.kind == kind));
    final players = p.slides.first.items.where((i) => i.kind == 'Attack');
    if (players.length < 2) return 0;
    if (!drawn('Pass')) return 1;
    if (!drawn('Move')) return 2;
    if (p.slides.length < 2) return 3;
    return watched ? count : 4;
  }

  /// What to do now, and the control it is about.
  static (String, String) now(int step, String tool, Line? draft) {
    final points = draft?.points.length ?? 0;
    switch (step) {
      case 0:
        return tool == 'Attack'
            ? ('Tap the court to place your players.', '')
            : (
                'Choose a formation to put your team on the court.',
                'Formation',
              );
      case 1:
        if (tool != 'Pass') return ('Now a pass. Press “[Pass]”.', 'Pass');
        if (points == 0) return ('Tap the player with the ball.', '');
        if (points == 1) return ('Tap the teammate who gets it.', '');
        return ('Press “[Finish]”.', 'Finish');
      case 2:
        if (tool != 'Move')
          return ('Now someone runs. Press “[Move]”.', 'Move');
        if (points == 0) return ('Tap the player who runs.', '');
        if (points == 1) return ('Tap where they run to.', '');
        return (
          'Tap more points for a longer way, or press “[Finish]”.',
          'Finish',
        );
      case 3:
        return ('Add a slide. Everyone starts where they ended.', 'Add slide');
      case 4:
        return ('Press “[Play]” and watch your play.', 'Play');
      default:
        return (
          'That is your first play. “[Animate]” shows it in 3D.',
          'Animate',
        );
    }
  }
}

/// The guide's line above the court.
class GuideBar extends StatelessWidget {
  final int step;
  final String text;
  final VoidCallback close;
  const GuideBar(this.step, this.text, this.close, {super.key});
  @override
  Widget build(BuildContext c) {
    final done = step >= Guide.count;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        color: c.colors.primaryContainer,
        padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
        child: Row(
          children: [
            done
                ? Icon(I.check, size: 20, color: c.colors.primary)
                : Text(
                    '${step + 1}/${Guide.count}',
                    style: TextStyle(
                      color: c.colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                c.told(text),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              onPressed: close,
              child: Text(c.tr(done ? 'Done' : 'Skip')),
            ),
          ],
        ),
      ),
    );
  }
}

/// The first start: the language, and the way into the guide.
/// Gives true to start it.
Future<bool> welcome(
  BuildContext c,
  Library lib,
  ValueChanged<Language> change,
) async =>
    await showDialog<bool>(
      context: c,
      builder: (d) => StatefulBuilder(
        builder: (d, update) => AlertDialog(
          title: heading(lib.language.tr('Welcome to Playmaker'), 20, 3),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lib.language.tr(
                      'Shall we make your first play together? It takes about a minute, and you can skip it anytime.',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final l in Language.values)
                        ChoiceChip(
                          label: Text(l.label, locale: l.locale),
                          selected: l == lib.language,
                          onSelected: (_) {
                            try {
                              change(l);
                            } catch (_) {
                              return;
                            }
                            update(() {});
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d),
              child: Text(lib.language.tr('Look around first')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(d, true),
              child: Text(lib.language.tr('Make a play')),
            ),
          ],
        ),
      ),
    ) ??
    false;

const _intros = <String, (String, List<(IconData, String)>)>{
  '3D': (
    'Your play in 3D',
    [
      (I.move3d, 'Drag to look around. Pinch or scroll to zoom.'),
      (I.video, '“[Camera]” has ready views from every side.'),
      (
        I.clapperboard,
        '“[Classic]” and “[Cinema]” are two looks of the same play.',
      ),
    ],
  ),
  'Footwork': (
    'Welcome to Footwork',
    [
      (I.footprints, 'Ready-made moves show each step of the feet.'),
      (I.copy, '“[Copy & edit]” makes one yours to change.'),
      (I.plus, '“[New move]” starts one of your own.'),
    ],
  ),
  'Ball Handling': (
    'Welcome to Ball Handling',
    [
      (I.hand, 'Ready-made movements show every dribble in 3D.'),
      (I.plus, '“[New movement]” joins single moves into your own.'),
      (I.bookmarkPlus, 'Keep the moves you use most under “[My moves]”.'),
    ],
  ),
};

/// A few words the first time a part of the app is opened.
Future<void> introduce(BuildContext c, Library lib, String part) async {
  if (!lib.unseen.contains(part)) return;
  lib.saw(part);
  final (title, lines) = _intros[part]!;
  await showDialog<void>(
    context: c,
    builder: (d) => AlertDialog(
      title: heading(d.tr(title), 20, 3),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (glyph, text) in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    children: [
                      Icon(glyph, size: 22, color: d.colors.primary),
                      const SizedBox(width: 14),
                      Expanded(child: Text(d.told(text))),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(d),
          child: Text(d.tr('Got it')),
        ),
      ],
    ),
  );
}

/// Everything worth knowing, by part of the app.
const _help = <(String, List<(String, String)>)>[
  (
    'Plays',
    [
      (
        'Place',
        'Pick Attack or Defense and tap the court. Drag anyone to move them.',
      ),
      (
        'Formations',
        'On an empty court, or with “[Formation]”, choose how the teams start. You can keep your own there too.',
      ),
      (
        'Draw',
        'Pick a line, tap the player, then tap points along the way and choose Finish. Tap a line later to change it.',
      ),
      (
        'Shots, passes and arms',
        'Tap a shot near the basket, a pass or a defender. Above the court you choose jump shot or layup, normal or bounce pass, steady or active arms.',
      ),
      (
        'Next slide',
        'Add slide starts where everyone ended. Hold a slide to reorder it.',
      ),
      (
        'Watch',
        'Play runs every slide. Everyone moves together and arrives together.',
      ),
      (
        'See it in 3D',
        '“[Animate]” acts the play out. Drag to look around, pinch or scroll to zoom, or choose a camera. “[Classic]” and “[Cinema]” are two looks.',
      ),
      (
        'Speed and captions',
        'Below the court, the clock sets how fast a slide runs, and “[Caption]” writes a line that shows during the animation.',
      ),
      (
        'Notes',
        'Every slide has room for a name and coaching points. They show while the play runs.',
      ),
      (
        'Court and colors',
        '“[Edit play]” changes the court color and the floor. “[Defaults for new plays]”, under “[Options]”, does the same for every new play.',
      ),
      (
        'Practice plans',
        'Put plays, moves and own activities in order under “[Practice]”. Touch one for its minutes, notes, equipment and group. Two groups can work at the same time.',
      ),
      (
        'Running a practice',
        '“[Start practice]” shows a large timer, what is on and what comes next. A whistle says when the time is up. The screen stays on.',
      ),
      (
        'Presenting to the team',
        '“[Present]” in the menu of a play fills the screen of a television or projector. It plays one step at a time, and you can draw on top. Clickers for presentations work too.',
      ),
      (
        'A board at the court',
        '“[Courtside]” opens a blank board or a starred play in two taps. One finger draws at once. Your plays never change there, and a drawing is kept only if you save it.',
      ),
      (
        'Printing and PDF',
        '“[Print]” in the menu of a play, a folder, a practice or several selected plays shows the pages first. Print them or keep them as a PDF, on A4 or Letter, in color or black and white.',
      ),
      (
        'Options in a play',
        'A play can answer the defense. Choose “[Add an option]” in the menu of a slide, such as “[If they switch]”, and draw how it goes on from there.',
      ),
      (
        'Several things at once',
        'Draw a box on the court, or use “[Select several]”, to move, copy, align or delete things together. The menu of a slide can mirror it, or the whole play, to run it on the other side.',
      ),
      (
        'A defense for your play',
        'Draw the attack, then tap “[Suggest a defense]”. Defenders follow the ball, the cuts and the screens on every slide, man-to-man or in a zone. Change the attack and ask again: only what you have not touched is worked out anew.',
      ),
      (
        'When the shot misses',
        'Tap the line of a shot and choose “[Missed]”. The ball comes off the rim to whoever you pick, and “[Box out]” sends the defenders between their players and the basket. The next slide goes on from there.',
      ),
      (
        'A second look',
        '“[Check this play]”, under the dots beside the slides, points out what may be wrong: a run nobody could make, two players in one spot, a ball that changes hands without a pass. Tap a hint to see it, or hide it. “[Hints while drawing]” in the options shows a small lamp as soon as there is one.',
      ),
      (
        'Point something out',
        '“[Highlight]” lays a zone, an arrow or a text on the court, under the players. It belongs to its slide and shows in 2D, 3D, prints and videos. Choose it to change its color, size and transparency, or to show it on the following slides too.',
      ),
      (
        'Your own players',
        'Write your players down once under “[Teams]”. The shirt above the court, or in the menu of a play, puts them on its numbers, so the court says Miguel under the 4. Names stay on this device: sharing asks each time, and the file of a play never holds them unless you say so.',
      ),
      (
        'One file for the whole club',
        '“[Club packs]”, under “[Options]”, puts folders, plays, moves and practices into one file for the other coaches. Share it again later: they see what is new and what changed, and nothing they changed themselves is replaced without asking.',
      ),
      (
        'One library for several coaches',
        '“[Club library]”, under “[Options]”, keeps plays in a folder that you and the other coaches already share with a service of your choice. Everyone gets what the others change. If two change the same play, you see both and decide.',
      ),
      (
        'For the players',
        'Send your players a club pack. On their phone, “[Player mode]” under “[Options]” leaves only watching and quizzes made from your plays, such as where 3 goes next. What they know is kept on their phone only.',
      ),
      (
        'Pictures and shapes',
        '“[Share]” also makes a picture of one slide or the whole play. Videos and pictures can be wide, square or vertical.',
      ),
      (
        'Folders and tags',
        'Use “[Folder and tags]” in the menu of a play to sort your library. “[Select several]”, or a long press on a card, does it for many at once. The search also reads your notes.',
      ),
      (
        'Coaching plays',
        'Ten ready plays against man, zone and press. Watch them, add the ones you like and change your copy freely.',
      ),
    ],
  ),
  (
    'Footwork',
    [
      (
        'Learn a move',
        'Open a ready-made move and go through its slides. Turn the view to see the feet from any side.',
      ),
      (
        'Your own footwork',
        '“[Copy & edit]” changes a ready-made move, and “[New move]” starts from the beginning. Drag the feet to place them.',
      ),
      (
        'Two moves side by side',
        '“[Compare]” in a footwork lesson shows it next to its most common mistake, step by step and from the same camera. A foot that travels gets a red ring. Your own moves can stand beside any other, and the pair can be shared as a video.',
      ),
      (
        'Next to a real video',
        '“[Real video]” puts a video from this device beside a move. Bring both to the same moment, choose “[They match here]”, and play them together, slowly or picture by picture. The video stays on this device unless you share the pair.',
      ),
    ],
  ),
  (
    'Ball Handling',
    [
      (
        'Build a movement',
        '“[New movement]” puts single moves in a row. Press the floor to dribble there, or choose a move.',
      ),
      (
        'My moves',
        'Save a move with your changes to use it again in other movements.',
      ),
      (
        'A defender to read',
        'Turn on “[Defender]” above the view. Choose what they do before a slide and the right answer. “[Practise the reads]” stops at each of them and asks what to do.',
      ),
      (
        'Drills with sets and rest',
        '“[Drill]” runs a movement again and again: sets, repetitions or time, rest and either hand. The left hand is shown as its exact mirror. In a practice, tap a movement and choose “[Run it as a drill]”.',
      ),
    ],
  ),
  (
    'Share and keep',
    [
      (
        'Move to your phone',
        'Share, then Share play. Send yourself the file and tap it on the phone.',
      ),
      (
        'Send a video',
        'Share, then Share animation, makes an MP4 that anyone can watch.',
      ),
      (
        'Deleted by mistake',
        'Press “[Undo]” at once, or open “[Trash]”. What you delete stays there for 30 days.',
      ),
      (
        'Backup',
        '“[Options]”, then “[Backup]”, writes everything into one file. Keep it on another device. Restoring shows what will change before it does.',
      ),
      (
        'No internet needed',
        'Everything stays on this device. There is no account, and nothing is sent anywhere unless you share it. The app only looks for a newer version now and then, which “[Options]” turns off.',
      ),
    ],
  ),
  (
    'Keyboard',
    [
      (
        'Keys',
        'Space plays. Ctrl Z undoes. Delete removes what is selected. Enter finishes a line. Ctrl N starts a play. Ctrl F searches.',
      ),
    ],
  ),
];

/// The help, with a search and the way back into the guide.
class HelpPage extends StatefulWidget {
  final VoidCallback start;
  const HelpPage(this.start, {super.key});
  @override
  State<HelpPage> createState() => _HelpPage();
}

class _HelpPage extends State<HelpPage> {
  String query = '';
  @override
  Widget build(BuildContext c) {
    final words = query.toLowerCase().split(' ').where((w) => w.isNotEmpty);
    final found = [
      for (final (part, list) in _help)
        (
          part,
          [
            for (final (title, text) in list)
              if (words.every(
                '${c.tr(part)} ${c.tr(title)} ${c.told(text)}'
                    .toLowerCase()
                    .contains,
              ))
                (title, text),
          ],
        ),
    ].where((e) => e.$2.isNotEmpty);
    return Scaffold(
      appBar: AppBar(title: Text(c.tr('How it works'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: TextField(
                    onChanged: (v) => setState(() => query = v),
                    decoration: InputDecoration(
                      hintText: c.tr('Search the help'),
                      prefixIcon: const Icon(I.search, size: 18),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    children: [
                      if (words.isEmpty)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pop(c);
                              widget.start();
                            },
                            icon: const Icon(I.play, size: 16),
                            label: Text(c.tr('Make a play step by step')),
                          ),
                        ),
                      if (found.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 40),
                          child: Center(
                            child: heading(c.tr('Nothing found'), 18, 2),
                          ),
                        ),
                      for (final (part, list) in found) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 18, bottom: 8),
                          child: heading(c.tr(part), 18, 2),
                        ),
                        for (final (title, text) in list) ...[
                          Text(
                            c.tr(title),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 2, bottom: 14),
                            child: Text(c.told(text)),
                          ),
                        ],
                      ],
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
}
