#!/usr/bin/env python3
"""The tower kit's junction shell (studio/context/seoul_towerkit_junction.py) on GUST's case: block 3's 495 x 385
outline and block 4's 445 x 340 turned 30 degrees further, both chamfered 15% (brief 60 item 6), over GUST's storey
(the user's "Full 92" answer). Each check names the failure it catches. The band and the caps are their own pieces'
(seoul_towerkit_band, seoul_towerkit_cap, with their own suites): here they are stood in by recorders, so the checks
cover the junction's own parts and what it asks of those pieces, including the decks' undersides as SOFFIT.
Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_junction_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
from __future__ import annotations

import math
import runpy
import sys
from pathlib import Path
from typing import Any, Callable, Optional

CONTEXT = Path(__file__).resolve().parent.parent
REPO = CONTEXT.parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_band as B  # noqa: E402
import seoul_towerkit_cap as C  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_junction as J  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

RP = runpy.run_path(str(REPO / "plans" / "render_plan.py"), run_name="notmain")   # MOONLIGHT's heights, read here
TOL = 1e-6                    # studs: float agreement (the writer's rows, unrounded)
CENTRE = (0.0, 0.0)
CHAMFER = 0.15                # brief 60 item 6: GUST's blocks chamfered 15%
LOWER_WD = (495.0, 385.0)     # brief 60 item 6: GUST's block 3
UPPER_WD = (445.0, 340.0)     # brief 60 item 6: GUST's block 4
LOWER_TURN = 60.0             # degrees: block 3 two turns up from block 1
BLOCK_TURN = 30.0             # brief 60 item 6: each block turns this much further than the one below
Z0, Z1 = 1988.0, 2080.0       # the user's answer: GUST's junction is MOONLIGHT's full storey, 1,988 to 2,080
PREFIX = "Junction"
ACCENTS_PER_BAY = 2           # item 12: one X a bay, two diagonals
ACCENT = V.accent_metal(V.TOWER_GUST)   # GUST's accent metal, passed to the band
_P = {c: i for i, c in enumerate(SR.FIELDS[SR.KEY_PARTS])}
_COMPONENT = SR.FIELDS[SR.KEY_META].index("component")
_FINISH = _P["finish"]


class Recorder:
    """Stands in for the band and the cap: records each call's arguments."""

    def __init__(self) -> None:
        self.bands: list[tuple[F.Outline, float, str]] = []
        self.caps: list[tuple[F.Outline, Optional[F.Outline], float, bool, str]] = []

    def band(self, sink: SK.Sink, outline: F.Outline, z: float, *, accent: str) -> B.BandOut:
        self.bands.append((outline, z, accent))
        return B.BandOut([], [])

    def cap(self, sink: SK.Sink, outer: F.Outline, inner: Optional[F.Outline], z: float, *,
            soffit: bool = False, finish: str) -> list[int]:
        self.caps.append((outer, inner, z, soffit, finish))
        return []


class Built:
    def __init__(self) -> None:
        self.rows = SR.RowWriter()
        self.sink = SK.Sink(self.rows, TR.HouseIds(), 0, PREFIX, SR.STREAM_ATOMIC)
        self.lower = F.chamfered(CENTRE, LOWER_WD[0], LOWER_WD[1], CHAMFER, LOWER_TURN).points
        self.upper = F.chamfered(CENTRE, UPPER_WD[0], UPPER_WD[1], CHAMFER, LOWER_TURN + BLOCK_TURN).points
        self.rec = Recorder()
        self.out = _with_recorder(self.rec, lambda: J.junction(self.sink, self.lower, self.upper, Z0, Z1,
                                                                                accent=ACCENT))
        metas = self.rows.decoded()[SR.KEY_META]
        self.role = {i: metas[self.rows.part(i)[_P["meta"]] - 1][_COMPONENT] for i in range(1, self.rows.count() + 1)}

    def parts(self, role: str) -> list[int]:
        return [i for i, r in self.role.items() if r == role]


def _with_recorder(rec: Recorder, run: Callable[[], Any]) -> Any:
    band, cap = B.band, C.cap
    B.band, C.cap = rec.band, rec.cap
    try:
        return run()
    finally:
        B.band, C.cap = band, cap


