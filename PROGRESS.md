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
- [x] RPM installed system-wide by the user (2.1.0)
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

# Technique revision (branch ChatGPT, merged)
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

- [x] Reviewed and merged into main as 2.2.0. 60 tests, invented plays now include every option. RPM run unpacked, APK updated an older install, 60 fps with 11 players on the emulator, 3D MP4 made on both
- [x] Fixed in review: knees flipping on turns, hands chasing a flying ball, rushed handoffs, hips dropping on impossible speeds, a layup out of range moving a hand-placed player

Known limits: no collision solver, so crowded players and screens can overlap. A distant handoff becomes a short toss. Several ball actions in one short slide still look rushed. Screen targets are inferred.

# Drawing order (2.2.1, pause in 2.2.2)
- [x] A pass drawn before a run leaves from where the passer stood, in the editor, 2D, 3D, MP4 and the next slide
- [x] Reproduced first with mouse and touch, then drawn again on both, undo and redo. A play saved by 2.2.0 opens corrected
- [x] Straight, curved and dribbled routes, bounce passes, moving receivers, catch, pass and go, edits, saving (automated)
- [x] Half a second of pause after the pass before the run, with an earlier release so the run is no faster

# Language and About
- [x] Persistent Language page, European Portuguese, Simplified Chinese, German, Russian
- [x] Localized library, editor, playback and sharing, About last with author and GitHub

- [ ] Native speakers should review coaching terms. Error messages stay in English

Next: the user runs Build-Windows.cmd on a Windows PC, then fix what it finds and test video and 3D there. Try the APK on the Redmi, above all crowded plays, video and speed.

# Animation and graphics review (ChatGPT-animations)
- [x] Linux launch, 110 tests, six examples and three drills at eight seats, two-angle technique sequences before changes.

Baseline observations
- Fast heels tuck tightly under the seat, slow runners still pump bent arms. Feet narrow in cuts and the torso stays high into stops. Shuffles chatter. Little difference between starting, chasing and settling.
- Idle players hang their arms straight down after passes. Defenders stare through cutters. The screen arrives late and releases abruptly. Hands bunch during close exchanges, dribbles stay on the right, and follow-through snaps back down.
- Shoulders and thighs look like separate tubes. Mitten hands, blank shoes, flat shorts and neck holes stand out. The pale player disappears into the wall.
- Bright void around a flat slab, solid cutout shadows, loud rings, thin flickering court lines. Ball seams read as a grid. Spindly support, faint rigid net, no sense of impact or spectators.
- [x] Gaits, stops, turns and off-ball reactions. Two views of walk, sprint, cut, jump and stride stops, retreat, screen and slide. Shortened the last stride and lowered heel recovery after review. 20 motion tests.
- [x] Ball handling and transitions. 22 pose tests and two-angle checks of cross, catch, pass, shot, pull-up, handoff and layup. Moved the low crossover ahead of the knees and anchored the wrist after release.
- [x] Lighting, contact shadows, floor, ball and hoop. Checked release and net every 50 ms from two views, closed the lower cord and hid obstructing rear braces. 22 tests.
- [x] Improved default mannequins and optional uniformed grey players. Two-angle sequences, height-aware gaze and narrower finger spacing on second pass. 113 tests then 32 pose and storage checks on the adjustment.
- [x] Optional six-row stands, GPU fan reactions and automatic row reduction. Both settings through disk, shared files and old plays. 113 tests, analyzer clean.
- [x] 512 frames across all eight seats, both styles, stands on and off, half and full court (1, 4, 10 and 14 players). Fixed protruding aisle steps.
- [x] Camera matrix, video, emulator measurements and builds. Signed release APK verified, installed and launched in the read-only emulator. Packages copied to dist/animation.

