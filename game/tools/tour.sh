#!/bin/sh
# Plays the game on the real screen under virtual displays, all parts at the same time. Pictures go to out/tour-*.png.
# PARTS="home campaign" plays only those.
PARTS=${PARTS:-mission stealth close bridge jobs village patrols skills tank coat dog campaign road ending comfort finds hold feel watch day home}
cd "$(dirname "$0")/.." || exit 1
mkdir -p ../out && rm -f ../out/tour*
part() {  # The game doesn't draw while it waits, so with fixed frames game time runs faster than real time.
	HOME=$(mktemp -d) XDG_DATA_HOME=$(mktemp -d) timeout "${LIMIT:-600}" xvfb-run -a -s "-screen 0 1600x1068x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 1600x1068 --fixed-fps 60 -s tools/tour.gd -- $1 > "../out/tour-$1.log" 2>&1
	echo "exit $?" >> "../out/tour-$1.log"
}
for p in $PARTS; do part "$p" & sleep 1; done; wait
grep -hE "^ok|^FAIL|ERROR|^ +at:" ../out/tour-*.log | head -600
[ "$(grep -l "^exit 0" ../out/tour-*.log | wc -l)" -eq "$(echo $PARTS | wc -w)" ] && ! grep -qE "^FAIL|SCRIPT ERROR|SHADER ERROR" ../out/tour-*.log