def _sides(outline: F.Outline) -> list[tuple[F.Point2, F.Point2, float]]:
    """Each side's first vertex, unit direction and length."""
    out = []
    for k in range(len(outline)):
        a, b = outline[k], outline[(k + 1) % len(outline)]
        n = math.hypot(b[0] - a[0], b[1] - a[1])
        out.append((a, ((b[0] - a[0]) / n, (b[1] - a[1]) / n), n))
    return out


def _local(side, p) -> tuple[float, float]:
    """A plan point as (along the side from its first vertex, outward of it)."""
    a, t, _ = side
    d = (p[0] - a[0], p[1] - a[1])
    return d[0] * t[0] + d[1] * t[1], d[0] * t[1] - d[1] * t[0]


def check_floor_level(b: Built) -> tuple[bool, str]:
    """Catches decks whose depths or offsets aren't MOONLIGHT's own, so its lower floor wouldn't land on the
    junction's floor or its mega-decks wouldn't match."""
    base = Z0 - RP["Z_DECK_BOT"]
    want = ((Z0, base + RP["Z_LOWER"]), (base + RP["Z_SOFFIT"], base + RP["Z_DECK_TOP"]))
    got = (b.out.floor_deck, b.out.ceiling_deck)
    if any(abs(g - w) > TOL for gp, wp in zip(got, want) for g, w in zip(gp, wp)):
        return False, "decks %r, MOONLIGHT's levels %r" % (got, want)
    levels = [z for pair in want for z in pair]
    zs = sorted({round(p[2], 6) for i in b.parts(J.ROLE_DECK) for p in b.rows.corners(i)})
    if any(all(abs(z - w) > TOL for w in levels) for z in zs):
        return False, "deck parts at levels %r, not MOONLIGHT's %r" % (zs, levels)
    return True, "floor top %.1f" % want[0][1]


def check_glazing_inset(b: Built) -> tuple[bool, str]:
    """Catches glazing on the block's face, at another inset, or not turned with the block below."""
    lower, glazing = _sides(b.lower), b.out.glazing
    if len(glazing) != len(b.lower):
        return False, "glazing has %d corners, lower %d" % (len(glazing), len(b.lower))
    for k, side in enumerate(lower):
        for p in (glazing[k], glazing[(k + 1) % len(glazing)]):
            off = _local(side, p)[1]
            if abs(off + V.JUNCTION_INSET) > TOL:
                return False, "glazing side %d stands %.6f off lower's, not %r inside" % (k, off, V.JUNCTION_INSET)
    return True, "every side %r inside" % V.JUNCTION_INSET


def _in_bay(b: Built, sides, corners) -> bool:
    lo, hi = b.out.floor_deck[1], b.out.ceiling_deck[0]
    for bay in b.out.bays:
        loc = [_local(sides[bay.side], p) for p in corners]
        if all(bay.s0 - TOL <= s <= bay.s1 + TOL and off >= J.GLASS_T / 2 - TOL for s, off in loc) and \
                all(lo - TOL <= p[2] <= hi + TOL for p in corners):
            return True
    return False


