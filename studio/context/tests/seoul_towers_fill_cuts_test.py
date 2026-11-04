#!/usr/bin/env python3
"""The roof seat's slot line where the roof edge leaves the glass inside one edge
(studio/context/seoul_towers_fill_cuts.py): on a square stand-in outline, a roof edge along edge 0 whose middle points
stand off the glass (as where it bows round a rig member) gives one line on edge 0 broken there by a SLOT_GAP point
into two pieces; slot_at is None in the break and the slot's z on either piece; cells hold no SLOT cell in the break
and SLOT cells on both pieces; slot_spans skip the break; a piece shorter than MERGE is dropped; a pair laid refuses
(laid: where a spine passes) breaks the line the same way; an edge wholly on the glass gives one unbroken line. Run from the
repo root:
    python3 studio/context/tests/seoul_towers_fill_cuts_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_towers_fill_cuts as FC  # noqa: E402

SIDE = 100.0          # the stand-in outline: a square this wide, CCW from the origin
OUT = 2.0             # the roof edge stands this far outside edge 0
Z = 120.0             # the roof edge's height
STEP = 5.0            # the roof edge's points this far apart along edge 0
OFF = (40.0, 60.0)    # the roof edge's points strictly between these x stand off the glass
SHORT = (40.0, 98.0)  # a break leaving a piece under MERGE long at edge 0's end
SPINE_X = 52.5        # a spine passes between the roof edge's points either side of this x
FAILS = []


def report(ok, msg):
    print(("PASS " if ok else "FAIL ") + msg)
    if not ok:
        FAILS.append(msg)


class Square:
    """A stand-in for seoul_towers_facade_recess.Lines: the square's line depth inside it, the same at every z."""

    def at(self, z, depth):
        a, b = depth, SIDE - depth
        return [(a, a), (b, a), (b, b), (a, b)]

    def chord(self, i, z, depth=FC.GLASS_IN):
        return SIDE - 2 * depth


def edge_points():
    n = int(SIDE / STEP)
    return [(i * STEP, -OUT, Z) for i in range(n + 1)]


def off_glass(span):
    return lambda q: not span[0] < q[0] < span[1]


def main():
    lines = Square()
    edge = edge_points()
    slot = FC.slot_lines(lines, 4, edge, on=off_glass(OFF))
    line = slot.get(0, [])
    breaks = [u for u, z in line if z is FC.SLOT_GAP]
    report(len(breaks) == 1 and len(line) > 3, f"edge 0: one line broken once where the edge stands off the glass "
                                               f"({len(line)} points, breaks at u {breaks})")
    chord = lines.chord(0, Z)
    u_in = (sum(OFF) / 2 - FC.GLASS_IN) / chord
    u_lo = ((OFF[0] + STEP) / 2 - FC.GLASS_IN) / chord              # between two of the edge's points
    u_hi = ((OFF[1] + SIDE + STEP) / 2 - FC.GLASS_IN) / chord
    report(FC.slot_at(line, u_in) is None and FC.slot_at(line, u_lo) == Z and FC.slot_at(line, u_hi) == Z,
           f"slot_at: none in the break (u {u_in:.3f}), z {Z} on both pieces")
    cells = FC.cells(chord, Z - 10, Z + 10, [], line)
    lit = [(u0, u1) for kind, u0, u1, *_ in cells if kind == FC.SLOT]
    report(not any(u0 < u_in < u1 for u0, u1 in lit) and any(u0 < u_lo < u1 for u0, u1 in lit)
           and any(u0 < u_hi < u1 for u0, u1 in lit), f"cells: lit cells on both pieces, none in the break ({lit})")
    spans = FC.slot_spans(line, Z - 1, Z + 1)
    report(len(spans) == 2 and spans[0][1] < u_in < spans[1][0], f"slot_spans: two spans either side of the break "
                                                                  f"{spans}")
    short = FC.slot_lines(lines, 4, edge, on=off_glass(SHORT)).get(0, [])
    report(short != [] and all(z is not FC.SLOT_GAP for _, z in short),
           f"a piece under MERGE ({FC.MERGE}) at the edge's end is dropped: one unbroken line ({len(short)} points)")
    spine = FC.slot_lines(lines, 4, edge, laid=lambda a, b: not (a[0] < SPINE_X < b[0])).get(0, [])
    u_spine = (SPINE_X - FC.GLASS_IN) / chord
    report(sum(1 for _, z in spine if z is FC.SLOT_GAP) == 1 and FC.slot_at(spine, u_spine) is None,
           f"laid: a pair refused (a spine passing) breaks the line there ({len(spine)} points)")
    whole = FC.slot_lines(lines, 4, edge).get(0, [])
    report(len(whole) >= 2 and all(z is not FC.SLOT_GAP for _, z in whole), "without on: one unbroken line on edge 0")
    print("ALL PASS" if not FAILS else f"{len(FAILS)} FAILED")
    sys.exit(1 if FAILS else 0)


if __name__ == "__main__":
    main()
