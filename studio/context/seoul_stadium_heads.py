"""The Seoul 2100 stadium section's check of s5's stair heads against what s2 builds (brief 42, s2): one of the facade's
section checks (seoul_stadium). The facade loads this module where its checks run, as this module imports it.

The rule (b1's brief, after b2's survey of seoul-s5-int): each opening s2 cuts for a head is exactly that head's points
in s5's seoul_below.stadium_heads record (nothing grown, on the arrival edge or anywhere), and no stadium part stands in
the volume of any tread of any Below stair, so every top tread stays whole and every flight keeps its full headroom.
- The openings: per Heads entry (the concourse wells, the arrival well, the deck's lift and spiral stair), the floor's
  material is every box and wedge row of the section whose z range holds its floor's mid-depth (the slab,
  dims.SLAB_BOTTOM to dims.SLAB_TOP, for the wells and the arrival; the deck, dims.DECK_BOTTOM to dims.STAGE_TOP, for
  the deck's two), by its plan footprint. Samples every seoul_stadium_checks.RING_STEP round the entry's outline stand
  JOINT_TOL (Kit.Detail) in from each edge and JOINT_TOL out, and at each corner JOINT_TOL in and out across both its
  edges: one inside (in the entry's own convex pieces) on material, or one outside (in none of its pieces) on neither
  material nor another opening of that floor (the other entries' pieces on it, and on the slab s3's risers from the
  facade's peer_openings), is a mismatch; so is material over the entry's pieces of more than a JOINT_TOL-wide band
  round the outline in area (an island in the opening).
- The treads: each Below stair's flights as s5 records them (seoul_below_stair's "Reading a Stair record": riser k of
  n at (k - 1) treads from a along a to b, tread k between risers k and k + 1 at z0 + k risers, the flight's width
  across; a flight of one riser has no tread), each tread's volume from its top down a riser and up Plan.luau's DOOR_H.
  No box or wedge row of the section overlaps one by more than seoul_stadium_checks.PENETRATION_TOL
  (seoul_stadium_checks.intrusions). Below's table is read from ctx.tables under its seoul_plan.SECTIONS key, as
  seoul_below_export writes it (STAIRS); when it is not there yet the line says the treads were not checked.

API
- checks(ctx, read, decoded) -> list[(bool, str)]: a line per Heads entry and a line per Below stair (or one line when
  Below's table is not in ctx.tables), on the section's rows through `read` (seoul_rows.reader) and its decoded rows.
- Pure, for the offline test (plan studs; no ctx):
  - head_openings(heads) -> list[HeadOpening]: the Heads entries of a stadium_heads record, in the facade's order (the
    concourse wells by name, the arrival, the deck's lift, the deck's spiral by its pieces).
  - material(parts, corners, z) -> list[Polygon]: the plan footprints of the box and wedge rows whose z range holds z.
  - match(head, material, others, tol) -> Match: the samples round the head's outline and its mismatches (above).
  - tread_volumes(stair, door_h) -> list[Tread]: a stair record's treads, each with its volume's eight corners.
- HeadOpening, Match, Tread: the records above; FLOOR_SLAB and FLOOR_DECK, the two floors a head is cut in.

Units: plan studs throughout (the Heads and Below's records are plan studs; the dims through ctx.z).
"""
from __future__ import annotations

import importlib
import math
import os
import sys
from typing import Any, NamedTuple, Sequence

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import seoul_rows as rows  # noqa: E402
import seoul_stadium as facade  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_geom as geom  # noqa: E402

Point = geom.Point
Polygon = facade.Polygon
Check = facade.Check
Vec = sc.Vec

