#!/bin/sh
# The scene-numerics package (studio/club/client/PreparedNumerics and its manifest) is current for the show inputs
# (docs/DECISIONS.md "Regenerate only on show changes"): the show data files and the Kit values the show compiler reads,
# checked by the Rust crate tools/rs/numerics, built and run by its wrapper. Run from the repo root:
#     sh studio/club/tests/prepared_freshness.sh
# A missing, stale or incomplete shipped package fails; a change to code, Kit's text or the tools doesn't. This never
# compiles show plans or regenerates data; it writes no files under the repo (the wrapper builds in the shared cargo
# target outside every checkout).
set -e
# The crate the wrapper builds, named so a change to it or a crate it depends on selects this suite (tools/rs/README.md
# "whichsuites").
CRATE=numerics
# The show data files, named in code so a change to one selects this suite (which_suites reads a script's paths); every
# Kit change selects it too (whichsuites EVERY_KIT_FIELD), since only the compile names the Kit values it reads. The
# list's one home is LIST, and this names exactly its paths.
LIST=docs/detail-notes/45-precomputed-shows/tools/show_inputs.txt
SHOW_DATA="studio/build/Plan.luau
studio/club/client/Show/TrackData.luau
studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau"
if [ "$(grep -v -e '^#' -e '^[[:space:]]*$' "$LIST")" != "$SHOW_DATA" ]; then
	echo "FAIL prepared_freshness: SHOW_DATA differs from $LIST" >&2
	exit 1
fi
tools/rs/bin/numerics check
