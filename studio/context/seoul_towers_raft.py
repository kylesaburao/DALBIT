#!/usr/bin/env python3
"""The towers' rafts cut by Below's slots (brief 42, s4; answer 100: a corridor-sized slot through each tower's
foundation, where s5's corridors end under the lobby at its stair and service lift; the foundation's checks treat the
slot as an intended opening). Pure Python: boxes and slots in, boxes out; it never runs section(). The one exception is
load_slots, which imports seoul_below lazily (the Below owner's module, pure by its contract). The suite:
python3 studio/context/tests/seoul_towers_raft_test.py.

A box is ((x, y, z), (sx, sy, sz), yaw) in plan studs, (x, y, z) its centre, sx along the yaw's u = (cos, sin), sy along
v = (-sin, cos) (rows.box's frame, as seoul_towers.raft_corners places the corners); a raft is
seoul_towers_loft.foundation_box's ((x, y), (sx, sy, sz), yaw) with its top z.

Answer 100's z range: a slot removes only its z0..z1 overlap with the raft, not the raft's full depth. Its z0 is Below's
L1 slab underside, inside the raft's depth, so the raft stays solid under the corridor's slab (the corridor's floor
bears on it) and opens from there up through the raft's top to the lobby.

API
    SLOT_TOWER, SLOT_POLY, SLOT_Z0, SLOT_Z1   seoul_below.raft_slots' keys: the tower's English name (a tower record's
                               nameEn), the slot's plan polygon (a rect, CCW, plan studs), its bottom (Below's L1 slab
                               underside) and its top (the lobby floor's top)
    ALIGN_TOL                  degrees: a slot whose every edge lies this near a raft axis is cut as the rect it is
    load_slots(ctx, note=print) -> [slot] or None: seoul_below.raft_slots(ctx) when the module and the function exist;
        else None, and note gets one NOTE line (None for no line)
    by_tower(slots, names) -> {name: [slot]}: the slots grouped by tower, every name in names present (an empty list
        when it has none); raises naming a slot's tower that isn't in names
    opening(raft, top, slot, warn=print) -> (u0, u1, v0, v1, z0, z1): the slot's hole in the raft's frame (u, v about
        the raft's centre, z plan), clipped to the raft; a slot turned more than ALIGN_TOL off the raft's axes is cut
        by its bounding box in the raft's frame and warn gets a NOTE naming the tower; a hole edge nearer a raft face
        than MIN_SIZE moves onto it (a NOTE), so no piece is thinner than a part may be; raises naming the tower and
        the numbers when the slot doesn't overlap the raft in plan or in z
    subtract(ext, hole) -> [ext]: an extent (u0, u1, v0, v1, z0, z1) less a hole, as at most six extents that share
        faces but don't overlap: under the hole, over it, then in the hole's z band the two u strips at full v and the
        two v strips between them; [ext] when the hole misses it
    cut(raft, top, slots, warn=print) -> [box]: the raft less each slot's opening, in that order; the first box is the
        piece under the hole (the largest) when there is one; [the whole raft] with no slots (the raft's own
        numbers, its centre z top - sz / 2)
    volume(ext) -> cubic studs; union_volume(exts) -> the volume their union covers
    check(raft, top, slots, pieces, tower) -> [(passed, message)]: pieces (boxes) inside the raft, on its yaw, no two
        overlapping, none reaching into an opening, and their volume the raft's less the openings' union (VOLUME_TOL);
        an INFO line with the pieces and openings
"""
import importlib
import importlib.util
import itertools
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from seoul_towers_values import MIN_SIZE  # noqa: E402

SLOT_TOWER, SLOT_POLY, SLOT_Z0, SLOT_Z1 = "tower", "poly", "z0", "z1"   # seoul_below.raft_slots' keys
BELOW_MODULE, BELOW_SLOTS = "seoul_below", "raft_slots"                  # the Below owner's module and function
ALIGN_TOL = 0.1      # degrees: a rect rounded to the tables' places turns far less; a slot laid on purpose turns more
QUARTER = 90.0       # degrees between a raft's axes
YAW_TOL = 1e-6       # degrees: a piece on the raft's yaw
FIT_TOL = 1e-6       # studs: a piece inside the raft, or touching an opening, after float rounding
VOLUME_TOL = 1e-6    # the pieces' volume against the raft's less the openings', as a share of the raft's
U0, U1, V0, V1, Z0, Z1 = range(6)   # an extent's fields


# ---------------------------------------------------------------------------------------------------- slots
def load_slots(ctx, note=print):
    fn = None
    if importlib.util.find_spec(BELOW_MODULE) is not None:
        fn = getattr(importlib.import_module(BELOW_MODULE), BELOW_SLOTS, None)
    if fn is None:
        if note is not None:
            note(f"NOTE seoul_towers_raft: {BELOW_MODULE}.{BELOW_SLOTS} isn't available yet, so every raft builds "
                 f"whole (answer 100's slots come from the Below owner)")
        return None
    return list(fn(ctx))


