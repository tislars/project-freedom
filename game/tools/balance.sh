#!/bin/sh
# Plays every mission many times with the real rules and prints how it went, one process for each mission and way.
# GAMES=40 is the number of games each, 20 if not given. FROM=1 is the first seed, JOBS=3 how many at once.
# MAPS="halden halden_b" are the missions, "_b" with the second set of routes, "_c" with the third and so on. MAPS=campaign plays whole campaigns.
# WAYS="quiet fight": quiet, ambush, open, wait, fight for the commander alone, camp to lie in wait until found, or lie to go on lying there. For a campaign also mixed.
# RESTED=1 starts every mission as after a rest, HURT=2 with two of yours at half strength. In a campaign REST=2 rests when two or more are wounded, and ROAD=second takes the second way wherever the road forks after a victory.
# TEAM="Tove Joss Ilse Rusk Petra Quill" begins a campaign with those six, TEAM=new with the six that aren't the usual ones.
# HABIT=pairs starts every mission as after that habit: pairs, old_hand, sooner or looks.
# DAY=fog starts every mission on that kind of day: rain or fog. For a campaign only DAY=none, which has no such days.
# FIND=1 has the commander fetch what lies off his way first, on the maps that have something: orrin and wendrel.
# SKILL=smoke gives that skill to each of yours who can learn it. The commander only knows how to use smoke.
# TUNE="senses.noise.2=6" tries other numbers of units.json, only for this run.
# The games are kept in out/balance/, or in OUT. "balance.sh sum FILE..." adds up files, also of several shards.
cd "$(dirname "$0")/.." || exit 1
play() { godot --headless --path . -s res://tools/balance.gd -- "$@"; }
if [ "$1" = sum ]; then
	shift
	play sum "$@" | grep -v "^Godot Engine"
	exit
fi
export GAMES="${GAMES:-20}" FROM="${FROM:-1}" OUT="${OUT:-$PWD/../out/balance}"
MAPS=${MAPS:-millbrook millbrook_b halden halden_b halden_c halden_d ostrel ostrel_b sorrel sorrel_b orrin orrin_b corvane corvane_b keldrow keldrow_b wendrel wendrel_b kestrane kestrane_b brannock brannock_b}
WAYS=${WAYS:-quiet ambush open wait fight}
mkdir -p "$OUT"
for map in $MAPS; do for way in $WAYS; do echo "$map $way"; done; done |
	xargs -P "${JOBS:-3}" -L 1 sh -c 'godot --headless --path . -s res://tools/balance.gd -- "$0" "$1" "$GAMES" "$FROM" | grep "^{" > "$OUT/$0-$1-$FROM.txt"'
set --
for map in $MAPS; do for way in $WAYS; do set -- "$@" "$OUT/$map-$way-$FROM.txt"; done; done
play sum "$@" | grep -v "^Godot Engine"
