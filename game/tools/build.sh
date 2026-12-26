#!/bin/sh
# Makes the web build in out/web/, and checks with built.gd that the game in it is whole.
cd "$(dirname "$0")/.." || exit 1
rm -rf ../out/web && mkdir -p ../out/web
godot --headless --path . --export-debug Web ../out/web/index.html > ../out/build.log 2>&1
[ -s ../out/web/index.html ] && [ -s ../out/web/index.wasm ] || { tail -20 ../out/build.log; exit 1; }
pack=$PWD/../out/web/index.pck
check=$PWD/tools/built.gd
log=$PWD/../out/built.log
cd "$(mktemp -d)" || exit 1  # Away from the project, so nothing is read from there.
timeout 120 godot --headless --main-pack "$pack" -s "$check" > "$log" 2>&1
code=$?
grep -E "^ok|^FAIL|ERROR" "$log"
[ $code -eq 0 ] && ! grep -q "SCRIPT ERROR" "$log"
