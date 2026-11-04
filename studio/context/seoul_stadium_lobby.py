"""The Seoul 2100 stadium's arrival lobby ceiling (brief 42, s2; d2's settlement): the G hall's walnut slat ceiling,
its slats over a dark backing, under the concourse soffit over the arrival's lobby, as part rows in the entrances'
Arrival model. All the glass stays.

What it builds (in the Arrival model, after seoul_stadium_entrances, so it reads that module's parts from the writer):
- The backing: a dark sheet (BACKING, LiftHallBacking's swatch) Kit.LiftHall.BACK_T thick, Kit.Detail.COPLANAR_SET
  under the soffit (dims.CONCOURSE_CLEAR), across the lobby (dims.GRAND_CLEAR, the portal's width, centred on the
  arrival's axis) from the inner wall's outer face (seoul_stadium_innerwall's wall_radius() + WALL_D / 2, so short
  of the inner fascia's plane, dims.INNER_FASCIA_R, where s3's washes mount) out to the glazing's inner faces (the
  entrances' R_IN, facet by facet of the dims.RING_FACETS-gon, under the portal's head bar), each COPLANAR_SET off.
  It leaves a straight band open across the lobby over the concourse cove's slot (cove_band: seoul_stadium_drum's
  COVE_R and COVE_W, COPLANAR_SET past the slot's edges), so the cove's glow shows between the slats as the G hall's
  glowing slots do, and stops Kit.LiftHall.REVEAL round each part of the lobby panel (the entrances' LOBBY_PANEL_ID: its
  hangers) that rises into the ceiling's depth.
- The slats (WALNUT, LiftHallWalnut's swatch) under the backing: the G hall's ceiling slats (Build/Core
  slatCeiling), Kit.LiftHall.SLAT_W wide and CEIL_D deep, running along the passage (radially, as the G hall's run
  along the hall), max(MIN_SLATS, floor(width / SLAT_PITCH)) of them evenly across the width (the pitch is the width
  over the count, the first half a pitch in). Each runs from the backing's inner edge to the glazing's inner face,
  COPLANAR_SET off, and stops REVEAL short of each panel part the backing stops round; a run shorter than a slat is
  wide is left out (Core cladWall's rule).
Every part is decor (no collide) and casts no shadow, so the cove's light and the panel's Kit.Light.LobbyCeiling
reach the floor. The panel hangs under the slats, its light facing down.

API (the facade's section-module contract):
- build(ctx, w, openings) -> {}: writes the rows through the section's writer w (the entrances' Arrival model must
  already be in it; a ValueError otherwise). `openings` is unused: the ceiling stands over the stair wells' heads.
- checks(ctx, tables) -> list[(bool, str)]: on the section's encoded tables: the parts it adds; the slats' section
  and the backing's depth equal Kit.LiftHall's, and their pitch is the G hall's rule; the LobbyCeiling light lit and
  nothing between it and the house door head over its glow; headroom over Plan.DOOR_H and the arrival's door head;
  every part short of the inner fascia's plane; no coplanar overlap or interpenetration with the section's parts
  round it.
- slat_set(ctx) -> SlatSet: the Kit values in metres. slat_count(ctx, width) -> (count, pitch): the G hall's rule.
- levels(s) -> Levels (the backing's top and bottom, the slats' underside), inner_edge(s) and cove_band(s): the
  ceiling's heights and extents in metres. axis_box(ctx, corners) -> (rect, z0, z1): a part's corners as its axis
  rect (metres) and z range (studs). arrival_model(w) -> the entrances' Arrival model's index in the writer.
- BACKING_ID, SLAT_ID: the parts' meta source ids (house.stadium.<role>.<nnn>).

Units: archive metres and degrees (dims, the entrances' public values, Kit's studs over ctx.studs(1.0)); plan studs
only through ctx.xy, ctx.z, ctx.studs and the entrances' Out.box. A point "at (t, r)" is r metres out along the
arrival's axis and t metres across it (CCW positive), as the entrances module has it.
"""
from __future__ import annotations

