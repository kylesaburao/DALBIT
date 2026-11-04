#!/usr/bin/env python3
"""The facade's side of the terrace door (brief 42, s4; answers 96, 97 and 104): a towers module (seoul_towers.MODULES,
after the lobby) that opens each design tower's facade where the terrace's glass door stands and glazes the terrace
hall's storey clear. Pure Python on ctx, the tower records and the door rows; its rows go through the section's writer.

The door. The terrace (b4's seoul_towers_terrace_plan) gives each tower's door as its Terraces row's `door`
{x, y, tx, ty, nx, ny, width, z0, z1, facet}: the door's middle on the facade's glass line at z0 (TERRACE_Z), the
facet's tangent and outward normal, the clear width, the opening's height range and the facet's 0-based index.
door_source() reads it lazily: seoul_towers_terrace_plan.door(ctx, tower) when that module exists with that
two-argument function, else None; add() then builds no opening, prints one NOTE and still gives the clear bands.

What the facade does there (the facade rule's "Windows", seoul_towers_facade):
- ClearBands: per design tower one band from TERRACE_Z to the hall's ceiling (hall_zc()), so the rule builds the hall's
  storey in clear glass with no lit panel or people, and the glass above the ceiling to the next floor line opaque.
- FacadeWindows: per tower with a door, one window {facets = [facet + 1], z0 = the door's z0, z1 = the head's top (the
  door's z1 + HEAD_H)}. The rule then leaves that whole facet to these rows from z0 to z1: its glass, its mullions'
  spans and the floor line at z0 (slab edge and spandrel; floor_extent overlaps the window). Its facet edges stand.
- The rows (model M_FACE under the tower's model), everything the window takes, rebuilt, less the opening, jointed
  so that no two faces lie coplanar over each other; the frame and the rebuilt mullions meet the glass face to face:
  - panes: the facet's glass from each facet corner to the outer face of the jamb on that side, as the rule's glass
    (glassT thick on its glass line, two triangles of two wedges each per pane and section, clearFinish inside a clear
    band); a pane's end lies on its jamb's side face
  - the frame (fin2W wide, P:Fin): the mullions' outer face out front (fin2D - SET outside the glass line, as the
    rule's mullions) and SET short of the glass's inner face behind, so it closes the facade's depth round the opening
    with no face in the glass's inner plane (frame_in, FRAME_DEPTH); two jambs from the sill's top at z0 to the
    window's top, their inner faces the opening's sides; a head HEAD_H tall between them over the opening, its top
    the window's top, so the rule's glass and mullions above start on it
  - the rule's mullions on the facet from z0 to the window's top on their own lines, less those within MIN_BAY of the
    frame's outer faces, their outer face the rule's and their inner face on the glass's outer face (MULLION_DEPTH: the
    rule's line moved out SET / 2 square to the member)
  - the floor line at z0, as the rule's slab edge (2 edge tall, centred on z0) either side of the frame to each jamb's
    middle, and between those a sill, the slab edge's lower half, upright (its top z0, flush with the hall's and the
    terrace's floors), square to the facade's lines at z0: its outer face the slab edge's, SET inside the terrace's
    inner edge, and reaching in to the hall floor's edge (FLOOR_IN) where the glass stood; the spandrel the whole
    facet wide, as the rule's but its inner face on the glass line (the rule's sits SET into the glass, in the slab
    edge's inner plane)
  So the opening (the door's width, z0 to z1, through the facade's depth) holds no part.
- Placement on the facet: the door's middle is the point at the same fraction f of the facet's outline chord at every
  height (f measured at z0 from the row's point), and a point `a` studs along and D in from the outline at height z is
  that middle + a * the facet's tangent - D * its outward normal (at z). Jambs, head and panes use these points on
  the frame's and the glass's lines; the floor line uses the rule's facet frame (its facetBox) at the same along
  positions.

API (plan studs; z above the street)
    TERRACE_Z, HEAD_H, M_FACE, ROLE (role -> house role), DOOR_KEYS (the door row's keys)
    door_source() -> (fn or None, why): the terrace plan's door(ctx, tower), or None and the reason
    hall_zc() -> the terrace hall's ceiling: the terrace plan's HALL_ZC when it has one, else the lobby's ceiling rule
        one storey up (seoul_towers_layout.ZC + FLOOR)
    clear_band() -> {z0, z1}: the terrace storey's clear band
    facet_of(tower, door) -> 0-based facet: the facade facet whose glass line at the door's z0 lies nearest its point
    window(tower, door) -> {facets, z0, z1}: the door's facade window
    frame(tower, door) -> dict: the door on its facet (k, f, half, z0, z1, top, point(z, a, depth), tangent(z),
        normal(z)): the placement above
    build(rows, ids, tower, door, bands) -> (model, {role: [Parts index]}): the rows above, in M_FACE (a Models
        index) under the tower's model; bands the tower's clear bands (the panes' finish)
    doors_of(ctx, towers) -> ({towerKey: door row} or None, why): door_source()'s rows
    add(ctx, rows, towers, doors=None) -> {ClearBands, FacadeWindows}: the module's tables (FacadeWindows only with
        doors); doors {towerKey: door row} given (the test's stub) or from door_source()
    checks(ctx, tables) -> [(passed, message)]: seoul_towers_terrace_face_checks.checks

The suite: python3 studio/context/tests/seoul_towers_terrace_face_test.py
"""
import importlib
import inspect
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_joint as TJ  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_lobby as L  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_sky as SKY  # noqa: E402

