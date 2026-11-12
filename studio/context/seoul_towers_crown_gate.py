#!/usr/bin/env python3
"""SKY GATE's crown (brief 42, s4; answers 71, 76, 83, 84, 94, 103): seoul_towers_crown.py's, loaded with runpy.

Everything is read off the loft's polygon at the crown's foot (700 m) in the crown's own frame: `along` the arrival
axis toward the boulevard (seoul_towers_crown.boulevard) and `across` square to it on the spec's frame_side, toward
the axis (the tower's inner side, answer 76; seoul_towers_loft.axis_side resolves both), s a point's offset across
from the polygon's vertex mean and t along. W is the polygon's width across.
From the boulevard the opening is a window through the crown, open along the axis, so the sky shows through it:
- the post: the polygon's cap within POST_SHARE W of its inner extreme (s_max), carried up from the foot (the body's
  outer edge carried up), glazed as the facade, its inner face too;
- the body: the far side, beyond the opening's far face, glazed as the facade, the far face glazed too. The far face is
  a plane through the axis's direction leaning back as it rises, so the opening is OPEN_FOOT W wide at the foot and
  OPEN_TOP W at the beam (the frame's far diagonal edge);
- the door (door()): the sky floor's lift hall stands in the body (the core moved by core_offset), so the far face has a
  door to the pod, DOOR_W (Plan CLEAR_PRIMARY) clear between its jambs and DOOR_H (Plan DOOR_H) from the pod's floor to
  its head, on the line out of the hall's mouth (CLEAR_PRIMARY / 2 out, square to the axis, so leaving the hall a
  walker turns straight through it into the pod). Its frame (two jambs and a head, the facade's mullion section,
  P:Fin) lies in the face's plane; the face's glass is split round it, every piece butting a member or the landing the
  sky floor lays through the opening (the frame's width less nothing: its jambs stand on the landing);
- the beam and the slanted top: over the beam (its underside BEAM_M, about 785 m) the whole polygon rises to a roof
  that slopes from a storey over the beam at the post (s_max) up to TOP_M (800 m) at the far side (s_min), glazed as the
  facade; under it, across the opening, a P:Charcoal soffit with warm P:Glow ribs along the axis at the facade's fin
  step (answer 103: the house's warm lit finish, steady, outside the show);
- the deck: the opening's floor, a P:Stone slab on the loft's top, and at each mouth a planted ledge (a P:Concrete
  planter a guard's height tall, a lawn top and shrubs: answer 71's planted ledge at the frame's foot);
- the pod (answer 84): its box on the deck between the ledges and the opening's sides, an aisle off each (pod(); the
  sky floors build it), looking out through the frame both ways;
- the show runs (answers 74, 103, 110), through seoul_towers_lines' Runs API: house.SkyGate.frame_edge.001 (ring)
  round the opening's mouth on the boulevard side and .002 round its stadium mouth, each LINE_OUT out along the axis;
  house.SkyGate.curve_line.001 (the post's outer line down the loft's surface to the lobby's top, then up the post)
  and house.SkyGate.curve_line.002 (the far face's foot down the loft's surface), at the lines' clearance off the
  facade (seoul_towers_lines.clear_offset on the vertex lines: every run on the loft clears it alike).

API (seoul_towers_crown re-exports pod, core_offset, door and body as sky_gate_pod, sky_gate_core_offset,
sky_gate_door and sky_gate_body)
    geometry(ctx, record) -> dict: the frame's figures (poly, centre, along, across, s_min, s_max, s_post, s_far0,
        s_far1, foot, deck, beam, low, top, slope (the far face's ds/dz))
    pod(ctx, record), core_offset(ctx, record), door(ctx, record), body(ctx, record, z): seoul_towers_crown's docstring
    glass_s(g, z, depth) -> s: the across value at height z of the plane depth studs in from the far face (square to it)
    sky_gate(ctx, w, runs, record) -> dict: builds the crown through the crown's writer and the tower's Runs
        (seoul_towers_lines); returns the figures the Crowns table records
"""
import math
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towers as ST  # noqa: E402
import seoul_towers_crown_band as CB  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_lift as LF  # noqa: E402
import seoul_towers_lines as LN  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