JOINT_TOL = sc.kit_detail("JOINT_TOL")   # Kit.Detail: an opening this close to its Heads points is them
SAMPLE_STEP = sc.RING_STEP               # studs between samples along an edge: finer than any slab piece's side
FLOOR_SLAB, FLOOR_DECK = "slab", "deck"
SHAPE_COLUMN = sc.SHAPE_COLUMN
PLAN_DOOR_H = "DOOR_H"                   # Plan.luau's door height (studs): the headroom over every tread
EXPORT_MODULE = "seoul_below_export"     # s5's written shape of the Below table (its STAIRS key)
# s5's Stair record fields (seoul_below_stair's "Reading a Stair record"); s5's modules export no names for them
STAIR_NAME, FLIGHTS = "name", "flights"
FLIGHT_A, FLIGHT_B, FLIGHT_Z0, FLIGHT_Z1, FLIGHT_RISERS, FLIGHT_WIDTH = "a", "b", "z0", "z1", "risers", "width"


class HeadOpening(NamedTuple):
    """A Heads entry: its name, the floor it is cut in, its outline (s5's points, CCW) and the convex pieces whose
    union is the outline (the outline itself when it is convex)."""
    name: str
    floor: str
    outline: Polygon
    pieces: list[Polygon]


class Match(NamedTuple):
    samples: int                 # samples taken, each a pair (in and out)
    material_in: list[Point]     # inside samples on material
    uncovered: list[Point]       # outside samples on neither material nor another opening
    island: float                # sq studs of material over the pieces
    island_limit: float          # the band JOINT_TOL wide round the outline, sq studs

    @property
    def ok(self) -> bool:
        return len(self.material_in) == 0 and len(self.uncovered) == 0 and self.island <= self.island_limit


class Tread(NamedTuple):
    flight: int                  # 1-based, in the stair's order
    tread: int                   # 1-based up the flight
    corners: list[Vec]           # the volume's eight corners


# --- the Heads entries ---------------------------------------------------------------------------------------------
def _points(poly: Sequence[Sequence[float]]) -> Polygon:
    return [(float(p[0]), float(p[1])) for p in poly]


def head_openings(heads: dict[str, Any]) -> list[HeadOpening]:
    out: list[HeadOpening] = []
    for r in sorted(heads[facade.HEADS_CONCOURSE], key=lambda r: r[facade.HEAD_NAME]) + [heads[facade.HEADS_ARRIVAL]]:
        out.append(HeadOpening(r[facade.HEAD_NAME], FLOOR_SLAB, _points(r[facade.HEAD_POLY]),
                               [_points(r[facade.HEAD_POLY])]))
    lift, spiral = heads[facade.HEADS_DECK_LIFT], heads[facade.HEADS_DECK_SPIRAL]
    out.append(HeadOpening(lift[facade.HEAD_NAME], FLOOR_DECK, _points(lift[facade.HEAD_POLY]),
                           [_points(lift[facade.HEAD_POLY])]))
    out.append(HeadOpening(spiral[facade.HEAD_NAME], FLOOR_DECK, _points(spiral[facade.HEAD_POLY]),
                           [_points(p) for p in spiral[facade.HEAD_PIECES]]))
    return out


def material(parts: Sequence[Any], corners: sc.CornersFn, z: float) -> list[Polygon]:
    out: list[Polygon] = []
    for row in parts:
        if row[SHAPE_COLUMN] not in sc.FACE_SHAPES:
            continue
        points = list(corners(row))
        if min(p[2] for p in points) < z < max(p[2] for p in points):
            out.append(sc.hull([(p[0], p[1]) for p in points]))
    return out


# --- the match -----------------------------------------------------------------------------------------------------
def _in_any(polys: Sequence[Polygon], p: Point) -> bool:
    return any(geom.inside_convex(q, p, 0.0) for q in polys)


def _near(polys: Sequence[Polygon], box: tuple[float, float, float, float]) -> list[Polygon]:
    x0, y0, x1, y1 = box
    return [q for q in polys if min(p[0] for p in q) <= x1 and max(p[0] for p in q) >= x0
            and min(p[1] for p in q) <= y1 and max(p[1] for p in q) >= y0]


def _normal(a: Point, b: Point) -> Point:
    """A CCW outline's outward unit normal on the edge a to b."""
    length = math.dist(a, b)
    return ((b[1] - a[1]) / length, -(b[0] - a[0]) / length)