import math
import os
import sys
from typing import Any, NamedTuple, Sequence

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import seoul_rows as rows  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_drum as drum  # noqa: E402
import seoul_stadium_entrances as ent  # noqa: E402
import seoul_stadium_geom as geom  # noqa: E402
import seoul_stadium_innerwall as iw  # noqa: E402
import seoul_stadium_parts as parts  # noqa: E402

Point = geom.Point
Polygon = list[Point]
TR = tuple[float, float]                   # (t, r) on the arrival's axis, metres
Rect = tuple[float, float, float, float]   # (t0, t1, r0, r1) on the arrival's axis, metres
Check = tuple[bool, str]

# --- names ------------------------------------------------------------------------------------------------------------
LIFT_HALL = "LiftHall"                     # Kit.LiftHall: the G hall's slat set
KIT_SLAT_W, KIT_CEIL_D, KIT_PITCH, KIT_BACK_T, KIT_REVEAL = "SLAT_W", "CEIL_D", "SLAT_PITCH", "BACK_T", "REVEAL"
KIT_STANDOFF = "COPLANAR_SET"              # Kit.Detail's one offset that keeps two faces out of one plane
BACKING_ID = "house.stadium.lobby_ceiling_backing.001"
SLAT_ID = "house.stadium.lobby_ceiling_slat.001"
P = rows.FINISH_PALETTE
# The rows writer has no prefix for a top-level Kit.Finish entry, so the G hall's finishes go by their swatches.
WALNUT = P + "Walnut"    # Kit.Finish.LiftHallWalnut's swatch (Kit.Palette.Walnut)
BACKING = P + "Hood"     # Kit.Finish.LiftHallBacking's swatch (Kit.Finish.PanelBack, Kit.Palette.Hood)
DECOR = rows.FLAG_DECOR + rows.FLAG_NO_SHADOW
MIN_SLATS = 2            # Build/Core slatCeiling's least count of slats across a ceiling
ARRIVAL_KEY, ARRIVAL_DEG = dims.ARRIVAL[0], dims.ARRIVAL[1]
HALF_WIDTH = dims.GRAND_CLEAR / 2          # the lobby either side of the axis: the portal's width
F_NAME, F_PARENT, F_META, F_SOURCE, F_CLASS, F_PART = "name", "parent", "meta", "sourceId", "class", "part"
F_SX, F_SZ = "sx", "sz"                    # a box's width (across the axis, Out.box) and its height
PLAN_SCALARS, PLAN_DOOR_H = "P", "DOOR_H"  # seoul_plan.CP's Plan.luau scalars, and the house's door height there

HALF_TURN, FULL_TURN = 180.0, 360.0
LENGTH_EPS = 1e-6        # metres or studs: lengths this close are equal
MAX_LISTED = 5


def _col(key: str, name: str) -> int:
    return rows.FIELDS[key].index(name)


# --- Kit's values -----------------------------------------------------------------------------------------------------
class SlatSet(NamedTuple):
    """The G hall's ceiling slat set (Kit.LiftHall) and the house's stand-off (Kit.Detail), in metres."""
    width: float      # Kit.LiftHall.SLAT_W
    depth: float      # Kit.LiftHall.CEIL_D: the ceiling slats' depth
    pitch: float      # Kit.LiftHall.SLAT_PITCH: slats about this far apart
    back: float       # Kit.LiftHall.BACK_T: the backing's thickness
    reveal: float     # Kit.LiftHall.REVEAL: the reveal round what is set into the slats
    stand_off: float  # Kit.Detail.COPLANAR_SET


def slat_set(ctx: Any) -> SlatSet:
    m = ctx.studs(1.0)
    hall = [sc.kit_number(LIFT_HALL, k) / m for k in (KIT_SLAT_W, KIT_CEIL_D, KIT_PITCH, KIT_BACK_T, KIT_REVEAL)]
    return SlatSet(*hall, sc.kit_detail(KIT_STANDOFF) / m)


