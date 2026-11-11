"""Offline test of the forks' branches giving way to a tower's own members (seoul_stadium_wall_forks_give.py, brief 60).

Run from the repo root: python3 studio/context/tests/seoul_stadium_wall_forks_give_test.py

On made-up level branch pieces along +x (depth up) and a made-up member (an upright box beside or across them): a piece
the member crosses is cut over a stretch whose two ends stand COPLANAR_SET (within the bisection's precision) off it
and the rest of the piece is kept, split round it; a piece whose strip face comes within COPLANAR_SET of the member is
cut too; a piece COPLANAR_SET and more off, or no members, keeps it whole; a member at a piece's end raises.
Ends `ALL PASS` (exit 0) or lists each FAIL (exit 1).
"""
from __future__ import annotations

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)

import seoul_roof_checks as rc  # noqa: E402
import seoul_roof_dims as rdims  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium_wall_forks as forks  # noqa: E402
import seoul_stadium_wall_forks_geom as geom  # noqa: E402
import seoul_stadium_wall_forks_give as give  # noqa: E402
import seoul_stadium_wall_forks_knuckle as knuckle  # noqa: E402

KEY = "Test"
LENGTH = 20.0                  # studs: each made-up branch's run along +x
MEMBER = (10.0, 0.0, 3.0)      # the member's size: 3 across x, its y face at 0 (it stands at y >= 0), 3 tall
UP = (0.0, 0.0, 1.0)
FINISH = rows.FINISH_PALETTE + rdims.BRONZE
TOL = 1e-9                     # studs: the cut's ends against COPLANAR_SET, past HALVINGS' precision

failures: list[str] = []


def check(ok: bool, msg: str) -> None:
    print("%s %s" % ("PASS" if ok else "FAIL", msg))
    if not ok:
        failures.append(msg)


def member() -> object:
    """An upright box from y 0 to y 3, x 8.5 to 11.5, z -1.5 to 1.5: its near face on y 0."""
    w = rows.RowWriter()
    model = w.model("Member")
    i = w.box(MEMBER[0], MEMBER[1] + MEMBER[2] / 2, 0.0, MEMBER[2], MEMBER[2], MEMBER[2], 0.0,
              finish=FINISH, meta=0, flags="", model=model)
    return rc.solid_of(w.part(i), KEY, i)


def piece(y: float, x0: float = 0.0) -> tuple:
    """A level piece along +x from x0 to LENGTH, its centre line at y."""
    return ((x0, y, 0.0), (LENGTH, y, 0.0))


def main() -> int:
    half = geom.W / 2
    m = member()
    across = piece(MEMBER[2] / 2)                     # the member stands across it
    near = piece(-half - give.SET / 2)                # its face SET / 2 off the member's
    off = piece(-half - give.SET * 2)                 # its face 2 SET off
    cut = give.gaps([across], UP, forks.GIVE_DEPTH, [m])
    kept = give.split([across], cut)
    ends = [knuckle.solids([geom.Bar(a, b, geom.W, forks.GIVE_DEPTH, UP)])[0] for a, b in kept]
    gaps = [rc.convex_distance(e, m) for e in ends]
    check(len(cut) == 1 and len(kept) == 2 and kept[0][0] == across[0] and kept[1][1] == across[1]
          and all(abs(g - give.SET) < TOL for g in gaps),
          "a piece across the member is cut round it, both ends COPLANAR_SET off it (%s)" % ["%.6f" % g for g in gaps])
    check(len(give.gaps([near], UP, forks.GIVE_DEPTH, [m])) == 1, "a piece SET / 2 off the member gives way too")
    check(give.gaps([off], UP, forks.GIVE_DEPTH, [m]) == [] and give.gaps([across], UP, forks.GIVE_DEPTH, []) == []
          and give.split([off], []) == [off], "a piece 2 SET off, or with no members, stays whole")
    try:
        give.gaps([piece(MEMBER[2] / 2, MEMBER[0])], UP, forks.GIVE_DEPTH, [m])
        raised = False
    except ValueError:
        raised = True
    check(raised, "a member at a piece's end raises (the branch would be cut off)")
    if failures:
        print("%d FAILED" % len(failures))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
