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

# Footwork (ChatGPT-footwork from 801fd52)
- [x] Up-and-under solver and close-up renders. Two passes at four angles. Fixed feet framing, defender stance and wrist recovery. Mirrored contact, reach and timing tests pass.
- [x] Isolated move storage, JSON and pivot hint. Four tests. Inspected numbered overlays on wood from four cameras.
- [x] Library, placement pad, precise values, notes, orbit, mirror and repeat. Recreated all nine moments via editor widgets and compared saved values. Simulated mouse and touch made three moves each. Fixed vertical shoe dragging and Russian phone overflow. 24 previous interface tests pass.
- [x] Six post lessons including the two reads off a Dream Shake. Rendered 32 frames per angle from four cameras per move. Corrected airborne weights and simultaneous foot numbering, added late contests and repeated the drop step and double fake. 12 editor and motion tests passed.
- [x] Corrected the defender’s crossed arm targets, checked the additional rear view and added a reach and handedness test.
- [x] Forward and reverse pivot, jab to shot and defensive drop. Five cameras × 32 frames per lesson. Retested the slide with lower steps and more active hands. 14 motion and file tests.
- [x] Stride stop, jump stop on step two, layup and Euro step. Two sets of 640 frames. Lengthened toe support and kept the driving knee up through release. All 14 lessons checked for timing, reach, mirrored ball and foot positions, and file round trip.
- [x] Resumed after interruption. Linux app launched and 135 tests passed including 113 existing tests.
- [x] Copy and share the displayed side. Compared saved mirrors of all 14 lessons and rendered the mirrored Euro step. Exercised Share, Copy & edit, reopen and Import with a temporary file replacing the chooser.
- [x] Tested extreme weight and reach, crossed heels, reversed feet and 180° turns. All 25 Footwork tests passed. Compared the stable pivot camera with the tracking version, then reframed the close-up to retain the landing.
- [x] tool/performance.dart --dart-define=FOOTWORK=true. Release Pixel 4 emulator at 1080×2400, full-screen Dream Shake with guides and defender. After the hand fix whole body and Feet averaged 60.00 and 59.91 fps, p95 build 1.04 and 1.11 ms, raster 17.05 and 16.96 ms.
- [x] Cleared wrist artifacts, rounded the fingers and relaxed the arms after landing. Rechecked 192 detailed frames, a release Android capture and 21 motion tests. Analyzer clean.
- [x] Tested a three-second release, checked rim contact from the rear and side, and verified net response and floor clearance. 22 motion and file tests.
- [x] 14 editable samples and H.264 exports in dist/footwork/videos. All decoded at 1920×1080, 30 fps. Durations within the last-frame allowance. Inspected seven frames per file.
- [x] Localized the main controls, tested library, viewing, copying and editing at 320×640 in four additional languages. Eight widget tests passed. Lesson text and on-court annotations remain English.

## Earlier Footwork review (2.2.2)
- lib/practice.dart holds the separate library, viewer and slide editor. lib/lessons.dart has 14 editable drills. lib/footwork.dart solves contacts, arms, weight and the reactive defender. lib/studio.dart draws the same camera and guides live and in films. lib/storage.dart keeps moves separate. The play clock and action sequencing are unchanged.
- Added matching shoe and guide colors, a stable camera during pivots, a pressure readout, repeat range, precise measurements and copies that keep the displayed shooting side. All geometry is original.
- [x] Linux launch, analyzer clean, 143 tests passed including all 113 pre-Footwork tests. Verified the RPM digest and launched the extracted package with a mirrored Euro step. The stored move matched the shared file byte for byte.
- [x] Verified the release APK signature and installed it on the read-only Pixel 4 emulator. Edited a copy by touch and recovered the moved shoe after force-stop. Imported the Fedora Euro step, orbited and mirrored it. A new MP4 reached the share sheet. Replayed Spain Pick & Roll in 2D and switched 3D cameras.
- dist/footwork holds the RPM and APK, screens/ and videos/ with matching .playmaker files. Packages retain the project version 2.2.2. dist/animation holds the earlier branch builds and comparison clips. Generated outputs stay local.
- The placement pad is quick for simple steps. Precise sequences take scrolling on a phone. Fast reversals in the double fake can look deliberate, and the defender follows scripted cues. A custom pose can still intersect itself or the defender. Pressure is illustrative and travel warnings rely on the coach marking possession correctly.
- [ ] Physical Redmi, Windows, external recipient delivery and a live coach session remain untested. Android offered no receiving app for the editable file. No external files were sent. Check phone rendering, both share formats and terminology with a coach before release.

