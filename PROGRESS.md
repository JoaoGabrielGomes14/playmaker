# Playmaker 4.1 and 4.2
SPEC.md holds the brief (THE 4.2 BRIEF, at the end). Ticked means exercised in the native app, by test or by hand.

## Now
- main: 4.1.0 for Windows. Then tag before-4.2, and everything else on branch version/4.2
- The user allowed merging feature/qr-share into main, and version/4.2 into main only if every point of PART 8 is true
- Safe points, never change them: tag before-3.0 and branch stable/2.x (2.7.2), tag before-4.2
- Tests and hand checks use a data folder of their own, never the user's plays: PLAYMAKER_DATA=<folder> on Windows, XDG_DATA_HOME on Linux. The user's library of 2 January is copied in C:\playmaker-build\library-backups
- Measuring tools of this PC are in C:\playmaker-build\bench\tools (bench.py, measure.py, win.py)

## Checklist of the 4.2 brief
- [x] Installed 2.7.2 measured (table below), before any change
- [x] PART 1: 4.1.0, but for the webcam below
  - [x] feature/qr-share merged, 791 tests pass, analyze clean, version 4.1.0
  - [x] Windows app built and installed with native/windows.ps1 over 2.7.2: the six plays of the user are byte for byte the same, a copy is in backups/before-3. A 2.7.2 library with footwork and movements opens too
  - [x] Tried on this PC: whistle (measured at the output of the app), screen kept on and released, full screen with F11 and Esc, printing (the PDF opens in the reader), a video from a folder with accents beside a move, opening a .playmaker file
  - [x] Found and fixed: in full screen Windows took the keyboard from the app; full HD videos had a green line below
  - [ ] Webcam: it opens and sends pictures, but the camera switch of this laptop is off, so they are black, which the app now explains. Reading a real code with it is still to be tried
  - [x] Fedora package from GitHub's Linux machine
  - [x] v4.1.0 published, README without "coming soon", tag before-4.2, branch version/4.2
- [x] PART 2: Practice redesigned. Seen in the Windows app at 1920x1200 and at phone width. An hour from nothing took 9 clicks and 10 s by script
  - What fought for attention before: the library panel always open with four tabs, a coloured time bar, start times, grips, minus and plus on every row, a menu on every row, notes, gear and groups in the rows, five header buttons, four round buttons and the plan's name while it runs, and folders nobody could see
  - [ ] Long press and drag with a finger on a real touch screen
- [ ] PART 3: animations from real movement, one sequence first, compared with the old ones
- [ ] PART 4: existing features feel better
- [ ] PART 5: all examples redone, offered beside what the user has
- [ ] PART 6: faster and lighter, tests for repaints and memory
- [ ] PART 7: README as a showcase, ARCHITECTURE.md
- [ ] PART 8: merged and released only if all is true

## Speed of 2.7.2 on 2 January 2027 (installed release, RTX 5060 laptop, 1920 x 1200 at 165 Hz, maximised, on mains)
| View | fps | slowest ms | paints per frame | UI ms | private MB | video MB |
|---|---|---|---|---|---|---|
| Plays Classic, 10 players, fans, wall | 165 | 8.5 | 1.0 | 1.5 | 1565 | 1184 |
| Plays Cinema, 10 players, fans, wall | 165 | 8.7 | 1.0 | 1.8 | 1755 | 1185 |
| Footwork Classic | 166 | 9.8 | 1.0 | 1.1 | 1270 | 669 |
| Footwork Cinema | 165 | 9.1 | 1.0 | 1.2 | 1700 | 1056 |
| Ball Handling Classic | 165 | 10.3 | 1.0 | 1.0 | 1247 | 795 |
| Ball Handling Cinema | 167 | 8.4 | 1.0 | 1.2 | 1792 | 1132 |
| Library after closing 3D | - | - | - | - | 1539 | 1131 |

No stutters. The RTX draws (11 to 33 % busy), the Intel only shows the window. First picture 3.5 s after a cold start. 69 MB installed, 19 MB installer.