CROWN = runpy.run_path(str(HERE / "seoul_towers_crown.py"), run_name="notmain")
SG = runpy.run_path(str(HERE / "skygarden_plan.py"), run_name="notmain")   # the Sky Garden's guard height

# ---------------------------------------------------------------------------------------------------- names
FRAME_EDGE, CURVE_LINE = LN.FRAME_EDGE, LN.CURVE_LINE   # the show runs' roles (the brief's run ids)
C_DECK, C_SOFFIT, C_RIB = "crown_deck", "crown_soffit", "crown_rib"
C_LEDGE, C_LAWN, C_SHRUB = "crown_ledge", "crown_lawn", "crown_shrub"
C_DOOR = "crown_door"
P = ST.SR.FINISH_PALETTE
FIN_DECK, FIN_SOFFIT, FIN_PLANTER = ST.FIN_STONE, P + "Charcoal", ST.FIN_CONCRETE
FIN_LAWN, FIN_SHRUB = P + "Lawn", P + "Foliage"

# ---------------------------------------------------------------------------------------------------- sources
ROOF_T, GLASS_IN = CB.ROOF_T, CB.GLASS_IN
BAND_H = CROWN["BAND_H"]
CLEAR_AISLE, CLEAR_PRIMARY = LY.RP["CLEAR_AISLE"], LY.RP["CLEAR_PRIMARY"]
LEDGE_H = SG["GUARD_H"]                      # the planter stands a guard's height: the ledge's edge is its guard
LAWN = ST.DETAIL["lawn"]                     # junction and garden lawns: in from the edge, height
RIB_PITCH = ST.TIER["fin_step"]              # the ribs: the facade fins' step
RIB = (ST.TIER["fin_w"], ST.TIER["fin_d"])   # a rib's section (across, deep): the facade's fin
LINE_OUT, LINE_W = CROWN["LINE_OUT"], CROWN["LINE_W"]

# ---------------------------------------------------------------------------------------------------- decisions
BEAM_M = 785.0           # answer 84: the opening runs to a beam at about 785 m
TOP_M = 800.0            # answer 84: under a slanted top to 800 m (the brief's height for SKY GATE)
POST_SHARE = 0.08        # the post's width across, of W: slim, as the board's frame leg
OPEN_FOOT = 0.30         # the opening across at the foot, of W: room for the pod (answer 53's 43) and an aisle
                         # each side
OPEN_TOP = 0.45          # and at the beam: wider at the top, the far face stepping back (the board's frame)
LEDGE_D = 2 * CLEAR_AISLE   # the planted ledge's least depth from the mouth: a planter bed two aisles deep
SHRUBS = 3               # shrubs on each ledge, evenly across it
MOUTHS = (1, -1)         # the opening's mouths along the axis: the boulevard's (+1) then the stadium's (-1)
SHRUB = (2.0, 3.0)       # a shrub's side and height: low against the guard-tall planter
LOBBY_STRIP = CLEAR_PRIMARY + CLEAR_AISLE   # the hall's floor between the core and the opening's far face (the
                                            # analyst's trial check 8: at least 18, a primary route and an aisle)
DOOR_W, DOOR_H = CLEAR_PRIMARY, LY.DOOR_H   # the far face's door: a primary route wide, a door's height
DOOR_FRAME = (LY.FIN2_W, LY.FIN2_D)         # its jambs and head: the facade's mullion section (across, deep)
FLOOR_SET = ST.SET       # a floor stops the coplanar set inside the glass's inner face (the sky floors' FLOOR_IN)


def _unit(v):
    return LY.vunit(v)


