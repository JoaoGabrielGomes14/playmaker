#!/usr/bin/env bash
# Run from the repository root with the Flutter toolchain on PATH.
# tool/measure.sh label [runs] [seconds of continuous playback per run]
set -euo pipefail
out="$PWD/dist/perf/${1:?run label}"
mkdir -p "$out"
if [[ ${REUSE:-0} != 1 ]]; then
    flutter build linux --release -t tool/measure.dart
    test ! -e "$out/bench"
    cp -a build/linux/x64/release/bundle "$out/bench"
fi
export XDG_DATA_HOME="$out/data" XDG_CACHE_HOME="$out/cache" XDG_CONFIG_HOME="$out/config"
for ((i=1; i<=${2:-3}; ++i)); do
    mkdir -p "$out/$i"
    date +%s%6N > "$out/$i/start"
    dbus-run-session -- "$out/bench/playmaker" "$out/$i" "${3:-0}" > "$out/$i/run.log" 2>&1
    test -s "$out/$i/metrics.json"
done