TERRACE_Z = TJ.TERRACE_Z            # the terrace's floor and the door's sill
HEAD_H = L.HEAD_H                   # the door's head member (the lobby's doors')
MIN_BAY = ST.MIN_BAY                # no mullion closer than this to an opening's edge (the facade's)
FLOOR_IN = SKY.FLOOR_IN             # a floor's edge inside the facade's glass (the sky floors' and the terrace hall's)
TERRACE_PLAN, DOOR_FN, HALL_ZC_NAME = "seoul_towers_terrace_plan", "door", "HALL_ZC"   # b4's module and names
DOOR_ARGS = 2                       # door(ctx, tower): its parameters without defaults
DOOR_KEYS = ("x", "y", "tx", "ty", "nx", "ny", "width", "z0", "z1", "facet")
D_X, D_Y, D_TX, D_TY, D_NX, D_NY, D_WIDTH, D_Z0, D_Z1, D_FACET = DOOR_KEYS
W_FACETS, W_Z0, W_Z1 = "facets", "z0", "z1"   # a facade window's keys (the rule's "Windows")
B_Z0, B_Z1 = "z0", "z1"                        # a clear band's keys
M_FACE = "TerraceFace"              # the rows' model under the tower's model
COMPONENT = "terrace_face"
ROLE_PREFIX = COMPONENT + "_"
PANE, JAMB, HEAD, MULLION, SLAB, SILL, SPANDREL = "pane", "jamb", "head", "mullion", "slab", "sill", "spandrel"
ROLE = {r: ROLE_PREFIX + r for r in (PANE, JAMB, HEAD, MULLION, SLAB, SILL, SPANDREL)}
NOTE_NO_DOOR = "NOTE seoul_towers_terrace_face: terrace door not available (%s): no facade opening; clear bands only"

D = ST.facade_detail()


# ---------------------------------------------------------------------------------------------------- sources
def door_source():
    if not (HERE / (TERRACE_PLAN + ".py")).exists():
        return None, f"{TERRACE_PLAN}.py not yet written"
    mod = importlib.import_module(TERRACE_PLAN)
    fn = getattr(mod, DOOR_FN, None)
    if fn is None or not callable(fn):
        return None, f"{TERRACE_PLAN} has no {DOOR_FN}()"
    needed = [p for p in inspect.signature(fn).parameters.values() if p.default is inspect.Parameter.empty]
    if len(needed) != DOOR_ARGS:
        return None, f"{TERRACE_PLAN}.{DOOR_FN} doesn't take (ctx, tower)"
    return fn, ""


def hall_zc():
    if (HERE / (TERRACE_PLAN + ".py")).exists():
        got = getattr(importlib.import_module(TERRACE_PLAN), HALL_ZC_NAME, None)
        if got is not None:
            return got
    return LY.ZC + ST.FLOOR


