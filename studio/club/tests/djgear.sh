#!/bin/sh
# Runs studio/club/tests/djgear.luau with the sources it needs: Plan, Kit, Props and Club. Run from the repo root:
#     sh studio/club/tests/djgear.sh [dump]
# The sources go in through a bundle file (the test wrapped in a function called with them as long strings), not as
# command-line arguments, which together pass macOS's argument limit. Any arguments (for example "dump") follow the
# sources into the test.
set -e
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
python3 studio/gates/kit_source.py > "$TMP/Kit.luau"
python3 - "$TMP" <<'EOF'
import os, sys
sys.path.insert(0, os.path.join("studio", "gates", "tests"))
from build_mock_test import long_string

tmp = sys.argv[1]
sources = [
    "studio/build/Plan.luau",
    os.path.join(tmp, "Kit.luau"),
    "studio/build/Build/Props.luau",
    "studio/build/Build/Club.luau",
]
texts = []
for path in sources:
    with open(path, encoding="utf-8") as f:
        texts.append(long_string(f.read()))
with open(os.path.join("studio", "club", "tests", "djgear.luau"), encoding="utf-8") as f:
    test = f.read()
with open(os.path.join(tmp, "djgear.luau"), "w", encoding="utf-8") as f:
    f.write("return (function(...)\n" + test + "\nend)(\n" + ",\n".join(texts) + ",\n...)\n")
EOF
if [ $# -gt 0 ]; then
    luau "$TMP/djgear.luau" -a "$@"
else
    luau "$TMP/djgear.luau"
fi
