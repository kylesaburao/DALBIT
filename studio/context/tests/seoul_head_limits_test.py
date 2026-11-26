#!/usr/bin/env python3
"""The stadium's head limits on the committed page equal the generator's: SeoulShowPlan.Production.HeadLimits is
read from the page and compared, number by number, with seoul_production_client.head_limits() written as the page
writes it (seoul_plan_luau.normalise: rounded to DIGITS places). It catches a Kit head input (the Rave cones' moment
speeds and acceleration, HeadTiltPastDown, PanHalfTurns) or the generator's limits changing with no matching change
to the page's block, without a full seoul_plan run.

Run from the repo root: python3 studio/context/tests/seoul_head_limits_test.py
"""
import re
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_plan_luau as W  # noqa: E402

PAGE = CONTEXT.parent / "services" / "ReplicatedStorage" / "DalbitShared" / "SeoulShowPlan.luau"
BLOCK = re.compile(r"^\t\tHeadLimits = \{\n(.*?)^\t\t\},\n", re.M | re.S)  # the data block, not the type's `HeadLimits: {`
FIELD = re.compile(r"^\t\t\t(\w+) = (-?[0-9.]+),$", re.M)


def page_limits(text):
    blocks = BLOCK.findall(text)
    if len(blocks) != 1:
        raise SystemExit("FAIL %s: %d HeadLimits data blocks, expected 1" % (PAGE.name, len(blocks)))
    return {k: float(v) for k, v in FIELD.findall(blocks[0])}


def main():
    generated = W.normalise(runpy.run_path(str(CONTEXT / "seoul_production_client.py"), run_name="notmain")["head_limits"]())
    written = page_limits(PAGE.read_text())
    bad = [k for k in sorted(set(generated) | set(written)) if generated.get(k) != written.get(k)]
    for k in bad:
        print("FAIL HeadLimits.%s: page %r, generator %r" % (k, written.get(k), generated.get(k)))
    if bad:
        sys.exit(1)
    print("PASS SeoulShowPlan HeadLimits equal the generator's (%d fields)" % len(generated))


main()
