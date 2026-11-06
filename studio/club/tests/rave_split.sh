#!/bin/sh
# Runs studio/club/tests/rave_split.luau, one part of the rave tests (rave.luau's header names the set), through rave.sh,
# which passes it the sources. Run from the repo root: sh studio/club/tests/rave_split.sh
exec sh studio/club/tests/rave.sh rave_split
