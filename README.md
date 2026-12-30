# Playmaker

A basketball app for coaches with three sections in one library: Plays (FIBA court diagrams, 2D and 3D playback), Footwork (step-by-step moves) and Ball Handling (dribble moves). It works offline and exports MP4 videos. It runs natively on Fedora, Windows and Android, built with Flutter.

## Install

- **Windows:** double-click `Playmaker-Setup.exe`. If Windows shows "Windows protected your PC", click **More info**, then **Run anyway**. Then click **Install**. You don't need an administrator password. Saved plays are kept when you update.
- **Fedora:** `sudo dnf install ./playmaker-<version>.rpm` (it pulls in `openh264` for video).
- **Android:** install the signed `Playmaker-<version>.apk` (any phone) or `Playmaker-<version>-phone.apk` (smaller, for 64-bit ARM phones).

## Build

- **Windows installer:** double-click `Build-Windows.cmd`. The first run installs the free tools it needs and shows one administrator prompt for Visual Studio. It also asks you to turn on Developer Mode in Settings. It tests and builds the app, then puts `Playmaker-Setup.exe` in the project folder and on the Desktop. If Smart App Control is on, it blocks Flutter's build tools, so turn it off first.
- **Fedora package:** `native/fedora.sh`, output in `dist/native`.
- **Android:** `sh native/android.sh` on Fedora, output in `dist/android` (needs the private signing files, which are not in git).
- **Tests:** `flutter analyze lib test tool` and `flutter test`.

SPEC.md holds the requirements, PROGRESS.md what has been tested, and DECISIONS.md why things are built the way they are.
