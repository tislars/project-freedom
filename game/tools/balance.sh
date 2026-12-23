#!/bin/sh
# Plays AI against AI on every map, four processes at a time, and sums up. GAMES=6 per process.
cd "$(dirname "$0")/.." || exit 1
mkdir -p ../out && rm -f ../out/sim-*.log
for m in ${MAPS:-halden kestrel}; do for f in 0 100; do
	godot --headless --path . -s tools/simulate.gd -- --map=$m --from=$f --games="${GAMES:-6}" --show=1 > "../out/sim-$m-$f.log" 2>&1 &
done; done
wait
if grep -l "ERROR" ../out/sim-*.log; then exit 1; fi
for m in ${MAPS:-halden kestrel}; do
	echo "$m: player won $(cat ../out/sim-$m-*.log | grep -c 'winner=0') of $(cat ../out/sim-$m-*.log | grep -c 'winner=')"
done
grep -ho 'slowest_plan=[0-9]*ms' ../out/sim-*.log | sort -t= -k2 -n | tail -1
