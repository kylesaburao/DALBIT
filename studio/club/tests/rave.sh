#!/bin/sh
# Runs studio/club/tests/rave.luau with the sources it needs: Plan, Kit, ClubRig (with its rave hook), today's ClubRig
# (the template at BASE, before the hook) and RaveRig. Run from the repo root: sh studio/club/tests/rave.sh
# The sources go in through a bundle file (the test wrapped in a function called with them as long strings), not as
# command-line arguments, which together pass macOS's argument limit. The bundle sits in a temporary tests/ folder
# beside a copy of studio/club/client, so the test's relative requires (../client/...) resolve as they do in the repo.
set -e
BASE=14bd855
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
mkdir "$TMP/tests"
cp -R studio/club/client "$TMP/client"
git show $BASE:studio/build/Build/ClubRig.client.luau > "$TMP/base.luau"
python3 studio/gates/kit_source.py > "$TMP/Kit.luau"
python3 - "$TMP" <<'EOF'
import os, sys
sys.path.insert(0, os.path.join("studio", "gates", "tests"))
from build_mock_test import long_string

tmp = sys.argv[1]
sources = [
    "studio/build/Plan.luau",
    os.path.join(tmp, "Kit.luau"),
    "studio/build/Build/ClubRig.client.luau",
    os.path.join(tmp, "base.luau"),
    "studio/club/client/RaveRig.client.luau",
]
texts = []
for path in sources:
    with open(path, encoding="utf-8") as f:
        texts.append(long_string(f.read()))
with open(os.path.join("studio", "club", "tests", "rave.luau"), encoding="utf-8") as f:
    test = f.read()
with open(os.path.join(tmp, "tests", "rave.luau"), "w", encoding="utf-8") as f:
    f.write("return (function(...)\n" + test + "\nend)(\n" + ",\n".join(texts) + "\n)\n")
EOF
luau "$TMP/tests/rave.luau"