## Sharing by QR code
- [x] The clubs are gone: no screen, button, network code, permission or text was left. Only old beta backups that mention packs still open. What the 4.0 beta had stored for them is now removed at the start
- [x] Codes: made by qrcodegen, read by zxing-cpp, tested in every size and through a simulated camera (blur, tilt, turn, size, darkness, glare)
- [x] Transfer: fountain codes with any order, gaps, repeats and damage; 1, 10, 100 and 500 items, older libraries, accents, pictures and names
- [x] Android camera: refused, refused for good, allowed in the settings, turned, left and come back, tried in the emulator with a filmed screen. No real phone camera was tried
- [x] Webcam on Fedora: the one of this PC opens (1080p), and two windows filming each other copy everything identically
- [x] Share screen, choose list, code page, scan page, what arrived, Update or Keep both: three taps to share everything, two to receive it
- [x] Translations, both themes, 320 wide to 1920, large letters
- [x] Times between two windows: one play 0.2 s, ten plays 0.9 s, 64 items (71 KB) 7.0 s. A hand and a real camera add to that
- [x] Windows compiles and passes all tests on GitHub, iPhone in the simulator. The camera of Windows was never opened
- [x] Beta 4.1.0-beta.1 for Android and Fedora in dist/, GitHub Windows build tried
- [ ] Tried by the user on two real devices: one play, ten plays, everything, a dark room, phone to PC
- [ ] Approved by the user, then merged into main

## Before the first feature
- [x] Fetch, worktrees checked: all clean, nothing loose. main equals GitHub and works
- [x] Safe point tagged, branched and pushed
- [x] Playmaker Beta: a version with -beta in pubspec.yaml builds a separate app (name, icon mark, ID, data folder). Fedora: runs beside a copy of the normal data and leaves it byte for byte the same; its RPM shares no file with the normal one. Android: org.playmaker.beta, same certificate. It says on first start how to bring a copy of the plays
- [ ] The Windows side of the beta (own folder, ID, installer, mutex) is built and tested by GitHub, but not tried on a real PC
- [x] test/old holds libraries written by the code of nine versions, 2.0.0 to 2.7.2; test/older_test.dart opens and saves them all. The first start of 3.0 copies everything to plays/backups/before-3, checked against the original; if that fails nothing is changed and the app says why

## Version 3.0
- [x] 1. New play: one tap opens Untitled, named later; left empty it leaves nothing behind. 8 attacking and 5 defensive formations (lib/formations.dart) plus the coach's own, offered on the empty court and under Formation. test/formation_test.dart checks lane, arc, spacing and man-to-man geometry. Seen on Linux at PC and phone size
- [x] 2. Coaching plays: a page of their own in the sidebar and section menu, a last card under All plays and a button in an empty library. Watch in 2D or 3D without saving, add one or the rest. Names, descriptions and all 44 slide notes in five languages (lib/clinic.dart); test/coaching_test.dart
- [x] 3. Visible options: selecting a pass, a close shot or a defender shows its two choices above the court (a button with a list on phones); right click and long press still work. test/options_test.dart, seen at PC and phone size. Error messages are now translated too
- [x] 4. Safe deleting: plays, own moves and movements, My moves and own formations go to trash/ (files moved unchanged, name says when, what and which), with Undo at once and a Trash page for all sections; swept after 30 days at start. Floor pictures of deleted plays stay. Restoring never replaces. test/trash_test.dart and trash_screen_test.dart, seen at PC size
- [x] 5. Full backup: Options, Backup writes one .playmaker file with plays, own moves and movements, My moves, formations, floor pictures and settings. Opening it shows what is new, the same or different (keep both, use the backup with yours going to the trash, or keep yours); settings only if ticked. A quiet line reminds after a week without one or a month since the last, only with new work. Proven with the nine old libraries (test/backup_test.dart). Saving on Android still to be seen on the emulator
- [x] 6. First-time guide: a new library opens in the language of the device and offers a first play. The guide reads the play itself (lib/guide.dart), rings the control it speaks of and can be skipped; also under How it works, now a searchable page. 3D, Footwork and Ball Handling introduce themselves once; people who had the app before see none of it. Texts name buttons as [Finish], so they always match (test/texts_test.dart). test/guide_test.dart plays it through at four sizes
- [x] 7. Folders and tags in all three sections, kept inside each file (lib/filing.dart), so they travel with sharing and backups; older versions ignore them. Folders in the sidebar and section menu, tag chips to filter, long press or Select several to file, share or delete many with one Undo, search in all notes showing the note found. 500 plays open in about 70 ms in tests. test/filing_test.dart, folders_test.dart
- [x] 8. Update notice: once a day the app reads the public list of GitHub releases (lib/updates.dart), sends nothing about the coach and stays silent on any trouble. One quiet line with a link, dismissed per version, turned off under Options. The normal app ignores betas, the beta hears of both. Android needed the internet permission for this, which the app never had before. test/updates_test.dart; seen against the real GitHub on Linux
- [x] 9. Error reports: what fails is kept as a short text in the library's reports folder (lib/reports.dart), at most 20, without home folders, user name or the contents and names of files. Said once per start, read, shared by hand or deleted under Options (lib/trouble.dart), never sent. test/reports_test.dart
- [x] Whole app used again as a new coach on Linux and an Android emulator (beta beside an old 2.2.2, whose files stayed identical), 387 tests, speed as 2.7.2. v3.0.0-beta.1 published as a pre-release on 31 December 2026 from 76e2ac8, Android and Fedora