# ---------------------------------------------------------------------------------------------------- the frame
def geometry(ctx, record):
    poly, centre = CROWN["foot_polygon"](ctx, record)
    along = CROWN["boulevard"](ctx, record["key"])
    across = CROWN["spec_side"](ctx, record["key"], CROWN["FRAME_SIDE"])
    ss = [(p[0] - centre[0]) * across[0] + (p[1] - centre[1]) * across[1] for p in poly]
    s_min, s_max = min(ss), max(ss)
    width = s_max - s_min
    foot = CROWN["crown_foot"](ctx, record)
    beam = ctx.z(BEAM_M)
    s_post = s_max - POST_SHARE * width
    s_far0, s_far1 = s_post - OPEN_FOOT * width, s_post - OPEN_TOP * width
    return dict(poly=poly, centre=centre, along=along, across=across, s_min=s_min, s_max=s_max, width=width,
                s_post=s_post, s_far0=s_far0, s_far1=s_far1, foot=foot, deck=foot + ROOF_T, beam=beam,
                low=beam + ST.FLOOR, top=ctx.z(TOP_M), slope=(s_far1 - s_far0) / (beam - foot))


def plan(g, s, t):
    c, a, x = g["centre"], g["along"], g["across"]
    return (c[0] + x[0] * s + a[0] * t, c[1] + x[1] * s + a[1] * t)


def s_of(g, p):
    return (p[0] - g["centre"][0]) * g["across"][0] + (p[1] - g["centre"][1]) * g["across"][1]


def t_span(g, s, poly=None):
    return CB.chord_span(g["poly"] if poly is None else poly, g["centre"], g["along"], g["across"], s)


def far_s(g, z):
    """The opening's far face across at height z."""
    return g["s_far0"] + g["slope"] * (z - g["foot"])


def _halfplane(g, s, keep_above):
    """LY.clip's (normal, c) keeping s >= value (keep_above) or s <= value."""
    x, c = g["across"], g["centre"]
    base = x[0] * c[0] + x[1] * c[1]
    if keep_above:
        return x, base + s
    return (-x[0], -x[1]), -(base + s)


def band_poly(g, s_lo, s_hi, poly=None):
    poly = g["poly"] if poly is None else poly
    out = LY.clip(poly, *_halfplane(g, s_lo, True))
    return LY.ccw(LY.clip(out, *_halfplane(g, s_hi, False))) if len(out) >= 3 else []


def far_cut(g):
    """The far face as a cut keeping the body (s <= far_s(z)), glazed."""
    x, c = g["across"], g["centre"]
    n = (x[0], x[1], -g["slope"])
    d = g["s_far0"] - g["slope"] * g["foot"] + x[0] * c[0] + x[1] * c[1]
    ln = TR.length(n)
    return (TR.scale(n, 1 / ln), d / ln, CB.GLAZED)


def slant_cut(g):
    """The slanted top as a cut keeping z <= low + (s_max - s) m, m rising to top at s_min: a roof."""
    x, c = g["across"], g["centre"]
    m = (g["top"] - g["low"]) / g["width"]
    n = (m * x[0], m * x[1], 1.0)
    d = g["low"] + m * g["s_max"] + m * (x[0] * c[0] + x[1] * c[1])
    ln = TR.length(n)
    return (TR.scale(n, 1 / ln), d / ln, CB.ROOF)


def roof_z(g, s):
    return g["low"] + (g["s_max"] - s) * (g["top"] - g["low"]) / g["width"]


# ---------------------------------------------------------------------------------------------------- the pod
def _ledge_cut(g, sign):
    """The t (times sign, toward that mouth) where the ledge at that mouth starts: LEDGE_D in from the mouth's
    nearest point across the opening's foot."""
    deck = band_poly(g, g["s_far0"], g["s_post"])
    reach = []
    for s in sorted({s_of(g, p) for p in deck} | {g["s_far0"], g["s_post"]}):
        span = t_span(g, s, deck)
        if span is not None:
            reach.append(span[1] if sign > 0 else -span[0])
    return min(reach) - LEDGE_D