def slat_count(ctx: Any, width: float) -> tuple[int, float]:
    """The G hall's rule (Core slatCeiling) over a width in metres: max(MIN_SLATS, floor(width / SLAT_PITCH)) slats,
    in studs as the G hall counts them, and the pitch in metres (width over the count)."""
    n = max(MIN_SLATS, math.floor(ctx.studs(width) / sc.kit_number(LIFT_HALL, KIT_PITCH)))
    return n, width / n


# --- the axis frame ---------------------------------------------------------------------------------------------------
def _archive(t: float, r: float) -> Point:
    a = math.radians(ARRIVAL_DEG)
    return (r * math.cos(a) - t * math.sin(a), r * math.sin(a) + t * math.cos(a))


def _plan(ctx: Any, pts: Sequence[TR]) -> Polygon:
    return [ctx.xy(*_archive(t, r)) for t, r in pts]


def _rect_points(rect: Rect) -> list[TR]:
    t0, t1, r0, r1 = rect
    return [(t0, r0), (t1, r0), (t1, r1), (t0, r1)]


def _ring(vertex_r: float, reach: float) -> list[TR]:
    """The RING_FACETS-gon's vertices at this vertex radius whose t lies within `reach` of the axis, plus one more
    each side, sorted by t."""
    a_reach = math.degrees(math.asin(min(1.0, reach / vertex_r))) + dims.BAY_DEG
    out: list[TR] = []
    for k in range(dims.RING_FACETS):
        off = (dims.RING_PHASE + k * dims.BAY_DEG - ARRIVAL_DEG + HALF_TURN) % FULL_TURN - HALF_TURN
        if abs(off) <= a_reach:
            out.append((vertex_r * math.sin(math.radians(off)), vertex_r * math.cos(math.radians(off))))
    return sorted(out)


def _face(verts: list[TR], t: float) -> float:
    """r of the ring's far side at t (a chord between the vertices bracketing t)."""
    for (ta, ra), (tb, rb) in zip(verts, verts[1:]):
        if ta - LENGTH_EPS <= t <= tb + LENGTH_EPS:
            return ra + (rb - ra) * (t - ta) / (tb - ta)
    raise ValueError("seoul_stadium_lobby: t %.3f m lies outside the ring's vertices" % t)


def _glazing(s: SlatSet) -> list[TR]:
    """The glazing's inner faces moved COPLANAR_SET in (the ring at the vertex radius whose apothem is that much
    less): the ceiling's outer limit."""
    return _ring(ent.R_IN - s.stand_off / math.cos(ent.HALF_FACET), HALF_WIDTH)


def inner_edge(s: SlatSet) -> float:
    """The ceiling's inner edge (metres along the axis): the inner wall's outer face, COPLANAR_SET off."""
    return iw.wall_radius() + iw.WALL_D / 2 + s.stand_off


def _outline(s: SlatSet) -> list[TR]:
    """The backing's outline before its holes: the lobby's width from the inner edge to the glazing (convex)."""
    glazing = _glazing(s)
    r_in, h = inner_edge(s), HALF_WIDTH
    inside = [v for v in glazing if -h + LENGTH_EPS < v[0] < h - LENGTH_EPS]
    return [(-h, r_in), (h, r_in), (h, _face(glazing, h))] + inside[::-1] + [(-h, _face(glazing, -h))]


# --- what the ceiling stops round -------------------------------------------------------------------------------------
class Levels(NamedTuple):
    """The ceiling's heights (metres): the backing's top and bottom, the slats' underside."""
    top: float
    back: float
    under: float


def levels(s: SlatSet) -> Levels:
    top = dims.CONCOURSE_CLEAR - s.stand_off
    return Levels(top, top - s.back, top - s.back - s.depth)


def axis_box(ctx: Any, corners: Sequence[Sequence[float]]) -> tuple[Rect, float, float]:
    """A part's corners as its (t0, t1, r0, r1) bounding rect on the axis (metres) and its z range (studs)."""
    m = ctx.studs(1.0)
    tr = [ent.local(ctx, ARRIVAL_DEG, (c[0], c[1])) for c in corners]
    ts, rs = [p[0] / m for p in tr], [p[1] / m for p in tr]
    zs = [c[2] for c in corners]
    return (min(ts), max(ts), min(rs), max(rs)), min(zs), max(zs)


