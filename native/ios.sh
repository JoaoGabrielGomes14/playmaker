#!/bin/sh
# Prepares the iPhone and iPad app on a Mac with Xcode and Flutter. Run from
# anywhere: sh native/ios.sh
# Without an Apple account it can only be tried in a simulator. For a real
# device open ios/Runner.xcworkspace, choose a team under Signing, and run it.
set -e
cd "$(dirname "$0")/.."
# A version such as 3.0.0-beta.1 is the separate app Playmaker Beta.
if grep -q '^version:.*-beta' pubspec.yaml; then
  rm -f ios/Flutter/Kind.xcconfig
else
  printf 'APP_ID = org.playmaker\nAPP_NAME = Playmaker\nAPP_ICON = AppIcon\n' > ios/Flutter/Kind.xcconfig
fi
flutter pub get
flutter build ios --release --no-codesign
echo "Built without a signature in build/ios/iphoneos. No device takes it like that."
