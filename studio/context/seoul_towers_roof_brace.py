#!/usr/bin/env python3
"""SKY GATE's tip bearer under the roof's return (brief 59 item 4, the user's roof interview: "Cantilever + knee brace",
then "Option 1: land on the column"): one dark bronze beam from the tower's face carries the return's tip E, and a
dark bronze knee brace under it runs down to the face; each meets the face on its own bronze bearing plate with brass
bolt caps, which the facade lets through as it does the roof's shoes (seoul_towers_roof_seat's cuts). The return's
warm line runs on unbroken through a channel in the beam's top. Pure Python on the tower record and the roof's
published return; seoul_towers_roof_seat calls it (seat_plans, its rows and its checks).

The roof is read through the seat's roof module (seoul_towers_roof_seat.load_roof):
    roof_return(ctx) -> {RET_TOWER (a tower key), RET_POINTS [E, J] as (x, y, deck z), RET_SECTION (w, h)}: the level
        return; its underside is deck z less h
    the warm line under the return (tip_line): roof_tip_line(ctx) -> [(plan polygon, z0, z1)] where the roof publishes
        it (a stand-in roof), else the return's line band from the roof's edge plan (EDGES_MODULE's plan on the roof's
        inputs(ctx).shell, dims and spine_curves(ctx); RETURN_MODULE's line_band of the return landing on the tower) as
        one row: the band's centre line a to b, half_w each side, from its underside up its depth
    dims: seoul_roof_dims (TOWER_EDGE_W, TOWER_EDGE_H, NODE_T, NODE_BOLTS, BOLT_CAP_D, BOLT_CAP_H)
A roof without roof_return has no bearer; one giving no line can't place the channel, so it has none either (bearer_of
says why, and seoul_towers_roof_seat.seat_plans prints it as one NOTE line).

What it lays (plan studs, z above the street; s along the beam from its foot, out from the face)
- The beam: level and square to the face facet nearest E, on its outward normal through E slid along the facet the
  least (slide: SET clear) that keeps both plates out of the neighbouring facets' facade shells (their corner margins,
  seoul_towers_fill_cuts.shell_cut) at every height they span, so the facade outside the bearer's own holes stays as
  it is; E stays over the beam (the slide is under half its width, or check_geometry fails). In the roof's tower edge
  section (TOWER_EDGE_W across, TOWER_EDGE_H deep), its top at the return's underside, from its plate's front face out
  to E (its end face square to it through E: the tip rests on its end, the user's drawing). Where the line's rows cross
  it, the top is a channel LINE_REVEAL clear of them along and under: a body box under the channel and a cheek box over
  each stretch the line doesn't cross (one past the channel shorter than the beam's width is left open).
- The knee brace: BRACE_DEG off level in the beam's vertical plane, brace_w(dims) across and as deep, its axis meeting
  the beam's underside BRACE_REACH out from its plate's front face. Its two cut ends: a box between its square end
  faces and one right-angled wedge at each end filling to the beam's underside and to the plate (the roof springer's
  method: one face square to the member, one on the bearing face).
- The plates: the beam's and the brace's, each centred on its member's bearing on the face, the member's footprint
  there and the shoes' SHOE_MARGIN round it, from the glass's inner face (the shoes' SHOE_DEPTH in from the outline,
  through the facade's hole) out to NODE_T proud of the outline at every height it spans. Four brass caps (BOLT_CAP_D by
  BOLT_CAP_H) one diameter in from each plate's sides, square to it, on its front face (the node plates' rule).

API
    BRACE_DEG, BRACE_REACH: the brace's decisions; brace_w(dims) its section (the beam's width, square); BEARER_ROLE the
        bearer's house role and its plates', caps', brace's and wedges' Meta component; BEARER_BEAM_ROLE the beam's
        rows' Meta component (the roof's clearance lets them bear the return, seoul_roof_tower_rules)
    tip_line(ctx, roof, tower_key) -> [(plan polygon, z0, z1)] or None: the warm line's rows the channel clears
    Bearer: tower, facet (0-based on the loft), foot (plan), out (unit plan normal), top, end (s of the far end),
        beam [box], channel (s0, s1) or None and its bottom z, plates [box], caps [(centre, axis)], brace (p0, p1),
        wedges [(corner, a, b)] (3-D right triangles), brace_contact (z0, z1) on the face; a box is the seat's
        {ENV_C, ENV_S, ENV_YAW} upright box
    bearer(tower, tip, section, line, dims) -> Bearer: the bearer under tip E (x, y, deck z) of a return of section (w,
        h); raises ValueError when the brace's plate meets a floor line, the channel reaches the beam's bottom or both
        neighbouring facets need a slide
    slide(tower, k, f, plates) -> studs along f (facet k's unit direction, square to the plates): the least move, SET
        clear, that takes the plates out of facets k - 1's and k + 1's facade shells at every height they span (0 when
        they are clear)
    bearer_of(ctx, roof, tower) -> (Bearer or None, note or None); a kit tower's on its stone (with_stone)
    with_stone(ctx, roof, tower) -> the record, a kit tower's carrying KIT_STONE (z -> the roof's stone outline): the
        bearer then stands on the stone, its plates COPLANAR_SET off it NODE_T thick, no slide, no floor lines (the
        kit has no facade there); check_kit_plates(tower, b) holds the plates so
    boxes(b) -> [box]: its upright boxes and the brace's upright bound (the facade's cuts take the plates alone)
    build(rows, b, meta_of, model): its rows (FIN_FIN bronze, FIN_BRASS caps, structural), meta_of(component) their
        Meta row: BEARER_BEAM_ROLE for the beam's boxes, BEARER_ROLE for the rest
    checks(ctx, tables, view, plans) -> [(passed, message)]: per plan holding a bearer, its geometry (square, level,
        top at the return's underside, E over it, the brace's angle and reach), its plates wholly on the face's plain
        stretch, out of every other facet's facade shell and clear of the floor lines, the channel clear of the line,
        its rows built, meeting no other Towers row and no facade rule outside the windows
The suite: python3 studio/context/tests/seoul_towers_roof_brace_test.py
"""
import importlib
import math
import sys
from pathlib import Path
from typing import NamedTuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_facade_recess_geom as G  # noqa: E402
import seoul_towers_roof_seat as RS  # noqa: E402
import seoul_towers_roof_seat_checks as RSC  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

