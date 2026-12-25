#!/usr/bin/env bash
# Runs the whole suite as N shards, J at a time (each shard has its own lock, watchdog and retries: tests/run.sh).
#   tests/pshards.sh build/Capeline.rbxl      (SHARDS=24 JOBS=3 by default; SHARD_LIST="5 7" runs only those)
# A shard that froze every try is reported as "no result", never as a pass.
set -u
N="${SHARDS:-24}"
J="${JOBS:-3}"
DIR="${SHARD_DIR:-/tmp/capeline-shards}"
mkdir -p "$DIR"
HERE="$(dirname "$0")"
export N DIR HERE
one() {
	k="$1"
	shift
	SHARD="$k/$N" LUNE_LOCK="$DIR/lock.$k" LUNE_PAUSE="" LUNE_LIMIT="${LUNE_LIMIT:-420}" LUNE_TRIES="${LUNE_TRIES:-4}" \
		"$HERE/run.sh" "$@" >"$DIR/$k.txt" 2>&1
	line="$(grep -E '[0-9]+ passed' "$DIR/$k.txt" | tail -1)"
	echo "shard $k/$N: ${line:-NO RESULT} (${SECONDS}s)"
}
export -f one
LIST="${SHARD_LIST:-$(seq 1 "$N")}"
rm -f "$DIR"/*.txt
printf '%s\n' $LIST | xargs -P "$J" -I{} bash -c 'one "$@"' _ {} "$@"
echo "--- failures"
grep -hE "^  (FAIL|ERROR)" "$DIR"/*.txt | cut -c1-300
