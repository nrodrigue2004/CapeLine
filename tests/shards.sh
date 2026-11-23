#!/usr/bin/env bash
# Runs the whole suite as N shorter shards (SHARD=k/N in tests/run.luau), each through tests/run.sh's freeze
# watchdog and retries, and sums them (2026-11-23: the full suite's one long run kept hitting Lune 0.8.9's freeze).
#   tests/shards.sh build/Capeline.rbxl        (SHARDS=8 by default)
set -u
N="${SHARDS:-8}"
total_p=0
total_f=0
bad=0
for k in $(seq 1 "$N"); do
	out="$(SHARD="$k/$N" "$(dirname "$0")/run.sh" "$@" 2>&1)"
	code=$?
	echo "$out" | grep -E "FAIL|ERROR" | head -50
	line="$(echo "$out" | grep -E '^[0-9]+ passed, [0-9]+ failed' | tail -1)"
	if [ "$code" -eq 124 ] || [ -z "$line" ]; then
		echo "shard $k/$N: no result (froze or crashed)"
		bad=1
		continue
	fi
	p="${line%% passed*}"
	f="${line##*passed, }"
	f="${f%% failed*}"
	echo "shard $k/$N: $line"
	total_p=$((total_p + p))
	total_f=$((total_f + f))
done
echo "ALL SHARDS: $total_p passed, $total_f failed"
if [ "$bad" -ne 0 ]; then
	echo "some shards gave no result (not a pass)"
	exit 124
fi
[ "$total_f" -eq 0 ]
