#!/bin/sh
# Runs the lower bars' and the champagne tower's offline tests. Run from the repo root:
#     sh studio/services/ServerScriptService/DalbitBars/tests/run.sh
# rules.luau loads the stubbed Kit copy studio/npc/tests/kit.sh makes (and kit.sh runs the house's Kit checks with it,
# so Kit.Bars is checked against the rest of Kit first); then the tower's runner.
set -e
dir=studio/services/ServerScriptService/DalbitBars/tests
sh studio/npc/tests/kit.sh > /dev/null
luau "$dir/rules.luau"
luau "$dir/tower.luau"