def _panel_holes(ctx: Any, w: Any, s: SlatSet) -> list[Rect]:
    """The lobby panel's parts that rise into the ceiling's depth, each grown by REVEAL (axis rects, metres)."""
    d = w.decoded()
    source, meta = _col(rows.KEY_META, F_SOURCE), _col(rows.KEY_PARTS, F_META)
    panel = {i for i, row in enumerate(d[rows.KEY_META], start=1) if row[source] == ent.LOBBY_PANEL_ID}
    if len(panel) == 0:
        raise ValueError("seoul_stadium_lobby: no %s in the writer; the entrances build first" % ent.LOBBY_PANEL_ID)
    floor = ctx.z(levels(s).under - s.stand_off)
    out: list[Rect] = []
    for row in d[rows.KEY_PARTS]:
        if row[meta] in panel:
            (t0, t1, r0, r1), _, z1 = axis_box(ctx, rows.corners(row))
            if z1 > floor:
                out.append((t0 - s.reveal, t1 + s.reveal, r0 - s.reveal, r1 + s.reveal))
    return out


def cove_band(s: SlatSet) -> Rect:
    """The band the backing leaves open over the cove's slot (seoul_stadium_drum's COVE_R and COVE_W, its edges on the
    ring's vertices): across the lobby's width, from the slot's inner edge at its nearest to its outer edge at its
    farthest, COPLANAR_SET past each (axis rect, metres)."""
    h = HALF_WIDTH
    inner = _ring(drum.COVE_R - drum.COVE_W / 2, h)
    outer = _ring(drum.COVE_R + drum.COVE_W / 2, h)
    ts = [-h, h] + [t for t, _ in outer if -h < t < h]
    return (-h, h, min(_face(inner, t) for t in ts) - s.stand_off, max(_face(outer, t) for t in ts) + s.stand_off)


# --- build ------------------------------------------------------------------------------------------------------------
def arrival_model(w: Any) -> int:
    name, parent = _col(rows.KEY_MODELS, F_NAME), _col(rows.KEY_MODELS, F_PARENT)
    found = [i for i, row in enumerate(w.decoded()[rows.KEY_MODELS], start=1)
             if row[name] == ARRIVAL_KEY and row[parent] == 0]
    if len(found) != 1:
        raise ValueError("seoul_stadium_lobby: %d %s models in the writer, expected one (the entrances build first)"
                         % (len(found), ARRIVAL_KEY))
    return found[0]


def _backing(ctx: Any, o: ent.Out, s: SlatSet, holes: list[Rect]) -> None:
    lv = levels(s)
    cutters = [_plan(ctx, _rect_points(h)) for h in holes + [cove_band(s)]]
    traps = geom.strip_fill(_plan(ctx, _outline(s)), None, cutters)
    pieces = [p for trap in traps for p in geom.trapezoid_pieces(trap)]
    o.use(ARRIVAL_KEY, BACKING_ID)
    parts.slab(o.w, pieces, ctx.z(lv.back), ctx.z(lv.top), finish=BACKING, meta=o.meta, flags=DECOR,
               model=o.models[ARRIVAL_KEY])


def _runs(r0: float, r1: float, t0: float, t1: float, holes: list[Rect], least: float) -> list[tuple[float, float]]:
    """r0..r1 less every hole the band t0..t1 crosses; runs shorter than `least` left out."""
    runs = [(r0, r1)]
    for h0, h1, a, b in holes:
        if h0 < t1 and h1 > t0:
            runs = [piece for lo, hi in runs for piece in ((lo, min(hi, a)), (max(lo, b), hi)) if piece[1] > piece[0]]
    return [(lo, hi) for lo, hi in runs if hi - lo >= least]