def _pod_s(g):
    """The pod's sides across: an aisle off the far face's foot and off the post."""
    return g["s_far0"] + CLEAR_AISLE, g["s_post"] - CLEAR_AISLE


def pod(ctx, record):
    g = geometry(ctx, record)
    s0, s1 = _pod_s(g)
    t1, t0 = _ledge_cut(g, 1) - CLEAR_AISLE, -(_ledge_cut(g, -1) - CLEAR_AISLE)
    corners = LY.ccw([plan(g, s, t) for s, t in ((s0, t0), (s1, t0), (s1, t1), (s0, t1))])
    level = g["deck"] + ROOF_T
    xs, ys = [p[0] for p in corners], [p[1] for p in corners]
    return dict(key=record["key"], x0=min(xs), y0=min(ys), x1=max(xs), y1=max(ys), z0=g["deck"], level=level,
                z1=level + BAND_H, corners=corners, along=g["along"], across=g["across"],
                opening=band_poly(g, g["s_far0"], g["s_post"]))


def core_offset(ctx, record):
    g = geometry(ctx, record)
    p = pod(ctx, record)
    lay = LF.lift_layout(ctx, record, centre=record["centre"])   # from the tower's own centre: no offset read back
    rect = LF.local_rect(lay, lay["ub"], lay["um"], lay["vb0"], lay["vb1"])
    core_s = max(s_of(g, (x, y)) for x in (rect[0], rect[2]) for y in (rect[1], rect[3]))
    have = far_s(g, p["z1"]) - GLASS_IN - core_s
    need = max(0.0, LOBBY_STRIP - have)
    away = (-g["across"][0], -g["across"][1])
    return dict(x=away[0] * need, y=away[1] * need, studs=need, need=LOBBY_STRIP, have=have)


def glass_s(g, z, depth):
    return far_s(g, z) - depth * math.sqrt(1 + g["slope"] ** 2)


def body(ctx, record, z):
    g = geometry(ctx, record)
    depth = GLASS_IN + CB.GLASS_T + FLOOR_SET
    return LY.ccw(LY.clip(LY.inset(g["poly"], depth), *_halfplane(g, glass_s(g, z, depth), False)))


def door(ctx, record):
    g = geometry(ctx, record)
    p = pod(ctx, record)
    lay = LF.lift_layout(ctx, record)
    out = (lay["x"](lay["um"] + CLEAR_PRIMARY / 2), lay["cy"] + (lay["v0"] + lay["v1"]) / 2)   # out of the hall's mouth
    t = (out[0] - g["centre"][0]) * g["along"][0] + (out[1] - g["centre"][1]) * g["along"][1]
    half = DOOR_W / 2 + DOOR_FRAME[0]                  # the frame's half width: the landing's
    span = t_span(g, _pod_s(g)[0])
    if span is None or not span[0] < t - half < t + half < span[1]:
        raise ValueError("seoul_towers_crown_gate: the far face's door (t %.2f) misses the pod's near side %s"
                         % (t, span))
    s_floor = glass_s(g, p["level"], GLASS_IN + CB.GLASS_T + FLOOR_SET)
    s_pod = _pod_s(g)[0]
    landing = LY.ccw([plan(g, s, tt) for s, tt in ((s_floor, t - half), (s_pod, t - half), (s_pod, t + half),
                                                   (s_floor, t + half))])
    return dict(t=t, width=DOOR_W, frame=DOOR_FRAME[0], sill=p["level"], head=p["level"] + DOOR_H,
                centre=plan(g, glass_s(g, p["level"], GLASS_IN + CB.GLASS_T / 2), t), sFloor=s_floor, sPod=s_pod,
                landing=landing, along=g["along"], across=g["across"], origin=g["centre"])