def by_tower(slots, names):
    out = {name: [] for name in names}
    for slot in slots:
        if slot[SLOT_TOWER] not in out:
            raise ValueError(f"seoul_towers_raft: a slot names tower {slot[SLOT_TOWER]!r}, which isn't one of "
                             f"{list(names)}")
        out[slot[SLOT_TOWER]].append(slot)
    return out


# ---------------------------------------------------------------------------------------------------- the frame
def _axes(yaw):
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    return c, s


def to_local(raft, p):
    (x, y), _, yaw = raft
    c, s = _axes(yaw)
    dx, dy = p[0] - x, p[1] - y
    return (c * dx + s * dy, -s * dx + c * dy)


def to_box(raft, ext):
    (x, y), _, yaw = raft
    c, s = _axes(yaw)
    uc, vc = (ext[U0] + ext[U1]) / 2, (ext[V0] + ext[V1]) / 2
    return ((x + c * uc - s * vc, y + s * uc + c * vc, (ext[Z0] + ext[Z1]) / 2),
            (ext[U1] - ext[U0], ext[V1] - ext[V0], ext[Z1] - ext[Z0]), yaw)


def raft_extent(raft, top):
    _, (sx, sy, sz), _ = raft
    return (-sx / 2, sx / 2, -sy / 2, sy / 2, top - sz, top)


def turn(raft, poly):
    """The most any edge of poly turns off the raft's nearest axis, degrees."""
    yaw = raft[2]
    worst = 0.0
    for a, b in zip(poly, poly[1:] + poly[:1]):
        deg = math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])) - yaw
        off = deg % QUARTER
        worst = max(worst, min(off, QUARTER - off))
    return worst


# ---------------------------------------------------------------------------------------------------- the cut
def _snap(lo, hi, a, b):
    """The hole's span (a, b) clipped to (lo, hi), an end nearer a face than MIN_SIZE moved onto it; and whether one
    moved."""
    a, b = max(a, lo), min(b, hi)
    na = lo if a - lo < MIN_SIZE else a
    nb = hi if hi - b < MIN_SIZE else b
    return na, nb, (na, nb) != (a, b)


def opening(raft, top, slot, warn=print):
    name = slot[SLOT_TOWER]
    ext = raft_extent(raft, top)
    pts = [to_local(raft, p) for p in slot[SLOT_POLY]]
    us, vs = [p[0] for p in pts], [p[1] for p in pts]
    hole = (min(us), max(us), min(vs), max(vs), slot[SLOT_Z0], slot[SLOT_Z1])
    if not _overlaps(hole, ext):
        raise ValueError(f"seoul_towers_raft: {name}'s slot doesn't meet its raft: slot u "
                         f"{hole[U0]:.3f}..{hole[U1]:.3f}, v {hole[V0]:.3f}..{hole[V1]:.3f}, "
                         f"z {hole[Z0]:.3f}..{hole[Z1]:.3f} in the raft's frame; "
                         f"raft u {ext[U0]:.3f}..{ext[U1]:.3f}, v {ext[V0]:.3f}..{ext[V1]:.3f}, "
                         f"z {ext[Z0]:.3f}..{ext[Z1]:.3f} (centre {raft[0]}, yaw {raft[2]})")
    off = turn(raft, list(slot[SLOT_POLY]))
    if off > ALIGN_TOL and warn is not None:
        warn(f"NOTE seoul_towers_raft: {name}'s slot turns {off:.3f} degrees off its raft's axes (ALIGN_TOL "
             f"{ALIGN_TOL}): cut by its bounding box in the raft's frame, {hole[U1] - hole[U0]:.3f} by "
             f"{hole[V1] - hole[V0]:.3f}")
    u0, u1, mu = _snap(ext[U0], ext[U1], hole[U0], hole[U1])
    v0, v1, mv = _snap(ext[V0], ext[V1], hole[V0], hole[V1])
    z0, z1, mz = _snap(ext[Z0], ext[Z1], hole[Z0], hole[Z1])
    if (mu or mv or mz) and warn is not None:
        warn(f"NOTE seoul_towers_raft: {name}'s slot ends within MIN_SIZE {MIN_SIZE} of a raft face, so the opening "
             f"reaches that face")
    return (u0, u1, v0, v1, z0, z1)


def _overlaps(a, b, tol=0.0):
    return all(min(a[hi], b[hi]) - max(a[lo], b[lo]) > tol for lo, hi in ((U0, U1), (V0, V1), (Z0, Z1)))


