#!/bin/sh
# The patrol workshop: proposes other sets of routes for a mission, plays them, and prints which are worth playing, for example: game/tools/workshop.sh halden 1 10
# The numbers are the first and how many. The same number always gives the same set. "workshop.sh halden sets" judges the sets that are there.
# On GitHub, spread over machines: -f shards="1 11 21 31 41" -f run='game/tools/workshop.sh halden $SHARD 10'
cd "$(dirname "$0")/.." || exit 1
godot --headless --path . -s res://tools/workshop.gd -- "$@" | grep -v "^Godot Engine"