def far_glass(w, g, d, face, inside, finish):
    """The far face's glass (face: the glass's outer face, a planar convex 3D polygon) split round the door d, and the
    door's frame: the glass above the head, beside the frame under the head's top, and under the landing; two jambs
    from the landing's top to the head and the head over both, centred on the glass, each piece butting the next."""
    n = far_cut(g)[0]                                  # the face's outward normal
    h = (g["along"][0], g["along"][1], 0.0)            # along the face, level
    u = TR.unit(TR.cross(n, h), "far face")            # up the face
    if u[2] < 0:
        u = TR.scale(u, -1)
    o = (*plan(g, glass_s(g, d["sill"], GLASS_IN), d["t"]), d["sill"])   # the door's sill on the glass's outer face
    hc, ws = TR.dot(h, o), TR.dot(u, o)
    fw, fd = DOOR_FRAME
    h0, h1 = hc - d["width"] / 2 - fw, hc + d["width"] / 2 + fw
    w_deck = ws - (ROOF_T + max(0.0, -n[2]) * CB.GLASS_T) / u[2]   # the landing's underside: the glass under it
    w_head = ws + DOOR_H / u[2]
    w_top = w_head + fw
    neg = (TR.scale(h, -1), TR.scale(u, -1))
    pieces = [CB.clip3(face, neg[1], -w_top),
              CB.clip3(CB.clip3(face, u, w_top), h, h0),
              CB.clip3(CB.clip3(face, u, w_top), neg[0], -h1),
              CB.clip3(CB.clip3(CB.clip3(face, u, w_deck), neg[0], -h0), h, h1)]
    count = sum(CB.glass_face(w, q, inside, finish) for q in pieces if len(q) >= 3)
    mid = TR.scale(n, -CB.GLASS_T / 2)                 # the glass's middle plane off its outer face

    def at(hh, ww):
        return TR.add(TR.add(TR.add(o, TR.scale(h, hh - hc)), TR.scale(u, ww - ws)), mid)

    w_foot = ws + (fd + CB.GLASS_T) / 2 * abs(n[2]) / u[2]   # a jamb's foot: its lowest edge on the landing's top
    for hh in (h0 + fw / 2, h1 - fw / 2):
        count += _door_member(w, at(hh, w_foot), at(hh, w_head), fw, fd, n)
    count += _door_member(w, at(h0, w_head + fw / 2), at(h1, w_head + fw / 2), fw, fd, n)
    return count


def _door_member(w, a, b, fw, fd, n):
    model, meta = w.put(C_DOOR, 1)
    TR.member(w.rows, a, b, fw, fd, finish=CB.FIN_FIN, meta=meta, flags=CB.STRUCT, model=model, up=n)
    return 1


# ---------------------------------------------------------------------------------------------------- building
def sky_gate(ctx, w, runs, record):
    g = geometry(ctx, record)
    count = CB.slab_ring(w, g["poly"], g["foot"])
    post = band_poly(g, g["s_post"], g["s_max"] + 1)
    body = band_poly(g, g["s_min"] - 1, g["s_far0"])
    count += CB.band(w, CB.Solid(post, g["foot"], g["beam"]), top=CB.BARE, on_ring=True)
    d = door(ctx, record)
    count += CB.band(w, CB.Solid(body, g["foot"], g["beam"], [far_cut(g)]), top=CB.BARE, on_ring=True,
                     cut_glass=lambda w_, _i, face, inside, fin: far_glass(w_, g, d, face, inside, fin))
    count += CB.band(w, CB.Solid(g["poly"], g["beam"], g["top"], [slant_cut(g)]), top=CB.BARE)
    count += soffit(w, g)
    deck = band_poly(g, g["s_far0"], g["s_post"])
    count += CB.plate(w, deck, g["foot"], g["deck"], C_DECK, FIN_DECK)
    count += sum(ledge(w, g, deck, sign) for sign in (1, -1))
    lines = sum(frame_edge(runs, g, sign) for sign in MOUTHS) + curve_lines(runs, record, g)
    p = pod(ctx, record)
    return dict(beam=g["beam"], low=g["low"], top=g["top"], width=g["width"],
                opening=dict(post=g["s_post"], far0=g["s_far0"], far1=g["s_far1"]),
                pod=dict(x0=p["x0"], y0=p["y0"], x1=p["x1"], y1=p["y1"], z0=p["z0"], level=p["level"], z1=p["z1"]),
                coreOffset=core_offset(ctx, record),
                door=dict(t=d["t"], width=d["width"], frame=d["frame"], sill=d["sill"], head=d["head"]),
                lineSamples=lines, builtParts=count)


