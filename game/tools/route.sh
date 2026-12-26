#!/bin/sh
# Plays a route through a mission from tests/routes/ and prints what happens, for example: game/tools/route.sh village_fight_wait maps
# "known" tells only what your side knows, to play by hand. A path that ends in .txt is played from there.
# After the name: "maps" draws each turn, "seed=7" plays another seed, "seeds=20" gives one line for each of 20 seeds.
cd "$(dirname "$0")/.." || exit 1
godot --headless --path . -s res://tools/route_run.gd -- "$@" | grep -v "^Godot Engine"
