#!/bin/sh
# Required publish-data freshness validation through the normal suite discovery: the scene-numerics package
# (studio/club/client/PreparedNumerics and its manifest) matches this tree's inputs, checked by the Rust crate
# tools/rs/numerics, built and run by its wrapper. Run from the repo root:
#     sh studio/club/tests/prepared_freshness.sh
# A missing/stale/incomplete shipped package fails. This never compiles show plans, regenerates data, changes gates, or
# accepts the first-song staging scope; it writes no files under the repo (the wrapper builds in the shared cargo target
# outside every checkout).
# The saved boundary is all configured family scene-data stages, shared by every runtime motion policy.
set -e
# The crate the wrapper builds, named so a change to it or a crate it depends on selects this suite (tools/rs/README.md
# "whichsuites").
CRATE=numerics
# The generator whose package this checks, named in code so a change to it, to the modules it imports and to the files
# it reads selects this suite (which_suites reads a script's paths and follows a named .py through its imports and
# literals; the check is Rust, whose reads it doesn't walk). Every one of them is an input in the manifest's
# dependencies.
GENERATOR=docs/detail-notes/45-precomputed-shows/tools/generate_numerics.py
test -f "$GENERATOR"
tools/rs/bin/numerics check
