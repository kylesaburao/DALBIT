#!/bin/sh
# TRANSITIONAL FEED, to be removed once its readers have moved to their own Kit (the Kit fix, 2026-11-01): writes the
# stubbed Kit copy studio/npc/tests/.kitcheck/Kit.luau (studio/build/Kit.luau with the Roblox stubs of
# studio/npc/tests/kit.luau, their one source between its BEGIN STUBS and END STUBS markers, in front) and Plan beside
# it, for the other owners' tests that still read them: studio/club/tests/clubclient.luau, dance.luau, dancehud.luau,
# djplan.luau, glasshold.luau and guest.luau; studio/services/ServerScriptService/DalbitBars/tests/run.sh (rules.luau,
# tower.luau); and studio/services/ReplicatedStorage/DalbitFood/tests/grill.luau. Their headers run it before them. Each copy is written
# under a name of its own and moved into place, so a run reading it never sees a part-written file. It runs no test:
# kit.luau loads its own Kit (its header names its command). Run from the repo root.
set -e
dir=studio/npc/tests/.kitcheck
mkdir -p "$dir"
{ sed -n '/^-- BEGIN STUBS/,/^-- END STUBS/p' studio/npc/tests/kit.luau; python3 studio/gates/kit_source.py; } > "$dir/Kit.luau.$$"
cp studio/build/Plan.luau "$dir/Plan.luau.$$"
mv -f "$dir/Plan.luau.$$" "$dir/Plan.luau"
mv -f "$dir/Kit.luau.$$" "$dir/Kit.luau"
