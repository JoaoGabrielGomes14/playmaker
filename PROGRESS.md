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
- [ ] Windows installer: NEVER BUILT. GitHub refuses the job over account billing
- [ ] Smoothness on a real Redmi Note 12 Pro+ 5G. Emulator: about 0.6 ms to build a playback frame, 0.3 ms while dragging; GPU time not measurable there

Next — once billing is fixed, run the Windows workflow (gh workflow run build.yml), fix what it finds, then try the installer on a PC. Try the APK on the phone.

# Arms, floors, video and 3D (branch animate-3d)
- [x] Part 1: attacker arms, rotation, on/off per kind, app default and per play
- [x] Part 2: wooden floor, own image, app default and per play, travels with a shared play
- [x] Part 3: Share menu, MP4 of the 2D animation made and checked on Fedora and the Android emulator
- [x] Part 4 engine test: flutter_scene in release mode on Fedora and the Android emulator, all cameras, frames read back
- [x] 3D court, characters, ball, eight cameras and controls, viewed on Fedora. 2D and 3D positions match (automated, 46 plays)
- [x] Animate button at every window size, and a clear message where 3D cannot start
- [ ] Run Animate and its speed in the finished app on Android (the APK builds, not yet run)
- [ ] 3D MP4 through the app: dialogs work, but the one scripted try on Fedora saved no file. Cause unknown (script or app), look here first
- [ ] Cancel button, full court and other speeds in videos, picture floors in 3D, light theme in 3D
- [ ] Version bump, new RPM and APK in dist/native, old features rechecked
- [ ] Windows: one script for the user's PC (untested there)