## Version 3.1
- [x] 10. Practice plans (lib/plan.dart data, planner.dart page, courtsider.dart timer, whistle.dart sounds and keeping the screen on): plays, footwork, ball handling and own activities by drag or tap, minutes, notes, equipment, groups at the same time, undo, duplicate, templates, folders, trash, backup, sharing with the plays inside. Used by mouse on Linux and by touch on an Android emulator; the sound was recorded on Linux. Windows sound and keep-awake not tried yet. test/plan_test.dart, planner_test.dart
- [x] 11. Presentation mode (lib/stage.dart, Playback in editor.dart): “Present” in a play's menu, the button in 2D and 3D playback, or F11. Large controls, one step at a time, arrows and clickers, drawing in four colors that is never saved. Used on Linux (2D, 3D, real full screen) and an Android emulator, upright and sideways. The Windows full screen code is written but not tried yet. test/stage_test.dart
- [x] 12. Courtside mode (lib/sideline.dart): the Courtside button, then a blank board or a starred play. Black on white, one finger draws, players move like magnets, one tap clears. It works on a copy; “Save” makes a play of it, also for a while after leaving. Drawings are stored as an optional “ink” of a slide. Used on Linux and by touch on an Android emulator. Bright sun needs a real phone. test/sideline_test.dart
- [x] 13. Print and PDF (lib/paper.dart pages and PDF, printing.dart page with preview): one play per page, small cards, folders and selections as a playbook with a list, practices with or without their plays, A4 and Letter, color and black and white. Checked with a separate PDF reader, on Linux and in Android's print service. Not on a real printer. test/paper_test.dart
- [x] 14. Pictures and videos (lib/poster.dart, sharePicture in share.dart): PNG of a slide or the whole play, and wide, square and vertical MP4 of 2D, 3D, Footwork and Ball Handling. Vertical 2D shows the names in the free space. Whoever throws the ball in gets extra room. 12 videos looked at on Linux, picture and vertical video shared on an Android emulator. test/picture_test.dart
- [x] Whole app used again on Linux (fresh start, German, dark, phone and PC sizes) and Android: 3.0 beta updated to 3.1 beta with its play files identical. 425 tests. Speed on Fedora as 3.0: 2D, Classic and Cinema 60 fps (limit 60 Hz), no stutters. v3.1.0-beta.1 published as a pre-release on 31 December 2026 from fe39dd6, Android and Fedora

