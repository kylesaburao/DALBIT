#!/bin/sh
# Usage: sh studio/club/tests/show/eclipse_proofs.sh [--plain] [ref]
# Proves a change leaves the venues' show core alone at compile level. It runs eclipse_dump.luau (ECLIPSE's
# EclipseRoom.build, VenueTrack.compile and RoomShow.evaluate values and hashes) and flash_probe.luau (the flash limits'
# outcome on the Hanmadang show); each one's header says what it covers and leaves out.
#
# Run by hand from the repo root; no suite runs it. With no ref it prints both dumps, and fails when one does not reach
# DONE. With a git ref it extracts the ref's studio/ to a temp folder, runs the working tree's two dump files
# over the ref's sources (through the ref's own luau_bundle.py, which reads Kit beside itself, so the ref needs only that
# runner, KitShim and the modules the dumps require), runs them on the working tree, uncommitted changes included, and
# compares. It ends with ECLIPSE PROOFS SAME, or with the first differences and ECLIPSE PROOFS DIFF.
# Each side runs its own luau_bundle.py's default flags: native code, or plain on a ref whose runner has no flags. --plain
# runs both sides on the plain interpreter through luau_bundle's switch, as a delivery's final proofs do.
# Each dump takes one slot of the machine pool (machine_slot.py).
# Exit 0: same, or printed. 1: different. 2: a dump did not finish (also ECLIPSE PROOFS DIFF), or a bad argument.
set -u

SHOW=studio/club/tests/show
GATES=studio/gates
PLAIN_ARG=--plain
DUMPS="eclipse_dump flash_probe"
SOURCES="kit studio/npc/tests/kit.luau"
MACHINE_SLOT="$GATES/machine_slot.py"
LAST_LINE=DONE
FAILURE_TAIL=5
FAILURE_WIDTH=400
MAX_DIFFS=5
EXIT_DIFF=1
EXIT_ERROR=2
SAME_TEXT="ECLIPSE PROOFS SAME"
DIFF_TEXT="ECLIPSE PROOFS DIFF"

cd "$(dirname "$0")/../../../.." || exit $EXIT_ERROR
export PYTHONDONTWRITEBYTECODE=1

if [ "${1:-}" = "$PLAIN_ARG" ]; then
	shift
	switch=$(python3 -c "import sys; sys.path.insert(0, '$GATES'); import luau_bundle; print(luau_bundle.PLAIN_ENV)") || exit $EXIT_ERROR
	export "$switch=1"
fi

if [ $# -gt 1 ]; then
	echo "usage: sh $SHOW/eclipse_proofs.sh [$PLAIN_ARG] [ref]" >&2
	exit $EXIT_ERROR
fi

TEMP=$(mktemp -d) || exit $EXIT_ERROR
trap 'rm -rf "$TEMP"' EXIT
trap 'exit $EXIT_ERROR' INT TERM

# run_dump <tree> <dump> <output file>: 0 when the dump exits 0 and its last line is LAST_LINE
run_dump() {
	python3 "$MACHINE_SLOT" --cwd "$1" --output "$3" -- python3 "$GATES/luau_bundle.py" "$SHOW/$2.luau" $SOURCES
	status=$?
	if [ $status -ne 0 ] || [ "$(tail -n 1 "$3")" != "$LAST_LINE" ]; then
		echo "$2 on $1 did not reach $LAST_LINE (exit $status):"
		tail -n $FAILURE_TAIL "$3" | cut -c 1-$FAILURE_WIDTH
		return 1
	fi
}

if [ $# -eq 0 ]; then
	for dump in $DUMPS; do
		run_dump . "$dump" "$TEMP/$dump.log" || exit $EXIT_ERROR
		cat "$TEMP/$dump.log"
	done
	exit 0
fi

COMMIT=$(git rev-parse --verify --quiet "$1^{commit}")
if [ -z "$COMMIT" ]; then
	echo "$1 is not a commit" >&2
	exit $EXIT_ERROR
fi
REF_TREE="$TEMP/ref"
mkdir -p "$REF_TREE" || exit $EXIT_ERROR
git archive --format=tar -o "$TEMP/ref.tar" "$COMMIT" studio || exit $EXIT_ERROR
tar -xf "$TEMP/ref.tar" -C "$REF_TREE" || exit $EXIT_ERROR
mkdir -p "$REF_TREE/$SHOW" || exit $EXIT_ERROR

different=0
for dump in $DUMPS; do
	cp "$SHOW/$dump.luau" "$REF_TREE/$SHOW/" || exit $EXIT_ERROR
	if ! run_dump "$REF_TREE" "$dump" "$TEMP/$dump.ref.log" || ! run_dump . "$dump" "$TEMP/$dump.tree.log"; then
		echo "$DIFF_TEXT"
		exit $EXIT_ERROR
	fi
	if ! cmp -s "$TEMP/$dump.ref.log" "$TEMP/$dump.tree.log"; then
		different=1
		python3 - "$dump" "$TEMP/$dump.ref.log" "$TEMP/$dump.tree.log" "$MAX_DIFFS" <<'PY'
# A dump's lines run to hundreds of kilobytes, so each difference prints as a window around its first changed column.
import itertools
import sys

WINDOW_BEFORE = 60
WINDOW_AFTER = 100
LABEL_FIELDS = 2

dump, ref_path, tree_path, max_diffs = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
with open(ref_path, encoding="utf-8", errors="replace") as f:
    ref_lines = f.read().splitlines()
with open(tree_path, encoding="utf-8", errors="replace") as f:
    tree_lines = f.read().splitlines()
diffs = [(i + 1, a, b) for i, (a, b) in enumerate(itertools.zip_longest(ref_lines, tree_lines, fillvalue="")) if a != b]
print("%s: %d lines differ" % (dump, len(diffs)))
for number, a, b in diffs[:max_diffs]:
    column = next((i for i, (x, y) in enumerate(zip(a, b)) if x != y), min(len(a), len(b)))
    start = max(0, column - WINDOW_BEFORE)
    label = " ".join((a or b).split("\t")[:LABEL_FIELDS])[:WINDOW_BEFORE]
    print("  line %d (%s) column %d" % (number, label, column + 1))
    print("    ref:  %s" % a[start:column + WINDOW_AFTER])
    print("    tree: %s" % b[start:column + WINDOW_AFTER])
PY
	fi
done

if [ $different -ne 0 ]; then
	echo "$DIFF_TEXT"
	exit $EXIT_DIFF
fi
echo "$SAME_TEXT"
