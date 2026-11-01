#!/bin/sh
# A thin runner for studio/player/tests/updraft.luau, from the repo root: runs that test with Kit's source as its
# argument, the command in the test's own header (the suite runner runs that command, not this script). It writes no
# files. Extra arguments pass through to luau.
set -e
luau studio/player/tests/updraft.luau -a "$(python3 studio/gates/kit_source.py)" "$@"
