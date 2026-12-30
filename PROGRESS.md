# Playmaker 2.6.0: Plays, Footwork and Ball Handling in one app
Ticked means exercised in the native app, by test or by hand. The history of each part is in git.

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

## Performance
Read-only Pixel 4 emulator with the PC's graphics card, release, 1080×2400, whole screen. Not a real phone.
- [x] Plays: Classic 60 fps, with fans 60. Cinema 58, with fans 51 at first, then 60 after it lowered its detail by itself
- [x] Close views: Classic 60 fps. Cinema 57 to 58 for the body and 52 to 53 for the feet, measured while it lowers its detail

## Open
- [ ] Windows: nothing has run there. Build-Windows.cmd is checked for syntax only
- [ ] A real mid-range Android phone (Redmi Note 12 Pro+ 5G)
- [ ] Hook and turnaround releases in Footwork still look deliberate. The defender follows authored cues
- [ ] Extreme poses made by hand can still push limbs into the body. Cinema's shorts stretch at very high knees
- [ ] Coach and native-speaker review of the technique and translations

## ChatGPT-performance from 19cdbf9
- [x] Isolated Fedora launch, 261 tests, signed baseline APK and RPM, three AOT samples with 28 screenshots/frames and three complete MP4s each in dist/perf/base. Median Cinema raster ~93 ms, floor upload and mipmaps ~200 ms per style.
- [x] Three Android AOT samples on disposable 4-core 4 GiB Android 15 host-GPU AVD, production cold launches 215/160/157 ms. Full MP4 and reference captures in dist/perf/base/phone.
- [ ] Hour-long playback, optimize and compare against both baselines, rebuild packages. Targets 100× speed, 90% less memory and storage with identical features and quality.
- [x] Shader builds, 261 tests, three Fedora runs and frame comparisons. Assets 35.56 → 18.26 MB, Cinema export 12.78 → 9.33 s. One transient first frame in DECISIONS.
- [x] Shared live courts. 261 tests, three Fedora samples and frame comparisons. Cinema open after Classic 465 → 181 ms (plays), 366 → 46 ms (feet), 391 → 23 ms (ball). First opens unchanged.
- [x] Cinema buffers 11.38 → 5.43 MB on live desktop uniforms, RSS with both styles 305 → 296 MB. Verified 172,109 triangles, 261 tests, three release runs, screenshots and MP4s.
- [x] Bounded label layout reuse. Three Fedora runs and 261 tests. Drag 587 → 496 µs, 2D 314 → 222 µs vs original medians. Check frame tails in final controls.
Next: sparse play storage, confirm main can still read every field.
