#!/bin/sh
# Runs the HUD icons' checks: the offline test of the generated shapes and the generator's --check (the committed
# studio/player/client/HudIconShapes.luau matches a fresh generation from the spec's ICONS; the generator is the Rust
# crate tools/rs/hudicons, built and run by its wrapper). Run from the repo root:
#     sh studio/player/tests/hud_icons.sh
# It writes no files under the repo (the wrapper builds in the shared cargo target outside every checkout).
set -e
# The crate the wrapper builds, named so a change to it or a crate it depends on selects this suite (tools/rs/README.md
# "whichsuites").
CRATE=hudicons
# The generator's input, named in code so a change to the spec selects this suite (which_suites reads a script's paths;
# the generator itself is Rust, whose reads it doesn't walk).
SPEC=docs/ui-spec/moonlight-hud/source/generator/kit.py
test -f "$SPEC"
luau studio/player/tests/hud_icons.luau
tools/rs/bin/hudicons --check