def subtract(ext, hole):
    if not _overlaps(ext, hole):
        return [ext]
    u0, u1 = max(ext[U0], hole[U0]), min(ext[U1], hole[U1])
    v0, v1 = max(ext[V0], hole[V0]), min(ext[V1], hole[V1])
    z0, z1 = max(ext[Z0], hole[Z0]), min(ext[Z1], hole[Z1])
    eu0, eu1, ev0, ev1, ez0, ez1 = ext
    out = [(eu0, eu1, ev0, ev1, ez0, z0), (eu0, eu1, ev0, ev1, z1, ez1),
           (eu0, u0, ev0, ev1, z0, z1), (u1, eu1, ev0, ev1, z0, z1),
           (u0, u1, ev0, v0, z0, z1), (u0, u1, v1, ev1, z0, z1)]
    return [e for e in out if e[U1] > e[U0] and e[V1] > e[V0] and e[Z1] > e[Z0]]


def cut(raft, top, slots, warn=print):
    whole = raft_extent(raft, top)
    pieces = [whole]
    for slot in slots:
        hole = opening(raft, top, slot, warn)
        pieces = [p for piece in pieces for p in subtract(piece, hole)]
    if pieces == [whole]:   # the raft's own numbers to the last bit, not ones rebuilt from its extent
        (x, y), (sx, sy, sz), yaw = raft
        return [((x, y, top - sz / 2), (sx, sy, sz), yaw)]
    return [to_box(raft, p) for p in pieces]


# ---------------------------------------------------------------------------------------------------- checks
def volume(ext):
    return (ext[U1] - ext[U0]) * (ext[V1] - ext[V0]) * (ext[Z1] - ext[Z0])


def union_volume(exts):
    """The volume the extents' union covers: the grid of their faces, a cell counted when one covers it."""
    if not exts:
        return 0.0
    grid = [sorted({e[k] for e in exts for k in pair}) for pair in ((U0, U1), (V0, V1), (Z0, Z1))]
    total = 0.0
    for (ua, ub), (va, vb), (za, zb) in itertools.product(*(list(zip(g, g[1:])) for g in grid)):
        mid = ((ua + ub) / 2, (va + vb) / 2, (za + zb) / 2)
        if any(e[U0] < mid[0] < e[U1] and e[V0] < mid[1] < e[V1] and e[Z0] < mid[2] < e[Z1] for e in exts):
            total += (ub - ua) * (vb - va) * (zb - za)
    return total


def to_extent(raft, box):
    """A box on the raft's yaw as an extent in the raft's frame."""
    (x, y, z), (sx, sy, sz), _ = box
    u, v = to_local(raft, (x, y))
    return (u - sx / 2, u + sx / 2, v - sy / 2, v + sy / 2, z - sz / 2, z + sz / 2)


def check(raft, top, slots, pieces, tower):
    ext = raft_extent(raft, top)
    holes = [opening(raft, top, slot, None) for slot in slots]
    off_yaw = [k for k, b in enumerate(pieces) if abs((b[2] - raft[2] + 180.0) % 360.0 - 180.0) > YAW_TOL]
    exts = [to_extent(raft, b) for b in pieces]
    outside = [k for k, e in enumerate(exts)
               if e[U0] < ext[U0] - FIT_TOL or e[U1] > ext[U1] + FIT_TOL or e[V0] < ext[V0] - FIT_TOL
               or e[V1] > ext[V1] + FIT_TOL or e[Z0] < ext[Z0] - FIT_TOL or e[Z1] > ext[Z1] + FIT_TOL]
    overlapping = [(i, j) for i, j in itertools.combinations(range(len(exts)), 2)
                   if _overlaps(exts[i], exts[j], FIT_TOL)]
    in_hole = [k for k, e in enumerate(exts) if any(_overlaps(e, h, FIT_TOL) for h in holes)]
    want = volume(ext) - union_volume(holes)
    got = sum(volume(e) for e in exts)
    return [(not off_yaw and not outside, f"{tower} raft: {len(pieces)} pieces on its yaw and inside it "
                                          f"(off its yaw {off_yaw}, outside {outside})"),
            (not overlapping and not in_hole, f"{tower} raft: no two pieces overlap {overlapping} and none reaches "
                                              f"into a slot's opening {in_hole}"),
            (abs(got - want) <= VOLUME_TOL * volume(ext), f"{tower} raft: pieces' volume {got:.3f} against the "
                                                          f"raft's less its openings' {want:.3f}"),
            (True, f"INFO {tower} raft: {len(pieces)} pieces, {len(holes)} openings "
                   f"{[tuple(round(c, 3) for c in h) for h in holes]} (u, v about its centre; z plan)")]
