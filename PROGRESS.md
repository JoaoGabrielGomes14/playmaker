# Native verification
Ticked means exercised in the native app, by test or by hand.
- [x] Real Git history, session files, SDK, Linux tools, Android licenses and emulators
- [x] Flutter AOT, offline (APK has no internet permission), no web technology or Python in the APK, RPM or repository
- [x] FIBA half/full court to scale, markings, boards and hoops
- [x] Unlimited numbered attackers and defenders: place, drag, remove, renumber, turn by handle, carried to later slides
- [x] Colors, number styles, shapes, cones, markers, coach, loose and owned ball
- [x] Move, dribble, pass, screen, handoff and shot with standard symbols
- [x] Tap-through splines, straight/curve toggle, control-point editing, lines start on a player
- [x] Slides: inherit, add, duplicate, delete, drag to reorder, optional names and notes
- [x] Timing: simultaneous, proportional, even arc speed, on synthetic paths and all six examples (automated)
- [x] Moving catches, dribble then pass, possession continuity, whole-play and per-slide speed
- [x] 5v5 example with every action and five slides, viewed at six moments
- [x] Library first: create, open, rename, describe, delete, star, search, sort
- [x] Undo/redo, flushed save on every edit, unfinished lines survive a kill, damaged files never hide others
- [x] Transfer: KDE save dialog, file opened on Android by tapping, update or keep both
- [x] Alcove styling compared with its real library, light and dark, desktop, tablet, phone, landscape
- [x] Signed release APK on phone and tablet emulators, process death and reopen
- [x] RPM built, unpacked and run through its launcher entry in an isolated session
- [ ] RPM installed system-wide (needs the user's sudo)
- [ ] Smoothness on a real Redmi Note 12 Pro+ 5G. Emulator: about 0.6 ms to build a playback frame, 0.3 ms while dragging; GPU time not measurable there

# Arms, floors, video and 3D (branch animate-3d)
- [x] Part 1: attacker arms, rotation, on/off per kind, app default and per play
- [x] Part 2: wooden floor, own image, app default and per play, travels with a shared play
- [x] Part 3: Share menu, MP4 of the 2D animation made and checked on Fedora and the Android emulator
- [x] Part 4 engine test: flutter_scene in release mode on Fedora and the Android emulator, all cameras, frames read back
- [x] 3D court, characters, ball, eight cameras and controls, viewed on Fedora. 2D and 3D positions match (automated, 46 plays)
- [x] Animate button at every window size, and a clear message where 3D cannot start
- [x] Animate in the finished app on the Android emulator, 60 fps with 11 players
- [x] 3D MP4 on Fedora and Android, 2D and 3D full court at 1.5x, cancel leaves no file, frames viewed
- [x] FIBA floor from the user's reference picture, in 2D, 3D and video. Lane blocks filled on every floor
- [x] Picture floors in 3D, light and dark theme
- [x] Version 2.1.0 RPM (run unpacked) and APK in dist/native. Data written by the real 2.0 app opens unchanged
- [ ] Windows: Build-Windows.cmd checked for syntax only. NOTHING has run on Windows yet

# Technique revision on ChatGPT only (local commits, no merge or PR)
- [x] Linux app, baseline footage and 38 tests before edits
- [x] Research, test and inspect frame sequences from two angles per movement
- [x] Screen approach, angle, stop, wide plant and hold
- [x] Default jump shot, set, high release, guide hand, wrist, arc and landing
- [x] Inside-line layup choice, mirrored gather, shared route and inheritance
- [x] Turn, step, pass and receive, including moving catches
- [x] Optional bounce pass with late floor contact
- [x] Handoff posture and horizontal palms
- [x] Running, cuts, stops and planted feet
- [x] Defensive slides, steady or individually active arms
- [x] Faceless mesh surfaces, joints and hands inspected at close range
- [ ] Continuous transitions and contact under every possible path combination
- [x] Mouse and touch menus, file and share round trips, legacy defaults, 2D and 3D
- [x] 18 combined plays, both baskets, 4/10/14 players, varying speeds, high release after a moving catch, 53 tests and analyzer
- [x] 15 MP4s decoded, including 5v5. RPM run unpacked. Signed APK installed and run on Playmaker_pixel_4
- [ ] Current build on mid-range Android hardware

## For review
- Local ChatGPT only. Review lib/model.dart for shared routes, contacts and timing, lib/acting.dart for footwork and poses, lib/arena.dart for shapes. lib/editor.dart and lib/court.dart handle options and diagrams.
- In Select, right-click or long-press a pass, inside shot or defender. Each defender’s setting applies throughout the play. Older files use ordinary passes, jump shots and steady arms.
- tool/review.dart generates drills and close-ups. Local dist/technique holds frames and 30 fps H.264 samples including five-3d.mp4. dist/native holds the APK and RPM with the existing version. Generated artifacts stay ignored.
- Inspect fast cuts and crowded transfers. No collision solver. A distant handoff becomes a short toss, overlapping routes can clip and compressed timing can rush plants or hand contact. Screen targets are inferred. The renderer flagged overlapping projected shadows during one export.
- Final emulator playback with 11 players averaged 60 fps in three 127-frame samples. Real Redmi, Windows, on-device MP4 export in this revision and system RPM installation remain untested.
Next: Claude reviews ChatGPT. Check crowded plays and the exports on the Redmi.

# Language and About
- [x] Persistent Language page, European Portuguese, Simplified Chinese, German, Russian
- [x] Localized library, editor, playback and sharing, About last with author and GitHub

## For review
- `lib/language.dart` contains the offline translations. `main.dart` sets the locale and adds the two settings entries. `storage.dart` keeps the choice on this device. English remains the default. Error messages and play content stay unchanged.
- Analyzer clean, 58 tests passed including switching, persistence and phone layouts. Checked all four languages on Linux. RPM and APK built in `dist/native`, screenshots in `dist/native/languages`.
- Native speakers should review coaching terminology. No physical phone or Windows checks for this change.
