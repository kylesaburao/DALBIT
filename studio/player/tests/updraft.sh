#!/bin/sh
# Runs studio/player/tests/updraft.luau against the repo's current Kit, Plan and SkyGardenPlan: copies
# studio/build/Kit.luau with the Roblox stubs of studio/npc/tests/kit.luau (their one source, between its BEGIN STUBS
# and END STUBS markers) in front, and Plan beside it, into studio/player/tests/.kitcheck/ (generated, ignored), then
# runs the test. Each copy is written under a name of its own and moved into place, so a run reading it (tipsy.sh's
# and sprint's share the folder) never sees a part-written file. Run from the repo root: sh studio/player/tests/updraft.sh
set -e
dir=studio/player/tests/.kitcheck
mkdir -p "$dir"
{ sed -n '/^-- BEGIN STUBS/,/^-- END STUBS/p' studio/npc/tests/kit.luau; python3 studio/gates/kit_source.py; } > "$dir/Kit.luau.$$"
cp studio/build/Plan.luau "$dir/Plan.luau.$$"
mv -f "$dir/Plan.luau.$$" "$dir/Plan.luau"
mv -f "$dir/Kit.luau.$$" "$dir/Kit.luau"
luau studio/player/tests/updraft.luau