# Footwork export and animation revision
- [x] Started on ChatGPT-footwork at 6b87efc. No pending tracked edits. Linux launched and all 143 tests passed.
- [x] Preview the exact MP4 frame, current camera or preset, speed, footprints, guides and defender. Exercise progress and cancellation.
- [x] Versioned .footwork files, independent settings, platform associations, update or copy, safe validation and desktop–Android round trip. Retain play compatibility.
- [x] Part 1. Fedora and Android native H.264 at 1920×1080, 30 fps. Cancel removed the partial film on both. Inspected preview against encoded frames at start, midpoint and end of Side 1×, mirrored Feet 0.5× and custom 1.5×. Normalized pixel difference 0.96–1.18%. Nine UI tests and analyzer passed.
- [x] Part 2a. Version 2 preserves identity and viewing settings. Mirrored copies retain their shooting hand. Legacy files still open. All 24 model tests passed.
- [x] Part 2b. Eight UI tests passed, including damaged input, Keep both, Cancel and Update. Analyzer clean. Fedora export with automated destination → Android Downloads tap → touch edit → native share to a local test receiver → Linux launch. Only the two edited coordinates differed. Reopened data matched the returned bytes. Android recognized duplicates of both file types. Windows registration added, untested.

- [x] Part 3. Compared all 14 moves with the baseline frames from side, front, behind and close-up. Hips lead turns, feet roll, landings give. Fakes hold a beat. The defender dips, jumps in a true arc, lands, shuffles back from drives and jabs and contests with the hand near the ball. Smooth knees, padded shoe collars, one label per foot, and no made ball across the front lens.
- [x] Part 4. Footwork, 2D and 3D films with stands on Fedora and Footwork film on the Android emulator, all decoded. Emulator (host GPU) 60 fps with stands and in both Footwork views.

# Review and merge (2.3.0)
- [x] Merged ChatGPT-animations after fixing a hard edge in the 3D background. 113 tests on main.
- [x] Footwork is a section of the library: sidebar entry on a PC, Plays | Footwork switch on tablet and phone, shared search, Import and New buttons. Same header, cards, menus and dialogs as plays. Undo and redo in its editor.
- [x] Lessons, warnings, foot letters and guides in all five languages. Copies and videos keep the chosen language.
- [x] Uniforms and stands can be switched inside the 3D view. Edit play has two columns on a PC. Your picture no longer looks selected when it is not.
- [x] Checked at 1280×800, 800×1100, 412×880 and 880×412, light and dark, and by touch on the emulator. Plays saved by 2.0 open and play. Update from 2.2.2 keeps all plays.
- [ ] Untested: Windows, a real Redmi, a coach's opinion of the moves. Coaching terms need a native check.

Next: run Build-Windows.cmd on a Windows PC and test video, 3D and Footwork there. Try the APK on the Redmi, above all stands and Footwork speed.

# Ball Handling (branch ball-handling)
- [x] Engine: 23 moves for both hands as one continuous motion, checked at three speeds and in 40 random orders for sliding feet, limb length, floor, ball contact with the body and sudden jumps (automated)
- [x] Frame sequences viewed from front and side, both hands, single moves and combinations
- [x] Library, editor, settings, path map, problems with a one-tap fix, own moves, nine ready-made movements
- [x] By hand: drag on the player, typed values, timing, resets. Foot edits land exactly where dragged for every move and moment (automated)
- [x] The user's example built on Fedora, then feet in the between the legs changed by hand and viewed
- [x] Undo/redo, replace, duplicate, delete, share as .playmaker and import next to the original (automated)
- [x] Five languages at five window sizes without overflow (automated). Light and dark viewed on Fedora
- [x] MP4 of the example made on Fedora and viewed
- [x] Android emulator: build, drag a foot by touch, portrait and landscape, steady 60 fps
- [x] Both hands in the behind the back dragged by hand and stepped through. MP4 made and offered for sharing on the Android emulator
- [ ] Anything on Windows, and a real Redmi Note 12 Pro+ 5G
- [ ] Small leftovers: the ball can brush the thigh by up to 2 cm while it is picked up for a jump shot at speed. From the front camera the basket stands before the shooter

Next: run Build-Windows.cmd on a Windows PC and test Ball Handling there. Try the APK on the Redmi. Have a coach judge the form of the moves and the translated terms.

