#!/bin/sh
# Compares ECLIPSE's rig session's writes across a refactor: rave_golden.luau's text dump of the matrix it lists, under
# the repo's Kit. From the repo root:
#     sh studio/club/tests/rave_golden.sh [<ref>]
# With no ref it dumps the working tree to the path it prints, and that dump (about a gigabyte) is the caller's to delete.
# With a ref (golden_compare.py) it runs that ref's dump, from that tree's own harness, and the working tree's at once,
# compares them as they stream with neither written to disk, and prints GOLDEN SAME, or GOLDEN DIFF with the first
# differing lines and the warnings and coverage that differ, exiting 1. A dump that fails ends the run with its status, and
# a ref with no rave_golden.luau exits 2. Each dump takes one slot of the machine pool (machine_slot.py, and two at once for
# the ref form); waiting prints the pool's line on stderr. Not a suite: the full suite doesn't run it.
set -e
export PYTHONDONTWRITEBYTECODE=1
REF=${1-}
if [ -n "$REF" ]; then
	exec python3 studio/club/tests/golden_compare.py "$REF"
fi
OUT=$(mktemp -d)
cleanup() {
	rm -r "$OUT"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
TREE_DUMP="$OUT/tree.txt"
WARNINGS="=== WARNINGS"

python3 studio/gates/machine_slot.py -- sh studio/club/tests/rave.sh rave_golden > "$TREE_DUMP"
# the sections rave_golden.luau ends with: the warnings on, coverage included
sed -n "/^$WARNINGS\$/,\$p" "$TREE_DUMP"
trap - EXIT
echo "GOLDEN DUMP $TREE_DUMP"