def clear_band():
    return {B_Z0: TERRACE_Z, B_Z1: hall_zc()}


# ---------------------------------------------------------------------------------------------------- placement
def _facet(poly, k):
    """Facet k's start, unit tangent, outward unit normal and length."""
    n = len(poly)
    a, b = poly[k], poly[(k + 1) % n]
    ln = math.hypot(b[0] - a[0], b[1] - a[1])
    t = ((b[0] - a[0]) / ln, (b[1] - a[1]) / ln)
    sgn = 1 if LY.area(poly) >= 0 else -1
    return a, t, (sgn * t[1], -sgn * t[0]), ln


def facet_of(tower, door):
    glass = ST.inset(ST.envelope(tower, door[D_Z0]), D["glassIn"])
    n = len(glass)
    p = (door[D_X], door[D_Y])
    return min(range(n), key=lambda k: LY.seg_dist(p, glass[k], glass[(k + 1) % n]))


def window(tower, door):
    return {W_FACETS: [facet_of(tower, door) + 1], W_Z0: door[D_Z0], W_Z1: door[D_Z1] + HEAD_H}


def frame(tower, door):
    k = facet_of(tower, door)
    z0 = door[D_Z0]
    a, t, nrm, ln = _facet(ST.envelope(tower, z0), k)
    p = (door[D_X] + nrm[0] * D["glassIn"], door[D_Y] + nrm[1] * D["glassIn"])   # the row's point on the outline
    f = ((p[0] - a[0]) * t[0] + (p[1] - a[1]) * t[1]) / ln

    def tangent(z):
        return _facet(ST.envelope(tower, z), k)[1]

    def normal(z):
        return _facet(ST.envelope(tower, z), k)[2]

    def point(z, along, depth):
        s, tz, nz, lz = _facet(ST.envelope(tower, z), k)
        return (s[0] + tz[0] * (f * lz + along) - nz[0] * depth, s[1] + tz[1] * (f * lz + along) - nz[1] * depth, z)

    return dict(k=k, f=f, half=door[D_WIDTH] / 2, z0=z0, z1=door[D_Z1], top=door[D_Z1] + HEAD_H, point=point,
                tangent=tangent, normal=normal)


# A rebuilt mullion's depth (the rule's mullions' outer face to the glass's outer face) and the frame's (from that
# outer face to SET short of the glass's inner face).
MULLION_DEPTH = D["fin2D"] - D["set"]
FRAME_DEPTH = MULLION_DEPTH + D["glassT"] - D["set"]


def mullion_in():
    """The rule's mullions' centre line, in from the outline (its mullionIn): the rebuilt mullions' lines."""
    return D["glassIn"] + D["set"] - D["fin2D"] / 2


def frame_in():
    """The frame's centre, in from the outline (FRAME_DEPTH from the rule's mullions' outer face)."""
    return D["glassIn"] + D["set"] - D["fin2D"] + FRAME_DEPTH / 2


def jamb_along(fr):
    """A jamb's centre, studs along from the door's middle (its inner face on the opening's side)."""
    return fr["half"] + D["fin2W"] / 2


def frame_out(fr):
    """The frame's outer faces, studs along from the door's middle."""
    return fr["half"] + D["fin2W"]


def levels(tower, z0, z1):
    """z0, the facade sections' ends strictly between, z1: the spans the rule's lines run straight over."""
    return [z0] + sorted({e for s0, s1, _ in ST.facade_sections(tower) for e in (s0, s1) if z0 < e < z1}) + [z1]


