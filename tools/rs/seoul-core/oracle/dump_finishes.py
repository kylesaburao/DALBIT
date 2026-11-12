#!/usr/bin/env python3
"""The finish keys' oracle (seoul-core `finishes`): every finish key the committed Seoul pages
(studio/context/SeoulPlan*.luau) hold, each with `seoul_rows_finish.Finishes`' swatch (material, transparency) and
opaque, dumped as JSON with every float as its repr (round-trip exact). A light run: it imports seoul_rows_finish (with
seoul_rows, seoul_below_luau and kit_source) only, never the plan.

Run:  python3 -E -B tools/rs/seoul-core/oracle/dump_finishes.py <repo> <out.json>
Then: SEOUL_ORACLE_FINISHES=<out.json> cargo test -p seoul-core --test finishes_oracle
(without the variable the test reads the committed copy, tests/fixtures/finishes.json). After a new dump, copy it
into tests/fixtures/finishes.json, then record the inputs it was dumped from:
SEOUL_ORACLE_RECORD=1 cargo test -p seoul-core --test finishes_oracle
(rewrites tests/fixtures/finishes.inputs; until then the test prints STALE ORACLE finishes and skips whenever a key's
swatch source has moved since the last record).
"""
import glob
import json
import os
import re
import sys

PAGES = "SeoulPlan*.luau"           # the committed Seoul pages, in studio/context
STRING = re.compile(r'"([^"\\]*)"')  # a page's string literals (finish keys hold no escapes)


def main(repo, out):
    context = os.path.join(repo, "studio", "context")
    sys.path.insert(0, context)
    import seoul_rows as SR
    import seoul_rows_finish as RF
    keys = set()
    for path in sorted(glob.glob(os.path.join(context, PAGES))):
        with open(path, encoding="utf-8") as fh:
            keys.update(s for s in STRING.findall(fh.read()) if SR.is_finish(s))
    finishes = RF.Finishes()
    dump = {}
    for key in sorted(keys):
        material, transparency = finishes.swatch(key)
        dump[key] = {"material": material, "transparency": repr(float(transparency)),
                     "opaque": finishes.opaque(key)}
    with open(out, "w", encoding="utf-8") as f:
        json.dump(dump, f, indent=1, sort_keys=True)
        f.write("\n")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