# ---------------------------------------------------------------------------------------------------- decisions
KIT_STONE = "kitStone"   # a kit tower record's stone at a height (with_stone: the roof's seoul_roof.stone_at for it)
BRACE_DEG = 45.0       # the knee brace's axis off level (brief 59 item 4: "about 45 degrees")
BRACE_REACH = 16.0     # studs: where the brace's axis meets the beam's underside, out from its plate's front face; its
                       # foot lands between two of SKY GATE's floor lines (a brace plate on a floor line raises)
LINE_REVEAL = ST.SET   # Kit.Detail.COPLANAR_SET, the roof's LINE_REVEAL (seoul_roof_edges): the channel's clearance

# ---------------------------------------------------------------------------------------------------- names
ROOF_RETURN, ROOF_TIP_LINE = "roof_return", "roof_tip_line"     # the roof's functions read here
ROOF_INPUTS, ROOF_CURVES = "inputs", "spine_curves"
EDGES_MODULE, RETURN_MODULE = "seoul_roof_edges", "seoul_roof_edges_return"   # the roof's edge plan and its return
RET_TOWER, RET_POINTS, RET_SECTION = "tower", "points", "section"   # roof_return's fields
DIM_EDGE_W, DIM_EDGE_H, DIM_NODE_T = "TOWER_EDGE_W", "TOWER_EDGE_H", "NODE_T"   # the roof dims read here
DIM_BOLTS, DIM_CAP_D, DIM_CAP_H = "NODE_BOLTS", "BOLT_CAP_D", "BOLT_CAP_H"
BEARER_ROLE = "roofseat_bearer"   # the bearer's house role and its plates', caps', brace's and wedges' Meta component
BEARER_BEAM_ROLE = "roofseat_bearer_beam"   # the beam's rows' Meta component: they bear the roof's return
CAP_SIGNS = ((-1, -1), (1, -1), (1, 1), (-1, 1))   # the node plates' four caps, one at each corner


class Bearer(NamedTuple):
    id: str
    tower: str
    facet: int
    foot: tuple
    out: tuple
    top: float
    end: float
    beam: list
    channel: list
    channel_z: float
    plates: list
    caps: list
    brace: tuple
    wedges: list
    brace_contact: tuple
    brace_w: float
    cap: tuple


