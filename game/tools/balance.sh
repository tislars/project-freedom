#!/bin/sh
# Plays AI against AI on every map in all conditions, four processes at a time, and sums up. GAMES=9 per process.
# FORCE=0 plays battles with chosen forces, and sums up per list. Another number shifts who meets whom.
cd "$(dirname "$0")/.." || exit 1
mkdir -p ../out && rm -f ../out/sim-*.log
for m in ${MAPS:-halden kestrel orrin}; do for w in ${WEATHER:-summer rain fog night winter}; do echo "$m $w"; done; done |
	xargs -P 4 -L 1 sh -c 'godot --headless --path . -s tools/simulate.gd -- --map=$0 --weather=$1 --from='"${FROM:-0}"' --games='"${GAMES:-9}"' '"${FORCE:+--force=$FORCE}"' --show=1 > ../out/sim-$0-$1.log 2>&1'
if grep -l "ERROR" ../out/sim-*.log; then exit 1; fi
sums() { awk -v key="$1" '/winner=/ { k = $key; n[k]++; if (/winner=0/) w[k]++; for (i = 1; i <= NF; i++) { if ($i ~ /^storms=/) s[k] += substr($i, 8); if ($i ~ /^bridges=/) b[k] += substr($i, 9) } }
	END { for (k in n) printf "  %-8s player won %2d of %2d, stormed %.1f, bridges %.1f per game\n", k, w[k], n[k], s[k] / n[k], b[k] / n[k] }'; }
for m in ${MAPS:-halden kestrel orrin}; do
	echo "$m"
	cat ../out/sim-$m-*.log | sums 2
done
echo "maps" && cat ../out/sim-*.log | sums 1
echo "commanders" && cat ../out/sim-*.log | sums 4
[ -z "$FORCE" ] || cat ../out/sim-*.log | awk '$1 == "force" { split($4, w, "="); n[$2]++; m[$3]++; if (w[2] == 0) a[$2]++; else d[$3]++ }
	END { for (k in n) printf "  %-10s won %3d of %3d: %3d of %3d as the player, %3d of %3d as the enemy\n", k, a[k] + d[k], n[k] + m[k], a[k], n[k], d[k], m[k] }' | sort
grep -ho 'slowest_plan=[0-9]*ms' ../out/sim-*.log | sort -t= -k2 -n | tail -1