## Version 3.2
- [x] 15. Options in a play (Branch in lib/model.dart, lib/ways.dart): “Add an option” in the menu of a slide, named with one tap, drawn like any slides, watched alone or one after another in 2D, 3D, Present, Courtside, videos, pictures and prints. One level deep: an option does not branch again. A play without options is saved as before. An older app shows the main line only, and drops the options if it saves the play. Used on Linux at PC and phone sizes; 2D and 3D films looked at. test/branches_test.dart
- [x] 16. Editing several things (lib/several.dart): a box drawn on the court, “Select several”, Ctrl or Shift click, Ctrl+A/C/V and arrow keys. Move, copy and paste across slides and plays, align, delete. Mirror a slide or the whole play: positions, turns, dribbling and layup hands are the exact reflection on all ten coaching plays. test/several_test.dart, mouse and touch at four sizes
- [x] 17. Zones, arrows and text (lib/marks.dart, Highlight in model.dart): one “Highlight” tool, drawn with mouse or touch; color, transparency, size, words, oval; per slide, or carried on to the following ones; fades between slides. In 3D the floor shaders lay them into the wood, under shadows, and texts face the camera. Seen in 2D, Classic, Cinema, print and phone; test/highlight_test.dart. Older apps ignore them, and drop them when they save the play on the court, with color, size and transparency, per slide, in 2D, 3D and exports
- [x] 18. Automatic defense (lib/defense.dart, dialog in guarding.dart): the shield above the court. Man-to-man (stay or switch on screens), 2-3, 3-2 and 1-3-1, with a moving preview; options too. Measured on the ten coaching plays: attackers untouched, nobody runs through anybody, human speeds. What the coach changes is theirs and stays when asking again. test/defense_test.dart
- [x] 19. Missed shots: a shot goes in or misses. A miss comes off the rim by where it was taken from, long shots further, to a chosen player who jumps for it, or to the floor; the next slide goes on from there. Box out sends free defenders between their players and the basket. Older versions show such a shot as made. test/miss_test.dart; seen in 2D at PC and phone size and in Classic and Cinema
- [x] 20. Gentle hints: Check this play, under Slide options, names impossible speed, players in one spot or too close, a ball that jumps, is missing or left lying, out of bounds, over and back, a long stay in the lane and a sixth player. A tap shows the place, each can be hidden and brought back. A lamp while drawing is an option, off by default. Silent on the ten coaching plays with every suggested defense and on all formations. test/hints_test.dart, seen at PC and phone size, in German
- [x] 21. Footwork: the travelling hint, checked against article 25 of the FIBA rules of 2026, says which step and which foot, rings it on the floor and in the slide row. Compare puts two moves side by side, step by step or each at its own pace, with one scene and camera, and shares them as a video. All 14 lessons have their usual mistake (lib/mistakes.dart), nine of them travels. test/compare_test.dart; all mistakes looked at frame by frame (tool/duels.dart), page seen at PC and phone size, in German
- [x] 22. Footwork: “Video” puts a real clip of the coach beside a move, with a common start and finish set by hand, one control for both, and slow motion. It stays on the device; the move remembers only the marks (lib/footage.dart, screening.dart, beside.dart). Decoded by each system itself: Linux tried with several formats at 60 fps, Android 15 emulator tried, Windows built and tested by GitHub (run 53034064619) but not watched on a real PC. 10-bit HDR is refused on Android with a clear message. test/footage_test.dart
- [x] 23. Ball Handling: a defender who reacts (lib/shadow.dart), an option of each movement with the room they give. They react late, step with planted feet and bite on fakes; a coach sets what they do before a move and the right answer, and “Practise the reads” stops there and asks. “Read the defender” is ready-made. Seen in Classic and Cinema at PC, phone and landscape size, 60 fps with two bodies. test/shadow_test.dart
- [x] 24. Ball Handling drills (lib/dose.dart, drilling.dart): “Drill” runs a movement with sets, repetitions or time, rest and the right, left or both hands, counting and whistling. The other hand is the exact mirror, checked on every move. In a practice plan a movement can be run as a drill; its minutes follow, also in courtside mode and in print. 60 fps on the RTX. Seen at PC, phone and landscape size. test/dose_test.dart
- [x] 25. Visual flaws: hooks stay side on with a long arm and the elbow out, jump shots keep the guide hand at the ball, the knee drives up in layups, turning feet follow the hips and go around the other leg, elbows and forearms stay out of the trunk, dribbles go over the knee. All 22 lessons and 10 ready-made movements looked at in Classic or Cinema, four coaching plays in both. test/body_test.dart measures every lesson and move; in the ten plays the contacts fell to about a third (170 to 55), what is left are legs touching for a moment in very sharp turns, and an elbow, forearm or ball brushing the body in a few Cinema moments. 60 fps in Classic and Cinema
- [x] 3.2 used again on Linux (packaged app, fresh start) and by touch on an Android emulator: 3.1 beta updated to 3.2 with its 13 library files identical, drill, defender video, Compare, suggested defense, Cinema. 611 tests. Plays 60 fps in Classic and Cinema at 1280 x 800 (limit 60 Hz). v3.2.0-beta.1 published as a pre-release on 31 December 2026 from 833220a, Android and Fedora

## Version 4.0
- [x] 26. Teams (lib/roster.dart, teams.dart, names.dart): names, numbers and positions, a whole list can be pasted. “Who plays?” puts players on the numbers of a play, by position in one tap; also names without a team, and their shirt numbers. Shown in 2D, Classic, Cinema, Present, prints, pictures and videos; no plate ever covers a number. The names are in files of their own, never in the file of a play. Sharing a file or a video asks each time, pictures and prints leave them out until asked, a backup asks too. test/roster_test.dart; seen at PC and phone size
- 27. Club packs: built, then removed at the user's wish (1 January 2027)
- [x] 28. Player mode under Options (lib/quiz.dart, locker.dart): only watching and learning. Plays in 2D and 3D, moves and movements step by step with speed, mirror and drills, nothing editable. Quizzes from the plays, options included: where does 3 go next, who gets the ball, what does 4 do. The slide before leads up to each question and the answer is acted out. For one position or all, wrong ones come back first, progress stays on the device and starts anew for a moment the coach changes. 246 questions from the ten coaching plays in 36 ms. test/quiz_test.dart; seen at PC and phone size
- 29. Club library: built, then removed at the user's wish (1 January 2027)
- [x] A folder holds plays, footwork and ball handling: Add to this folder, on the page and while empty, opens one picker with the three kinds. test/folders_test.dart, seen at PC and phone size
- [x] 30. iPhone and iPad (ios/, handheld in lib/version.dart): the same app, with sharing, printing, whistle and video written in Swift. Built and tried in an iPhone 17 and an iPad simulator on GitHub's free Mac (run 53049733449): 3D in both styles, a video written and read back, all sections, a file opened from outside, the share sheet. Not on a real device, not a claim that it works there: folder choice, printing, sound and speed need one. Requirements and cost of Apple in DECISIONS.md
- [x] 4.0 used again on Linux (packaged app) and by touch on an Android emulator: 3.2 beta updated to 4.0 with its 13 library files identical, teams, names in Cinema and in a 3D video, player mode, a whole quiz, a drill, the largest letters. 736 tests. Plays 60 fps in Classic and Cinema at 1280 x 800 (limit 60 Hz), as 3.2. v4.0.0-beta.1 published as a pre-release on 31 December 2026 from e7cbc7d, Android and Fedora