def _dims(dims):
    return {k: getattr(dims, k) for k in (DIM_EDGE_W, DIM_EDGE_H, DIM_NODE_T, DIM_BOLTS, DIM_CAP_D, DIM_CAP_H)}


def brace_w(dims):
    """The brace's section: the beam's width, square."""
    return getattr(dims, DIM_EDGE_W)


# ---------------------------------------------------------------------------------------------------- the face
def _outline(tower, z):
    """The face the bearer stands on at z: a kit tower's stone (KIT_STONE, with_stone), else its loft."""
    stone = tower.get(KIT_STONE)
    return ST.envelope(tower, z) if stone is None else stone(z)


def with_stone(ctx, roof, tower):
    """The tower record, a kit tower's carrying its stone (KIT_STONE: the roof's seoul_roof.stone_at for it)."""
    if not ST.is_kit(tower):
        return tower
    t = next(t for t in roof.inputs(ctx).towers if t.key == tower["key"])
    return {**tower, KIT_STONE: roof.stone_at(t)}


def _facet(tower, p, z):
    """(k, a, along unit, outward normal) of the face's edge (_outline) nearest plan point p at z."""
    poly = _outline(tower, z)
    k, _ = RS.nearest(poly, p)
    a, b = poly[k], poly[(k + 1) % len(poly)]
    ln = math.dist(a, b)
    return k, a, ((b[0] - a[0]) / ln, (b[1] - a[1]) / ln), RS.facet_normals(poly)[k]


def _face_s(tower, k, foot, out, z):
    """The facet k's plane at z, as s along out from foot."""
    a = _outline(tower, z)[k]
    return (a[0] - foot[0]) * out[0] + (a[1] - foot[1]) * out[1]


def _box(foot, out, s0, s1, across, z0, z1):
    """An upright box from s0 to s1 along out, across wide, z0 to z1."""
    mid = (s0 + s1) / 2
    return {RS.ENV_C: (foot[0] + out[0] * mid, foot[1] + out[1] * mid, (z0 + z1) / 2),
            RS.ENV_S: (s1 - s0, across, z1 - z0), RS.ENV_YAW: math.degrees(math.atan2(out[1], out[0]))}


def _plate(tower, k, foot, out, across, z0, z1, d):
    """(plate, s of its front face): a plate across wide over z0..z1 (the member's footprint and SHOE_MARGIN round it
    given), from SHOE_DEPTH inside the face to NODE_T proud of it at every height it spans. Raises when a floor line's
    slab edge or spandrel would meet it. On a kit tower's stone (no facade, STONE_SHOE_DEPTH): from COPLANAR_SET off the
    stone at every height it spans to NODE_T in front of that."""
    levels = RS.levels(tower, z0, z1)
    if KIT_STONE in tower:
        s_in = max(_face_s(tower, k, foot, out, z) for z in levels) + ST.SET + RS.STONE_SHOE_DEPTH
        return _box(foot, out, s_in, s_in + d[DIM_NODE_T], across, z0, z1), s_in + d[DIM_NODE_T]
    for _, z in ST.floor_lines(tower):
        lo, hi = ST.floor_extent(z)
        if lo < z1 and hi > z0:
            raise ValueError(f"seoul_towers_roof_brace: {tower['key']}'s plate {z0:.2f}..{z1:.2f} meets the floor line "
                             f"at {z} ({lo:.2f}..{hi:.2f})")
    s_out = max(_face_s(tower, k, foot, out, z) for z in levels) + d[DIM_NODE_T]
    s_in = min(_face_s(tower, k, foot, out, z) for z in levels) - RS.SHOE_DEPTH
    return _box(foot, out, s_in, s_out, across, z0, z1), s_out


def _plates(tower, k, foot, out, d, bottom, top, bw):
    """(beam plate, its front face's s, brace plate, its front face's s) on facet k at foot."""
    ew, margin = d[DIM_EDGE_W], RS.SHOE_MARGIN
    plate, s0 = _plate(tower, k, foot, out, ew + 2 * margin, bottom - margin, top + margin, d)
    a_rad = math.radians(BRACE_DEG)
    hit_z, half = bottom - BRACE_REACH * math.tan(a_rad), bw / 2 / math.cos(a_rad)
    bplate, bs = _plate(tower, k, foot, out, bw + 2 * margin, hit_z - half - margin, hit_z + half + margin, d)
    return plate, s0, bplate, bs


