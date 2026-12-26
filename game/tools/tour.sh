#!/bin/sh
# Plays scripted battles and the menu on the real screen under virtual displays, at the same time. Pictures go to out/tour-*.png.
# PARTS="menu papers" plays only those.
PARTS=${PARTS:-mission stealth bridge jobs skills campaign battle conditions menu telegram specialists papers}
cd "$(dirname "$0")/.." || exit 1
mkdir -p ../out && rm -f ../out/tour*
part() {
	steady=; case "$1" in mission|stealth|bridge|jobs|skills|campaign) steady="--fixed-fps 60" ;; esac  # Those parts don't draw while they wait, so game time runs faster than real time.
	HOME=$(mktemp -d) XDG_DATA_HOME=$(mktemp -d) timeout "${LIMIT:-600}" xvfb-run -a -s "-screen 0 1600x1068x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 1600x1068 $steady -s tools/tour.gd -- $1 > "../out/tour-$1.log" 2>&1
	echo "exit $?" >> "../out/tour-$1.log"
}
for p in $PARTS; do part "$p" & sleep 1; done; wait
grep -hE "^ok|^FAIL|ERROR|^ +at:" ../out/tour-*.log | head -600
[ "$(grep -l "^exit 0" ../out/tour-*.log | wc -l)" -eq "$(echo $PARTS | wc -w)" ] && ! grep -qE "^FAIL|SCRIPT ERROR|SHADER ERROR" ../out/tour-*.log
