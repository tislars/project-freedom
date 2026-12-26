#!/bin/sh
# Runs the test files four processes at a time, the biggest files first. A file that does not parse never quits by itself, hence the timeout. TESTS="test_campaign.gd test_mission_job.gd" runs only those.
cd "$(dirname "$0")/.." || exit 1
logs=$(mktemp -d)
for f in ${TESTS:-$(cd tests && ls -S test_*.gd)}; do echo "$f"; done |
	LOGS=$logs xargs -P 4 -I{} sh -c 'timeout 300 godot --headless --path . -s res://tests/run.gd -- {} > "$LOGS/{}.log" 2>&1 || echo "FAILED {}" >> "$LOGS/{}.log"'
cat "$logs"/*.log > ../out/test.log
grep -vE '^(Godot Engine|$|[0-9]+ tests, 0 failed)' ../out/test.log
awk '/^[0-9]+ tests, / { ran += $1; failed += $3 } END { printf "%d tests, %d failed\n", ran, failed; exit ran == 0 }' ../out/test.log &&
	# A script error stops a test without failing it, so look for those too.
	! grep -qE '^FAILED|SCRIPT ERROR' ../out/test.log