# Footwork redesign and drills
- [x] Isolated the existing ChatGPT-footwork branch in dist/ChatGPT-footwork. Clean b7649cf, Linux launched, all 148 tests passed.
- [x] Direct floor editing. Drag a toe or tap to place a stance. Draw path fits a curve and adds off-ball steps with one undo. The slide strip and plus stay visible in landscape too. Body adjustments collapse. Checked Fedora captures, both input types, five cameras, portrait and landscape, plus all 12 practice tests and analyzer. The first phone pass scrolled the path button out of reach, now pinned.
- [x] Studied nine public frame sequences and FIBA 2026 Article 25. FOOTWORK_RESEARCH.md separates observed frames from authored teaching beats. The two Instagram reels and the coaching session videos were inaccessible.
- [x] Dream Shake. Inspected both shows, pivot sweep and recovery across four cameras. Added continuous pressure and stance curves, torso counterbalance, a leading gaze, shoulder lift, hand offsets and breathing to the editor solver. All 27 model tests passed, including dense ball and shoulder samples.
- [x] Compared two passes on the Dream Shake, including cropped 1440×1080 hand frames. New Footwork-only kit and parquet shaders, toe and heel shadows, sock bands, shoe tongue, lacing and tread, jersey seams, ball channels and 12 moving finger segments per hand. Analyzer and 28 model tests passed.
- [x] Second-angle review of the post family and both pivots. Wind the heel before turning, extend hooks beside the head and keep the two Shake openings matched. Checked feet and upper bodies before and after, 28 tests passed.
- [x] Rechecked each jab, slide, stop and finish from the side and at the feet. Adjusted jab recovery, second-foot cushioning, defensive level and Euro ball sweep. Compared all 14 against originals, 28 tests passed. The ball can leave a low close crop after release.
- [x] 14 individual moves plus eight editable drills, with a Drills filter and three levels. Rendered 600 frames across five cameras in the first drill pass, sampled front, side and foot strips and revised the defensive turns. Nine drill tests and 12 practice tests passed.
- [x] Thumbnails. Rendered and inspected 22 lesson pictures, corrected phone card proportions, checked the desktop and phone library, 16 thumbnail and practice tests and clean analysis. A move can carry the current camera and time as a still or a photo cropped from the device. Automatic regenerates after edits. Old moves open without a picture.
- [x] Defensive hands. Generated 480 frames for Slide and drop, Slide shuttle and Retreat and recover at five angles, comparing selected strips to the earlier poses. The low hand now stays with the lane across the recovery and changes sides on a reversal. Mirrored continuity test, 168 tests total, clean analyzer. Rebuilt three covers and videos.
- [x] Replay after drawing. A 13-slide route on the release emulator stopped at the last hold on the first Play press. Reproduced on all three editor test sizes. Fixed the last-key preview and reran all three tests including undo.

## For review — ChatGPT-footwork
- [x] Final analyzer clean and all 168 tests passed. Verified 2.3.0 RPM digest, opened the Android return file using the extracted package, verified APK signature and installed the upgrade. On the final APK I drew the curve again by touch. The first Play press ran from the beginning through slide 13. See dist/device-final-route.png, dist/device-final-replay.png and dist/device-final-end.png.
- lib/practice.dart and lib/studio.dart map gestures to the court. Draw path produces editable off-ball steps. lib/footwork.dart holds the shared pose and contact solver. lib/drills.dart joins lessons into practice sequences. lib/footwork_cover.dart and tool/covers.dart generate personal and lesson art.
- Added a fixed plus button, toe handles, undo for a whole path, linked progressions, independent hand and gaze cues, camera stills, automatic covers and photo cropping. Footwork-specific materials, grip and detail meshes live separately. lib/arena.dart selects the study parts. Play animation, shared lighting and play materials retain their defaults.
- [x] Desktop Dream Shake to the Android release app, changed the name and camera and used a close-up as the thumbnail. The native share sheet delivered to an offline test receiver. Only name, cover and view changed. Reopened in the extracted Fedora RPM and compared bytes. Also verified Automatic, photo selection and duplicate prompts for .footwork and .playmaker.
- [x] Cancellation and side 1×, mirrored feet 0.5× and custom 1.5× video on both platforms. Compared 18 beginning, middle and end frames to preview renders at 640×360. Normalized pixel RMSE 0.0128–0.0168. Decoded 43 H.264 1080p30 files including a play with stands, plus the 1920×624 side-by-side review. Verified 22 cover payloads.
- [x] Release Dream Shake with defender, read-only Pixel 4 emulator, host GPU, two 12 s samples. Body 60.0 fps, median/p95 build 1.03/1.19 ms and raster 16.32/16.87 ms. Feet 57.7 fps, build 1.23/1.95 and raster 16.27/23.79 ms. This measures the emulator only.
- [ ] Physical mid-range Android, Windows, coach and native language review. Dream Shake, Up and under and Euro step are the most convincing. Hook and turnaround releases still look deliberate. Guard recoveries can repeat, the defender anticipates from authored cues and extreme poses can intersect. Pressure is illustrative. The teaching sessions and Instagram clips were unavailable. See FOOTWORK_RESEARCH.md for observed sequences and inferred contacts.
- Local outputs relative to this worktree are dist/native, dist/comparison.mp4, dist/before, dist/after, dist/android, dist/exports and dist/play. Desktop and device captures are in dist. No videos in Git.