def _along(p, g):
    return p[0] * g[0] + p[1] * g[1]


def _clear_of(tower, k, o, g, plates):
    """How far the plates (their across axis along unit g) move along g to leave facet o's facade shell at every
    height they span: the farthest point along g of that shell inside their sweep along g (facet k's length), less
    their own nearest; 0 when the sweep misses it."""
    need = 0.0
    for pl in plates:
        z0, z1 = RS.box_z(pl)
        (cx, cy, cz), (sd, sa, sz) = pl[RS.ENV_C], pl[RS.ENV_S]
        back = min(_along(p, g) for p in RS.box_rect(pl))
        for z in RS.levels(tower, z0, z1):
            poly = ST.envelope(tower, z)
            n = len(poly)
            reach = math.dist(poly[k % n], poly[(k + 1) % n])
            swept = dict(pl, **{RS.ENV_C: (cx + g[0] * reach / 2, cy + g[1] * reach / 2, cz),
                                RS.ENV_S: (sd, sa + reach, sz)})
            cut = RS.loft_shell_cut(poly, o % n, RS.box_rect(swept))
            if cut:
                need = max(need, max(_along(q, g) for q in cut) - back)
    return need


def slide(tower, k, f, plates):
    if KIT_STONE in tower:   # a kit tower's stone has no facade shells to keep out of
        return 0.0
    away_next = _clear_of(tower, k, k + 1, (-f[0], -f[1]), plates)
    away_prev = _clear_of(tower, k, k - 1, f, plates)
    if away_next > 0.0 and away_prev > 0.0:
        raise ValueError(f"seoul_towers_roof_brace: {tower['key']}'s plates on facet {k} meet both neighbouring "
                         f"facets' shells ({away_prev:.3f} and {away_next:.3f} studs in)")
    if away_next > 0.0:
        return -(away_next + ST.SET)
    if away_prev > 0.0:
        return away_prev + ST.SET
    return 0.0


def _caps(plate, out, d):
    """The plate's four caps, one diameter in from its sides, on its front face: [(centre, axis)]."""
    if d[DIM_BOLTS] != len(CAP_SIGNS):
        raise ValueError(f"seoul_towers_roof_brace: the plates carry {len(CAP_SIGNS)} caps, the roof's NODE_BOLTS is "
                         f"{d[DIM_BOLTS]}")
    (cx, cy, cz), (sd, sa, sz) = plate[RS.ENV_C], plate[RS.ENV_S]
    left = (-out[1], out[0])
    front = sd / 2 + d[DIM_CAP_H] / 2
    out3 = (out[0], out[1], 0.0)
    return [((cx + out[0] * front + left[0] * i * (sa / 2 - d[DIM_CAP_D]),
              cy + out[1] * front + left[1] * i * (sa / 2 - d[DIM_CAP_D]), cz + j * (sz / 2 - d[DIM_CAP_D])), out3)
            for i, j in CAP_SIGNS]


# ---------------------------------------------------------------------------------------------------- the channel
def _clip(poly, f):
    out = []
    for i, a in enumerate(poly):
        b = poly[(i + 1) % len(poly)]
        fa, fb = f(a), f(b)
        if fa >= 0:
            out.append(a)
        if (fa >= 0) != (fb >= 0):
            t = fa / (fa - fb)
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    return out


def channel_of(foot, out, half, top, line):
    """((s0, s1) or None, bottom z or None): the one channel along the beam over every line row starting under its top
    (within LINE_REVEAL) that crosses its width grown by LINE_REVEAL, LINE_REVEAL more each way; its bottom LINE_REVEAL
    under the lowest of them."""
    left = (-out[1], out[0])

    def across(p):
        return (p[0] - foot[0]) * left[0] + (p[1] - foot[1]) * left[1]

    ss, bottom = [], None
    for poly, z0, _ in line:
        if z0 >= top + LINE_REVEAL:
            continue
        got = _clip(_clip(poly, lambda p: half + LINE_REVEAL - across(p)), lambda p: half + LINE_REVEAL + across(p))
        if len(got) < 3:
            continue
        ss += [(p[0] - foot[0]) * out[0] + (p[1] - foot[1]) * out[1] for p in got]
        bottom = z0 - LINE_REVEAL if bottom is None else min(bottom, z0 - LINE_REVEAL)
    return ((min(ss) - LINE_REVEAL, max(ss) + LINE_REVEAL) if ss else None), bottom


