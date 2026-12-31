#!/bin/sh
# Builds the signed Playmaker APKs on Fedora with the key in .signing/.
# Run from anywhere: sh native/android.sh
set -e
cd "$(dirname "$0")/.."
export JAVA_HOME="$HOME/development/jdk-21" ANDROID_HOME="$HOME/Android/Sdk" FLUTTER_SUPPRESS_ANALYTICS=true
export PATH="$HOME/development/flutter/bin:$JAVA_HOME/bin:$PATH"
if [ ! -f .signing/playmaker.p12 ] || [ ! -f .signing/store.password ]; then
  echo "The signing key is not in .signing/. Nothing was built."
  exit 1
fi
unset PLAYMAKER_TEST_SIGNING
# A version such as 3.0.0-beta.1 builds the separate app Playmaker Beta.
version=$(sed -n 's/^version: *\([^+ ]*\).*/\1/p' pubspec.yaml)
flutter pub get
flutter build apk --release --split-debug-info=build/symbols
mkdir -p dist/android
cp build/app/outputs/flutter-apk/app-release.apk "dist/android/Playmaker-$version.apk"
flutter build apk --release --split-per-abi --split-debug-info=build/symbols
cp build/app/outputs/flutter-apk/app-arm64-v8a-release.apk "dist/android/Playmaker-$version-phone.apk"
echo "Signed APKs in dist/android:"
ls -l dist/android
