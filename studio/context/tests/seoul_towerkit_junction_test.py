#!/usr/bin/env python3
"""The tower kit's junction (studio/context/seoul_towerkit_junction.py) on GUST's case: block 4's 445 x 340 outline,
chamfered 15% and turned (brief 60 item 6), from the junction's foot over MOONLIGHT's storey (the user's "Full 92"),
its faces skinned with the junction's screen zone (every second pier through, the X screens) so the spandrels span
the skin's real openings. Each check names the failure it catches.
Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_junction_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
from __future__ import annotations

import math
import runpy
import sys
from pathlib import Path
from typing import Callable

CONTEXT = Path(__file__).resolve().parent.parent
REPO = CONTEXT.parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_junction as J  # noqa: E402
import seoul_towerkit_rhythm as RH  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_skin as KS  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

RP = runpy.run_path(str(REPO / "plans" / "render_plan.py"), run_name="notmain")   # MOONLIGHT's heights, read here
TOL = 1e-6                    # studs: float agreement (the writer's rows, unrounded)
CENTRE = (0.0, 0.0)
CHAMFER = 0.15                # brief 60 item 6: GUST's blocks chamfered 15%
UPPER_WD = (445.0, 340.0)     # brief 60 item 6: GUST's block 4
UPPER_TURN = 90.0             # degrees: block 4 three turns of 30 up from block 1
Z0, Z1 = 1988.0, 2080.0       # the user's answer: GUST's junction is MOONLIGHT's full storey, 1,988 to 2,080
SPAN_TOP = Z1 + 2 * V.JOINT_PITCH    # the sample skin span runs on past the storey, so the piers cross z1
KEEP_EVERY = 2                # the director's answer: every second pier runs through
PREFIX = "Junction"
_P = {c: i for i, c in enumerate(SR.FIELDS[SR.KEY_PARTS])}
_COMPONENT = SR.FIELDS[SR.KEY_META].index("component")

Extent = tuple[float, float, float, float, float, float]   # along (min, max), outward (min, max), z (min, max)


class Built:
    def __init__(self) -> None:
        self.rows = SR.RowWriter()
        self.sink = SK.Sink(self.rows, TR.HouseIds(), 0, PREFIX, SR.STREAM_ATOMIC)
        shape = F.chamfered(CENTRE, UPPER_WD[0], UPPER_WD[1], CHAMFER, UPPER_TURN)
        self.outline = shape.points
        self.zone = J.zone(Z0, Z1, V.PATTERN_X, V.BRONZE, KEEP_EVERY)
        self.slots: list[KS.Slot] = []
        for f in F.Form((F.Block(shape, shape, Z0, SPAN_TOP),)).faces(0):
            out = KS.skin(self.sink, f, Z0, SPAN_TOP, pattern=V.PATTERN_BITSAL, joint_pitch=V.JOINT_PITCH,
                          screens=(self.zone,))
            self.slots += out.slots
        self.skin_parts = self.rows.count()
        self.out = J.junction(self.sink, self.outline, Z0, Z1, slots=tuple(self.slots))
        metas = self.rows.decoded()[SR.KEY_META]
        self.role = {i: metas[self.rows.part(i)[_P["meta"]] - 1][_COMPONENT] for i in range(1, self.rows.count() + 1)}

    def parts(self, role: str) -> list[int]:
        return [i for i, r in self.role.items() if r == role]


def _sides(outline: F.Outline) -> list[tuple[F.Point2, F.Point2]]:
    """Each side's first vertex and outward unit normal."""
    return [(outline[k], F.edge_normal(outline[k], outline[(k + 1) % len(outline)])) for k in range(len(outline))]


def _out(a: F.Point2, n: F.Point2, p) -> float:
    """How far a point stands outward of the line through a with outward normal n."""
    return (p[0] - a[0]) * n[0] + (p[1] - a[1]) * n[1]


