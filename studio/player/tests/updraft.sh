#!/bin/sh
# A thin runner for studio/player/tests/updraft.luau, from the repo root: runs that test with Kit's source and the
# stubs' host (studio/npc/tests/kit.luau) as its arguments through luau_bundle.py, the command in the test's own header
# (the suite runner runs that command, not this script). It writes no files under the repo.
set -e
python3 studio/gates/luau_bundle.py studio/player/tests/updraft.luau kit studio/npc/tests/kit.luau