def check_accents_in_bays(b: Built) -> tuple[bool, str]:
    """Catches X members that cross a mullion or post, leave their bay or the glass's clear height, sit behind the
    glass, or a bay without its one X (item 12: accents, one per bay)."""
    sides = _sides(b.out.glazing)
    accents = b.parts(J.ROLE_ACCENT)
    if len(accents) != ACCENTS_PER_BAY * len(b.out.bays):
        return False, "%d accent members for %d bays" % (len(accents), len(b.out.bays))
    for i in accents:
        if not _in_bay(b, sides, b.rows.corners(i)):
            return False, "accent part %d leaves every bay" % i
    for bay in b.out.bays:
        side = sides[bay.side]
        for i in b.parts(J.ROLE_MULLION):
            loc = [_local(side, p) for p in b.rows.corners(i)]
            if all(abs(off) <= J.MULLION_D for _, off in loc) and \
                    max(s for s, _ in loc) > bay.s0 + TOL and min(s for s, _ in loc) < bay.s1 - TOL:
                return False, "mullion part %d stands in bay %r" % (i, bay)
    return True, "%d X in %d bays" % (len(accents) // ACCENTS_PER_BAY, len(b.out.bays))


def check_storey(b: Built) -> tuple[bool, str]:
    """Catches any junction part (decks, glazing, accents) reaching above z1 into block 4 or below z0 into block 3."""
    if sorted(b.out.parts) != list(range(1, b.rows.count() + 1)):
        return False, "out.parts lists %d of the %d parts written" % (len(b.out.parts), b.rows.count())
    for i in b.out.parts:
        zs = [p[2] for p in b.rows.corners(i)]
        if min(zs) < Z0 - TOL or max(zs) > Z1 + TOL:
            return False, "part %d (%s) spans %.3f to %.3f" % (i, b.role[i], min(zs), max(zs))
    return True, "%d parts in %r to %r" % (b.rows.count(), Z0, Z1)


def check_stone_calls(b: Built) -> tuple[bool, str]:
    """Catches the band off block 3's outline or the storey's foot or without the tower's accent, or a cap that isn't
    block 3's top (from z0 up, STONE) or block 4's underside (down to z1, SOFFIT) round the glass line, so stone would
    float or overlap the decks."""
    glazing = b.out.glazing
    want_caps = [(b.lower, glazing, Z0, False, V.STONE), (b.upper, glazing, Z1, True, V.SOFFIT)]
    if b.rec.bands != [(b.lower, Z0, ACCENT)]:
        return False, "band calls %r" % (b.rec.bands,)
    if b.rec.caps != want_caps:
        return False, "cap calls %r" % (b.rec.caps,)
    return True, "band on lower at z0 with the accent; caps on z0 (STONE) and under z1 (SOFFIT) round the glazing"


def check_slabs_within(b: Built) -> tuple[bool, str]:
    """Catches a deck reaching past block 3's outline (a slab hanging off the tower)."""
    sides = _sides(b.lower)
    for i in b.parts(J.ROLE_DECK):
        for p in b.rows.corners(i):
            if any(_local(side, p)[1] > TOL for side in sides):
                return False, "deck part %d corner %r outside lower" % (i, p)
    return True, "%d deck parts inside lower" % len(b.parts(J.ROLE_DECK))


def check_storey_guard(b: Built) -> tuple[bool, str]:
    """Catches a storey that isn't MOONLIGHT's being built anyway (its decks would no longer match)."""
    rows = SR.RowWriter()
    sink = SK.Sink(rows, TR.HouseIds(), 0, PREFIX, SR.STREAM_ATOMIC)
    try:
        _with_recorder(Recorder(), lambda: J.junction(sink, b.lower, b.upper, Z0, Z1 + 1, accent=ACCENT))
    except ValueError:
        return True, "a storey one stud taller raises"
    return False, "a storey one stud taller built %d parts" % rows.count()


def check_undersides(b: Built) -> tuple[bool, str]:
    """Catches the ceiling deck's underside (the storey's ceiling, seen through the glazing) in any role but SOFFIT,
    or the floor deck reaching past the glass line or off block 3's top, where its underside would show."""
    ceiling, floor = [], []
    for i in b.parts(J.ROLE_DECK):
        zs = [p[2] for p in b.rows.corners(i)]
        (ceiling if min(zs) >= b.out.ceiling_deck[0] - TOL else floor).append((i, min(zs)))
    roles = {b.rows.part(i)[_FINISH] for i, _ in ceiling}
    if len(ceiling) == 0 or roles != {V.SOFFIT}:
        return False, "the ceiling deck's %d parts are %r, not SOFFIT" % (len(ceiling), roles)
    sides = _sides(b.out.glazing)
    for i, bottom in floor:
        if abs(bottom - Z0) > TOL or any(_local(side, p)[1] > TOL for side in sides for p in b.rows.corners(i)):
            return False, "floor deck part %d shows its underside (bottom %.3f, or past the glass line)" % (i, bottom)
    return True, "the ceiling deck's %d parts are SOFFIT; the floor deck's %d sit on block 3 inside the glass line" % (
        len(ceiling), len(floor))


CHECKS: tuple[Callable[[Built], tuple[bool, str]], ...] = (
    check_floor_level, check_glazing_inset, check_accents_in_bays, check_storey, check_stone_calls,
    check_slabs_within, check_undersides, check_storey_guard)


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
