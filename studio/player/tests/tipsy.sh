#!/bin/sh
# TRANSITIONAL FEED, to be removed once studio/player/tests/sprint.luau loads its own Kit (the Kit fix, 2026-11-01):
# writes the stubbed Kit copy studio/player/tests/.kitcheck/Kit.luau (studio/build/Kit.luau with the Roblox stubs of
# studio/npc/tests/kit.luau, their one source between its BEGIN STUBS and END STUBS markers, in front) and Plan beside
# it, then runs sprint.luau, whose header runs this script. Each copy is written under a name of its own and moved into
# place, so a run reading it (updraft.sh's included) never sees a part-written file. tipsy.luau and tipsy_fx.luau load
# their own Kit (their headers name their commands). Run from the repo root.
set -e
dir=studio/player/tests/.kitcheck
mkdir -p "$dir"
{ sed -n '/^-- BEGIN STUBS/,/^-- END STUBS/p' studio/npc/tests/kit.luau; python3 studio/gates/kit_source.py; } > "$dir/Kit.luau.$$"
cp studio/build/Plan.luau "$dir/Plan.luau.$$"
mv -f "$dir/Plan.luau.$$" "$dir/Plan.luau"
mv -f "$dir/Kit.luau.$$" "$dir/Kit.luau"
luau studio/player/tests/sprint.luau
