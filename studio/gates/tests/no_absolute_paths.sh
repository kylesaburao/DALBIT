#!/bin/sh
# No file of the repo's tree holds an absolute home path (docs/ops/rules.md "No absolute paths", the user, 2026-11-20:
# "Please generalize the file and folder paths in this repo, as I want to be able to move the folder in the future"). The
# check is the whichsuites crate's test no_absolute_paths_test (its doc comment is the contract): it fails naming each
# file and line, with the frozen Python it allows listed exactly. Run from the repo root:
#     sh studio/gates/tests/no_absolute_paths.sh
# The test program comes from the prebuilt cache (tools/rs/bin/prebuilt; tools/rs/README.md "prebuilt"), as in
# studio/context/tests/production_kit_inputs.sh. It reads the repo and writes nothing.
# which_suites selects this suite for a change to any file of the repo: READS=repo below marks the whole repo as read
# (tools/rs/README.md "whichsuites"), and CRATE names the crate whose test it runs.
set -e
CRATE=whichsuites
TEST=no_absolute_paths_test
READS=repo
CARGO_MANIFEST_DIR="$(pwd)/tools/rs/$CRATE" tools/rs/bin/prebuilt "$CRATE-$TEST" test -q -p "$CRATE" --test "$TEST" \
	--no-run -- --quiet
