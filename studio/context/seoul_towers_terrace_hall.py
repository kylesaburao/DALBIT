#!/usr/bin/env python3
"""The terrace's hall, its plan (brief 60's later answers: the terrace's lift stop moved up to the ledge; answers 97
and 104 kept): pure Python on the ledge (seoul_towers_terrace_ledge.Ledge), the lift layout and the site, with no rows.
seoul_towers_terrace builds from it and seoul_towers_terrace_checks checks against it.

The hall is the tower's storey at the ledge's z inside the skin's glass: the lift bank's terrace landing and the glass
doors onto the ledge (answer 97). Its floor stops HALL_IN inside the shaft's face: the skin's glass (the kit's
GLASS_SET back, GLASS_T thick) and the house's SET inside its inner face, so no slab meets the glass coplanar. The lift
alone reaches it: answer 97's open stair from the lobby has no design for the collar's rise (an odd number of the
Sky Garden's risers, about three times the old stair's run), an open item with the director.

API
    hall_poly(led) -> polygon: the hall's floor outline (the face moved HALL_IN in)
    hall_rings(led, lay, site) -> [polygon]: the hall's floor read even-odd: its outline (notched round a megacolumn's
        envelope across it), the shafts and the envelopes inside it, each COLUMN_GAP grown
    notch(outline, hole) -> polygon: a simple polygon less a convex hole across its boundary

The suite: python3 studio/context/tests/seoul_towers_terrace_test.py
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_lobby_design_plan as DP  # noqa: E402
from seoul_towers_layout import SET, ccw, contains, inside, vlen, vsub  # noqa: E402
from seoul_towers_lift import local_rect  # noqa: E402

HALL_IN = KV.GLASS_SET + KV.GLASS_T + SET   # the hall's floor inside the shaft's face: the skin's glass, SET more


def hall_poly(led):
    return ccw(DL.offset(ccw(list(led.face)), -HALL_IN))


def hall_rings(led, lay, site):
    """The hall's floor as rings read even-odd: its outline (hall_poly, notched round each megacolumn's envelope that
    crosses it), the shafts and the envelopes inside it."""
    outline = hall_poly(led)
    holes = [DP.rect_poly(local_rect(lay, lay["ub"], lay["uf"], lay["vb0"], lay["vb1"]))]
    for c in site[DP.COLUMNS]:
        if c["z1"] <= led.z or c["z0"] >= led.z:
            continue
        env = ccw(DL.offset(c["env"], DP.COLUMN_GAP))
        n_in = sum(1 for q in env if contains([outline], q))
        if n_in == len(env):
            holes.append(env)
        elif n_in > 0:
            outline = notch(outline, env)
    return [outline] + holes


def notch(outline, hole):
    """A simple polygon less a convex CCW hole across one of its edges (no vertex of it in the hole): that edge runs to
    where it enters the hole, round the hole's boundary inside the polygon, and on from where it leaves."""
    n = len(outline)
    if any(inside(hole, q) for q in outline):
        raise ValueError("seoul_towers_terrace_hall: a megacolumn's envelope holds a corner of the hall's outline")
    k0 = next(k for k in range(len(hole)) if not contains([outline], hole[k]))
    inner = [q for q in hole[k0:] + hole[:k0] if contains([outline], q)]
    out = []
    for k in range(n):
        a, b = outline[k], outline[(k + 1) % n]
        out.append(a)
        span = DL.segment_inside(a, b, hole)
        if span is None:
            continue
        p0 = (a[0] + (b[0] - a[0]) * span[0], a[1] + (b[1] - a[1]) * span[0])
        p1 = (a[0] + (b[0] - a[0]) * span[1], a[1] + (b[1] - a[1]) * span[1])
        path = inner if vlen(vsub(inner[0], p0)) <= vlen(vsub(inner[-1], p0)) else inner[::-1]
        out += [p0] + path + [p1]
    return out
