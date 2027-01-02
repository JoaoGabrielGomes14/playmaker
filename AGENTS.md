Read SPEC.md (revisions at end), PROGRESS.md, DECISIONS.md and recent git log at session start.
Run the app and tests before changes. Finish one piece, test, update PROGRESS.md and commit.
Tick only tested work. Keep session files short and current. No other documentation.
Change SPEC only for user changes. Use real .git with approval. Do not use .history.
export JAVA_HOME=$HOME/development/jdk-21 ANDROID_HOME=$HOME/Android/Sdk FLUTTER_SUPPRESS_ANALYTICS=true
export PATH="$HOME/development/flutter/bin:$JAVA_HOME/bin:$ANDROID_HOME/cmdline-tools/19.0/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"
Flutter commands: flutter pub get, flutter run -d linux, flutter analyze lib test tool, flutter test
Build the Fedora RPM with native/fedora.sh (output in dist/native) and the signed APKs with sh native/android.sh (dist/android). On Windows run Build-Windows.cmd; Android tools there are in C:\playmaker-build\android, and PLAYMAKER_TEST_SIGNING=1 makes a debug-signed test APK.
iPhone and iPad (ios/, needs a Mac): sh native/ios.sh builds unsigned, bash native/ios_simulator.sh tries it in simulators, the GitHub workflow ios.yml does both. handheld in lib/version.dart means Android or iOS.
Folders: folders.dart holds the page parts and the picker of a folder, for plays and moves alike.
Shared: lib/model.dart plays and motion, storage.dart files, share.dart sharing, video.dart and native/video MP4, language.dart translations, main.dart theme and library, floors.dart floor pictures.
Shared looks: caption.dart captions and holds, icons.dart icons, strip.dart slide row and caption dialog, shelf.dart library page of Footwork and Ball Handling, animate.dart playback, cameras and style switch, film_dialog.dart video dialog, cover.dart card pictures.
QR codes: handoff.dart the pages, parcel.dart what is packed, beam.dart the fountain code, codes.dart and native/scan making and reading codes, scanner.dart and Scanner.kt the camera, tool/codes.dart measures. PLAYMAKER_CAMERA="<GStreamer source>" stands in for the webcam on Linux, such as ximagesrc of a second window.
3D: arena.dart is the scene and the Classic style, cinema.dart and performer.dart the Cinema style, acting.dart the poses of plays, stands.dart the fans, closeup.dart the close view of one player.
Plays: court.dart painting, editor.dart the editor and playback. ways.dart options of a play, several.dart selecting and mirroring, marks.dart highlights, defense.dart and guarding.dart suggested defense, rebounds and box-outs, hints.dart and advice.dart hints. plays/ holds ten coaching plays to import.
Teams: roster.dart teams and who plays, names.dart what the court shows, teams.dart the pages. No file of a play holds a name unless the coach asks for it.
Players: quiz.dart makes questions from plays, locker.dart is the app in player mode, the quiz and the watch-only view of a move.
Footwork: footwork.dart solver, duel.dart and compare.dart two moves side by side, footage.dart, screening.dart and beside.dart a real video next to a move (native/video/read_*, Clip.kt decode it), mistakes.dart usual mistakes, lessons.dart and drills.dart moves, phrases.dart translations, footwork_style.dart and footwork_grip.dart shoes and fingers, studio.dart camera and guides, practice.dart library and editor.
Ball Handling: shadow.dart the defender and the reads, dose.dart sets and rest, drilling.dart the drill page, handling.dart engine, skills.dart moves and ready-made movements, words.dart translations, court_side.dart camera and handles, workshop.dart library and editor.
Add a move by writing one Take for the right hand in skills.dart and listing it in catalogue. test/handling_test.dart checks it.
tool/moves.dart, tool/feet.dart and tool/duels.dart render close-up frames in either style, films.dart one MP4 per section, review.dart plays, still.dart still 3D frames from a job file, covers.dart the packaged pictures, performance.dart frame rates. Speed of the installed app: run it with PLAYMAKER_FRAMES=<file> (lib/bench.dart), then python tool/frames.py <file>; paints per frame must be 1.0. PLAYMAKER_LIBRARY=<folder> gives the installed app data of its own; always use it for tests by hand.
Keep signing material private. Never accept Android licenses on behalf of the user.
Alcove source is in ../Discord Project. Use isolated demo data only, never modify Alcove.