## Every version
- [x] 4.0: letters up to twice their size on 24 pages in three languages and four sizes, buttons of at least 40 x 40 on phones, a label on every button (test/large_text_test.dart), contrast of the theme at least 5.2 to 1. Seen on an Android emulator at its largest letters. A real screen reader was not tried
- [x] 4.0: 30,000 randomly damaged plays, moves and practices are refused or open safely, a play of 150 crowded slides opens (test/odd_files_test.dart), a really full disk loses nothing. Older files: test/older_test.dart
- [x] 3.0: licences checked for use by a club, including the installer tool (DECISIONS.md), and shown under About

## For people to check (never ticked by an agent)
- [ ] A coach, 3.0: first play with the guide, the formations and their spacing, the texts of the ten coaching plays, folders and tags on a real library
- [ ] A coach: the plays and moves themselves
- [ ] Native speakers (Portuguese of Portugal, Simplified Chinese, German, Russian), 3.0: welcome, guide, How it works, Backup, Trash, folders and tags, error reports
- [ ] Redmi Note 12 Pro+ 5G, 3.0 beta: installs beside the normal app, first play by touch, 3D and Cinema stay smooth, backup saved and restored, link to a new version opens
- [ ] A coach, 3.1: a real practice run with the timer, Present on a real TV with a clicker, Courtside in sunlight, a page from a real printer
- [ ] Native speakers, 3.1: Practice, Present, Courtside, Print, pictures and shapes of videos
- [ ] Redmi Note 12 Pro+ 5G, 3.1 beta: whistle and screen staying on, one-finger drawing, printing, a vertical video
- [ ] A coach, 3.2: options, the suggested defense and the hints on real plays, the usual mistakes in Footwork, the defender's reads, a drill with real players, an own video next to a move
- [ ] Native speakers, 3.2: Options, Highlight, Check this play, suggested defense, mistakes, Drill
- [ ] Redmi Note 12 Pro+ 5G, 3.2 beta: an own video next to a move, two players in Cinema stay smooth, box selection by touch
- [ ] A coach, 4.0: a real team with "Who plays?", whether the quiz questions make sense
- [ ] Native speakers, 4.0: Teams, folders, Player mode and the quiz
- [ ] Redmi Note 12 Pro+ 5G, 4.0 beta: update from 3.2 keeps everything, player mode and quiz by touch, the largest letters of the system, TalkBack

## Seen in other branches
- origin/ChatGPT-performance has 7 commits that are not in main (lighter shaders and buffers, faster drag, unfinished storage changes). local-screenshots has 1. Not touched; the user decides

# Done up to 2.7.2
The history of each part is in git.

## Shared by all three sections
- [x] One library with search, import, pictures, copy, rename and delete. English and four other languages
- [x] Classic and Cinema in every 3D view with the same switch, also in the video dialog. Same moment, camera and poses. Saved and shared with the work, older files open in Classic
- [x] One slide row: picture, number, drag to reorder, plus always in sight. Mouse and touch
- [x] Undo and redo, save on every edit, damaged files never hide others
- [x] MP4 from every section, H.264 1920×1080 at 30 fps. Cinema on Fedora decoded and viewed frame by frame, Ball Handling in Cinema exported to the Android share sheet
- [x] Data written by the 2.4.0 package opens unchanged in 2.6.0. The new APK updated an older install and kept its 8 plays
- [x] A version 1 lesson in a .playmaker file opens from the command line. Update or Keep both on known ones

## Plays
- [x] FIBA half and full court, unlimited players, all actions, splines, notes, floors, own pictures, arms and uniforms
- [x] 2D and 3D from one timeline, checked against each other by tests. Eight cameras, fans, speeds
- [x] Shots, layups, passes, bounce passes, handoffs, screens, stops, dribbles against pressure, defenders' arms