def check_levels(b: Built) -> tuple[bool, str]:
    """Catches slabs whose depths or offsets aren't MOONLIGHT's own, so its lower floor wouldn't land on the floor
    deck's top or its slab edges wouldn't match its floors, or a junction part in another finish than SLAB_EDGE."""
    base = Z0 - RP["Z_DECK_BOT"]
    want = ((Z0, base + RP["Z_LOWER"]), (base + RP["Z_LOWER_CEIL"], base + RP["Z_MAIN"]),
            (base + RP["Z_SOFFIT"], base + RP["Z_DECK_TOP"]))
    if any(abs(g - w) > TOL for gp, wp in zip(b.out.levels, want) for g, w in zip(gp, wp)):
        return False, "levels %r, MOONLIGHT's %r" % (b.out.levels, want)
    flat = [z for pair in want for z in pair]
    zs = sorted({round(p[2], 6) for i in b.parts(J.ROLE_SLAB) for p in b.rows.corners(i)})
    if len(zs) == 0 or any(all(abs(z - w) > TOL for w in flat) for z in zs):
        return False, "slab parts at levels %r, not MOONLIGHT's %r" % (zs, flat)
    if any(b.rows.part(i)[_P["finish"]] != V.SLAB_EDGE for i in b.out.parts):
        return False, "a junction part isn't SLAB_EDGE"
    return True, "floor top %.1f on MOONLIGHT's lower floor; slabs at %r, all SLAB_EDGE" % (want[0][1], want)


def check_slabs_behind(b: Built) -> tuple[bool, str]:
    """Catches a slab reaching the glass line (block 4's outline inset GLASS_SET + GLASS_T) or nearer it than SET,
    where it would touch the glass or the skin's pocket."""
    line = V.GLASS_SET + V.GLASS_T
    worst = max(_out(a, n, p) for i in b.parts(J.ROLE_SLAB) for p in b.rows.corners(i) for a, n in _sides(b.outline))
    if worst > -line - J.SET + TOL:
        return False, "a slab corner %.4f off the outline, inside the glass line %.4f by less than SET" % (worst, line)
    return True, "every slab part stands at least %.3f inside the outline, behind the glass line %.3f by more than " \
        "SET" % (-worst, line)


def check_storey(b: Built) -> tuple[bool, str]:
    """Catches a junction part reaching above z1 into block 4 or below z0 into block 3, or a part it wrote but
    didn't list."""
    want = list(range(b.skin_parts + 1, b.rows.count() + 1))
    if sorted(b.out.parts) != want:
        return False, "out.parts lists %d of the %d parts the junction wrote" % (len(b.out.parts), len(want))
    for i in b.out.parts:
        zs = [p[2] for p in b.rows.corners(i)]
        if min(zs) < Z0 - TOL or max(zs) > Z1 + TOL:
            return False, "part %d (%s) spans %.3f to %.3f" % (i, b.role[i], min(zs), max(zs))
    return True, "%d junction parts in %r to %r" % (len(want), Z0, Z1)


def check_storey_guard(b: Built) -> tuple[bool, str]:
    """Catches a storey that isn't MOONLIGHT's being built anyway (its slabs would no longer match)."""
    rows = SR.RowWriter()
    sink = SK.Sink(rows, TR.HouseIds(), 0, PREFIX, SR.STREAM_ATOMIC)
    try:
        J.junction(sink, b.outline, Z0, Z1 + 1)
    except ValueError:
        return True, "a storey one stud taller raises"
    return False, "a storey one stud taller built %d parts" % rows.count()


def _on(b: Built, slot: KS.Slot, i: int) -> Extent:
    """A part's extents in the slot's frame: along its line from a, outward of it, and z."""
    length = math.dist(slot.a, slot.b)
    t = ((slot.b[0] - slot.a[0]) / length, (slot.b[1] - slot.a[1]) / length)
    corners = b.rows.corners(i)
    s = [(p[0] - slot.a[0]) * t[0] + (p[1] - slot.a[1]) * t[1] for p in corners]
    d = [_out(slot.a, slot.normal, p) for p in corners]
    z = [p[2] for p in corners]
    return min(s), max(s), min(d), max(d), min(z), max(z)