# ---------------------------------------------------------------------------------------------------- rows
def _panes(rows, tower, fr, bands, kw):
    k, n = fr["k"], tower["sides"]
    out = []
    zs = levels(tower, fr["z0"], fr["top"])
    for za, zb in zip(zs, zs[1:]):
        lo, hi = ST.inset(ST.envelope(tower, za), D["glassIn"]), ST.inset(ST.envelope(tower, zb), D["glassIn"])
        inside = (sum(p[0] for p in lo) / n, sum(p[1] for p in lo) / n, za)
        clear = any(b[B_Z0] <= za and zb <= b[B_Z1] for b in bands)
        finish = D["clearFinish"] if clear else D["glassFinish"]
        for sgn, corner in ((-1, k), (1, (k + 1) % n)):
            ca, cb = (*lo[corner], za), (*hi[corner], zb)
            ja = fr["point"](za, sgn * frame_out(fr), D["glassIn"])
            jb = fr["point"](zb, sgn * frame_out(fr), D["glassIn"])
            for tri in ((ca, ja, jb), (ca, jb, cb)):
                out += TR.triangle(rows, *tri, D["glassT"], finish=finish, inside=inside, **kw)
    return out


def _frame_rows(rows, fr, jamb_kw, head_kw):
    depth = frame_in()
    up = (*fr["normal"](fr["z0"]), 0.0)
    jambs = [TR.member(rows, fr["point"](fr["z0"], sgn * jamb_along(fr), depth),
                       fr["point"](fr["top"], sgn * jamb_along(fr), depth), D["fin2W"], FRAME_DEPTH,
                       finish=D["edgeFinish"], up=up, **jamb_kw) for sgn in (-1, 1)]
    zh = fr["z1"] + HEAD_H / 2
    head = TR.member(rows, fr["point"](zh, -fr["half"], depth), fr["point"](zh, fr["half"], depth), HEAD_H,
                     FRAME_DEPTH, finish=D["edgeFinish"], up=(*fr["normal"](zh), 0.0), **head_kw)
    return jambs, [head]


def _mullions(rows, tower, fr, kw):
    k, n = fr["k"], tower["sides"]
    k1 = (k + 1) % n
    out = []
    for s0, s1, _ in ST.facade_sections(tower):
        za, zb = max(s0, fr["z0"]), min(s1, fr["top"])
        if zb - za < TR.MIN_LEG:
            continue
        raw_lo, raw_hi = ST.envelope(tower, s0), ST.envelope(tower, s1)
        nrm = _facet(raw_lo, k)[2]
        mlo, mhi = ST.inset(raw_lo, mullion_in()), ST.inset(raw_hi, mullion_in())
        up = (*nrm, 0.0)
        m = ST.mullions(_facet(raw_lo, k)[3])
        for q in range(1, m + 1):
            g = q / (m + 1)
            p0 = (*_lerp(mlo[k], mlo[k1], g), s0)
            p1 = (*_lerp(mhi[k], mhi[k1], g), s1)
            a, b = _on(p0, p1, za), _on(p0, p1, zb)
            if min(abs(_along(fr, a)), abs(_along(fr, b))) < frame_out(fr) + MIN_BAY:
                continue
            x = TR.unit(TR.sub(b, a))
            out_d = TR.scale(TR.unit(TR.sub(up, TR.scale(x, TR.dot(up, x)))), (D["fin2D"] - MULLION_DEPTH) / 2)
            out.append(TR.member(rows, TR.add(a, out_d), TR.add(b, out_d), D["fin2W"], MULLION_DEPTH,
                                 finish=D["edgeFinish"], up=up, **kw))
    return out


def _lerp(a, b, g):
    return (a[0] + (b[0] - a[0]) * g, a[1] + (b[1] - a[1]) * g)


def _on(p0, p1, z):
    """The point of the straight member p0-p1 at height z (the Luau's putMember)."""
    if z == p0[2]:
        return p0
    if z == p1[2]:
        return p1
    g = (z - p0[2]) / (p1[2] - p0[2])
    return tuple(p0[i] + (p1[i] - p0[i]) * g for i in range(3))


def _along(fr, p):
    """p's studs along the facet from the door's middle at p's height."""
    c, t = fr["point"](p[2], 0.0, 0.0), fr["tangent"](p[2])
    return (p[0] - c[0]) * t[0] + (p[1] - c[1]) * t[1]