- [x] A player who throws the ball in can be dragged behind the line and stays there

## Coaching plays (branch ChatGPT-plays)
Ten plays with 44 slides in plays/, to import with Import. Not part of the six bundled examples. test/play_library_test.dart checks passing order, spacing, screens, speeds and ball position. Positions, timing and notes are original.
- [x] 01 Backdoor, 02 UCLA cut, 03 High pick, 04 Short corner against a 2–3 zone, 05 Three lanes 3-on-2, 06 Diamond press breaker, 07 Baseline box, 08 Sideline inbounder cut, 09 Hammer corner three, 10 X-out on the help side
- [ ] Coach review: the long advance against a live trap (06), screen timing and switching (07 to 09), the weak-side exchange (10)

## Footwork
- [x] 22 lessons and drills, defender, mirror, guides, close-ups, picture chooser
- [x] Editor on the floor: tap, drag a toe, draw a route, exact values, reorder slides
- [x] .footwork files with picture and view

## Ball Handling
- [x] 23 moves that connect with carried speed, 9 ready-made movements with pictures
- [x] The floor is the editor: tap, or draw a curve in one stroke, bend it later. No separate map
- [x] Shoes, body and ball by hand at each key moment, own moves
- [x] Hesitation without the unreal burst, slide numbers apart, camera never inside the net

## Windows (release build on a Windows 11 laptop, RTX 5060, 125% scale)
- [x] All 261 tests pass and analyze is clean with Flutter 3.50.4 and Visual Studio Build Tools 2022
- [x] Plays, Footwork and Ball Handling open; 2D and 3D in Classic and Cinema, cameras, fans, uniforms, wood floor, defender
- [x] MP4 through Media Foundation from all three sections, checked frame by frame: plays 2D and Cinema, footwork Cinema, ball handling Classic
- [x] Save, close, reopen; share a play into a folder named "pasta ção" and import it back (Update or Keep both); import a coaching play
- [x] Drag players and draw a Ball Handling path with the real mouse
- [x] Window opens centered inside the free screen area, cannot shrink below 480 × 520; checked at 100, 125 and 150 % scale
- [x] Build-Windows.cmd: one double-click tests, builds and makes Playmaker-Setup.exe (21 MB), installs it and copies it to the Desktop

## Windows installer (Playmaker-Setup.exe, tested on this PC)
- [x] Downloaded copy: SmartScreen "Windows protected your PC", More info, Run anyway. Then one page with Install, no administrator prompt, and Finish with Launch Playmaker
- [x] Desktop and Start menu shortcuts with the icon; made a play on the FIBA floor, watched it in Cinema, exported a 3D MP4 (100 frames decoded, encoder DLL loaded from the install folder), closed and reopened from the Start menu
- [x] Double-click a .footwork and a .playmaker file (folder "pasta ção") opens them in Playmaker
- [x] Install over a running Playmaker closes it and keeps the saved work
- [x] Uninstall, also while the app is open: removes the app, shortcuts, file types and uninstall entry. Asks whether to delete saved work; No keeps it and a reinstall finds it, Yes deletes it
- [x] Wizard follows the Windows language; Portuguese and Chinese shown correctly
- [x] Installed app loads only its own folder and C:\Windows. No Windows Sandbox on Windows 11 Home, so not tried on a clean PC

## Performance
Read-only Pixel 4 emulator with the PC's graphics card, release, 1080×2400, whole screen. Not a real phone.
- [x] Plays: Classic 60 fps, with fans 60. Cinema 58, with fans 51 at first, then 60 after it lowered its detail by itself
- [x] Close views: Classic 60 fps. Cinema 57 to 58 for the body and 52 to 53 for the feet, measured while it lowers its detail

## Energy wall (2.7)
- [x] Option per play (new play, play details, Appearance menu in 3D) and default for new plays, off by default, saved and shared only when on
- [x] Glass pane in front of the screener, turning with the body: rises as they slow into the screen, stays while it is held, fades as they run off. Several at once. Seen in Classic and Cinema from four seats, with fans, on plain, FIBA and wood floors (tool/still.dart). test/acting_test.dart checks timing and saving

## Captions (2.7)
- [x] Per slide in Plays, Footwork and Ball Handling (slide menu or slide bar, Caption). None by default, separate from the name and notes, with one tap to copy either. Automatic, top or bottom place
- [x] Shown over 2D and 3D playback and in MP4 when chosen (Share asks with or without). A hide/show button while watching. Long lines warn and offer to hold the end of the slide; nothing is held unless the coach accepts
- [x] Saved and shared as caption, captionAt, captionHold; older files open. test/caption_test.dart. Seen in the real app: 2D, Classic, Cinema with energy wall, hold, hide, Footwork and Ball Handling editors, and a 1920 x 1080 MP4 from Share (13.2 s with a 2.5 s hold)

