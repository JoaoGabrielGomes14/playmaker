#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
# PLAYMAKER_BUILT=1 packs the last build again instead of building.
[ -n "${PLAYMAKER_BUILT:-}" ] || flutter build linux --release
# A version such as 3.0.0-beta.1 becomes the separate package playmaker-beta.
version=$(sed -n 's/^version: *\([^+ ]*\).*/\1/p' pubspec.yaml)
beta=0
[[ $version == *-beta* ]] && beta=1
desktop-file-validate native/org.playmaker*.desktop
mkdir -p dist/native
work=$(mktemp -d)
rpmbuild -bb --define "_tmppath $work" --define "_topdir $work" --define "project $PWD" --define "appversion ${version/-/\~}" --define "beta $beta" native/playmaker.spec
cp "$work"/RPMS/x86_64/*.rpm dist/native/