## For review — ChatGPT-animations
- See lib/model.dart for shared bounces, lib/acting.dart for pressure, individual gaits, stops and recovery. No change to route timing, action order or the pause after passing.
- lib/arena.dart, lib/stands.dart and assets/*.fmat contain the original meshes, lighting and crowd. Added vertical gaze, help-side stance, protected crossovers, contact pools and directional net recoil. lib/main.dart and Look expose and persist both options.
- [x] 113 tests, analyzer, RPM digest and seven decoded H.264s under dist/animation/videos. tool/review.dart accepts a drill and matrix for all combinations.
- [x] tool/performance.dart, release Pixel 4 emulator (host GPU, 1080×2400, 10 uniformed players). After warmup, off/on 59.76/59.56 fps, p95 build 1.78/1.99 ms and raster 16.92/16.98 ms. Desktop GPU contention during simultaneous exports gave 51.97/38.78 fps.
- [ ] Physical Redmi and Windows untested. No collision solver. Tight handoffs and arms can overlap, very fast paths can slip, short successive actions look hurried. The net response is procedural. Camera changes can pop whole stands into view.

# Second 3D style (branch Claude-animations)
References: two portrait reels of a Spain pick-and-roll (35 s and 61 s, 1080x1920, 30 fps), viewed as whole-video sheets and 7.5 to 10 frames a second around the pop and shot, roll and finish, screens and help. Not in git.

What gives them their feel
- Timing: bursts between held poses. Fast first step, short braking step, then a settled stance that still shifts weight. The catch turns straight into the dip, about 0.3 s from catch to set and 0.2 s to release. The follow-through is held for about half a second, then the arms fall loosely.
- Weight: hips drop well before a stop or shot, long split strides with a straight push-off leg, trunk leaning into the run, defenders low and wide with arms out. Everyone turns the hips before the feet.
- Characters: tall and slim, about 7.5 heads, long smooth tapered limbs, sculpted shoulders, fitted tank top, loose shorts with a contrast hem and side stripe, high-contrast shoes with a dark sole.
- Light: a dark arena with a warm pool on the court, one high key light, soft shaped shadows a body length long, shoes darkened where they touch, light streaks on the varnish, edges fading to dark.
- Court: visible boards, strong painted lane, clean white lines, dark padded stand, dim silhouettes behind.
- Camera: high, 35 to 50 degrees down, slow drift and push-in. Effects are floor arrows and labels, which explain a narrated video and are not part of a coach's play.

Missing in our view: real cast and self shadows, dark surroundings and light falloff, varnish reflections, one continuous body instead of separate parts, cloth shape, captured motion (weight shift, hip and shoulder counter-rotation, relaxed arms), deep loading and held follow-through, the floor ring removed.

Done
- [x] Both videos studied, 113 tests green before changes
- [x] tool/capture.dart makes assets/motion.bin from nine CMU captures
- [x] lib/performer.dart: captured movement over the shared timeline, planted steps, hands on the ball
- [x] tool/sculpt.dart makes assets/figure.bin: one skinned body, both character types, two levels of detail
- [x] lib/cinema.dart: dark hall, one key light with real shadows, varnished floor for every floor choice, hoop, net and fans
- [x] Run, stop, catch and shoot compared with the videos, then every other movement in closely spaced frames
- [x] Switch in the 3D view, in Colors and looks and for videos. Same moment and seat, also during playback, saved per play, in all languages
- [x] Detail drops by itself, judged by the time between frames (tested), and starts lighter on Android
- [x] Every seat with both character types, fans on and off, plain, wood and FIBA floors, full court with 14 players
- [x] First style unchanged: 72 close-ups match the build from before this branch, as closely as two runs of one build match
- [ ] A real phone. Only an emulator on this computer's graphics card was measured

## For review: Claude-animations
What changed: a second 3D style, "Cinema", beside the first, now called "Classic". Old plays and new plays open in Classic until the coach switches.

Shared files changed
- lib/acting.dart: loads performer.dart, and three optional settings for a deeper stop and a longer hold after a shot
- lib/arena.dart: opens the style of the play, shapes used by both styles moved to functions, background and digits split out, frame gap for slow phones
- lib/model.dart: `Look.style`, written only when it is not the first style
- lib/editor.dart, lib/animate.dart, lib/share.dart, lib/main.dart: the switch, the choice when making a video, the frame gap, movement data credit in About
- lib/language.dart: three new texts. assets/fans.fmat: a brightness for the dark hall
- tool/review.dart and tool/performance.dart: both styles

Likely merge conflicts (dry run against main 4897150)
- lib/arena.dart: ball and cone shapes, and the arguments of `Arena.open` (keep both `style` and `study`)
- lib/main.dart: imports, and the 3D part of Colors and looks. tool/performance.dart. The three session files
- NOT reported by git: main renamed `_bend` to `bendJoint`. Rename it in lib/performer.dart too, or it will not compile
- Footwork and Ball Handling on main have scenes of their own, which stay in the first style

Performance (Spain Pick & Roll with ten players, release build, Pixel 4 emulator on this computer's graphics card, 60 Hz)
- Classic: 60 frames a second, with and without fans
- Cinema at full Android detail with fans: 47 to 49 at first. It then gives up detail by itself, and holds 60 at the lightest level, reached within seconds if needed. Without fans: 53 to 54 at first
- Building a frame takes 1.2 ms (95%: 1.9 ms) against 1.0 ms. Memory 137 MB. Another program was using the processor in one of the two runs
- Leaving unused lighting out of the release shaders is what made it usable: the first build started near 45
- Switching in the debug app without a graphics card: first picture after 20 to 830 ms

Outputs, not in git: dist/native (RPM and signed APK, version still 2.2.2) and dist/comparisons (four MP4s, both styles in one MP4, and pictures beside the reference videos)
Unfinished or uncertain
- A real mid-range phone and Windows are untested for this style
- The camera does not move by itself and there are no arrows or labels as in the videos, so that switching keeps the angle
- Floor reflections are painted light, not mirrored players. Cloth follows the body and does not swing. Shoulders crease a little with the arms straight up
- Players still walk through each other when their paths cross
