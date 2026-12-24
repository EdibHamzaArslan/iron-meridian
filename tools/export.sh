#!/bin/bash
# Builds the Linux and Windows games into build/<version>/. Each is a single file.
# The version is config/version in project.godot. An existing version is never overwritten.
cd "$(dirname "$0")/.." || exit 1
version=$(sed -n 's/^config\/version="\([0-9.]*\)"$/\1/p' project.godot)
[ -n "$version" ] || { echo "No config/version in project.godot"; exit 1; }
out="build/$version"
if [ -e "$out" ]; then echo "$out already exists. Raise config/version in project.godot first."; exit 1; fi
mkdir -p build
tmp=$(mktemp -d "build/.unfinished-XXXXXX") || exit 1
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/linux" "$tmp/windows"
godot --headless --path . --import >/dev/null 2>&1
for p in "Linux linux/IronMeridian.x86_64" "Windows windows/IronMeridian.exe"; do
	set -- $p
	log=$(godot --headless --path . --export-release "$1" "$tmp/$2" 2>&1)
	if [ $? -ne 0 ] || [ ! -s "$tmp/$2" ] || grep -q "ERROR" <<<"$log"; then echo "$1 FAILED"; echo "$log" | grep -A2 ERROR; exit 1; fi
done
chmod 755 "$tmp"
mv -nT "$tmp" "$out" && [ ! -e "$tmp" ] || { echo "Could not create $out"; exit 1; }
ls -lh "$out"/*/*
