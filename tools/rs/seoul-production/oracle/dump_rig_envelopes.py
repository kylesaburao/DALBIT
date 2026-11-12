#!/usr/bin/env python3
"""The rig envelopes' oracle (brief 62 order item 3; the Roof-first interface spec, section 3c): the Python's
seoul_production.rig_envelopes(ctx) on the repo's archive, inside seoul_face_cuts.placing as the Roof-first primaries
run, dumped as JSON with every float as its repr (round-trip exact) and every dict key as the Python writes it.

Run:  python3 -I tools/rs/seoul-production/oracle/dump_rig_envelopes.py <repo> <out.json>
Then: SEOUL_ORACLE_RIG_ENVELOPES=<out.json> cargo test -p seoul-production --test oracle
(without the variable the test reads the committed copy, tests/fixtures/rig_envelopes.json)

After a new dump, copy (or sample) it into tests/fixtures/rig_envelopes.json, then record the inputs it was dumped from:
SEOUL_ORACLE_RECORD=1 cargo test -p seoul-production --test oracle
(rewrites tests/fixtures/rig_envelopes.inputs; until then the test prints STALE ORACLE rig_envelopes and skips
whenever the repo inputs it names have moved since the last record).
"""
import json
import os
import runpy
import sys

OUT_KEY = "rig_envelopes"


def reprs(v):
    """v with every float as its repr string."""
    if isinstance(v, float):
        return repr(v)
    if isinstance(v, (list, tuple)):
        return [reprs(x) for x in v]
    if isinstance(v, dict):
        return {k: reprs(x) for k, x in v.items()}
    return v


def main(repo, out):
    ctxdir = os.path.join(repo, "studio", "context")
    sys.path.insert(0, ctxdir)   # -I drops the script's own folder; the modules insert their own HERE
    plan = runpy.run_path(os.path.join(ctxdir, "seoul_plan.py"), run_name="notmain")
    objects, constants, _ = plan["load_archive"]()
    ctx = plan["Ctx"](objects, constants)
    import seoul_face_cuts as FCX
    production = runpy.run_path(os.path.join(ctxdir, "seoul_production.py"), run_name="notmain")
    with FCX.placing(ctx):
        envelopes = production["rig_envelopes"](ctx)
    with open(out, "w", encoding="utf-8") as f:
        json.dump({OUT_KEY: reprs(envelopes)}, f, indent=1)
        f.write("\n")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
