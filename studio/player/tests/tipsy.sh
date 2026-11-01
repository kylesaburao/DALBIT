#!/bin/sh
# Runs studio/player/tests/tipsy.luau and tipsy_fx.luau one after another; each loads its own Kit in memory
# (studio/npc/tests/kitload.luau) and names its own command in its header, which the suite runner runs (not this
# script). Run from the repo root.
set -e
for t in tipsy tipsy_fx; do
	python3 studio/gates/luau_bundle.py "studio/player/tests/$t.luau" kit studio/npc/tests/kit.luau
done
