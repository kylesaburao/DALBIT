"""The Seoul 2100 stadium's floor (brief 42, s2): the slab at the street's level from the stage pit's wall to the drum,
the audience floor's pattern (answer 58), the drainage channel, the concourse floor with its brass lines and the
arrival runner, the heads of the stair wells (guards, nosings, signs) and the risers' edge trims. No lights.

What it owns
- The slab, dims.SLAB_BOTTOM to dims.SLAB_TOP, flags "s", a tiling with every opening cut, exact but for the strips
  of a fill lower than STRIP_MIN (Kit.Detail.COPLANAR_SET, where a lobby outline's edge runs nearly along a fill's
  strips): their parts would be thinner than the coplanar check's tolerance, so each is left open, a crack flush to
  the eye, and its area counted (FloorRecord.dropped, the area check's "left open"):
  - the audience floor (site.grade_slab.001), BlackStone, from the pit's edge (a dims.STAGE_FACETS-gon at
    dims.PIT_EDGE_R) to dims.AUDIENCE_R (the dims.RING_FACETS-gon), strip-filled per model sector with the pit and the
    openings as holes;
  - per facet of the RING_FACETS-gon from dims.DRAIN_R0 to dims.SLAB_R, one column of boxes over the facet's common
    span (the drainage channel's grate, site.drainage_channel.001; the brass edge line; the concourse's Stone,
    site.concourse_slab.001) and the facet's two side triangles in the concourse's Stone (narrower than a hair where
    they pass the channel and the edge line); a facet an opening or the runner touches is strip-filled per zone in its
    own frame instead; inside a joint's arc (seoul_stadium_joints) the concourse stops at the seam, the glazing's
    outer face (the RING_FACETS-gon at dims.FIN_R0), and s4's lobby floor runs on from it; the concourse also stops
    at each tower lobby's floor outline (the facade's OPEN_LOBBIES pieces, cut like the other openings), so the
    lobby's floor is the only floor inside it;
  - the arrival runner on the arrival axis: BlackStone edged in Brass, from the slab's edge in to dims.CONCOURSE_R0,
    either side of the arrival well (Moonlight's G hall runner).
- Inlays laid on the slab's top, Kit.Detail.INLAY_STEP or two proud (flush to the eye, never sunk into the slab or
  into each other): the pale Stone bands every RING_PITCH (BAND_LAYER steps; each piece a facet's common span, its
  ends cut back to the sides of the radial joint between it and the next); the radial joints (F_JOINT) on every
  JOINT_EVERY-th facet line, running on between the band pieces; the concourse's brass lines every BRASS_LINE_EVERY
  bays, mid-way between the columns, from the inner glazed wall's kick to the drum's glazing; the channel's slot
  (F_SLOT, SLOT_W down the grate's middle, a piece per facet); LINE_LAYER steps for all but the bands. Each stops at
  every well's head (head_reach round it), at a riser's trim and at the runner.
- Each well's head: a brass nosing round the opening; the house glass balustrade (a Fin shoe on the slab, the glass on
  the shoe, a brass cap rail on the glass, GUARD_H tall) on its three sides other than the side people step down
  from; one "계단 STAIRS" sign on a small BlackStone plate on the far guard's glass, facing the approach across the
  well. No part above the inlays stands in the LANE_W lanes round a head. A riser's opening gets only a thin trim.
- The models Floor01..FloorNN (parent 0, Atomic): one per SECTOR_DEG sector of the floor, by each part's centre.

The step-off side: with s5's step-offs (the facade's OPEN_WELL_STEPS and OPEN_ARRIVAL_STEPS), each well's edge
nearest its step-off (seoul_stadium.step_edge; a ValueError when the step-off stands on no edge). Without them, the
PROVISIONAL rules: the arrival well's short edge farther from the stage (STEP_OFF_OUTER, the portal's side); each
concourse well's short edge at its counter-clockwise end (STEP_OFF_CCW, archive angle increasing). Every well is a
rectangle (a ValueError otherwise).

API
- build(ctx, w, openings) -> dict: writes the floor's rows through w; returns {} (no extra tables).
- floor(ctx, w, openings) -> FloorRecord: the same, returning what verify needs.
- head_specs(openings) -> list[HeadSpec]: the wells it heads, in order (concourse wells, then the arrival well), each
  with its PROVISIONAL rule and s5's step-off (None until sent). step_side(ctx, spec) -> int: the index of the edge
  people step off from (the side without a guard).
- INLAY_RISE: studs; a part whose top is at most this over the slab lies flush in it (the inlays), walked over.
- verify(ctx, w, record) -> list[(bool, str)]: the floor's checks on the rows it wrote.
- head_reach(ctx) -> float: studs from a well's edge to its head's outer extent on every side (nosing and guard): a
  well head occupies the well's rectangle grown by this (for the inner glazed wall's posts).
- checks(ctx, tables) -> list[(bool, str)]: builds the floor again on a fresh writer with the facade's openings and
  verifies it (the section's tables are only used for the count the facade recorded).
`openings` is the facade's peer_openings dict: plan-stud convex polygons, CCW, per key (risers, wells, arrival, the
lobbies' pieces; the deck's are the stage's), and the wells' and arrival's step-offs when s5 sent them. Units: archive metres here, plan
studs only through ctx.xy, ctx.z, ctx.studs and ctx.yaw; Kit's house details (INLAY_STEP, SHOE_H, SHOE_D, GLASS_T)
are read in studs through seoul_stadium_checks.kit_detail.
"""
from __future__ import annotations

import math
import os
import sys
from typing import Any, NamedTuple, Optional, Sequence

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import seoul_rows as rows  # noqa: E402
import seoul_stadium as facade  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_geom as geom  # noqa: E402
import seoul_stadium_innerwall as iw  # noqa: E402  (the inner glazed wall's line, read at build time)
import seoul_stadium_joints as joints  # noqa: E402
import seoul_stadium_parts as parts  # noqa: E402

Point = geom.Point
Polygon = list[Point]
Check = tuple[bool, str]

# --- the audience floor's pattern (answer 58) ----------------------------------------------------------------------
RING_PITCH = 7.0          # a pale band every 23 studs: a few metres, so the rings read across a 444-stud floor
BAND_W = 0.6              # a band 2 studs wide: a stride's width, pale against the BlackStone at a distance
FIRST_BAND_R = dims.STAGE_R + RING_PITCH   # the first band one pitch out from the stage's base
LAST_BAND_CLEAR = RING_PITCH / 2           # the last band ends at least half a pitch inside the audience floor's edge
BAND_FACETS = dims.STAGE_FACETS            # each band piece spans two of the floor edge's facets
JOINT_EVERY = dims.RING_FACETS // BAND_FACETS   # a radial joint on every second facet line: where band pieces meet
JOINT_W = 0.07            # a fine dark line, about a quarter stud: reads at a stride, quiet across the floor
SLOT_W = (dims.DRAIN_R1 - dims.DRAIN_R0) / 3   # the channel's slot: the grate's middle third (a slot drain)