def _samples(outline: Polygon, tol: float) -> list[tuple[Point, Point]]:
    """(in, out) pairs round the outline: along each edge from tol past one corner to tol short of the next, SAMPLE_STEP
    apart at most, tol in and out on its normal; and at each corner, tol in and out across both its edges."""
    out: list[tuple[Point, Point]] = []
    for i, a in enumerate(outline):
        b, prev = outline[(i + 1) % len(outline)], outline[i - 1]
        n, m = _normal(a, b), _normal(prev, a)
        corner = (n[0] + m[0], n[1] + m[1])
        out.append(((a[0] - corner[0] * tol, a[1] - corner[1] * tol), (a[0] + corner[0] * tol, a[1] + corner[1] * tol)))
        length = math.dist(a, b)
        k = max(1, math.ceil((length - 2 * tol) / SAMPLE_STEP))
        for j in range(k + 1):
            s = tol + (length - 2 * tol) * j / k
            q = (a[0] + (b[0] - a[0]) * s / length, a[1] + (b[1] - a[1]) * s / length)
            out.append(((q[0] - n[0] * tol, q[1] - n[1] * tol), (q[0] + n[0] * tol, q[1] + n[1] * tol)))
    return out


def _island(head: HeadOpening, near: Sequence[Polygon]) -> float:
    area = 0.0
    for piece in head.pieces:
        for foot in near:
            clip = geom.clip_convex(foot, piece)
            if len(clip) >= geom.MIN_POLYGON_SIDES:
                area += geom.polygon_area(clip)
    return area


def match(head: HeadOpening, mat: Sequence[Polygon], others: Sequence[Polygon], tol: float) -> Match:
    """The head's outline against the floor's material and the floor's other openings (module docstring)."""
    xs, ys = [p[0] for p in head.outline], [p[1] for p in head.outline]
    pad = 2 * tol + SAMPLE_STEP
    near = _near(mat, (min(xs) - pad, min(ys) - pad, max(xs) + pad, max(ys) + pad))
    material_in: list[Point] = []
    uncovered: list[Point] = []
    pairs = _samples(head.outline, tol)
    for p_in, p_out in pairs:
        if _in_any(head.pieces, p_in) and _in_any(near, p_in):
            material_in.append(p_in)
        if not _in_any(head.pieces, p_out) and not _in_any(near, p_out) and not _in_any(others, p_out):
            uncovered.append(p_out)
    perimeter = sum(math.dist(a, head.outline[(i + 1) % len(head.outline)]) for i, a in enumerate(head.outline))
    return Match(len(pairs), material_in, uncovered, _island(head, near), tol * perimeter)


# --- the treads ----------------------------------------------------------------------------------------------------
def tread_volumes(stair: dict[str, Any], door_h: float) -> list[Tread]:
    out: list[Tread] = []
    for f_index, f in enumerate(stair[FLIGHTS], start=1):
        n = int(f[FLIGHT_RISERS])
        if n < 2:
            continue
        a, b = (f[FLIGHT_A][0], f[FLIGHT_A][1]), (f[FLIGHT_B][0], f[FLIGHT_B][1])
        run = math.dist(a, b)
        tread, riser, half = run / (n - 1), (f[FLIGHT_Z1] - f[FLIGHT_Z0]) / n, f[FLIGHT_WIDTH] / 2
        u, v = ((b[0] - a[0]) / run, (b[1] - a[1]) / run), (-(b[1] - a[1]) / run, (b[0] - a[0]) / run)
        for k in range(1, n):
            top = f[FLIGHT_Z0] + k * riser
            heights = (top - riser, top + door_h)
            corners = [(a[0] + u[0] * s + v[0] * t, a[1] + u[1] * s + v[1] * t, z)
                       for s in ((k - 1) * tread, k * tread) for t in (-half, half) for z in heights]
            out.append(Tread(f_index, k, corners))
    return out


