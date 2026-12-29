Read SPEC.md (revisions at end), PROGRESS.md, DECISIONS.md and recent git log at session start.
Run the app and tests before changes. Finish one piece, test, update PROGRESS.md and commit.
Tick only tested work. Keep session files short and current. No other documentation.
Change SPEC only for user changes. Use real .git with approval. Do not use .history.
export JAVA_HOME=$HOME/development/jdk-21 ANDROID_HOME=$HOME/Android/Sdk FLUTTER_SUPPRESS_ANALYTICS=true
export PATH="$HOME/development/flutter/bin:$JAVA_HOME/bin:$ANDROID_HOME/cmdline-tools/19.0/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"
Flutter commands: flutter pub get, flutter run -d linux, flutter analyze, flutter test
Build the Fedora RPM with native/fedora.sh (output in dist/native) and the APK with flutter build apk --release. On Windows run Build-Windows.cmd.
lib/model.dart holds plays and motion, court.dart painting, storage.dart files and sharing, editor.dart the editor and playback, main.dart theme and library.
floors.dart holds floor pictures, share.dart sharing, video.dart and native/video MP4 export, acting.dart 3D poses, arena.dart the 3D scene, animate.dart its cameras, language.dart translations.
footwork.dart holds the Footwork solver, lessons.dart its moves, phrases.dart their translations, studio.dart its camera and guides, practice.dart its library and editor.
handling.dart holds the Ball Handling engine, skills.dart its moves and ready-made movements, words.dart their translations, court_side.dart its camera and handles, workshop.dart its library and editor.
Add a move by writing one Take for the right hand in skills.dart and listing it in catalogue. test/handling_test.dart checks it.
tool/moves.dart renders any sequence of moves.
tool/review.dart renders one drill per movement for close inspection.
Keep signing material private. Never accept Android licenses on behalf of the user.
Alcove source is in ../Discord Project. Use isolated demo data only, never modify Alcove.