def facet_box(rows, lo, hi, k, a0, a1, z_end, depth, **kw):
    """The rule's facetBox at along a0..a1 (studs from the facet's middle on lo): an upright box on facet k from its
    bottom on lo up the facet (toward hi) to height z_end, depth deep."""
    n = len(lo)
    k1 = (k + 1) % n
    x = TR.unit((lo[k1][0] - lo[k][0], lo[k1][1] - lo[k][1], 0.0))
    am = (a0 + a1) / 2
    b = TR.add((*_lerp(lo[k], lo[k1], 0.5), lo[k][2]), TR.scale(x, am))
    top = TR.add((*_lerp(hi[k], hi[k1], 0.5), hi[k][2]), TR.scale(x, am))
    yaw, pitch, roll = TR.angles(x, TR.sub(top, b))
    y = TR.axes(yaw, pitch, roll)[1]
    h = (z_end - b[2]) / y[2]
    c = TR.add(b, TR.scale(y, h / 2))
    return rows.box(c[0], c[1], c[2], a1 - a0, depth, h, yaw, pitch, roll, **kw)


def _line(tower, z, d):
    return [(*p, z) for p in ST.inset(ST.envelope(tower, z), d)]


def _floor(rows, tower, fr, meta, kw):
    """The floor line at z0 on the door's facet: the rule's slab edge either side of the frame to each jamb's middle,
    the upright sill between them, the spandrel whole (the rule's addFloorEdges on one facet)."""
    k, z, e = fr["k"], fr["z0"], D["edge"]
    slab_in = (D["glassIn"] + D["set"] - D["slabOut"]) / 2
    depth = D["glassIn"] + D["set"] + D["slabOut"]
    lo, hi = _line(tower, z - e, slab_in), _line(tower, z + e, slab_in)
    half_w = _facet(ST.inset(ST.envelope(tower, z), -D["slabOut"]), k)[3] / 2
    mid = (*_lerp(lo[k], lo[(k + 1) % len(lo)], 0.5), z - e)
    ac = -_along(fr, mid)              # the door's middle, studs along from the slab line's middle
    cut_l, cut_r = ac - jamb_along(fr), ac + jamb_along(fr)
    slab_kw = dict(kw, finish=D["slabFinish"], meta=meta[SLAB])
    slabs = [facet_box(rows, lo, hi, k, -half_w, cut_l, z + e, depth, **slab_kw),
             facet_box(rows, lo, hi, k, cut_r, half_w, z + e, depth, **slab_kw)]
    top = _line(tower, z, slab_in)    # the slab line at the sill's top: the terrace's and the hall's floor line
    sill = _sill(rows, lo, hi, top, k, cut_l, cut_r, z, depth, dict(kw, finish=D["slabFinish"], meta=meta[SILL]))
    zb, zt = z - e - D["spandrel"] + D["set"], z - e + D["set"]
    sp_in = D["glassIn"] - D["spandrelOut"] / 2
    slo, shi = _line(tower, zb, sp_in), _line(tower, zt, sp_in)
    half_s = _facet(ST.inset(ST.envelope(tower, z), D["glassIn"] - D["spandrelOut"]), k)[3] / 2
    spandrel = facet_box(rows, slo, shi, k, -half_s, half_s, zt, D["spandrelOut"], finish=D["spandrelFinish"],
                         meta=meta[SPANDREL], **kw)
    return slabs, [sill], [spandrel]


def _sill(rows, lo, hi, top, k, a0, a1, z, depth, kw):
    """The slab edge's lower half between a0 and a1 (along from the slab line's middle, as the slab edges' ends),
    upright, its top z, square to facet k of top (the slab line at z), so its plan stands on the facade's lines at z:
    its outer face the slab edge's (SLAB_OUT out of the envelope), reaching in past the slab edge's inner face to the
    hall floor's edge (FLOOR_IN in from the outline)."""
    e = D["edge"]
    k1 = (k + 1) % len(lo)
    x_lo = TR.unit((lo[k1][0] - lo[k][0], lo[k1][1] - lo[k][1], 0.0))
    a, t, nrm, _ = _facet([(p[0], p[1]) for p in top], k)
    x = (t[0], t[1], 0.0)
    extra = FLOOR_IN - (D["glassIn"] + D["set"])
    m_lo, m_hi = (*_lerp(lo[k], lo[k1], 0.5), z - e), (*_lerp(hi[k], hi[k1], 0.5), z + e)
    c = TR.add(TR.add(m_lo, TR.scale(TR.sub(m_hi, m_lo), 0.25)), TR.scale(x_lo, (a0 + a1) / 2))
    out = (c[0] - a[0]) * nrm[0] + (c[1] - a[1]) * nrm[1]    # c off the top line, square to it
    c = TR.add(c, TR.scale((nrm[0], nrm[1], 0.0), -out - extra / 2))
    yaw, pitch, roll = TR.angles(x, TR.UP)
    return rows.box(c[0], c[1], c[2], a1 - a0, depth + extra, e, yaw, pitch, roll, **kw)


