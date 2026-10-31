#!/bin/sh
# Runs the celebrity visits' offline tests. Run from the repo root:
#     sh studio/services/ServerScriptService/DalbitCeleb/tests/run.sh
# data.luau loads the stubbed Kit copy studio/npc/tests/kit.sh makes (and kit.sh runs the house's Kit checks with it,
# so Kit.Celeb's section is checked against the rest of Kit first); then the rules, the data, the runtime, the chef's
# kitchen visit, the photocards' and the card in the hand's tests.
set -e
dir=studio/services/ServerScriptService/DalbitCeleb/tests
sh studio/npc/tests/kit.sh
luau "$dir/rules.luau"
luau "$dir/data.luau"
luau "$dir/runtime.luau"
luau "$dir/chef.luau"
luau "$dir/card.luau"
luau "$dir/held.luau"
