#!/bin/sh
# Runs the HUD icons' checks: the offline test of the generated shapes and the generator's --check (the committed
# studio/player/client/HudIconShapes.luau matches a fresh generation from the spec). Run from the repo root:
#     sh studio/player/tests/hud_icons.sh
# It writes no files under the repo.
set -e
luau studio/player/tests/hud_icons.luau
python3 tools/hud/icon_shapes.py --check