# ---------------------------------------------------------------------------------------------------- the bearer
def _beam(foot, out, s0, s1, w, z0, z1, channel, channel_z):
    """The beam's boxes: whole without a channel; else a body under channel_z and a cheek over each stretch of s0..s1
    the channel leaves (a stretch past it shorter than the beam's width is left open: the channel runs out the end)."""
    if channel is None:
        return [_box(foot, out, s0, s1, w, z0, z1)]
    if channel_z <= z0:
        raise ValueError(f"seoul_towers_roof_brace: the channel's bottom {channel_z:.3f} reaches the beam's bottom "
                         f"{z0:.3f}")
    out_boxes = [_box(foot, out, s0, s1, w, z0, channel_z)]
    if channel[0] > s0:
        out_boxes.append(_box(foot, out, s0, channel[0], w, channel_z, z1))
    if s1 - channel[1] >= w:
        out_boxes.append(_box(foot, out, channel[1], s1, w, channel_z, z1))
    return out_boxes


def _brace(foot, out, s_face, bottom, w):
    """(p0, p1, wedges, contact): the brace's box axis ends, its two end wedges (corner, a, b) and its bearing's
    heights on the plate, from the plate's front face at s_face up to the beam's underside at bottom."""
    a = math.radians(BRACE_DEG)
    u, v = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))   # along the brace, square to it upward

    def at(p, *terms):
        q = (p[0] + sum(k * t[0] for k, t in terms), p[1] + sum(k * t[1] for k, t in terms))
        return (foot[0] + out[0] * q[0], foot[1] + out[1] * q[0], q[1])

    hit = (s_face, bottom - BRACE_REACH * math.tan(a))
    top = (s_face + BRACE_REACH, bottom)
    c_top, c_foot = w / 2 / math.tan(a), w / 2 * math.tan(a)
    wedges = [(at(top, (-c_top, u), (-w / 2, v)), at(top, (-c_top, u), (w / 2, v)),
               at(top, (-c_top, u), (-w / 2, v), (w / math.tan(a), u))),
              (at(hit, (c_foot, u), (-w / 2, v)), at(hit, (c_foot, u), (w / 2, v)),
               at(hit, (c_foot, u), (-w / 2, v), (-w * math.tan(a), u)))]
    half = w / 2 / math.cos(a)
    return at(hit, (c_foot, u)), at(top, (-c_top, u)), wedges, (hit[1] - half, hit[1] + half)


def bearer(tower, tip, section, line, dims, bearer_id=""):
    d = _dims(dims)
    ew, eh = d[DIM_EDGE_W], d[DIM_EDGE_H]
    top = tip[2] - section[1]
    bottom = top - eh
    k, a, f, out = _facet(tower, tip, (top + bottom) / 2)
    bw = brace_w(dims)
    t = (tip[0] - a[0]) * f[0] + (tip[1] - a[1]) * f[1]
    t += slide(tower, k, f, _plates(tower, k, (a[0] + f[0] * t, a[1] + f[1] * t), out, d, bottom, top, bw)[::2])
    foot = (a[0] + f[0] * t, a[1] + f[1] * t)
    end = (tip[0] - foot[0]) * out[0] + (tip[1] - foot[1]) * out[1]
    plate, s0, bplate, bs = _plates(tower, k, foot, out, d, bottom, top, bw)
    channel, channel_z = channel_of(foot, out, ew / 2, top, line)
    p0, p1, wedges, contact = _brace(foot, out, bs, bottom, bw)
    plates = [plate, bplate]
    caps = [c for pl in plates for c in _caps(pl, out, d)]
    return Bearer(bearer_id, tower["key"], k, foot, out, top, end,
                  _beam(foot, out, s0, end, ew, bottom, top, channel, channel_z), channel, channel_z, plates, caps,
                  (p0, p1), wedges, contact, bw, (d[DIM_CAP_D], d[DIM_CAP_H]))


def _band_row(band):
    """A LineBand (seoul_roof_edges_return) as one row: its centre line a to b, half_w each side, its underside up its
    depth."""
    a, b = band.a, band.b
    ln = math.hypot(b[0] - a[0], b[1] - a[1])
    left = (-(b[1] - a[1]) / ln * band.half_w, (b[0] - a[0]) / ln * band.half_w)
    poly = [(a[0] + left[0], a[1] + left[1]), (a[0] - left[0], a[1] - left[1]), (b[0] - left[0], b[1] - left[1]),
            (b[0] + left[0], b[1] + left[1])]
    return poly, band.under, band.under + band.depth


