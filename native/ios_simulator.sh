#!/bin/bash
# Tries the app in the simulators of a Mac: sh native/ios_simulator.sh
# Pictures and results go to build/simulator.
set -e
cd "$(dirname "$0")/.."
out=$PWD/build/simulator
mkdir -p "$out"
flutter build ios --simulator --debug -t tool/ios_check.dart
app=$(ls -d build/ios/iphonesimulator/*.app | head -1)
id=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Info.plist")
failed=0
for kind in iPhone iPad; do
  device=$(xcrun simctl list devices available | grep "^ *$kind" | tail -1 | grep -oE '[0-9A-F-]{36}')
  name=$(echo "$kind" | tr 'A-Z' 'a-z')
  xcrun simctl list devices | grep "$device"
  xcrun simctl boot "$device" || true
  xcrun simctl bootstatus "$device" -b
  xcrun simctl install "$device" "$app"
  xcrun simctl launch "$device" "$id"
  data=$(xcrun simctl get_app_container "$device" "$id" data)/Documents
  # Ten minutes at most. The app says when it is done.
  for _ in $(seq 1500); do
    if [ "$(cat "$data/want.txt" 2> /dev/null)" = open ]; then
      xcrun simctl openurl "$device" "file://$data/arrives.playmaker" || true
      rm "$data/want.txt"
    elif [ -f "$data/want.txt" ]; then
      xcrun simctl io "$device" screenshot "$out/$name-$(cat "$data/want.txt").png" > /dev/null 2>&1 || true
      rm "$data/want.txt"
    fi
    grep -q '^END' "$data/check.txt" 2> /dev/null && break
    sleep .4
  done
  cat "$data/check.txt" | tee "$out/$name.txt"
  cp "$data"/*.png "$data"/*.jpg "$data"/*.mp4 "$out/" 2> /dev/null || true
  grep -q '^END' "$data/check.txt" && ! grep -q '^FAILED' "$data/check.txt" || failed=1
  xcrun simctl spawn "$device" log show --last 12m --style compact --predicate 'process == "Runner"' 2> /dev/null | grep -i 'flutter\|error' | tail -200 > "$out/$name.log" || true
  xcrun simctl shutdown "$device"
done
exit $failed