def _check_floor_lines(tower, fr, bands):
    """Only the floor line at z0 may meet the window, and no lit floor (the rows rebuild that line alone)."""
    w = [{W_Z0: fr["z0"], W_Z1: fr["top"]}]
    for j, z in ST.floor_lines(tower):
        lo, hi = ST.floor_extent(z)
        if z != fr["z0"] and lo < fr["top"] and hi > fr["z0"] and not any(b[B_Z0] < z < b[B_Z1] for b in bands):
            raise ValueError(f"seoul_towers_terrace_face: {tower['key']}'s door window meets the floor line at {z}")
        if ST.is_lit(tower, j, z, bands) and ST.lit_band(z)[0] < w[0][W_Z1] and ST.lit_band(z)[1] > w[0][W_Z0]:
            raise ValueError(f"seoul_towers_terrace_face: {tower['key']}'s door window meets lit floor {j}")
    if not any(z == fr["z0"] for _, z in ST.floor_lines(tower)):
        raise ValueError(f"seoul_towers_terrace_face: {tower['key']}'s door sill {fr['z0']} is on no floor line")


def build(rows, ids, tower, door, bands):
    fr = frame(tower, door)
    _check_floor_lines(tower, fr, bands)
    model = rows.model(M_FACE, tower["model"], SR.STREAM_DEFAULT, attrs={
        ST.ATTR_SOURCE: tower["sourceId"], ST.ATTR_GROUP: ST.GROUP, ST.ATTR_COMPONENT: COMPONENT,
        ST.ATTR_PLACEMENT: tower["key"]})
    meta = {r: rows.meta(ids.next(ROLE[r]), ST.GROUP, ROLE[r], tower["key"]) for r in ROLE}
    kw = dict(model=model)
    out = {PANE: _panes(rows, tower, fr, bands, dict(kw, meta=meta[PANE]))}
    out[JAMB], out[HEAD] = _frame_rows(rows, fr, dict(kw, meta=meta[JAMB]), dict(kw, meta=meta[HEAD]))
    out[MULLION] = _mullions(rows, tower, fr, dict(kw, meta=meta[MULLION]))
    out[SLAB], out[SILL], out[SPANDREL] = _floor(rows, tower, fr, meta, kw)
    return model, out


# ---------------------------------------------------------------------------------------------------- the module
def doors_of(ctx, towers):
    """{towerKey: door row} from door_source(), and the reason when there is none."""
    fn, why = door_source()
    if fn is None:
        return None, why
    return {t["key"]: fn(ctx, t) for t in towers}, ""


def add(ctx, rows, towers, doors=None):
    design = [t for t in towers if t["source"] == TL.DESIGN]
    if not design:
        return {}
    band = clear_band()
    bands = {t["key"]: [band] for t in design}
    if doors is None:
        doors, why = doors_of(ctx, design)
        if doors is None:
            print(NOTE_NO_DOOR % why)
            return {ST.CLEAR_BANDS: bands}
    ids = TR.HouseIds()
    windows = {}
    for t in design:
        build(rows, ids, t, doors[t["key"]], bands[t["key"]])
        windows[t["key"]] = [window(t, doors[t["key"]])]
    return {ST.CLEAR_BANDS: bands, ST.FACADE_WINDOWS: windows}


def checks(ctx, tables):
    import seoul_towers_terrace_face_checks as FC   # lazily: it imports this module at its top level
    return FC.checks(ctx, tables)
