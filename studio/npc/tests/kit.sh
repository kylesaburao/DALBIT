#!/bin/sh
# Runs studio/npc/tests/kit.luau against the repo's current Kit: copies studio/build/Kit.luau with the test's
# Roblox stubs in front, and Plan beside it, into studio/npc/tests/.kitcheck/ (generated, ignored), then runs the
# test. Run from the repo root: sh studio/npc/tests/kit.sh
set -e
dir=studio/npc/tests/.kitcheck
mkdir -p "$dir"
{ sed -n '/^-- BEGIN STUBS/,/^-- END STUBS/p' studio/npc/tests/kit.luau; python3 studio/gates/kit_source.py; } > "$dir/Kit.luau"
cp studio/build/Plan.luau "$dir/Plan.luau"
luau studio/npc/tests/kit.luau