# --- the concourse -------------------------------------------------------------------------------------------------
BRASS_W = dims.CONCOURSE_R0 - dims.DRAIN_R1   # every floor brass line as wide as the archive's channel-to-concourse edge
BRASS_LINE_EVERY = 5      # bays: a line every 15 degrees,
LINE_PHASE = BRASS_LINE_EVERY * dims.BAY_DEG / 2   # half way between the archive's columns (every 15 degrees, on
                                                   # every exit's and joint's axis): clear of columns and portals
LINE_END_R = dims.GLAZING_R - dims.GLAZING_T / 2   # the glazing's inner face's vertex radius (the drum's chords)
RUNNER_W = dims.ENTRY_PATH_W   # the arrival runner: the grand entrances' radial path width

# --- the wells' heads and the risers' trims ------------------------------------------------------------------------
TRIM_W = BRASS_W / 2      # a riser's edge trim: half a brass line (s3's plinth covers the riser)
GUARD_H = 1.05            # the house balustrade's 3.5 studs, the cap rail's top above the slab
CAP_W = 0.12              # the cap rail: wider than the glass (Kit GLASS_T), narrower than the shoe (Kit SHOE_D)
CAP_H = 0.05              # the cap rail's depth
PLATE_W = 1.2             # the stair sign's plate: wide enough for one row of "계단 STAIRS"
PLATE_H = 0.45            # its height: about half the glass between the shoe and the cap rail, which carries it
PLATE_T = 0.12            # its thickness, off the glass's inner face (still clear of the opening's edge)
LANE_W = 3.6              # a walking lane beside a well head: the house's primary route, 12 studs (docs/ops/rules.md)
SIGN_TEXT = "계단 STAIRS"
SIGN_FONT = "LabelFont"   # the house's in-world display font
SIGN_FACE = "Front"       # the plate's face toward the approach (Enum.NormalId)

# --- Kit's house details, in studs -----------------------------------------------------------------------------------
STEP = sc.kit_detail("INLAY_STEP")   # an inlay's offset from the face it lies on: flush to the eye, never coplanar
SHOE_H = sc.kit_detail("SHOE_H")
SHOE_D = sc.kit_detail("SHOE_D")
GLASS_T = sc.kit_detail("GLASS_T")
BAND_LAYER = 2            # the bands lie two steps proud (and deep), over the joints' one
LINE_LAYER = 1            # joints, brass lines, nosings and trims: one step proud and deep
INLAY_RISE = max(BAND_LAYER, LINE_LAYER) * STEP + sc.COPLANAR_TOL   # studs: a part whose top is at most this over
                                                                    # the slab lies flush in it, walked over
STRIP_MIN = sc.kit_detail("COPLANAR_SET")   # a fill's strip lower than this is left open: its parts would lie within
                                            # the coplanar tolerance of their neighbours' faces

# --- finishes (Kit.Palette, frozen) --------------------------------------------------------------------------------
F_FIELD = rows.FINISH_PALETTE + "BlackStone"
F_BAND = rows.FINISH_PALETTE + "Stone"
F_JOINT = rows.FINISH_PALETTE + "Hood"     # one step darker than BlackStone, matte: a shadowed joint
F_SLOT = rows.FINISH_PALETTE + "Hood"      # the channel's slot: the dark under the grate
F_GRATE = rows.FINISH_PALETTE + "Grate"
F_BRASS = rows.FINISH_PALETTE + "Brass"
F_CONCOURSE = rows.FINISH_PALETTE + "Stone"
F_SHOE = rows.FINISH_PALETTE + "Fin"       # the house balustrade's shoe
F_GLASS = rows.FINISH_PALETTE + "Glass"
F_PLATE = rows.FINISH_PALETTE + "BlackStone"

# --- ids (archive ids for the slabs and the channel; house ids "house.site.<role>.<nnn>") --------------------------
GROUP = "site"
GRADE_SLAB, CONCOURSE_SLAB, CHANNEL = "site.grade_slab.001", "site.concourse_slab.001", "site.drainage_channel.001"
ARCHIVE_IDS = (GRADE_SLAB, CONCOURSE_SLAB, CHANNEL)
HOUSE_ID = "house.site.%s.%03d"
ROLE_GRADE, ROLE_CONCOURSE, ROLE_CHANNEL = "grade_slab", "concourse_slab", "drainage_channel"
ROLE_EDGE, ROLE_BAND, ROLE_JOINT, ROLE_LINE = "edge_line", "floor_band", "floor_joint", "brass_line"
ROLE_SLOT = "drain_slot"
ROLE_RUNNER, ROLE_RUNNER_EDGE = "runner", "runner_edge"
ROLE_NOSING, ROLE_GUARD, ROLE_SIGN, ROLE_TRIM = "well_nosing", "well_guard", "stair_sign", "riser_trim"
AT_AUDIENCE, AT_CONCOURSE, AT_WELL, AT_RISER = "audience", "concourse", "well", "riser"

# --- models ----------------------------------------------------------------------------------------------------------
MODEL_NAME = "Floor%02d"
SECTOR_DEG = 60.0         # d2's ring sectors: six of 60 degrees
SECTOR_START = 30.0       # bounded by the radial truss lines (90, 210, 330) and their mid-lines, on the bay grid
QUARTER_TURN = 90.0       # a sector's frame: local +y along its bisector
MAX_PARTS = 1000          # an Atomic chunk's cap
FLOOR_AIM = 2000          # the floor's share of answer 39 item 6's floor-and-platform 3,000 (printed; the facade
                          # gates the group's budget)

# --- the step-off rules (PROVISIONAL, used while the openings carry no step-offs) ------------------------------------
STEP_OFF_OUTER, STEP_OFF_CCW = "outer", "ccw"
RECT_SIDES = 4
RIGHT_ANGLE_EPS = 1e-6    # |cos| between a rectangle's adjacent sides below this is a right angle
AREA_TOL = 1e-6           # relative tolerance of the floor's total area


class Style(NamedTuple):
    finish: str
    meta: int
    flags: str