## Animations (2.7, the new default)
- [x] Plays in 3D: the body turns with weight (zero-phase smoothing of the 2D facing; 2D unchanged). Fastest turn 1787 to 688 degrees a second, 99th percentile 652 to 424
- [x] Passes: the trunk winds and unwinds at a human pace, at most 70 degrees from the hips (fastest 2451 to 1027 degrees a second). A catch near the end of a slide settles into the next one and fades into the next pass, so the ball no longer swings across the body (hand speed peak 23 to 16 m/s); the ball is the same in 2D and 3D
- [x] Hips ease down as a leg straightens instead of jolting (99.9th percentile hip jolt 140 to 105 m/s2). Planted feet still never slide. Seen before and after in still frames; test/acting_test.dart guards it
- [x] Footwork and Ball Handling close-ups measured the same way: planted feet never slide (a pivot about any point of the shoe allowed), turns at most 514 and 566 degrees a second, no drags. Two softer hip curves were tried and undone: they changed the standing pose or did not help

## Speed and size (2.7)
- [x] Icons: only the 81 used, in a 28 KB font (was 3.9 MB of Lucide fonts). Screens pixel-identical
- [x] Debug symbols kept out of the app (app.so 11.25 to 9.33 MB); native/windows.ps1 uses --split-debug-info
- [x] Memory checked by opening and closing arenas ten times: no leak (Classic with fans steady near 720 MB, Cinema near 1200 MB; Cinema memory is not returned to Windows after it closes)
- Frame rates then were measured on the Intel graphics and only for Plays; see Speed 2.7.1 for what that missed
- Tried and left out: removing flutter_scene's shader bundles (Cinema needs the physical material), re-encoding floor pictures (lower quality)