def _slats(ctx: Any, o: ent.Out, s: SlatSet, holes: list[Rect]) -> None:
    lv = levels(s)
    glazing = _glazing(s)
    n, pitch = slat_count(ctx, 2 * HALF_WIDTH)
    o.use(ARRIVAL_KEY, SLAT_ID)
    for i in range(n):
        mid = -HALF_WIDTH + (i + 0.5) * pitch
        t0, t1 = mid - s.width / 2, mid + s.width / 2
        end = min(_face(glazing, t0), _face(glazing, t1))
        for r0, r1 in _runs(inner_edge(s), end, t0, t1, holes, s.width):
            o.box(ARRIVAL_DEG, t0, t1, r0, r1, lv.under, lv.back, WALNUT, DECOR)


def build(ctx: Any, w: Any, openings: Any) -> dict[str, Any]:
    s = slat_set(ctx)
    o = ent.Out(ctx, w)
    o.models[ARRIVAL_KEY] = arrival_model(w)
    holes = _panel_holes(ctx, w, s)
    _backing(ctx, o, s, holes)
    _slats(ctx, o, s, holes)
    return {}


# --- checks -----------------------------------------------------------------------------------------------------------
class Part(NamedTuple):
    """A section part as the checks see it: its 1-based row, its axis rect (metres) and z range (studs)."""
    index: int
    rect: Rect
    z0: float
    z1: float


def _parts(ctx: Any, d: dict[str, list[Any]], sources: Sequence[str]) -> list[Part]:
    """The section's parts whose meta source is one of `sources`."""
    source, meta = _col(rows.KEY_META, F_SOURCE), _col(rows.KEY_PARTS, F_META)
    metas = {i for i, row in enumerate(d[rows.KEY_META], start=1) if row[source] in sources}
    out: list[Part] = []
    for i, row in enumerate(d[rows.KEY_PARTS], start=1):
        if row[meta] in metas:
            out.append(Part(i, *axis_box(ctx, rows.corners(row))))
    return out


def _overlap(a: Rect, b: Rect) -> bool:
    return (a[0] < b[1] - LENGTH_EPS and b[0] < a[1] - LENGTH_EPS
            and a[2] < b[3] - LENGTH_EPS and b[2] < a[3] - LENGTH_EPS)


def _check_section(ctx: Any, d: dict[str, list[Any]], s: SlatSet) -> list[Check]:
    sx, sz = _col(rows.KEY_PARTS, F_SX), _col(rows.KEY_PARTS, F_SZ)
    slats, backing = _parts(ctx, d, (SLAT_ID,)), _parts(ctx, d, (BACKING_ID,))
    rows_ = d[rows.KEY_PARTS]
    section_ok = all(abs(rows_[p.index - 1][sx] - ctx.studs(s.width)) < LENGTH_EPS
                     and abs(rows_[p.index - 1][sz] - ctx.studs(s.depth)) < LENGTH_EPS for p in slats)
    back_ok = all(abs(p.z1 - p.z0 - ctx.studs(s.back)) < LENGTH_EPS for p in backing)
    n, pitch = slat_count(ctx, 2 * HALF_WIDTH)
    mids = sorted({round((p.rect[0] + p.rect[1]) / 2, 6) for p in slats})
    steps = [b - a for a, b in zip(mids, mids[1:])]
    pitch_ok = len(mids) == n and all(abs(step - pitch) < LENGTH_EPS for step in steps)
    return [(len(slats) > 0 and len(backing) > 0, "the lobby ceiling adds %d parts to %s: %d backing, %d slats" % (
                len(slats) + len(backing), ARRIVAL_KEY, len(backing), len(slats))),
            (section_ok and back_ok, "the lobby's slats Kit.LiftHall's ceiling section, %.2f by %.2f studs, on a "
             "backing %.2f studs thick" % (ctx.studs(s.width), ctx.studs(s.depth), ctx.studs(s.back))),
            (pitch_ok, "the lobby's %d slat lines %.4f studs apart: the G hall's rule (at least %d, about %.2f studs "
             "apart) gives %d at %.4f" % (len(mids), ctx.studs(steps[0]) if len(steps) > 0 else 0.0, MIN_SLATS,
                                         ctx.studs(s.pitch), n, ctx.studs(pitch)))]


