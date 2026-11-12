#!/bin/sh
# The Towers section's committed pages against their generator: builds the towers binary of the Rust crate named by
# CRATE from this checkout and runs its --check (the binary's doc comment, in the crate's src/bin, is the contract). The
# pages (SeoulPlanTowers.luau with the pages it joins, and the Towers table of SeoulShowPlan.luau) must equal a fresh
# run, and no blocking Towers check may fail. Run from the repo root:
#     sh studio/context/tests/seoul_towers_check.sh
# The build holds machine-pool slots (tools/rs/bin/mhold slots build) and goes to this checkout's own cargo target, the
# in-tree tools/rs/target or CARGO_TARGET_DIR when set; mhold refuses the machine's shared build folder itself. The run
# keeps its entries in the shared towers cache, never under the repo. which_suites selects this suite for a change to
# the crate, to a crate it depends on, or to a page below (tools/rs/README.md "whichsuites").
set -e
CRATE=seoul-facades
BIN=towers
# The pages, named so a change to one selects this suite: the glob is the index and the numbered pages it joins, read
# as the files it matches.
PAGES="studio/context/SeoulPlanTowers*.luau"
SHOW_PLAN=studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau
ls $PAGES > /dev/null
test -f "$SHOW_PLAN"
cd tools/rs
bin/mhold slots build --quiet -- cargo build --release -q -p "$CRATE" --bin "$BIN"
"${CARGO_TARGET_DIR:-target}/release/$BIN" --check
