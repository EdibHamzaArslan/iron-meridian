#!/bin/bash
# Builds the Linux and Windows games into build/. Each is a single file.
cd "$(dirname "$0")/.." || exit 1
mkdir -p build/linux build/windows
godot --headless --path . --import >/dev/null 2>&1
code=0
for p in "Linux build/linux/IronMeridian.x86_64" "Windows build/windows/IronMeridian.exe"; do
	set -- $p
	rm -f "$2"
	log=$(godot --headless --path . --export-release "$1" "$2" 2>&1)
	if [ $? -ne 0 ] || [ ! -s "$2" ] || grep -q "ERROR" <<<"$log"; then echo "$1 FAILED"; echo "$log" | grep -A2 ERROR; code=1; else ls -lh "$2"; fi
done
exit $code