def tip_line(ctx, roof, tower_key):
    published = getattr(roof, ROOF_TIP_LINE, None)
    if published is not None:
        return list(published(ctx))
    inputs, curves = getattr(roof, ROOF_INPUTS, None), getattr(roof, ROOF_CURVES, None)
    if inputs is None or curves is None:
        return None
    dims = getattr(roof, RS.ROOF_DIMS)
    plan = importlib.import_module(EDGES_MODULE).plan(inputs(ctx).shell, dims, curves(ctx))
    rets = [r for r in plan.returns if r.tower == tower_key]
    if not rets:
        return None
    return [_band_row(importlib.import_module(RETURN_MODULE).line_band(rets[0], dims))]


def bearer_of(ctx, roof, tower, ids):
    """(Bearer or None, note or None) for the tower: None without a return landing on it (or a roof without
    roof_return); with a note when the roof gives no line (tip_line). ids (seoul_towers_rows.HouseIds) names it."""
    ret_fn = getattr(roof, ROOF_RETURN, None)
    if ret_fn is None:
        return None, None
    ret = ret_fn(ctx)
    if ret[RET_TOWER] != tower["key"]:
        return None, None
    line = tip_line(ctx, roof, tower["key"])
    if line is None:
        return None, (f"NOTE seoul_towers_roof_brace: the roof gives no warm line under {tower['key']}'s return (no "
                      f"{ROOF_TIP_LINE} and no return in its edge plan): no bearer under its tip (its channel needs "
                      f"the line's rows)")
    dims = getattr(roof, RS.ROOF_DIMS)
    return bearer(with_stone(ctx, roof, tower), ret[RET_POINTS][0], ret[RET_SECTION], line, dims,
                  ids.next(BEARER_ROLE)), None


def boxes(b):
    """The bearer's upright boxes: the beam's, the plates' and the brace's upright bound."""
    p0, p1 = b.brace
    s_of = [(p[0] - b.foot[0]) * b.out[0] + (p[1] - b.foot[1]) * b.out[1] for p in (p0, p1)]
    bound = _box(b.foot, b.out, min(s_of) - b.brace_w, max(s_of) + b.brace_w, b.brace_w, b.brace_contact[0],
                 max(p[2] for p in (p0, p1)) + b.brace_w)
    return b.beam + b.plates + [bound]


def part_count(b):
    """The rows build() lays: the beam's boxes, the plates, their caps, the brace's box and its two wedges."""
    return len(b.beam) + len(b.plates) + len(b.caps) + 1 + len(b.wedges)


def build(rows, b, meta_of, model):
    meta = meta_of(BEARER_ROLE)
    for box, m in [(x, meta_of(BEARER_BEAM_ROLE)) for x in b.beam] + [(x, meta) for x in b.plates]:
        (cx, cy, cz), (sx, sy, sz) = box[RS.ENV_C], box[RS.ENV_S]
        rows.box(cx, cy, cz, sx, sy, sz, box[RS.ENV_YAW], finish=ST.FIN_FIN, meta=m, flags=SR.FLAG_STRUCTURAL,
                 model=model)
    up = (-b.out[0] * math.sin(math.radians(BRACE_DEG)), -b.out[1] * math.sin(math.radians(BRACE_DEG)),
          math.cos(math.radians(BRACE_DEG)))
    TR.member(rows, b.brace[0], b.brace[1], b.brace_w, b.brace_w, finish=ST.FIN_FIN, meta=meta,
              flags=SR.FLAG_STRUCTURAL, model=model, up=up)
    for corner, pa, pb in b.wedges:
        TR.right_triangle(rows, corner, pa, pb, b.brace_w, finish=ST.FIN_FIN, meta=meta, flags=SR.FLAG_STRUCTURAL,
                          model=model)
    d, h = b.cap
    yaw = math.degrees(math.atan2(b.out[1], b.out[0]))
    for c, _ in b.caps:
        rows.cyl(c[0], c[1], c[2], h, d, d, yaw, finish=ST.FIN_BRASS, meta=meta, flags=SR.FLAG_STRUCTURAL,
                 model=model)