# Ball Handling, second brief (branch ball-handling, not to be merged)
Used as a first-time coach at 1366×820 and 412×914. What was confusing, slow, awkward or ugly:
1. The floor does nothing when pressed. Moving means dragging 4 px dots on a corner map, which can only stretch or turn a move, so a drawn way is impossible and one drag shifts everything behind it.
2. On a phone the map covers the player or hides behind a button. The floor shows neither the way nor a single step.
3. No plus while watching. Watch, Edit and Copy & edit are three doors to one room.
4. The plus says Add and moves away. Slides have no numbers or pictures, and duplicate and delete sit in another panel than in plays.
5. A new movement asks for a choice among 23 names before anything happens. Two panels, a map and seven camera buttons stand around a small view.
6. Direction and distance are sliders with angles. Feet can only be reached after Adjust by hand, a key moment and a body part.
7. The camera follows so closely that nobody sees where the player is on the court.
8. Speed is flat (3.8 m/s for a second), falls to a 0.9 m/s crawl at each change of hand and jumps up again. That is the stop at every slide.
9. The body keeps one half squat, the free arm is stiff, and a shot ends with over a second of standing.

Plan
- [x] 1 Moving. A slide keeps points on the court. The engine fits a curve, brakes for bends, plants for sharp turns, chooses the steps and carries speed on. The floor of the main view shows start, way, points and numbered shoes, all of which can be tapped and dragged. A wide Court camera. The map is gone. Automated for walk, jog and sprint on five ways: every point passed, feet alternate, no crossed legs. Pressed, bent and shoes dragged on Linux.
- [x] 2 Slides. One row with pictures, numbers and a fixed plus, always there. Same menu, order and dragging as in plays. Changing a ready-made movement continues in a copy and says so (automated).
- [x] 3 Interface. One screen instead of Watch and Edit. One panel: the slide's few settings, or the choice of the next move. The rest under More settings. Viewed at 1366×820, 412×914 and 914×412. Five languages at five sizes without overflow (automated).
- [x] 4 Animation. A run holds 2 to 2.8 m/s through changes of hand (was 0.9), finishes come off the run (2.5 m/s to take-off, was 1.8), the body sinks onto each foot, leans with speed, arms swing from hip to chest, the shooting hand waits for the ball. Standing after a finish 0 s (was 1.3), after a jump shot 0.9 s. Measured on all nine ready-made movements and viewed in close frames from two sides, also cuts and curves drawn on the floor. No defender: it would need reactions to every move, and a poor one would teach the wrong thing.
- [x] 5 Five movements from nothing with the final build. Actions after New movement, by mouse and by touch: straight 3, curved 5, with a pivot 7, with a fake 5 (one more to fit the path when it ends beside the basket), many slides 14 by mouse (8 slides) and 17 by touch (9 slides). Finishes now shorten their run-up and turn to the basket from wherever the player was sent. All 193 tests pass, analyzer clean. A movement saved by the version before opens and plays. MP4 of a drawn movement made by the packaged Fedora app (save dialog answered by a stand-in) and on the Android emulator, both decoded. RPM and APK 2.5.0 in dist/native, before and after in dist/ball-handling.
- [ ] Left: a move that ends right beside the basket before a finish runs past the baseline until its warning is tapped. A hesitation bursts out a little fast (about 3.4 m/s). Numbers can overlap when slides end close together. Fakes have no defender to react to them.
- [ ] Untested: Windows, a real Redmi, a coach's opinion, native check of the new terms

Next: a coach should judge the motion, then decide on merging.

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
