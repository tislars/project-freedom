#!/bin/sh
# Plays scripted battles and the menu on the real screen under virtual displays, at the same time. Pictures go to out/tour-*.png.
cd "$(dirname "$0")/.." || exit 1
mkdir -p ../out && rm -f ../out/tour*
part() {
	HOME=$(mktemp -d) XDG_DATA_HOME=$(mktemp -d) timeout "${LIMIT:-400}" xvfb-run -a -s "-screen 0 1600x1068x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 1600x1068 -s tools/tour.gd -- $1 > "../out/tour-$1.log" 2>&1
	echo "exit $?" >> "../out/tour-$1.log"
}
part battle & sleep 1; part conditions & sleep 1; part menu & sleep 1; part large & wait
grep -hE "^ok|^FAIL|ERROR|^ +at:" ../out/tour-*.log | head -150
[ "$(grep -l "^exit 0" ../out/tour-*.log | wc -l)" -eq 4 ] && ! grep -qE "^FAIL|SCRIPT ERROR|SHADER ERROR" ../out/tour-*.log