def _check_light(ctx: Any, d: dict[str, list[Any]]) -> list[Check]:
    """The LobbyCeiling light is on its glow, and nothing stands over the glow between it and the house door head."""
    cls, part = _col(rows.KEY_LIGHTS, F_CLASS), _col(rows.KEY_LIGHTS, F_PART)
    glows = [row[part] for row in d[rows.KEY_LIGHTS] if row[cls] == ent.LOBBY_LIGHT]
    if len(glows) != 1:
        return [(False, "one %s light in the section (%d)" % (ent.LOBBY_LIGHT, len(glows)))]
    glow = Part(glows[0], *axis_box(ctx, rows.corners(d[rows.KEY_PARTS][glows[0] - 1])))
    head = ctx.z(ent.DOOR_HEAD_HOUSE)
    hits = []
    for i, row in enumerate(d[rows.KEY_PARTS], start=1):
        corners = rows.corners(row)
        if i == glow.index or min(c[2] for c in corners) >= glow.z0 or max(c[2] for c in corners) <= head:
            continue
        if _overlap(axis_box(ctx, corners)[0], glow.rect):
            hits.append(i)
    return [(len(hits) == 0, "the lobby's %s light on its glow, nothing over the glow from %.2f to %.2f studs "
             "(%d parts: %s)" % (ent.LOBBY_LIGHT, head, glow.z0, len(hits), hits[:MAX_LISTED]))]


def _check_clearances(ctx: Any, d: dict[str, list[Any]]) -> list[Check]:
    import seoul_plan  # Plan.luau's scalars (its CP); loaded here so the section's import stays light

    mine = _parts(ctx, d, (BACKING_ID, SLAT_ID))
    if len(mine) == 0:
        return [(False, "the lobby ceiling has no parts")]
    door = max(seoul_plan.CP[PLAN_SCALARS][PLAN_DOOR_H], ctx.z(ent.DOOR_HEAD_HOUSE))
    low = min(p.z0 for p in mine)
    centre = ctx.xy(0.0, 0.0)
    near = min(math.dist(centre, (c[0], c[1])) for p in mine for c in rows.corners(d[rows.KEY_PARTS][p.index - 1]))
    return [(low > door, "the lobby ceiling's underside at %.2f studs, over Plan.DOOR_H and the arrival's door head "
             "(%.2f)" % (low, door)),
            (near > ctx.studs(dims.INNER_FASCIA_R), "the lobby ceiling %.2f studs from the centre at its nearest, "
             "short of the inner fascia's plane (%.2f)" % (near, ctx.studs(dims.INNER_FASCIA_R)))]


def _check_neighbours(ctx: Any, d: dict[str, list[Any]]) -> list[Check]:
    """No coplanar overlap or interpenetration between a lobby part and any section part round the lobby."""
    all_rows = d[rows.KEY_PARTS]
    mine = {p.index for p in _parts(ctx, d, (BACKING_ID, SLAT_ID))}
    box = rows.bounds([all_rows[i - 1] for i in mine])
    pad = sc.CELL
    near = [i for i, row in enumerate(all_rows, start=1)
            if i in mine or _touches(rows.bounds([row]), box, pad)]
    subset = [all_rows[i - 1] for i in near]
    out: list[Check] = []
    for label, fn in (("coplanar overlap", sc.coplanar), ("interpenetration", sc.solids)):
        found = fn(subset, rows.corners)
        bad = [(near[i - 1], near[j - 1], v) for i, j, v in found["offenders"]
               if near[i - 1] in mine or near[j - 1] in mine]
        out.append((len(bad) == 0, "no %s between the lobby ceiling's %d parts and the %d round them (%d: %s)" % (
            label, len(mine), len(near) - len(mine), len(bad), bad[:MAX_LISTED])))
    return out


def _touches(a: Sequence[float], b: Sequence[float], pad: float) -> bool:
    return all(a[k] <= b[k + 3] + pad and b[k] <= a[k + 3] + pad for k in range(3))


def checks(ctx: Any, tables: dict[str, Any]) -> list[Check]:
    d = rows.reader(tables).decoded()
    s = slat_set(ctx)
    return _check_section(ctx, d, s) + _check_light(ctx, d) + _check_clearances(ctx, d) + _check_neighbours(ctx, d)
