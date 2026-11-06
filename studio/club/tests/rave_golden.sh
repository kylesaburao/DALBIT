#!/bin/sh
# Compares ECLIPSE's rig session's writes across a refactor: rave_golden.luau's text dump of the matrix it lists, under
# the repo's Kit. From the repo root:
#     sh studio/club/tests/rave_golden.sh [<ref>]
# With no ref it dumps the working tree to the path it prints, and that dump (about a gigabyte) is the caller's to delete.
# With a ref it also extracts that ref (git archive) to a temporary folder, dumps it with that tree's own harness,
# compares the two, and prints GOLDEN SAME, or GOLDEN DIFF with the first differing lines and the warnings and coverage
# that differ, exiting 1; both dumps and the extract are deleted on exit. A ref must carry rave_golden.luau: this
# script's commit or later. Not a suite: the full suite doesn't run it.
set -e
REF=${1-}
OUT=$(mktemp -d)
ARCHIVE=""
cleanup() {
	rm -r "$OUT"
	if [ -n "$ARCHIVE" ]; then
		rm -r "$ARCHIVE"
	fi
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
TREE_DUMP="$OUT/tree.txt"
REF_DUMP="$OUT/ref.txt"
WARNINGS="=== WARNINGS"
CONTEXT=20

# the sections rave_golden.luau ends with: the warnings on, coverage included
tail_sections() {
	sed -n "/^$WARNINGS\$/,\$p" "$1"
}

if [ -z "$REF" ]; then
	sh studio/club/tests/rave.sh rave_golden > "$TREE_DUMP"
	tail_sections "$TREE_DUMP"
	trap - EXIT
	echo "GOLDEN DUMP $TREE_DUMP"
	exit 0
fi

COMMON=$(git rev-parse --path-format=absolute --git-common-dir)
ARCHIVE=$(mktemp -d)
git archive "$REF" studio | tar -x -C "$ARCHIVE"
if [ ! -f "$ARCHIVE/studio/club/tests/rave_golden.luau" ]; then
	echo "rave_golden.sh: $REF has no studio/club/tests/rave_golden.luau" >&2
	exit 2
fi
# the ref's rave.sh reads its fixed older ClubRigs from the repo's history, and its tree has no .git
(cd "$ARCHIVE" && GIT_DIR="$COMMON" sh studio/club/tests/rave.sh rave_golden) > "$REF_DUMP"
sh studio/club/tests/rave.sh rave_golden > "$TREE_DUMP"
tail_sections "$TREE_DUMP"
if cmp -s "$REF_DUMP" "$TREE_DUMP"; then
	echo "GOLDEN SAME"
	exit 0
fi
AT=$(cmp "$REF_DUMP" "$TREE_DUMP" | sed -n 's/.* line \([0-9]*\).*/\1/p')
if [ -z "$AT" ]; then
	# cmp's "EOF on <file>": one dump is the start of the other
	AT=$(($(wc -l < "$REF_DUMP") + 1))
fi
echo "first difference at line $AT"
echo "--- ref"
sed -n "$AT,$((AT + CONTEXT - 1))p;$((AT + CONTEXT))q" "$REF_DUMP"
echo "--- tree"
sed -n "$AT,$((AT + CONTEXT - 1))p;$((AT + CONTEXT))q" "$TREE_DUMP"
echo "--- warnings and coverage that differ (< ref, > tree)"
tail_sections "$REF_DUMP" > "$OUT/ref.tail"
tail_sections "$TREE_DUMP" > "$OUT/tree.tail"
diff "$OUT/ref.tail" "$OUT/tree.tail" || true
echo "GOLDEN DIFF"
exit 1