class FloorRecord(NamedTuple):
    first: int                   # the floor's first Parts index
    last: int                    # its last
    models: dict[int, int]       # Models index -> parts written into it
    tiling: list[int]            # the slab's rows (SLAB_BOTTOM to SLAB_TOP)
    openings: list[Polygon]      # the risers', wells' and arrival well's polygons, the joints' seam cuts and the
                                 # lobbies' pieces
    signs: int                   # signs written
    wells: int                   # well heads built
    slab_sources: set[str]       # the source ids the slab's rows carry
    lanes: list[Polygon]         # the walking lanes round the well heads (no part above the inlays in them)
    dropped: list[Polygon]       # the fills' strips lower than STRIP_MIN, left open (plan studs)


class HeadSpec(NamedTuple):
    """A well to head: its polygon, the PROVISIONAL rule for its step-off side and s5's step-off (None until sent)."""
    poly: Polygon
    rule: str
    step: Optional[facade.StepOff]


class Rect(NamedTuple):
    centre: Point
    u: Point                     # unit along side 0
    v: Point                     # unit along side 1 (u turned a quarter CCW)
    lu: float                    # side 0's length
    lv: float                    # side 1's length


# --- plane helpers ---------------------------------------------------------------------------------------------------
def _add(a: Point, b: Point, k: float = 1.0) -> Point:
    return (a[0] + k * b[0], a[1] + k * b[1])


def _sub(a: Point, b: Point) -> Point:
    return (a[0] - b[0], a[1] - b[1])


def _dot(a: Point, b: Point) -> float:
    return a[0] * b[0] + a[1] * b[1]


def _unit(a: Point) -> Point:
    n = math.hypot(a[0], a[1])
    return (a[0] / n, a[1] / n)


def _turn(p: Point, deg: float) -> Point:
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return (p[0] * c - p[1] * s, p[0] * s + p[1] * c)


def _heading(d: Point) -> float:
    return math.degrees(math.atan2(d[1], d[0]))


def _overlap(a: Sequence[Point], b: Sequence[Point]) -> float:
    clip = geom.clip_convex(a, b)
    return geom.polygon_area(clip) if len(clip) >= geom.MIN_POLYGON_SIDES else 0.0


def _hull(points: Sequence[Point]) -> Polygon:
    """The convex hull, CCW (a part's plan footprint from its corners)."""
    return sc.hull(points)


def _rect(poly: Sequence[Point]) -> Rect:
    """A rectangle's frame from its CCW corners; ValueError when it is not a rectangle."""
    p = list(poly)
    if len(p) != RECT_SIDES:
        raise ValueError("seoul_stadium_floor: a well or riser must be a rectangle, got %d corners" % len(p))
    e0, e1 = _sub(p[1], p[0]), _sub(p[2], p[1])
    u, v = _unit(e0), _unit(e1)
    if abs(_dot(u, v)) > RIGHT_ANGLE_EPS or u[0] * v[1] - u[1] * v[0] <= 0:
        raise ValueError("seoul_stadium_floor: %r is not a CCW rectangle" % (poly,))
    centre = ((p[0][0] + p[2][0]) / 2, (p[0][1] + p[2][1]) / 2)
    return Rect(centre, u, v, math.hypot(*e0), math.hypot(*e1))


def _grow(r: Rect, d: float) -> Polygon:
    return geom.rect(r.centre[0], r.centre[1], r.lu + 2 * d, r.lv + 2 * d, _heading(r.u))