def soffit(w, g):
    """The beam's underside across the opening (P:Charcoal, ROOF_T) and its warm ribs along the axis."""
    region = band_poly(g, g["s_far1"], g["s_post"])
    count = CB.plate(w, region, g["beam"] - ROOF_T, g["beam"], C_SOFFIT, FIN_SOFFIT)
    width = g["s_post"] - g["s_far1"]
    n = max(1, math.floor(width / RIB_PITCH))
    for i in range(n):
        s = g["s_far1"] + width * (i + 0.5) / n
        span = t_span(g, s)
        if span is None:
            continue
        a, b = plan(g, s, span[0] + GLASS_IN), plan(g, s, span[1] - GLASS_IN)
        z = g["beam"] - ROOF_T - RIB[1] / 2
        model, meta = w.put(C_RIB, 1)
        TR.member(w.rows, (*a, z), (*b, z), RIB[0], RIB[1], finish=ST.FIN_GLOW, meta=meta, flags=CROWN["LIT"],
                  model=model, up=TR.UP)
        count += 1
    return count


def ledge(w, g, deck, sign):
    """A planted ledge at one mouth (sign +1 the boulevard's): the deck beyond LEDGE_D in, a planter LEDGE_H tall, a
    lawn top LAWN in from its edge, SHRUBS shrubs across it."""
    cut = _ledge_cut(g, sign)
    a = g["along"]
    nrm = (a[0] * sign, a[1] * sign)
    region = LY.ccw(LY.clip(deck, nrm, nrm[0] * g["centre"][0] + nrm[1] * g["centre"][1] + cut))
    if len(region) < 3:
        print("WARN seoul_towers_crown_gate: the ledge at mouth %d has no room on the deck; none built" % sign)
        return 0
    top = g["deck"] + LEDGE_H
    count = CB.plate(w, region, g["deck"], top - LAWN["h"], C_LEDGE, FIN_PLANTER)
    lawn = LY.ccw(LY.inset(region, LAWN["inset"]))
    count += CB.plate(w, lawn, top - LAWN["h"], top, C_LAWN, FIN_LAWN)
    lo, hi = g["s_far0"], g["s_post"]
    for i in range(SHRUBS):
        s = lo + (hi - lo) * (i + 0.5) / SHRUBS
        span = t_span(g, s, lawn)
        if span is None:
            continue
        t = (span[0] + span[1]) / 2
        p = plan(g, s, t)
        model, meta = w.put(C_SHRUB, 1)
        w.rows.box(p[0], p[1], top + SHRUB[1] / 2, SHRUB[0], SHRUB[0], SHRUB[1], finish=FIN_SHRUB, meta=meta,
                   flags=ST.SR.FLAG_DECOR + ST.SR.FLAG_STRUCTURAL, model=model)
        count += 1
    return count


# ---------------------------------------------------------------------------------------------------- the show runs
def _mouth(g, s, z, sign):
    """A mouth's point at across s and height z, LINE_OUT out along the axis (sign +1 the boulevard's mouth, -1 the
    stadium's)."""
    span = t_span(g, s)
    t = span[1] + LINE_OUT if sign > 0 else span[0] - LINE_OUT
    return (*plan(g, s, t), z)


def _between(g, lo, hi, sign):
    """The across values of the polygon's vertices strictly between lo and hi on that mouth's side, rising."""
    return sorted(s for s in {s_of(g, p) for p in g["poly"]
                              if sign * ((p[0] - g["centre"][0]) * g["along"][0]
                                         + (p[1] - g["centre"][1]) * g["along"][1]) > 0} if lo < s < hi)


