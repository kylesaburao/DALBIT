#!/bin/sh
# Runs the celebrity visits' offline tests one after another: the rules, the data, the runtime, the chef's kitchen
# visit, the photocards', the card in the hand's and its grip's tests. Each test's header names its own command, which
# the suite runner runs (not this script); every test but rules.luau loads its own Kit in memory (studio/npc/tests/kitload.luau).
# Run from the repo root.
set -e
dir=studio/services/ServerScriptService/DalbitCeleb/tests
luau "$dir/rules.luau"
for t in data runtime chef card held grip; do
	python3 studio/gates/luau_bundle.py "$dir/$t.luau" kit studio/npc/tests/kit.luau
done