def check_spandrels(b: Built) -> tuple[bool, str]:
    """Catches a spandrel off MOONLIGHT's levels, not across its whole slot opening (pier reveal to reveal), not
    flush (its face SET behind the pier face, SPANDREL_D deep), or a slot opening at a level with no spandrel; and
    the merged openings (2 x SLOT_W + PIER_W) carrying the main slab's spandrel across their width."""
    left = set(b.out.spandrels)
    merged = 0
    width = 2 * V.SLOT_W + RH.PIER_W
    for slot in b.slots:
        length = math.dist(slot.a, slot.b)
        for bottom, top in b.out.levels:
            z0, z1 = max(bottom, slot.z0), min(top, slot.z1)
            if z1 - z0 < V.MIN_SIZE:
                continue
            want = (0.0, length, -J.SET - J.SPANDREL_D, -J.SET, z0, z1)
            hit = next((i for i in left if all(abs(g - w) <= TOL for g, w in zip(_on(b, slot, i), want))), None)
            if hit is None:
                return False, "no spandrel %r across the slot opening %r" % (want, (slot.a, slot.b))
            left.discard(hit)
            merged += 1 if abs(length - width) <= TOL else 0
    if len(left) != 0 or merged == 0:
        return False, "%d spandrels over no slot opening; %d across merged openings" % (len(left), merged)
    return True, "%d spandrels at MOONLIGHT's levels across their slot openings, SET to SET + SPANDREL_D behind the " \
        "pier face; %d across merged openings %g wide" % (len(b.out.spandrels), merged, width)


def check_glass_behind(b: Built) -> tuple[bool, str]:
    """Catches the zone's glass coplanar with or in front of the spandrels: every pane in the storey sits SET behind
    the spandrels' backs."""
    want = J.SET + J.SPANDREL_D + J.SET
    panes = 0
    for slot in b.slots:
        if slot.z1 > Z1 + TOL:
            continue
        for i in b.parts(V.PIECE_SLOT):
            if b.rows.part(i)[_P["finish"]] != V.GLASS:
                continue
            e = _on(b, slot, i)
            if e[0] > -TOL and e[1] < math.dist(slot.a, slot.b) + TOL and e[4] > slot.z0 - TOL and \
                    e[5] < slot.z1 + TOL and e[2] > -KS.RECESS - TOL and e[3] < TOL:
                panes += 1
                if abs(-e[3] - want) > TOL:
                    return False, "a pane %g behind the pier face, not SET behind the spandrels (%g)" % (-e[3], want)
    if panes == 0:
        return False, "no pane in the storey"
    return True, "%d panes in the storey sit %g behind the pier face, SET behind the spandrels" % (panes, want)


def check_piers_through(b: Built) -> tuple[bool, str]:
    """Catches the through piers broken at the storey's foot or top (their reveals must run the sample span, z0 past
    z1) or the others not stopping at the opening."""
    o0, o1 = J.opening(Z0)
    zs = [(min(p[2] for p in c), max(p[2] for p in c)) for c in map(b.rows.corners, b.parts(KS.COMPONENT_REVEAL))]
    through = [z for z in zs if abs(z[0] - Z0) <= TOL and abs(z[1] - SPAN_TOP) <= TOL]
    stubs = [z for z in zs if z not in through]
    if len(through) == 0 or len(stubs) == 0 or any(abs(z[1] - o0) > TOL and abs(z[0] - o1) > TOL for z in stubs):
        return False, "%d through reveals, %d stub reveals not ending at the opening %r" % (
            len(through), len(stubs), (o0, o1))
    return True, "%d reveals run %g to %g across the storey; %d stub reveals end at the opening %r" % (
        len(through), Z0, SPAN_TOP, len(stubs), (o0, o1))


CHECKS: tuple[Callable[[Built], tuple[bool, str]], ...] = (
    check_levels, check_slabs_behind, check_storey, check_storey_guard, check_spandrels, check_glass_behind,
    check_piers_through)


def main() -> int:
    built = Built()
    failed = 0
    for check in CHECKS:
        ok, msg = check(built)
        print("%s %s: %s" % ("PASS" if ok else "FAIL", check.__name__, msg))
        failed += 0 if ok else 1
    print("ALL PASS" if failed == 0 else "%d FAILED" % failed)
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
