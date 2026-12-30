#!/usr/bin/env bash
# From the project root. Only installs on the freshly created disposable AVD.
set -euo pipefail
out="$PWD/dist/perf/${1:?label}/phone"
mkdir -p "$out"
if [[ ${REUSE:-0} != 1 ]]; then
    flutter build apk --release --target-platform android-x64 -t tool/measure.dart --dart-define="SOAK=${3:-0}"
    cp build/app/outputs/flutter-apk/app-release.apk "$out/bench.apk"
fi
export ANDROID_AVD_HOME="$out/avds"
mkdir -p "$ANDROID_AVD_HOME"
name="pm_$$"
echo no | avdmanager create avd -n "$name" -k 'system-images;android-35;default;x86_64' -d pixel_4
adb start-server
device=emulator-5582
phone(){ adb -s "$device" "$@"; }
if phone get-state 2>/dev/null; then exit 2; fi
emulator -avd "$name" -port 5582 -no-window -no-snapshot -no-audio -no-boot-anim -gpu host -feature -Vulkan -cores 4 -memory 4096 > "$out/emulator.log" 2>&1 &
emu=$!
trap 'kill "$emu" 2>/dev/null || true; wait "$emu" || true' EXIT
timeout 100 adb -s "$device" wait-for-device
[[ $(phone emu avd name | head -1 | tr -d '\r') == "$name" ]]
for i in {1..120}; do
    [[ $(phone shell getprop sys.boot_completed | tr -d '\r') == 1 ]] && break
    sleep 1
done
# The AOSP debug image restricts MediaStore files to their creator.
# Use its debug daemon only after checking this is our new test AVD.
phone root
timeout 30 adb -s "$device" wait-for-device
phone shell wm size 1080x2400
phone shell wm density 440
phone shell input keyevent 82
phone shell svc power stayon true
if [[ -f "$out/../app-release.apk" ]]; then
    phone install "$out/../app-release.apk"
    phone shell 'app=$(dirname "$(pm path org.playmaker | head -1 | cut -d: -f2)"); du -ak "$app"' > "$out/install"
    : > "$out/startup"
    for i in {1..3}; do
        phone shell am start -S -W -n org.playmaker/.MainActivity >> "$out/startup"
        sleep 2
    done
    phone shell dumpsys meminfo org.playmaker > "$out/idle"
    phone exec-out screencap -p > "$out/home.png"
fi
phone install -r "$out/bench.apk"
for ((i=1; i<=${2:-3}; ++i)); do
    mkdir -p "$out/$i"
    phone logcat -c
    phone shell am start -S -W -n org.playmaker/.MainActivity --esal dart_entrypoint_args "measure,${3:-0}" > "$out/$i/start"
    for ((j=0; j<300+${3:-0}; ++j)); do
        sleep 1
        phone shell pidof org.playmaker >/dev/null || break
    done
    phone logcat -d > "$out/$i/run.log"
    grep 'PM complete' "$out/$i/run.log"
    phone pull /sdcard/Android/data/org.playmaker/files/measure/. "$out/$i/"
done
phone emu kill
wait "$emu" || true
trap - EXIT