# ---------------------------------------------------------------------------------------------------- the checks
def _plan_gap(a, b):
    """Two convex plan polygons' least distance (0 where they overlap)."""
    if G.overlap(a, b, 0.0):
        return 0.0
    return min(min(RS.plan_dist(a, q) for q in b), min(RS.plan_dist(b, p) for p in a))


def _s(b, p):
    return (p[0] - b.foot[0]) * b.out[0] + (p[1] - b.foot[1]) * b.out[1]


def check_geometry(b, ret):
    """Square to its facet and level, its top at the return's underside, E over it; the brace's angle and reach."""
    tip, (_, h) = ret[RET_POINTS][0], ret[RET_SECTION]
    top, under = max(RS.box_z(x)[1] for x in b.beam), min(RS.box_z(x)[0] for x in b.beam)
    s0 = min(_s(b, x[RS.ENV_C]) - x[RS.ENV_S][0] / 2 for x in b.beam)
    across = (tip[0] - b.foot[0]) * -b.out[1] + (tip[1] - b.foot[1]) * b.out[0]
    over = s0 <= _s(b, tip) <= b.end + RSC.FIT_TOL and abs(across) <= b.beam[0][RS.ENV_S][1] / 2
    square = all(abs(x[RS.ENV_YAW] - math.degrees(math.atan2(b.out[1], b.out[0]))) <= RSC.FIT_TOL for x in b.beam)
    p0, p1 = b.brace
    slope = (p1[2] - p0[2]) / (_s(b, p1) - _s(b, p0))
    deg = math.degrees(math.atan(slope))
    mid = sum(b.brace_contact) / 2
    reach = (_s(b, p1) + (under - p1[2]) / slope) - (_s(b, p0) - (p0[2] - mid) / slope)
    ok = (abs(top - (tip[2] - h)) <= RSC.FIT_TOL and over and square and abs(deg - BRACE_DEG) <= RSC.FIT_TOL
          and abs(reach - BRACE_REACH) <= RSC.FIT_TOL)
    return (ok, f"{b.tower} bearer: the beam square to facet {b.facet} ({square}) and level, its top {top:.3f} at "
                f"the return's underside {tip[2] - h:.3f}, E over it ({over}), {b.end - s0:.2f} long from its plate; "
                f"the knee brace {deg:.2f} degrees off level (BRACE_DEG {BRACE_DEG}), meeting the beam's underside "
                f"{reach:.2f} out from its plate (BRACE_REACH {BRACE_REACH})")


def _room(fb, b, plate, z):
    """The plate's free length each side (studs) on the plain edge of facet b.facet holding its centre at z, or None
    when no plain edge holds its whole width there."""
    outline, edges = fb[RS.FB_OUTLINE_AT](z), fb[RS.FB_EDGES_AT](z)
    c, half = plate[RS.ENV_C], plate[RS.ENV_S][1] / 2
    for i, (k, depth) in enumerate(edges):
        if k != b.facet or depth is None or depth > 0.0:
            continue
        a, e = outline[i], outline[(i + 1) % len(outline)]
        ln = math.dist(a, e)
        t = ((c[0] - a[0]) * (e[0] - a[0]) + (c[1] - a[1]) * (e[1] - a[1])) / ln
        if half <= t <= ln - half:
            return t - half, ln - half - t
    return None


def _other_shells(tower, b, plate):
    """[(facet, z)]: the loft's facets other than b.facet whose facade shell (seoul_towers_roof_seat.loft_shell_cut,
    its corner margins included) the plate meets at a height it spans."""
    z0, z1 = RS.box_z(plate)
    rect = RS.box_rect(plate)
    out = []
    for z in RS.levels(tower, z0, z1):
        poly = ST.envelope(tower, z)
        out += [(o, round(z, 2)) for o in range(len(poly)) if o != b.facet and RS.loft_shell_cut(poly, o, rect)]
    return out


def check_kit_plates(tower, b):
    """On a kit tower's stone: each plate's back COPLANAR_SET (within FIT_TOL) off the stone at every height it spans,
    none of it inside the stone."""
    offs = []
    for pl in b.plates:
        z0, z1 = RS.box_z(pl)
        back = RS.box_rect(pl)[0], RS.box_rect(pl)[3]   # box_rect's corners behind the bearing face
        for z in RS.levels(tower, z0, z1):
            poly = _outline(tower, z)
            offs += [RS.plan_dist(poly, c) * (-1 if G.inside(c, poly) else 1) for c in back]
    ok = all(o >= ST.SET - RSC.FIT_TOL for o in offs)
    return (ok, f"{b.tower} bearer: plates' backs {min(offs):.3f} studs off the stone at least (COPLANAR_SET "
                f"{ST.SET}, on a kit tower's stone)")


