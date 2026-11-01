#!/bin/sh
# Runs the lower bars' and the champagne tower's offline tests, each with Plan.luau and its own Kit chunk (the text
# studio/gates/kit_source.py writes) handed in through studio/gates/luau_bundle.py. Run from the repo root:
#     sh studio/services/ServerScriptService/DalbitBars/tests/run.sh
set -e
dir=studio/services/ServerScriptService/DalbitBars/tests
python3 studio/gates/luau_bundle.py "$dir/rules.luau" studio/build/Plan.luau kit
python3 studio/gates/luau_bundle.py "$dir/tower.luau" studio/build/Plan.luau kit
