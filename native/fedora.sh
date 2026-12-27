#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
flutter build linux --release
desktop-file-validate native/org.playmaker.desktop
mkdir -p dist/native
work=$(mktemp -d)
rpmbuild -bb --define "_tmppath $work" --define "_topdir $work" --define "project $PWD" native/playmaker.spec
cp "$work"/RPMS/x86_64/*.rpm dist/native/