def check_plates(ctx, tower, b):
    """Each plate wholly on its facet's plain stretch (the stepped outline's edge on the loft's facet) at every height
    it spans, its front NODE_T proud, out of every other facet's facade shell, and off every floor line."""
    fb = RS.face_band(ctx, tower["key"], ST.LOBBY_TOP, tower["top"])
    rooms, off, floors, others = [], [], [], []
    for pl in b.plates:
        z0, z1 = RS.box_z(pl)
        others += _other_shells(tower, b, pl)
        got = [_room(fb, b, pl, z) for z in RS.levels(tower, z0, z1)]
        if any(g is None for g in got):
            off.append((round(z0, 2), round(z1, 2)))
            continue
        rooms.append((round(pl[RS.ENV_S][1], 3), round(min(min(g) for g in got), 3)))
        floors += [z for _, z in ST.floor_lines(tower) if ST.floor_extent(z)[0] < z1 and ST.floor_extent(z)[1] > z0]
    return (not off and not floors and not others and len(rooms) == len(b.plates),
            f"{b.tower} bearer: plates (width, least free length each side) {rooms} wholly on facet {b.facet}'s plain "
            f"stretch at every height ({off} not), the member's footprint and SHOE_MARGIN {RS.SHOE_MARGIN} round it; "
            f"in other facets' shells at (facet, z) {others}; on floor lines {floors}")


def check_channel(b, line):
    """The warm line's rows clear every beam box by LINE_REVEAL (less the tables' rounding)."""
    near, worst = [], math.inf
    for i, x in enumerate(b.beam):
        z0, z1 = RS.box_z(x)
        rect = RS.box_rect(x)
        for j, (poly, r0, r1) in enumerate(line):
            gap = max(r0 - z1, z0 - r1, _plan_gap(rect, poly))
            worst = min(worst, gap)
            if gap < LINE_REVEAL - RSC.FIT_TOL:
                near.append((i, j, round(gap, 3)))
    return (not near, f"{b.tower} bearer: the warm line's {len(line)} rows clear the beam by {worst:.3f} at least "
                      f"(LINE_REVEAL {LINE_REVEAL}); its channel {b.channel} "
                      f"along the beam, down to {b.channel_z}; {len(near)} nearer {near[:4]}")


def check_rows(view, tables, tower, b):
    """Its rows built, each meeting no other Towers row by more than TOUCH_TOL; its boxes meet no facade rule outside
    the windows (an iteration 2 tower's: a kit tower has no facade rule)."""
    own = RSC._parts_by_source(view).get(b.id, [])
    hits = sorted({i for j in own for i in RSC.hits_rows(view, view.corners(j), skip=set(own))})
    rule = [] if ST.is_kit(tower) else [   # a kit tower has no facade rule to meet
        h for box in boxes(b) for h in RSC.rule_hits(tower, RSC.tower_windows(tables, tower["key"]), box)]
    return (len(own) == part_count(b) and not hits and not rule,
            f"{b.tower} bearer {b.id}: {len(own)} rows (want {part_count(b)}: the beam's {len(b.beam)}, "
            f"{len(b.plates)} plates, {len(b.caps)} caps, the brace and its {len(b.wedges)} wedges), meeting "
            f"{len(hits)} other Towers rows {hits[:5]} and the facade rule at {len(rule)} facet heights {rule[:3]}")


def checks(ctx, tables, roof, view, plans):
    out = []
    for p in plans:
        b = p.get(RS.P_BEARER)
        if b is None:
            continue
        ret = getattr(roof, ROOF_RETURN)(ctx)
        line = tip_line(ctx, roof, b.tower)
        tower = with_stone(ctx, roof, p[RS.P_TOWER])
        plates = check_kit_plates(tower, b) if KIT_STONE in tower else check_plates(ctx, tower, b)
        out += [check_geometry(b, ret), plates, check_channel(b, line),
                check_rows(view, tables, p[RS.P_TOWER], b)]
    return out