## Speed 2.7.1 (installed release, RTX 5060 laptop, 1920 x 1200 at 165 Hz, maximised)
- [x] Cause 1: Footwork and Ball Handling set the floor light on every frame. The material change made the scene ask for a repaint in the middle of Flutter's paint, so the view was painted once more in every frame (28 to 59 paints per shown frame, memory up to 6.8 GB). light() now changes the material only when the light changes, and Redraw (arena.dart) moves a request made during a frame to its end. test/redraw_test.dart fails on the old behaviour
- [x] Cause 2: the app drew on the Intel graphics (98 % busy) while the RTX 5060 idled. The runner asks for the high-performance GPU (Flutter's DXGI preference and the NVIDIA/AMD exports); after a normal installation the app draws on the RTX
- [x] Before (2.7.0 code, Intel) and after (installed 2.7.1, RTX), fps / stutters in 7 to 10 s: Footwork Classic 6 / - to 165 / 0, Footwork Cinema 2 to 165 / 0, Ball Handling Classic 5 to 165 / 0, Ball Handling Cinema 2 to 166 / 0, Plays Classic 75 to 166 / 0, Plays Cinema with 10 players, fans, shadows, wall and captions 57 / 22 to 165 / 0. 2D playback 165 before and after. 60 s of Footwork Cinema: 166 fps, no detail step, memory flat at 1.26 GB
- [x] Per frame after: UI thread 1 to 2 ms (bodies 0.03 to 0.3, scene to GPU 0.4 to 1.0), raster 1.1 to 1.8 ms, one paint per frame, no readback or rebuilding. RTX 12 to 41 % busy. In full Cinema it drops from 38 % to: fans 25, MSAA 28, bloom 29, lighting 30, grading 32, wall 33, shadows 37. Everything stays on
- [x] Pictures unchanged: the same frames on Intel and RTX differ by 0.04 of 255 on average, the close views paused at the same moment by under 0.1
- [x] Android: same fix (shared code) and the engine's one GPU frame in flight. Emulator Footwork Classic 1.3 fps before, 40 after (emulated GPU, not a phone). Fedora shares the Dart fix; the runner change is Windows only, not built on Fedora here
- Why 2.7.0 missed it: the bug came in on 29 December with the shared close view, after the last close-view benchmark; the 2.7 speed check ran only Plays (tool/performance.dart's default) and on the Intel graphics, without checking which GPU drew
- [x] Plays editor: Transition speed and Caption are small icons left of "Slide n of m", lit when set; phones under 400 px wide keep them in the slide menu
- [x] README rewritten: architecture, data model, motion, video and speed as Mermaid diagrams and charts, with pictures in media/
- Benchmark: run the installed app with PLAYMAKER_FRAMES=<file> (and PLAYMAKER_OFF=part to leave one out), play a view, then python tool/frames.py <file>. It prints fps, frame times, stutters, paints per shown frame (must be 1.0) and the cost of each part

## Windows 2.7.0
- [x] Playmaker-Setup.exe (19 MB, was 20.6) built with Build-Windows.cmd: tests pass, installs for the user without administrator, Start menu and Desktop shortcuts, .playmaker opens with a double-click, updating from 2.6.1 kept all plays, silent uninstall removes the app, shortcuts and association and keeps the plays. Visual C++ runtime bundled, no developer paths. Left installed; the installer is on the Desktop

## Android 2.7.0
- [x] Tools on Windows in C:\playmaker-build\android (Microsoft OpenJDK 21, Google command-line tools 24, checksums checked); the user accepted the SDK licence. Test APK built with PLAYMAKER_TEST_SIGNING=1 (debug key, the real key is not on this PC): 70 MB universal, 30.8 MB for arm64 phones
- [x] Tested on an Android 16 emulator: touch, caption dialog with the keyboard, 3D with the caption (now clear of the style switch), background and back, Footwork, a 3D video with captions to the share sheet
- [x] On Fedora: sh native/android.sh builds the signed APKs into dist/android (stops if the key is missing). 2.7.2 has the same certificate as the earlier APKs

## Final check 2.7.0
- [x] analyze clean, 272 tests pass. Installed app rebuilt from the final code. Sample MP4 (Spain Pick & Roll, Cinema, energy wall and captions) made with the installed app: 1920 x 1080, 11.7 s, frames checked. It is on the Desktop, not in git

## Release 2.7.2 (tag v2.7.2, built on Fedora)
- [x] analyze clean, 273 tests pass. The app from the RPM opens with its library. Not tried on a phone

## Branches
- ChatGPT-plays was already in main. ChatGPT-performance, ChatGPT-polish and screen-wall were not on GitHub when 2.6.1 was made; if they exist on Fedora, push them and merge them later

## Working on: version 2.7 (brief "Finish Playmaker completely", 30 Dec 2026)
Order: measure speed first, energy wall, captions, animations, speed work, final check, Windows installer, Android APK, clean-up and tag.
Reference reels (not in git): instagram.com/reels/DfvqXNUkrrc and DgPu3tdueZ1, fetched with yt-dlp into the session scratchpad.
- Wall (reel B 5.0 to 6.4 s, 22 to 24 s): tall clear glass panel on the screener's side across the screened defender's path, thin bright edges, lighter band near the top, faint diagonal glints. Reel A tints it gold
- Captions: heavy condensed capitals centred at the top, white line then an optional glowing gold line, in and out over about 0.13 s with a fade and a small rise. Bricolage has wdth 75 and wght 800, so no new font
- No ChatGPT branches with new work exist on GitHub
- Speed baseline before 2.7 (Windows release, Intel graphics, 1600 x 900, Spain Pick & Roll with 10 players, FIBA floor, uniforms; tool/performance.dart): Classic 141 fps, 9.7/14.2 ms per frame (median/95 %), 499 MB; Classic with fans 109 fps, 15.8/18.7 ms, 521 MB; Cinema with fans at full detail 42 fps, 45/78 ms, 886 MB; Cinema without fans 60 fps, 27/59 ms, 1211 MB; peak 1424 MB. Build and raster CPU about 1 ms: the GPU and memory are the cost. Install folder 72.8 MB (22.2 MB flutter_scene shader bundles, 20.4 MB flutter_windows.dll, 11.0 MB app.so), installer 20.6 MB
- User rule: the energy wall and captions are options, off by default, and nothing else about default behaviour changes. The better animations ARE the new default. Speed work must not change the picture

## Open
- [ ] Windows installer for 2.7.2: build it from tag v2.7.2 with Build-Windows.cmd, add it to the release as Playmaker-Windows.exe, and take "coming soon" out of the release page and README. The GitHub workflow was cancelled after waiting for a machine, so its version fix is untried
- [ ] The installer is unsigned: SmartScreen warns, and Smart App Control blocks it where it is on. Only paid code signing fixes that
- [ ] A real mid-range Android phone (Redmi Note 12 Pro+ 5G)
- [ ] Hook and turnaround releases in Footwork still look deliberate. The defender follows authored cues
- [ ] Extreme poses made by hand can still push limbs into the body. Cinema's shorts stretch at very high knees
- [ ] Coach and native-speaker review of the technique and translations

