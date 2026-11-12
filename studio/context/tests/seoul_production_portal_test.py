#!/usr/bin/env python3
"""Offline check of the rig portal's lowered tops (the user, "Lower the rig columns", brief 60:
seoul_production_rigtable.portal_top) on the archive's ctx from s1's plan core.
The failure it catches: a portal column's cap plate or a collecting beam's top flange reaching above the stadium roof's
lowest underside less FIXTURE_CLEAR (steel showing above or through the roof's skin), or the column SKY GATE's roof
return lands on (RETURN_COLUMN) standing above the return's skin top or below what the return's shoe needs (the
return's top, its deck line, plus the shoe's lip).
- portal_top's rig_top is seoul_roof's own lowest underside (its trusses' deck lines, spring_z plus half the spine's
  depth, less its deepest member) less FIXTURE_CLEAR, and its return_top the deck line of the truss nearest
  RETURN_COLUMN in bearing plus skin_up: the rig's shell-free reading agrees with the roof's;
- every column envelope but RETURN_COLUMN's, and every collecting beam's, tops at or under rig_top, the columns within
  TOP_TOL of it (lowered to it, not past it);
- RETURN_COLUMN has no cap plate (its row's Cap False, every other column's True) and its shaft tops at return_top
  (within TOP_TOL), at or under the return's skin top and at or over its deck line plus the roof seat's SHOE_MARGIN;
- the same rules fail an envelope raised past them (the check catches what it states).
Prints a FAIL line per failed check and one DONE line; exits nonzero on a failure.
Run from the repo root: python3 studio/context/tests/seoul_production_portal_test.py
"""
import math
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import seoul_roof as roof  # noqa: E402
import seoul_roof_dims as dims  # noqa: E402

GENERATOR = HERE.parent / "seoul_plan.py"
RT = runpy.run_path(str(HERE.parent / "seoul_production_rigtable.py"), run_name="notmain")
RIG = RT["RIG"]
SP = RT["SP"]
PRECISION = SP["PRECISION"]
TOP_TOL = 2 * 10 ** -PRECISION   # a lowered top rounds down by at most this (seoul_production_rigtable._floor)
LIFT = 1.0                       # studs: the raised envelope the negative case feeds the rules
FAILS = []


def expect(ok, message):
    if not ok:
        FAILS.append(message)
        print("FAIL " + message)


def top_of(e):
    return e["C"][2] + e["S"][2] / 2


def over_roof(envelopes, rig_top):
    """The ids of the portal envelopes (but RETURN_COLUMN's) whose tops pass rig_top."""
    roles = (RIG["ENVELOPE_COLUMN"], RIG["ENVELOPE_BEAM"])
    return [e["Id"] for e in envelopes if e["Role"] in roles and e["Id"] != RT["RETURN_COLUMN"]
            and top_of(e) > rig_top]


def return_off(column, deck, margin):
    """Whether RETURN_COLUMN's envelope passes the return's skin top or falls short of its shoe's need."""
    top = top_of(column)
    return top > deck + dims.skin_up() or top < deck + margin


def main():
    plan = runpy.run_path(str(GENERATOR), run_name="notmain")
    objects, constants, _ = plan["load_archive"]()
    ctx = plan["Ctx"](objects, constants)
    rig_top, return_top = RT["portal_top"](ctx)

    trusses = roof.trusses(ctx)
    decks = [roof.spring_z(ctx, t, roof.spine_section(t)) + roof.spine_section(t)[1] / 2 for t in trusses]
    under = min(decks) - roof._deepest([roof.spine_section(t) for t in trusses])
    expect(math.isclose(rig_top, under - dims.FIXTURE_CLEAR, abs_tol=1e-9),
           "rig_top %.4f is the roof's lowest underside %.4f less FIXTURE_CLEAR %g" % (rig_top, under,
                                                                                    dims.FIXTURE_CLEAR))
    portal = RT["_portal"](ctx)
    envelopes = RIG["envelopes"](dict(portal, **{RIG["RIG_TRUSSES"]: []}))
    column = next(e for e in envelopes if e["Id"] == RT["RETURN_COLUMN"] and e["Role"] == RIG["ENVELOPE_COLUMN"])
    bearing = roof._bearing(ctx, column["C"])
    near = min(range(len(trusses)), key=lambda i: abs(math.remainder(trusses[i].angle - bearing, 2 * math.pi)))
    deck = decks[near]
    expect(math.isclose(return_top, deck + dims.skin_up(), abs_tol=1e-9),
           "return_top %.4f is the deck line %.4f of the return's truss plus skin_up" % (return_top, deck))

    over = over_roof(envelopes, rig_top)
    expect(not over, "portal under the roof: no column or beam over rig_top %.3f (over: %s)" % (rig_top, over))
    columns = [e for e in envelopes if e["Role"] == RIG["ENVELOPE_COLUMN"] and e["Id"] != RT["RETURN_COLUMN"]]
    short = [e["Id"] for e in columns if top_of(e) < rig_top - TOP_TOL]
    expect(len(columns) > 0 and not short, "portal columns lowered to rig_top within %g (short: %s)" % (TOP_TOL, short))
    beams = [e for e in envelopes if e["Role"] == RIG["ENVELOPE_BEAM"]]
    expect(len(beams) > 0, "a collecting beam stands (%d)" % len(beams))
    caps = {c["Id"]: c[RIG["COLUMN_CAP"]] for c in portal["Columns"]}
    expect(caps[RT["RETURN_COLUMN"]] is False and all(v is True for k, v in caps.items() if k != RT["RETURN_COLUMN"]),
           "no cap plate on %s alone (%s)" % (RT["RETURN_COLUMN"], caps))
    row = next(c for c in portal["Columns"] if c["Id"] == RT["RETURN_COLUMN"])
    expect(abs(row[RIG["COLUMN_TOP"]] - return_top) <= TOP_TOL and abs(top_of(column) - return_top) <= TOP_TOL,
           "%s's shaft (Top %.4f, envelope %.4f) tops at return_top %.4f" % (row["Id"], row[RIG["COLUMN_TOP"]],
                                                                          top_of(column), return_top))
    margin = roof.shoe_margin()
    expect(not return_off(column, deck, margin),
           "%s's top %.4f between the shoe's need %.4f and the return's skin top %.4f"
           % (column["Id"], top_of(column), deck + margin, deck + dims.skin_up()))

    raised = [dict(e, C=(e["C"][0], e["C"][1], e["C"][2] + LIFT)) for e in envelopes]
    expect(len(over_roof(raised, rig_top)) == len(columns) + len(beams),
           "the rule fails every column and beam raised %g past rig_top" % LIFT)
    up = dict(column, C=(column["C"][0], column["C"][1], column["C"][2] + LIFT))
    down = dict(column, C=(column["C"][0], column["C"][1], column["C"][2] - LIFT))
    expect(return_off(up, deck, margin) and return_off(down, deck, margin),
           "the rule fails %s raised or lowered %g" % (RT["RETURN_COLUMN"], LIFT))

    print("DONE seoul_production_portal: rig_top %.3f return_top %.3f, %d failed" % (rig_top, return_top, len(FAILS)))
    return 1 if FAILS else 0


if __name__ == "__main__":
    sys.exit(main())