# --- the checks ----------------------------------------------------------------------------------------------------
def _floor_z(ctx: Any) -> dict[str, float]:
    return {FLOOR_SLAB: ctx.z((dims.SLAB_BOTTOM + dims.SLAB_TOP) / 2),
            FLOOR_DECK: ctx.z((dims.DECK_BOTTOM + dims.STAGE_TOP) / 2)}


def _others(ctx: Any, heads: Sequence[HeadOpening], head: HeadOpening) -> list[Polygon]:
    """The floor's other openings round a head: the other heads' pieces on its floor, and on the slab the risers."""
    out = [p for h in heads if h.floor == head.floor and h.name != head.name for p in h.pieces]
    if head.floor == FLOOR_SLAB:
        out += facade.peer_openings(ctx, log=lambda _line: None)[facade.OPEN_RISERS]
    return out


def _match_line(head: HeadOpening, m: Match) -> Check:
    listed = ["(%.2f, %.2f)" % p for p in (m.material_in + m.uncovered)[:facade.MAX_LISTED]]
    return (m.ok, "head %s: the %s's opening is its Heads points within JOINT_TOL %.3f (%d samples round its %d "
            "edges: %d inside on stadium material, %d outside on no material or opening; %.4f sq studs of material "
            "over it, at most %.4f%s)" % (head.name, head.floor, JOINT_TOL, m.samples, len(head.outline),
                                          len(m.material_in), len(m.uncovered), m.island, m.island_limit,
                                          "" if len(listed) == 0 else ": " + ", ".join(listed)))


def _opening_checks(ctx: Any, d: Any) -> list[Check]:
    heads = head_openings(facade._heads(ctx))
    mats = {key: material(d[rows.KEY_PARTS], rows.corners, z) for key, z in _floor_z(ctx).items()}
    return [_match_line(h, match(h, mats[h.floor], _others(ctx, heads, h), JOINT_TOL)) for h in heads]


def _below_stairs(ctx: Any) -> tuple[list[dict[str, Any]], str]:
    """Below's Stair records from ctx.tables, and why there are none when there are none."""
    import seoul_plan  # the sections' keys; loaded here so the section's import stays light

    key = next(k for k, stem in seoul_plan.SECTIONS if stem == facade.BELOW)
    stairs = importlib.import_module(EXPORT_MODULE).STAIRS
    table = ctx.tables.get(key)
    if table is None:
        return [], "%s not run before these checks" % key
    if stairs not in table:
        return [], "%s's table holds no %s" % (key, stairs)
    return list(table[stairs]), ""


def _tread_checks(ctx: Any, read: Any, d: Any) -> list[Check]:
    import seoul_plan  # Plan.luau's DOOR_H; loaded here so the section's import stays light

    stairs, why = _below_stairs(ctx)
    if len(stairs) == 0:
        return [(True, "Below's stair treads not checked against the stadium's parts: %s" % why)]
    door_h = seoul_plan.CP["P"][PLAN_DOOR_H]
    out: list[Check] = []
    for stair in stairs:
        treads = tread_volumes(stair, door_h)
        hits = sc.intrusions([t.corners for t in treads], d[rows.KEY_PARTS], rows.corners)
        listed = ["flight %d tread %d: %s %.3f studs deep" % (treads[v].flight, treads[v].tread,
                                                             facade._describe(read, i), depth)
                  for v, i, depth in hits[:facade.MAX_LISTED]]
        out.append((len(hits) == 0, "Below's %s: no stadium part in its %d treads' volumes (a riser under each to "
                    "DOOR_H %.2f over it; %d in%s)" % (stair[STAIR_NAME], len(treads), door_h, len(hits),
                                                      "" if len(listed) == 0 else ": " + "; ".join(listed))))
    return out


def checks(ctx: Any, read: Any, decoded: Any) -> list[Check]:
    return _opening_checks(ctx, decoded) + _tread_checks(ctx, read, decoded)
