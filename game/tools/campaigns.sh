#!/bin/sh
# Plays campaigns, computer against computer, four processes at a time. FROM=0 GAMES=5 per process, REAL=1 for real battles.
# The logs stay in out/campaigns/, so a long trial can be done in parts. Only sums up with GAMES=0.
cd "$(dirname "$0")/.." || exit 1
out=../out/campaigns${TAG:+-$TAG}
mkdir -p "$out"
[ "${GAMES:-5}" -gt 0 ] && for p in 0 1 2 3; do echo $((${FROM:-0} + p * ${GAMES:-5})); done |
	xargs -P 4 -I{} sh -c 'godot --headless --path . -s tools/campaigns.gd -- --from={} --games='"${GAMES:-5}"' --real='"${REAL:-0}"' > '"$out"'/{}.log 2>&1'
if grep -l "ERROR" "$out"/*.log; then exit 1; fi
cat "$out"/*.log | awk '
function v(key,   i) { for (i = 3; i <= NF; i++) if (index($i, key "=") == 1) return substr($i, length(key) + 2); return "" }
function pair(key, xy) { split(v(key), xy, "-") }
/^battle/ { b++; pair("units", u); hi = u[1] > u[2] ? u[1] : u[2]; lo = u[1] + u[2] - hi; worse += hi > 2 * lo; two += hi == 2 * lo; even += 2 * hi <= 3 * lo
	pair("power", p); q = p[1] > p[2] ? p[1] : p[2]; uneven += q > 2 * (p[1] + p[2] - q)
	t = v("task"); n[t]++; w[t] += v("won") == v("attacker"); map = $4; m[map]++; mw[map] += v("won") == v("attacker"); turns += v("turns"); pair("picked_up", s); saved[1] += s[1]; saved[2] += s[2] }
/^campaign/ { c++; first += v("winner") == 0; k = v("week"); week[k]++; r[v("reason")]++; early += k <= 3
	split(v("leads"), l, ","); three = l[3] == "" ? v("winner") : l[3]; kept += three == v("winner") }
END {
	printf "%d campaigns: side 0 won %d, decided by week 3 %d, ahead after week 3 and won %d\n", c, first, early, kept
	printf "  ended in week"; for (k = 1; k <= 5; k++) printf " %d:%d", k, week[k]; printf ", by"; for (k in r) printf " %s:%d", k, r[k]; print ""
	if (b) { printf "%d battles: %.1f per campaign, %.1f turns, worse than 2 to 1 in units %d%%, exactly 2 to 1 %d%%, at most 3 to 2 %d%%, worse than 2 to 1 in power %d%%\n", b, b / c, turns / b, 100 * worse / b, 100 * two / b, 100 * even / b, 100 * uneven / b
		printf "  units picked up and kept: %d of side 0, %d of side 1\n", saved[1], saved[2]
		for (t in n) printf "  %-10s %3d, attacker won %d%%\n", t, n[t], 100 * w[t] / n[t]
		for (t in m) printf "  %-10s %3d, attacker won %d%%\n", t, m[t], 100 * mw[t] / m[t] } }'
