#!/bin/sh
# Repeats the trial of ADR-059 with the real rules, one process for each approach. FIGHTS=100 is the number of fights each, 20 if not given.
cd "$(dirname "$0")/.." || exit 1
for way in front-shoot front side side-hidden village; do echo "$way"; done |
	xargs -P 4 -I{} sh -c 'godot --headless --path . -s res://tools/approaches.gd -- {} "${FIGHTS:-20}" | grep against' | sort