def frame_edge(runs, g, sign):
    """house.SkyGate.frame_edge.NNN (ring) round one mouth (MOUTHS: .001 the boulevard's, .002 the stadium's): up the
    post's inner edge, along the soffit's mouth to the far face, down the far face's mouth, back along the deck's mouth;
    every corner on the mouth LINE_OUT out along the axis, the strips facing out of it. Returns its samples."""
    up = (g["along"][0] * sign, g["along"][1] * sign, 0.0)
    z_open = g["beam"] - ROOF_T
    s_top = far_s(g, z_open)
    pts = [_mouth(g, g["s_post"], g["deck"], sign), _mouth(g, g["s_post"], z_open, sign)]
    pts += [_mouth(g, s, z_open, sign) for s in reversed(_between(g, s_top, g["s_post"], sign))]
    pts.append(_mouth(g, s_top, z_open, sign))
    for s in _between(g, s_top, g["s_far0"], sign):
        pts.append(_mouth(g, s, g["foot"] + (s - g["s_far0"]) / g["slope"], sign))
    pts.append(_mouth(g, g["s_far0"], g["deck"], sign))
    pts += [_mouth(g, s, g["deck"], sign) for s in _between(g, g["s_far0"], g["s_post"], sign)]
    runs.ring(FRAME_EDGE, CROWN["nodes"](pts, [up] * len(pts)), LINE_W)
    return runs.domains[-1]["sampleCount"]


def _vertex_line(record, k, z0, z1):
    """Loft vertex k's line from z0 up to z1 through every ring between, as Runs API nodes on the loft: each the vertex
    with its corner's outward bisector (seoul_towers_lines.lift puts them off the surface)."""
    zs = [z0] + [z for z, _ in record["rings"] if z0 < z < z1] + [z1]
    out = []
    for z in zs:
        poly = LY.ccw(ST.envelope(record, z))
        n0, n1 = CB.outward(poly, k - 1), CB.outward(poly, k)
        b = _unit((n0[0] + n1[0], n0[1] + n1[1]))
        out.append(((poly[k][0], poly[k][1], z), (b[0], b[1], 0.0)))
    return out


def _nearest_vertex(poly, p):
    return min(range(len(poly)), key=lambda k: LY.vlen(LY.vsub(poly[k], p)))


def curve_lines(runs, record, g):
    """house.SkyGate.curve_line.001: the post's outer vertex line from the lobby's top up the loft and the post to the
    roof; .002: the loft's vertex line nearest the far face's foot on the boulevard's mouth, from the lobby's top to
    the foot. Both from the bottom up, at one offset: the least that clears the facade by the lines' LINE_CLEAR
    (seoul_towers_lines.clear_offset on both loft legs). Returns their samples."""
    k_post = max(range(len(g["poly"])), key=lambda k: s_of(g, g["poly"][k]))
    span = t_span(g, g["s_far0"])
    k_far = _nearest_vertex(g["poly"], plan(g, g["s_far0"], span[1]))
    legs = [(k, _vertex_line(record, k, ST.LOBBY_TOP, g["foot"]))
            for k in (k_post, k_far)]
    off = LN.clear_offset(record, [leg for _, leg in legs], LINE_W)
    count = 0
    for k, leg in legs:
        z_end = roof_z(g, s_of(g, g["poly"][k])) if k == k_post else g["foot"]
        if z_end > g["foot"]:
            prism = dict(record, rings=[(g["foot"], g["poly"]), (z_end, g["poly"])])
            leg = leg + _vertex_line(prism, k, g["foot"], z_end)[1:]
        lifted = LN.lift(leg, off)
        runs.path(CURVE_LINE, CROWN["nodes"]([p for p, _ in lifted], [n for _, n in lifted]), LINE_W)
        count += runs.domains[-1]["sampleCount"]
    return count
