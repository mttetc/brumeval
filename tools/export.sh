#!/bin/sh
# Construit les versions jouables : build/Les-Cendres-de-Brumeval-<version>.dmg (macOS,
# universel, signature ad hoc) et .exe (Windows 64 bits, données intégrées).
set -e
cd "$(dirname "$0")/.."
VERSION=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
NAME="Les-Cendres-de-Brumeval-$VERSION"
mkdir -p build
godot --headless --path . --import > /dev/null 2>&1 || true
godot --headless --path . --export-release "macOS" "build/$NAME.dmg"
godot --headless --path . --export-release "Windows" "build/$NAME.exe"
ls -lh build/"$NAME".*