# --- the writer's bookkeeping ----------------------------------------------------------------------------------------
class _Out:
    """The floor's writer: the sector models, each model's count and the slab's rows."""

    def __init__(self, ctx: Any, w: Any) -> None:
        self.ctx, self.w = ctx, w
        self.centre = ctx.xy(0.0, 0.0)
        self.first = w.count() + 1
        count = int(round(geom.FULL_TURN_DEG / SECTOR_DEG))
        self.model_ids = [w.model(MODEL_NAME % (k + 1)) for k in range(count)]
        self.counts = {m: 0 for m in self.model_ids}
        self.tiling: list[int] = []
        self.signs = 0
        self.sources: dict[int, str] = {}
        self.slab_sources: set[str] = set()
        self.dropped: list[Polygon] = []

    def meta(self, source: str, role: str, placement: str) -> int:
        index = self.w.meta(source, GROUP, role, placement)
        self.sources[index] = source
        return index

    def house(self, role: str, n: int, placement: str) -> int:
        return self.meta(HOUSE_ID % (role, n), role, placement)

    def model_at(self, p: Point) -> int:
        """The sector model holding plan point p (by its archive angle)."""
        plan_deg = _heading(_sub(p, self.centre))
        archive_deg = (plan_deg - self.ctx.yaw(0.0) - SECTOR_START) % geom.FULL_TURN_DEG
        return self.model_ids[min(int(archive_deg // SECTOR_DEG), len(self.model_ids) - 1)]

    def took(self, indices: Sequence[int], model: int, meta: int, tiling: bool) -> None:
        self.counts[model] += len(indices)
        if tiling:
            self.tiling.extend(indices)
            self.slab_sources.add(self.sources[meta])


def _polar(ctx: Any, r: float, deg: float) -> Point:
    """Archive polar (metres, degrees) to plan studs."""
    a = math.radians(deg)
    return ctx.xy(r * math.cos(a), r * math.sin(a))


def _ngon(ctx: Any, r: float, n: int, phase: float) -> Polygon:
    c = ctx.xy(0.0, 0.0)
    return geom.regular_polygon(c[0], c[1], ctx.studs(r), n, ctx.yaw(phase))


def _apothem(r: float, n: int) -> float:
    return r * math.cos(math.pi / n)


# --- emitting pieces -------------------------------------------------------------------------------------------------
def _emit(out: _Out, pieces: Sequence[geom.Piece], origin: Point, yaw: float, z: tuple[float, float],
          style: Style, tiling: bool) -> None:
    """Rows for strip-fill pieces given in a frame (origin, yaw): a box through parts.prism, a triangle through
    parts.slab (whose wedge takes any turned right triangle), each in the sector model of its centre."""
    for p in pieces:
        if p["kind"] == geom.KIND_BOX:
            poly = [_add(origin, _turn(q, yaw)) for q in geom.piece_polygon(p)]
        else:
            poly = [_add(origin, _turn(q, yaw)) for q in p["points"]]
        model = out.model_at((sum(q[0] for q in poly) / len(poly), sum(q[1] for q in poly) / len(poly)))
        kw = {"finish": style.finish, "meta": style.meta, "flags": style.flags, "model": model}
        if p["kind"] == geom.KIND_BOX:
            idx = parts.prism(out.w, poly, z[0], z[1], **kw)
        else:
            idx = parts.slab(out.w, [{"kind": geom.KIND_TRI, "points": tuple(poly)}], z[0], z[1], **kw)
        out.took(idx, model, style.meta, tiling)


def _fill(out: _Out, region: Sequence[Point], holes: Sequence[Sequence[Point]], origin: Point, yaw: float,
          style: Style) -> None:
    """The slab over a convex region less the holes that touch it, strip-filled in the frame (origin, yaw)."""
    def local(poly: Sequence[Point]) -> Polygon:
        return [_turn(_sub(q, origin), -yaw) for q in poly]

    touching = [local(h) for h in holes if _overlap(region, h) > geom.AREA_EPS]
    fill = geom.strip_fill_parts(local(region), None, touching, STRIP_MIN)
    pieces = [pc for t in fill.kept for pc in geom.trapezoid_pieces(t)]
    _emit(out, pieces, origin, yaw, _slab_z(out.ctx), style, tiling=True)
    out.dropped += [[_add(origin, _turn(q, yaw)) for q in geom.trapezoid_polygon(t)] for t in fill.dropped]


def _slab_z(ctx: Any) -> tuple[float, float]:
    return (ctx.z(dims.SLAB_BOTTOM), ctx.z(dims.SLAB_TOP))


def _layer_z(ctx: Any, layer: int) -> tuple[float, float]:
    """An inlay laid on the slab's top, `layer` steps proud."""
    top = ctx.z(dims.SLAB_TOP)
    return (top, top + layer * STEP)


def _bar(out: _Out, a: Point, b: Point, width: float, z: tuple[float, float], style: Style,
         model: Optional[int] = None) -> int:
    """One box on the centre line a to b, `width` across, z[0] to z[1]."""
    mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
    m = model if model is not None else out.model_at(mid)
    idx = out.w.box(mid[0], mid[1], (z[0] + z[1]) / 2, math.dist(a, b), width, z[1] - z[0], _heading(_sub(b, a)),
                    finish=style.finish, meta=style.meta, flags=style.flags, model=m)
    out.took([idx], m, style.meta, tiling=False)
    return idx


def _cut(a: Point, b: Point, width: float, keepouts: Sequence[Sequence[Point]]) -> list[tuple[Point, Point]]:
    """The runs of the strip a to b (`width` across) outside every keep-out, each cut square to the strip."""
    length = math.dist(a, b)
    u = _unit(_sub(b, a))
    strip = geom.rect((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, length, width, _heading(u))
    runs = [(0.0, length)]
    box = geom.bbox(strip)
    for k in keepouts:
        if not geom.bbox_meet(box, geom.bbox(k)):
            continue
        clip = geom.clip_convex(k, strip)
        if len(clip) < geom.MIN_POLYGON_SIDES or geom.polygon_area(clip) <= geom.AREA_EPS:
            continue
        ts = [_dot(_sub(q, a), u) for q in clip]
        lo, hi = min(ts), max(ts)
        runs = [r for s, e in runs for r in ((s, min(e, lo)), (max(s, hi), e)) if r[1] - r[0] > STEP]
    return [(_add(a, u, s), _add(a, u, e)) for s, e in runs]


def _inlay(out: _Out, a: Point, b: Point, width: float, layer: int, style: Style,
           keepouts: Sequence[Sequence[Point]]) -> None:
    for s, e in _cut(a, b, width, keepouts):
        _bar(out, s, e, width, _layer_z(out.ctx, layer), style)


# --- the slab --------------------------------------------------------------------------------------------------------
def _audience(out: _Out, holes: Sequence[Polygon]) -> None:
    """The audience floor, one strip fill per model sector (its arc of the edge's facets and the centre; the pit and
    the openings as holes), in the sector's frame: strips square to its bisector, so a hole splits only its own."""
    ctx = out.ctx
    outer = _ngon(ctx, dims.AUDIENCE_R, dims.RING_FACETS, dims.RING_PHASE)
    pit = _ngon(ctx, dims.PIT_EDGE_R, dims.STAGE_FACETS, 0.0)
    style = Style(F_FIELD, out.meta(GRADE_SLAB, ROLE_GRADE, AT_AUDIENCE), rows.FLAG_STRUCTURAL)
    per = int(round(SECTOR_DEG / dims.BAY_DEG))
    start = int(round((SECTOR_START - dims.RING_PHASE) / dims.BAY_DEG))
    for k in range(len(out.model_ids)):
        arc = [outer[(start + k * per + j) % len(outer)] for j in range(per + 1)]
        bisector = ctx.yaw(SECTOR_START + (k + 0.5) * SECTOR_DEG)
        _fill(out, [out.centre] + arc, [pit] + list(holes), out.centre, bisector - QUARTER_TURN, style)


def _zones(out: _Out) -> list[tuple[float, float, Style]]:
    """The outer ring's zones, inner to outer: the channel's grate, the brass edge line, the concourse."""
    s = rows.FLAG_STRUCTURAL
    return [(dims.DRAIN_R0, dims.DRAIN_R1, Style(F_GRATE, out.meta(CHANNEL, ROLE_CHANNEL, AT_AUDIENCE), s)),
            (dims.DRAIN_R1, dims.CONCOURSE_R0, Style(F_BRASS, out.house(ROLE_EDGE, 1, AT_CONCOURSE), s)),
            (dims.CONCOURSE_R0, dims.SLAB_R, Style(F_CONCOURSE, out.meta(CONCOURSE_SLAB, ROLE_CONCOURSE,
                                                                          AT_CONCOURSE), s))]


def _zone_quad(ctx: Any, seg: dict[str, Any], r_in: float, ra: float, rb: float) -> Polygon:
    """The zone ra..rb of a ring segment, in the segment's own frame (seoul_stadium_geom.ring_trapezoids)."""
    half = math.pi / dims.RING_FACETS
    y0 = seg["trap"][0]
    ya = y0 + ctx.studs(ra - r_in) * math.cos(half)
    yb = y0 + ctx.studs(rb - r_in) * math.cos(half)
    ha, hb = ctx.studs(ra) * math.sin(half), ctx.studs(rb) * math.sin(half)
    return [(-ha, ya), (ha, ya), (hb, yb), (-hb, yb)]


def _column(out: _Out, seg: dict[str, Any], zones: list[tuple[float, float, Style]]) -> None:
    """An untouched facet: the zones' boxes over the common span and the two side triangles in the concourse's."""
    ctx = out.ctx
    box, *tris = geom.trapezoid_pieces(seg["trap"])
    r_in = zones[0][0]
    for ra, rb, style in zones:
        quad = _zone_quad(ctx, seg, r_in, ra, rb)
        piece = {"kind": geom.KIND_BOX, "x0": box["x0"], "x1": box["x1"], "y0": quad[0][1], "y1": quad[2][1]}
        _emit(out, [piece], seg["centre"], seg["yaw"], _slab_z(ctx), style, tiling=True)
    _emit(out, tris, seg["centre"], seg["yaw"], _slab_z(ctx), zones[-1][2], tiling=True)


def _outer_ring(out: _Out, holes: Sequence[Polygon], runner: Polygon) -> None:
    ctx = out.ctx
    zones = _zones(out)
    c = ctx.xy(0.0, 0.0)
    segs = geom.ring_trapezoids(c[0], c[1], ctx.studs(dims.DRAIN_R0), ctx.studs(dims.SLAB_R), dims.RING_FACETS,
                                ctx.yaw(dims.RING_PHASE))
    for k, seg in enumerate(segs):
        plan = [seg["inner_start"], seg["outer_start"], seg["outer_end"], seg["inner_end"]]
        hit = [h for h in list(holes) + [runner] if _overlap(plan, h) > geom.AREA_EPS]
        span = joints.concourse_span(k)
        if len(hit) == 0 and not span.in_arc:
            _column(out, seg, zones)
            continue
        for i, (ra, rb, style) in enumerate(zones):
            last = i == len(zones) - 1
            zone_holes = list(holes) + ([runner] if last else [])
            if last:
                rb = span.r1
                for piece in span.keep:
                    _fill(out, [ctx.xy(*p) for p in piece], zone_holes, seg["centre"], seg["yaw"], style)
            quad = [_add(seg["centre"], _turn(q, seg["yaw"])) for q in _zone_quad(ctx, seg, dims.DRAIN_R0, ra, rb)]
            _fill(out, quad, zone_holes, seg["centre"], seg["yaw"], style)


def _runner_rect(ctx: Any, r0: float, r1: float, t0: float, t1: float) -> Polygon:
    """The rectangle r0..r1 out along the arrival axis and t0..t1 across it (archive metres), in plan studs."""
    deg = dims.ARRIVAL[1]
    a = math.radians(deg)
    radial, across = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
    mid_r, mid_t = (r0 + r1) / 2, (t0 + t1) / 2
    cx, cy = ctx.xy(radial[0] * mid_r + across[0] * mid_t, radial[1] * mid_r + across[1] * mid_t)
    return geom.rect(cx, cy, ctx.studs(r1 - r0), ctx.studs(t1 - t0), ctx.yaw(deg))


def _runner(out: _Out, arrival: Sequence[Polygon]) -> Polygon:
    """The arrival runner's tiles (Brass edges, a BlackStone field round the well); returns its whole rectangle."""
    ctx = out.ctx
    half = RUNNER_W / 2
    outer = _ngon(ctx, dims.SLAB_R, dims.RING_FACETS, dims.RING_PHASE)
    inner = _ngon(ctx, dims.CONCOURSE_R0, dims.RING_FACETS, dims.RING_PHASE)
    yaw = ctx.yaw(dims.ARRIVAL[1])
    s = rows.FLAG_STRUCTURAL
    strips = ((-half, -half + BRASS_W, Style(F_BRASS, out.house(ROLE_RUNNER_EDGE, 1, AT_CONCOURSE), s)),
              (-half + BRASS_W, half - BRASS_W, Style(F_FIELD, out.house(ROLE_RUNNER, 1, AT_CONCOURSE), s)),
              (half - BRASS_W, half, Style(F_BRASS, out.house(ROLE_RUNNER_EDGE, 2, AT_CONCOURSE), s)))
    for t0, t1, style in strips:
        rect = _runner_rect(ctx, dims.DRAIN_R0, dims.SLAB_R, t0, t1)
        region = geom.clip_convex(rect, outer)
        _fill(out, region, [inner] + list(arrival), _centroid(rect), yaw, style)
    return _runner_rect(ctx, dims.DRAIN_R0, dims.SLAB_R, -half, half)


def _centroid(poly: Sequence[Point]) -> Point:
    return (sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly))


# --- the inlays ------------------------------------------------------------------------------------------------------
def _bands(out: _Out, keepouts: Sequence[Polygon]) -> None:
    """The pale bands: each band's pieces are the common spans of its BAND_FACETS-gon ring's facets, each end cut back
    to the side of the radial joint on its facet line (the joint runs on between them)."""
    ctx = out.ctx
    c = ctx.xy(0.0, 0.0)
    inset = ctx.studs(JOINT_W) / 2 / math.cos(math.pi / BAND_FACETS)
    r, n = FIRST_BAND_R, 1
    while r + BAND_W <= dims.AUDIENCE_R - LAST_BAND_CLEAR:
        style = Style(F_BAND, out.house(ROLE_BAND, n, AT_AUDIENCE), rows.FLAG_DECOR)
        for seg in geom.ring_trapezoids(c[0], c[1], ctx.studs(r), ctx.studs(r + BAND_W), BAND_FACETS,
                                        ctx.yaw(dims.RING_PHASE)):
            box = geom.trapezoid_pieces(seg["trap"])[0]
            ym = (box["y0"] + box["y1"]) / 2
            a = _add(seg["centre"], _turn((box["x0"] + inset, ym), seg["yaw"]))
            b = _add(seg["centre"], _turn((box["x1"] - inset, ym), seg["yaw"]))
            _inlay(out, a, b, box["y1"] - box["y0"], BAND_LAYER, style, keepouts)
        r, n = r + RING_PITCH, n + 1


def _joints(out: _Out, keepouts: Sequence[Polygon]) -> None:
    """The radial joints from the stage's base to the audience floor's edge, on every JOINT_EVERY-th facet line."""
    ctx = out.ctx
    end = _apothem(dims.AUDIENCE_R, dims.RING_FACETS)   # inside the edge's facets on either side of the line
    for j in range(dims.RING_FACETS // JOINT_EVERY):
        deg = dims.RING_PHASE + j * JOINT_EVERY * dims.BAY_DEG
        style = Style(F_JOINT, out.house(ROLE_JOINT, j + 1, AT_AUDIENCE), rows.FLAG_DECOR)
        a, b = _polar(ctx, dims.STAGE_R, deg), _polar(ctx, end, deg)
        b = _add(b, _unit(_sub(a, b)), STEP)   # a step short of the edge, out of any field tile's end plane
        _inlay(out, a, b, ctx.studs(JOINT_W), LINE_LAYER, style, keepouts)


def _lines(out: _Out, keepouts: Sequence[Polygon]) -> None:
    """The concourse's brass lines across it, each on a facet's middle, a step clear of the inner glazed wall's kick
    (seoul_stadium_innerwall) and of the drum's glazing."""
    ctx = out.ctx
    half_bay = math.radians(dims.BAY_DEG / 2)
    start = ctx.studs(iw.wall_radius() * math.cos(half_bay) + iw.WALL_D / 2) + STEP
    end = ctx.studs(LINE_END_R * math.cos(half_bay)) - STEP   # the face's chord, at the facet's middle
    for j in range(dims.RING_FACETS // BRASS_LINE_EVERY):
        deg = dims.RING_PHASE + LINE_PHASE + j * BRASS_LINE_EVERY * dims.BAY_DEG
        u = _unit(_sub(_polar(ctx, dims.SLAB_R, deg), out.centre))
        style = Style(F_BRASS, out.house(ROLE_LINE, j + 1, AT_CONCOURSE), rows.FLAG_DECOR)
        _inlay(out, _add(out.centre, u, start), _add(out.centre, u, end), ctx.studs(BRASS_W), LINE_LAYER, style,
               keepouts)


def _slot(out: _Out, keepouts: Sequence[Polygon]) -> None:
    """The channel's slot down the grate's middle: per facet of the RING_FACETS-gon, the common span of the slot's
    ring (neighbouring pieces meet at the facet line's inner end, open by a sliver at its outer)."""
    ctx = out.ctx
    c = ctx.xy(0.0, 0.0)
    mid = (dims.DRAIN_R0 + dims.DRAIN_R1) / 2
    style = Style(F_SLOT, out.house(ROLE_SLOT, 1, AT_AUDIENCE), rows.FLAG_DECOR)
    for seg in geom.ring_trapezoids(c[0], c[1], ctx.studs(mid - SLOT_W / 2), ctx.studs(mid + SLOT_W / 2),
                                    dims.RING_FACETS, ctx.yaw(dims.RING_PHASE)):
        box = geom.trapezoid_pieces(seg["trap"])[0]
        ym = (box["y0"] + box["y1"]) / 2
        a = _add(seg["centre"], _turn((box["x0"], ym), seg["yaw"]))
        b = _add(seg["centre"], _turn((box["x1"], ym), seg["yaw"]))
        _inlay(out, a, b, box["y1"] - box["y0"], LINE_LAYER, style, keepouts)


# --- the wells' heads and the risers' trims ------------------------------------------------------------------------
class Head(NamedTuple):
    """A well head's frame: point(s, t) = origin + s * a + t * c; s runs from the step-off side (0) to the far
    side (length), t across (half the width either side)."""
    origin: Point
    a: Point
    c: Point
    length: float
    width: float

    def at(self, s: float, t: float) -> Point:
        return _add(_add(self.origin, self.a, s), self.c, t)


def _open_side(ctx: Any, spec: HeadSpec, centre: Point) -> int:
    """The step-off side's edge index (module docstring): the edge s5's step-off stands on, else the rule's."""
    poly = spec.poly
    if spec.step is None:
        return _open_edge(poly, centre, spec.rule)
    edges = [(poly[i], poly[(i + 1) % len(poly)]) for i in range(len(poly))]
    return facade.step_edge(ctx, edges, (spec.step.x, spec.step.y))


def step_side(ctx: Any, spec: HeadSpec) -> int:
    """The index of the well's edge people step off from (module docstring "The step-off side")."""
    return _open_side(ctx, spec, ctx.xy(0.0, 0.0))


def _open_edge(poly: Sequence[Point], centre: Point, rule: str) -> int:
    """The PROVISIONAL step-off side's edge index: one of the rectangle's two short edges, by the rule."""
    lengths = [math.dist(poly[i], poly[(i + 1) % RECT_SIDES]) for i in range(RECT_SIDES)]
    short = sorted(range(RECT_SIDES), key=lambda i: lengths[i])[:2]
    mids = {i: _centroid([poly[i], poly[(i + 1) % RECT_SIDES]]) for i in short}
    if rule == STEP_OFF_OUTER:
        return max(short, key=lambda i: math.dist(mids[i], centre))
    wc = _centroid(poly)
    radial = _sub(wc, centre)
    return max(short, key=lambda i: radial[0] * (mids[i][1] - wc[1]) - radial[1] * (mids[i][0] - wc[0]))


def _head(poly: Sequence[Point], k: int) -> Head:
    p0, p1, p2 = poly[k], poly[(k + 1) % RECT_SIDES], poly[(k + 2) % RECT_SIDES]
    c = _unit(_sub(p1, p0))
    return Head(_centroid([p0, p1]), _turn(c, 90.0), c, math.dist(p1, p2), math.dist(p0, p1))


def _nosing(out: _Out, h: Head, style: Style, model: int) -> None:
    """A brass frame round the opening, set back STEP from its edges (four bars, the sides full length)."""
    d0, d1 = STEP, STEP + out.ctx.studs(BRASS_W)
    mid, half = (d0 + d1) / 2, h.width / 2
    z = _layer_z(out.ctx, LINE_LAYER)
    for side in (-1, 1):
        t = side * (half + mid)
        _bar(out, h.at(-d1, t), h.at(h.length + d1, t), d1 - d0, z, style, model)
    for s in (-mid, h.length + mid):
        _bar(out, h.at(s, -(half + d0)), h.at(s, half + d0), d1 - d0, z, style, model)


def _guard_run(out: _Out, h: Head, off: float, across: float, z: tuple[float, float],
               ends: tuple[float, float, float], style: Style, model: int) -> None:
    """One layer of the balustrade (shoe, glass or cap), `across` wide on the guard line `off` out from the
    opening's edges: the two sides from s ends[0] to ends[1], the far side between them out to t +/- ends[2]."""
    half = h.width / 2
    for side in (-1, 1):
        t = side * (half + off)
        _bar(out, h.at(ends[0], t), h.at(ends[1], t), across, z, style, model)
    s = h.length + off
    _bar(out, h.at(s, -ends[2]), h.at(s, ends[2]), across, z, style, model)


def _guard(out: _Out, h: Head, meta: int, model: int) -> None:
    """The house glass balustrade on the two sides and the far side: a Fin shoe on the slab, the glass (flag "n")
    standing on the shoe and a brass cap rail on the glass, each resting on the one below; corners butt, the sides
    running through."""
    ctx = out.ctx
    top, gh, ch, cw = ctx.z(dims.SLAB_TOP), ctx.studs(GUARD_H), ctx.studs(CAP_H), ctx.studs(CAP_W)
    d1 = STEP + ctx.studs(BRASS_W)
    off = d1 + SHOE_D / 2
    half = h.width / 2
    _guard_run(out, h, off, SHOE_D, (top, top + SHOE_H), (-d1, h.length + d1 + SHOE_D, half + d1),
               Style(F_SHOE, meta, ""), model)
    _guard_run(out, h, off, GLASS_T, (top + SHOE_H, top + gh - ch),
               (-d1, h.length + off + GLASS_T / 2, half + off - GLASS_T / 2),
               Style(F_GLASS, meta, rows.FLAG_NO_SHADOW), model)
    _guard_run(out, h, off, cw, (top + gh - ch, top + gh), (-d1, h.length + off + cw / 2, half + off - cw / 2),
               Style(F_BRASS, meta, ""), model)


def _sign(out: _Out, h: Head, meta: int, model: int) -> None:
    """The stair sign's plate on the far guard's glass, on its inner face (toward the step-off side) and centred on
    it: it faces the approach across the well and stands in no lane."""
    ctx = out.ctx
    pw, ph, pt = ctx.studs(PLATE_W), ctx.studs(PLATE_H), ctx.studs(PLATE_T)
    off = STEP + ctx.studs(BRASS_W) + SHOE_D / 2
    centre = h.at(h.length + off - GLASS_T / 2 - pt / 2, 0.0)
    top = ctx.z(dims.SLAB_TOP)
    glass_mid = top + (SHOE_H + ctx.studs(GUARD_H) - ctx.studs(CAP_H)) / 2
    facing = _turn(h.a, 180.0)
    yaw = _heading(facing) - 90.0   # a box's Front (local -Z) faces plan (-sin yaw, cos yaw)
    idx = out.w.box(centre[0], centre[1], glass_mid, pw, pt, ph, yaw, finish=F_PLATE, meta=meta, flags="",
                    model=model)
    out.took([idx], model, meta, tiling=False)
    out.w.sign(idx, SIGN_FACE, SIGN_TEXT, SIGN_FONT, F_BRASS)
    out.signs += 1


def _span(h: Head, s0: float, s1: float, t0: float, t1: float) -> Polygon:
    """The rectangle s0..s1 by t0..t1 in a head's frame, in plan studs."""
    c = h.at((s0 + s1) / 2, (t0 + t1) / 2)
    return geom.rect(c[0], c[1], s1 - s0, t1 - t0, _heading(h.a))


def _lanes(ctx: Any, h: Head) -> list[Polygon]:
    """The walking lanes round a well head, LANE_W each, from the guard's outer faces: one across the step-off side's
    approach and one beside each guarded side, from the approach's far edge to the far guard's line."""
    d1 = STEP + ctx.studs(BRASS_W)
    e1, lane, half = head_reach(ctx), ctx.studs(LANE_W), h.width / 2
    out = [_span(h, -d1 - lane, -d1, -(half + e1), half + e1)]
    for side in (-1, 1):
        t = sorted((side * (half + e1), side * (half + e1 + lane)))
        out.append(_span(h, -d1 - lane, h.length + e1, t[0], t[1]))
    return out


def head_reach(ctx: Any) -> float:
    """Studs from a well's edge out to its head's outer extent, the same on every side: the nosing (set back STEP,
    BRASS_W wide) and then the guard's shoe (Kit SHOE_D, its widest layer; the glass, the cap rail and the sign plate
    stand inside it). A well head occupies the well's rectangle grown by this; nothing else may stand there."""
    return STEP + ctx.studs(BRASS_W) + SHOE_D


def _well_head(out: _Out, spec: HeadSpec, n: int) -> tuple[Polygon, list[Polygon]]:
    """A well's nosing, guard and sign; returns the keep-out the inlays stop at and the lanes round it."""
    poly = spec.poly
    r = _rect(poly)
    h = _head(poly, _open_side(out.ctx, spec, out.centre))
    model = out.model_at(r.centre)
    _nosing(out, h, Style(F_BRASS, out.house(ROLE_NOSING, n, AT_WELL), rows.FLAG_DECOR), model)
    _guard(out, h, out.house(ROLE_GUARD, n, AT_WELL), model)
    _sign(out, h, out.house(ROLE_SIGN, n, AT_WELL), model)
    return _grow(r, head_reach(out.ctx)), _lanes(out.ctx, h)


def _riser_trim(out: _Out, poly: Sequence[Point], n: int) -> Polygon:
    """A riser's thin edge trim, set back STEP from the opening; returns its keep-out."""
    r = _rect(poly)
    d0, d1 = STEP, STEP + out.ctx.studs(TRIM_W)
    mid = (d0 + d1) / 2
    z = _layer_z(out.ctx, LINE_LAYER)
    style = Style(F_BRASS, out.house(ROLE_TRIM, n, AT_RISER), rows.FLAG_DECOR)
    model = out.model_at(r.centre)
    for side in (-1, 1):
        o = _add(r.centre, r.v, side * (r.lv / 2 + mid))
        _bar(out, _add(o, r.u, -(r.lu / 2 + d1)), _add(o, r.u, r.lu / 2 + d1), d1 - d0, z, style, model)
        o = _add(r.centre, r.u, side * (r.lu / 2 + mid))
        _bar(out, _add(o, r.v, -(r.lv / 2 + d0)), _add(o, r.v, r.lv / 2 + d0), d1 - d0, z, style, model)
    return _grow(r, d1)


# --- the API ---------------------------------------------------------------------------------------------------------
def _steps(openings: dict[str, Any], key: str, polys: Sequence[Polygon]) -> list[Optional[facade.StepOff]]:
    """The step-offs parallel to polys under `key`, or None for each when the openings carry none."""
    steps = openings.get(key)
    if steps is None:
        return [None] * len(polys)
    if len(steps) != len(polys):
        raise ValueError("seoul_stadium_floor: openings[%r] has %d step-offs for %d wells" % (key, len(steps),
                                                                                             len(polys)))
    return list(steps)


def head_specs(openings: dict[str, Any]) -> list[HeadSpec]:
    """The wells to head, in order: the concourse wells, then the arrival well."""
    wells = list(openings.get(facade.OPEN_WELLS, []))
    arrival = list(openings.get(facade.OPEN_ARRIVAL, []))
    return ([HeadSpec(p, STEP_OFF_CCW, s) for p, s in zip(wells, _steps(openings, facade.OPEN_WELL_STEPS, wells))]
            + [HeadSpec(p, STEP_OFF_OUTER, s)
               for p, s in zip(arrival, _steps(openings, facade.OPEN_ARRIVAL_STEPS, arrival))])


def floor(ctx: Any, w: Any, openings: dict[str, Any]) -> FloorRecord:
    out = _Out(ctx, w)
    risers = list(openings.get(facade.OPEN_RISERS, []))
    wells = list(openings.get(facade.OPEN_WELLS, []))
    arrival = list(openings.get(facade.OPEN_ARRIVAL, []))
    holes = risers + wells + arrival
    lobbies = list(openings.get(facade.OPEN_LOBBIES, []))
    cuts = [joints.seam_cut(k) for k in range(dims.RING_FACETS)]
    seams = [[ctx.xy(*p) for p in cut] for cut in cuts if len(cut) > 0]
    keep: list[Polygon] = []
    lanes: list[Polygon] = []
    heads = head_specs(openings)
    for n, spec in enumerate(heads, start=1):
        head_keep, head_lanes = _well_head(out, spec, n)
        keep.append(head_keep)
        lanes += head_lanes
    keep += [_riser_trim(out, poly, n) for n, poly in enumerate(risers, start=1)]
    _audience(out, holes)
    runner = _runner(out, arrival)
    _outer_ring(out, holes + lobbies, runner)
    _bands(out, keep)
    _joints(out, keep)
    _lines(out, keep + [runner] + lobbies)
    _slot(out, keep)
    return FloorRecord(out.first, w.count(), dict(out.counts), list(out.tiling), holes + seams + lobbies, out.signs,
                       len(heads), set(out.slab_sources), lanes, list(out.dropped))


def build(ctx: Any, w: Any, openings: dict[str, Any]) -> dict[str, Any]:
    floor(ctx, w, openings)
    return {}


def _expected_area(ctx: Any, holes: Sequence[Polygon]) -> float:
    outer = _ngon(ctx, dims.SLAB_R, dims.RING_FACETS, dims.RING_PHASE)
    inner = _ngon(ctx, dims.PIT_EDGE_R, dims.STAGE_FACETS, 0.0)
    return (geom.polygon_area(outer) - geom.polygon_area(inner)
            - sum(_overlap(h, outer) - _overlap(h, inner) for h in holes))


def _footprint(w: Any, i: int) -> Polygon:
    return _hull([(p[0], p[1]) for p in w.corners(i)])


def _check_area(ctx: Any, w: Any, rec: FloorRecord) -> list[Check]:
    got = sum(geom.polygon_area(_footprint(w, i)) for i in rec.tiling)
    left = sum(geom.polygon_area(p) for p in rec.dropped)
    want = _expected_area(ctx, rec.openings)
    apart = all(_overlap(a, b) <= geom.AREA_EPS for i, a in enumerate(rec.openings) for b in rec.openings[i + 1:])
    return [(apart, "floor: the %d openings cut here are apart" % len(rec.openings)),
            (abs(got + left - want) <= AREA_TOL * want, "floor: the slab's plan area %.3f sq studs and the %d strips "
             "lower than %g studs left open (%.4f) equal the rings' less the openings, %.3f" % (
                 got, len(rec.dropped), STRIP_MIN, left, want))]


def _check_openings(w: Any, rec: FloorRecord) -> list[Check]:
    bad: list[str] = []
    for i in range(rec.first, rec.last + 1):
        foot = _footprint(w, i)
        for n, h in enumerate(rec.openings, start=1):
            area = _overlap(foot, h)
            if area > sc.SLIVER_AREA:
                bad.append("row %d over opening %d (%.4f sq studs)" % (i, n, area))
    return [(len(bad) == 0, "floor: no row over any of the %d openings%s" % (
        len(rec.openings), "" if len(bad) == 0 else ": " + "; ".join(bad[:facade.MAX_LISTED])))]


def _check_ids(rec: FloorRecord) -> list[Check]:
    return [(sid in rec.slab_sources, "floor: the slab carries %s" % sid) for sid in ARCHIVE_IDS]


def _pairs_text(found: dict[str, Any], first: int, unit: str) -> str:
    listed = ["rows %d and %d (%.4f %s)" % (first + i - 1, first + j - 1, v, unit)
              for i, j, v in found["offenders"][:facade.MAX_LISTED]]
    return "" if len(listed) == 0 else ": " + "; ".join(listed)


def _check_solids(w: Any, rec: FloorRecord) -> list[Check]:
    mine = [w.part(i) for i in range(rec.first, rec.last + 1)]
    flat = sc.coplanar(mine, rows.corners)
    deep = sc.solids(mine, rows.corners)
    return [(len(flat["offenders"]) == 0, "floor: no coplanar overlap among its %d parts%s" % (
                flat["checked"], _pairs_text(flat, rec.first, "sq studs"))),
            (len(deep["offenders"]) == 0, "floor: no two of its %d parts interpenetrate%s" % (
                deep["checked"], _pairs_text(deep, rec.first, "studs deep")))]


def _check_lanes(ctx: Any, w: Any, rec: FloorRecord) -> list[Check]:
    """No part standing above the inlays inside a walking lane round a well head."""
    inlay_top = ctx.z(dims.SLAB_TOP) + INLAY_RISE
    bad: list[str] = []
    for i in range(rec.first, rec.last + 1):
        if max(p[2] for p in w.corners(i)) <= inlay_top:
            continue
        foot = _footprint(w, i)
        for n, lane in enumerate(rec.lanes, start=1):
            area = _overlap(foot, lane)
            if area > sc.SLIVER_AREA:
                bad.append("row %d in lane %d (%.4f sq studs)" % (i, n, area))
    return [(len(bad) == 0, "floor: nothing above the inlays in the %d lanes round the well heads%s" % (
        len(rec.lanes), "" if len(bad) == 0 else ": " + "; ".join(bad[:facade.MAX_LISTED])))]


def verify(ctx: Any, w: Any, rec: FloorRecord) -> list[Check]:
    total = rec.last - rec.first + 1
    out = _check_area(ctx, w, rec) + _check_openings(w, rec) + _check_ids(rec) + _check_solids(w, rec)
    out += _check_lanes(ctx, w, rec)
    out += [(n <= MAX_PARTS, "floor: model %d holds %d parts (cap %d)" % (m, n, MAX_PARTS))
            for m, n in sorted(rec.models.items())]
    out.append((rec.signs == rec.wells, "floor: %d stair signs for %d wells" % (rec.signs, rec.wells)))
    out.append((True, "floor: %d parts in all (aim about %d)" % (total, FLOOR_AIM)))
    return out


def checks(ctx: Any, tables: dict[str, Any]) -> list[Check]:
    w = ctx.rows()
    rec = floor(ctx, w, facade.peer_openings(ctx, log=lambda _line: None))
    out = verify(ctx, w, rec)
    for b in tables.get(facade.BUILT_KEY, []):
        if b[facade.BUILT_MODULE] == facade.FLOOR:
            n = rec.last - rec.first + 1
            out.append((b[facade.BUILT_PARTS] == n, "floor: the section's floor rows (%d) are the floor built again "
                        "(%d)" % (b[facade.BUILT_PARTS], n)))
    return out
