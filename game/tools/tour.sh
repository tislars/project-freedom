#!/bin/sh
# Plays a scripted battle on the real screen under a virtual display. Pictures go to out/tour-*.png.
cd "$(dirname "$0")/.." || exit 1
mkdir -p ../out && rm -f ../out/tour*
timeout "${LIMIT:-55}" xvfb-run -a -s "-screen 0 1600x1068x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 1600x1068 -s tools/tour.gd > ../out/tour.log 2>&1
code=$?
grep -E "^ok|^FAIL|ERROR|^ +at:" ../out/tour.log | head -40
[ $code -eq 0 ] && ! grep -qE "^FAIL|SCRIPT ERROR" ../out/tour.log
