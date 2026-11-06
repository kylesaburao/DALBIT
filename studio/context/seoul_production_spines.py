#!/usr/bin/env python3
"""The roof's three spines over the rig (brief 42, answers 120, 123, 127, 137 and 139; the contract
docs/detail-notes/seoul/production.md "Spines"): where each radial truss ends (its seat, a bronze shoe on a tower's
drum-side face), the trusses trimmed to their seats, the spine lines the rings hang from, and the ring hangers. Pure
Python 3 on the Rig table's row shapes (seoul_production_rig's adapter) and plain callables; the loaders at the end
reach the roof (seoul_roof, b1's) and the towers' lofts (seoul_towers_loft, s4's) when their files are here. Nothing
here imports or calls the towers' roof seat (seoul_towers_roof_seat), whose face band reads seoul_production's
rig_envelopes, which reads this file's seats.

API (plan studs, z above the street; a truss row {Azimuth, Chords, Verticals, Diagonals} of beams {Id, A, B, W, H})
    SEAT_ROOF, SEAT_BEAM, SEAT_OUTLINE, SEAT_END   where a seat came from: the roof's spring, or (PROVISIONAL) an
                                        exposed beam's drum-facing face, the tower's loft outline or the truss's own
                                        outer face
    axis(truss, centre) -> Axis: the truss's plan axis from its inner end (nearer centre, the rings' centre) outward
    seat_along(truss, centre, point) -> (s, lateral): a point's distance out along the axis and off it, in plan
    outline_seat(truss, centre, outline_at, heights) -> s or None: the first place out along the axis where the truss's
        section (its envelope's half width each side of the axis) meets a polygon of outline_at(z) at any z of heights;
        None when none is met within the truss's length
    reach(truss, centre) -> how far the truss's outer face (its envelope's: the end vertical's half width) stands past
        its chords' outer end, along the axis
    outer_face(truss, centre) -> the outer face's distance out along the axis (length + reach)
    trim(truss, centre, s) -> truss row: every member re-panelled along the axis so the outer face lies s out from the
        inner end (each point's distance out scaled by (s - reach) / length, its offset and z kept), every id kept
    level_spine(truss, centre, source, seat) -> spine: a level truss (trimmed to seat) as its spine (SPINE_* keys)
    curve_spine(azimuth, points, section, source) -> spine: a curve (from its seat inward) as a spine, hung from it
    depth(truss) -> (underside, top, lower chord's centre z, mid z, half width): its envelope's
    ring_hangers(rings, spines, archive, production_role, house_id) -> [beam]: the ring hangers (below)
    inside(point, poly) -> whether a plan point lies strictly inside a polygon by more than FIT_TOL
    on_line(point, line) -> the 3-D distance from a point to a polyline
    roof() -> seoul_roof or None; has_curves() -> whether the roof is here and exposes its spine curves
    tower_outlines(ctx) -> outline_at(z) -> [polygon per tower]: each tower's loft outline at z as s4 builds it
        (seoul_towers_loft.loft with its own SOURCE, seoul_towers_facade.envelope), or None while the loft isn't here
    box_polygon(box) -> an envelope's plan outline
    beam_seat(truss, centre, beams) -> s or None: where the truss's section meets a kept beam's drum-facing face
    seats(ctx, trusses, centre, beams) -> [(s, seat point, source)]: each truss's seat (seats' docstring); s the
        seat's distance out along the axis, where trim puts the truss's outer face; only while the roof has no spine
        curves (they replace the trusses, answer 123)
    curves(ctx, trusses, centre) -> [spine] per truss from the roof's spine curves, or None while the roof has none

A spine is {Azimuth, Source, Seat (x, y, z), Line [(x, y, z), ...] its centre line from the seat inward, Hang [(x, y,
z), ...] the line hangers attach to, W, H (its section)}. A level truss's Line is its chords' mid height and its Hang
its lower chord's centre line, both from its outer end to its inner end; a roof curve's Hang is its soffit, under its Line by half its depth.

Ring hangers (answer 139: the rings hang from the spines at today's heights, on bronze hangers, all three rings): for
every ring and every spine, one hanger. Where the spine's Hang passes over the ring's band (plan radius InnerR..OuterR
from the ring's centre, within HANG_TOL) the hanger is plumb from the Hang point nearest the band's mid radius; where
it doesn't (a level truss ends at the production ring's outer edge, short of the inner rings) it rakes from the
Hang's inner end down to the band's mid radius under that end's bearing. Each ends `engage` below the ring's top (the
archive primary hanger's own reach into the production ring), section the archive hanger's. The production ring's
hangers keep the archive primary hangers' ids (each hanger the one whose top stands nearest its own top in plan: the
roof's spines meet at the crown, so only a hanger's place on the ring tells them apart); the rest are house ids.
A hanger under a sloped Hang (the user, brief 46 item 13: a sloped saddle part on each spine-hung hanger) stops short of
it by the slope over the hanger's half diagonal, so no corner of its flat top enters the soffit, and carries a Saddle: a
wedge in the hanger's finish, a square of that diagonal along the Hang's bearing, its flat underside on the hanger's top
and its sloped top on the soffit (saddle_id numbers them from 1 in ring then spine order).

The suite: python3 studio/context/tests/seoul_production_spines_test.py
"""
import importlib
import importlib.util
import math
import os
import sys
from collections import namedtuple

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seoul_production_rig as rig  # noqa: E402

# ---------------------------------------------------------------------------------------------------- names
SEAT_ROOF = "roof"          # the roof's spring for the truss (seoul_roof.roof_springs, role ROOF["RoleSpine"])
SEAT_OUTLINE = "outline"    # PROVISIONAL: where the truss meets a tower's loft outline (s4's loft as built)
SEAT_BEAM = "beam"          # PROVISIONAL: a kept collecting beam's drum-facing face (answer 142: SKY GATE's beam 002)
SEAT_END = "end"            # PROVISIONAL: the truss's own outer face, while none of the others is here

SPINE_AZIMUTH, SPINE_SOURCE, SPINE_SEAT, SPINE_LINE, SPINE_HANG, SPINE_W, SPINE_H = (
    "Azimuth", "Source", "Seat", "Line", "Hang", "W", "H")

# The roof's contract as this module reads it (seoul_roof.py, b1's roof, branch seoul-roof): one table, so a renamed
# field is one edit here.
ROOF = dict(
    Stem="seoul_roof",          # the module
    Springs="roof_springs",     # roof_springs(ctx) -> [spring]: three per tower
    RoleSpine="ROLE_SPINE",     # the module's constant naming a spine's spring (its value is the spring's Role)
    Curves="spine_curves",      # optional: spine_curves(ctx) -> [curve]: each spine's centre curve and section
    Role="role",                # a spring's role
    Point="point",              # a spring's seat point (x, y, z): where the spine lands in its bronze shoe
    Points="points",            # a curve's centre points (x, y, z), from its seat inward
    Section="section",          # a curve's section (w, h)
)
# The towers' lofts as this module reads them (s4's seoul_towers_loft, seoul_towers_facade and seoul_towers_values):
# one table, so a renamed field is one edit here. loft(ctx, key) with no source builds the tower's own SOURCE, as s4's
# tower_records does.
LOFT = dict(
    Stem="seoul_towers_loft",       # the module
    Loft="loft",                    # loft(ctx, key) -> (centre, rings): rings [(z, [(x, y), ...]), ...]
    Facade="seoul_towers_facade",   # the module whose envelope interpolates a loft's rings
    Envelope="envelope",            # envelope(record, z) -> [(x, y), ...]: the outline at z, CCW
    RecordKey="key",                # envelope's record: the tower's key
    RecordRings="rings",            # and its rings
    Values="seoul_towers_values",   # the module naming the towers
    Towers="TOWERS",                # its rows, one per tower
    KeyCol=0,                       # a row's tower key
)

# ---------------------------------------------------------------------------------------------------- tolerances
FIT_TOL = 1e-3     # studs: a point this far inside an outline still lies on it
HANGER_SADDLE, SADDLE_ID, SADDLE_SEAT, SADDLE_C, SADDLE_SIZE, SADDLE_ANGLES = (
    "Saddle", "Id", "Seat", "C", "Size", "Angles")
SADDLE_ID_FORMAT = "house.rigging.hanger_saddle.%03d"
SADDLE_SLOPE_MIN = 1e-6     # a Hang flatter than this takes no saddle (a level truss's chord)
SADDLE_SET = 0.01           # studs: a saddle's sloped top stands this under the soffit line: the built bays leave the line by
                            # about this much
HANG_TOL = 1e-3    # studs: a Hang point this far past a ring's band edge still lies over the band
CROSS_TOL = 1e-12  # a cross product this near zero: the axis runs along that facet

Axis = namedtuple("Axis", "inner out length")
TRUSS_KEYS = (rig.TRUSS_CHORDS, rig.TRUSS_VERTICALS, rig.TRUSS_DIAGONALS)


# ---------------------------------------------------------------------------------------------------- the axis
def _chord_ends(truss):
    return [(tuple(c["A"]), tuple(c["B"])) for c in truss[rig.TRUSS_CHORDS]]


def axis(truss, centre):
    """The truss's plan axis: its inner end (the first chord's end nearer centre), the unit plan vector outward and the
    chord's plan length."""
    a, b = _chord_ends(truss)[0]
    near, far = (a, b) if math.dist(a[:2], centre[:2]) <= math.dist(b[:2], centre[:2]) else (b, a)
    length = math.dist(near[:2], far[:2])
    out = ((far[0] - near[0]) / length, (far[1] - near[1]) / length)
    return Axis((near[0], near[1]), out, length)


def _along(ax, p):
    dx, dy = p[0] - ax.inner[0], p[1] - ax.inner[1]
    return dx * ax.out[0] + dy * ax.out[1], -dx * ax.out[1] + dy * ax.out[0]


def seat_along(truss, centre, point):
    """(s, lateral): point's distance out along the truss's axis from its inner end, and its plan distance off it."""
    s, off = _along(axis(truss, centre), point)
    return s, abs(off)


def depth(truss):
    """(underside, top, lower chord's centre z, mid z, half width) of a truss: its envelope's (chords and gussets)."""
    box = rig.truss_envelope(1, truss)
    zs = [p[2] for a, b in _chord_ends(truss) for p in (a, b)]
    return (box["C"][2] - box["S"][2] / 2, box["C"][2] + box["S"][2] / 2, min(zs), (min(zs) + max(zs)) / 2,
            box["S"][1] / 2)


def _ray_hit(origin, d, poly):
    """The smallest t >= 0 where origin + t d meets an edge of poly, or None."""
    best = None
    n = len(poly)
    for k in range(n):
        p, q = poly[k], poly[(k + 1) % n]
        ex, ey = q[0] - p[0], q[1] - p[1]
        den = d[0] * ey - d[1] * ex
        if abs(den) < CROSS_TOL:
            continue
        t = ((p[0] - origin[0]) * ey - (p[1] - origin[1]) * ex) / den
        u = ((p[0] - origin[0]) * d[1] - (p[1] - origin[1]) * d[0]) / den
        if t >= 0 and 0 <= u <= 1 and (best is None or t < best):
            best = t
    return best


def outline_seat(truss, centre, outline_at, heights):
    """The first s out along the axis where the truss's section meets an outline (module docstring), or None when
    none is met within its outer face."""
    ax = axis(truss, centre)
    half = depth(truss)[4]
    best = None
    for z in heights:
        for poly in outline_at(z):
            for side in (-half, 0.0, half):
                origin = (ax.inner[0] - side * ax.out[1], ax.inner[1] + side * ax.out[0])
                t = _ray_hit(origin, ax.out, poly)
                if t is not None and t <= ax.length + reach(truss, centre) and (best is None or t < best):
                    best = t
    return best


# ---------------------------------------------------------------------------------------------------- the trim
def _moved(ax, p, k):
    s, off = _along(ax, p)
    s *= k
    return (ax.inner[0] + s * ax.out[0] - off * ax.out[1], ax.inner[1] + s * ax.out[1] + off * ax.out[0], p[2])


def reach(truss, centre):
    """How far the truss's envelope stands past its chords' outer end along its axis."""
    ax = axis(truss, centre)
    box = rig.truss_envelope(1, truss)
    t = math.radians(box["Yaw"])
    ux, uy = math.cos(t), math.sin(t)
    c, sz = box["C"], box["S"]
    corners = [(c[0] + a * sz[0] / 2 * ux - b * sz[1] / 2 * uy, c[1] + a * sz[0] / 2 * uy + b * sz[1] / 2 * ux)
               for a in (-1, 1) for b in (-1, 1)]
    return max(_along(ax, q)[0] for q in corners) - ax.length


def outer_face(truss, centre):
    """The truss's outer face's distance out along its axis from its inner end."""
    return axis(truss, centre).length + reach(truss, centre)


def trim(truss, centre, s):
    """The truss re-panelled so its outer face lies s out from its inner end (module docstring); the row given is left
    as it was."""
    ax = axis(truss, centre)
    k = (s - reach(truss, centre)) / ax.length
    out = dict(truss)
    for key in TRUSS_KEYS:
        out[key] = [dict(m, A=_moved(ax, m["A"], k), B=_moved(ax, m["B"], k)) for m in truss[key]]
    return out


# ---------------------------------------------------------------------------------------------------- the spines
def level_spine(truss, centre, source, seat):
    """A level truss (trimmed to its seat) as its spine: Line at its chords' mid height, Hang its lower chord's centre
    line, both from its outer face inward; W its envelope's width, H its depth; Seat the seat point it was trimmed
    to."""
    ax = axis(truss, centre)
    under, top, low, mid, half = depth(truss)
    s = outer_face(truss, centre)
    outer = (ax.inner[0] + s * ax.out[0], ax.inner[1] + s * ax.out[1])
    return {SPINE_AZIMUTH: truss[SPINE_AZIMUTH], SPINE_SOURCE: source, SPINE_SEAT: tuple(seat),
            SPINE_LINE: [(outer[0], outer[1], mid), (ax.inner[0], ax.inner[1], mid)],
            SPINE_HANG: [(outer[0], outer[1], low), (ax.inner[0], ax.inner[1], low)],
            SPINE_W: 2 * half, SPINE_H: top - under}


def curve_spine(azimuth, points, section, source):
    """A curve from its seat inward as a spine, hung from its soffit (the curve less half its depth, seoul_roof_spines'
    hang_point)."""
    pts = [tuple(p) for p in points]
    soffit = [(p[0], p[1], p[2] - section[1] / 2) for p in pts]
    return {SPINE_AZIMUTH: azimuth, SPINE_SOURCE: source, SPINE_SEAT: pts[0], SPINE_LINE: pts, SPINE_HANG: soffit,
            SPINE_W: section[0], SPINE_H: section[1]}


# ---------------------------------------------------------------------------------------------------- the hangers
def _radius(p, c):
    return math.hypot(p[0] - c[0], p[1] - c[1])


def _over_band(hang, c, lo, hi):
    """The Hang point over the band lo..hi (plan radius about c) nearest its mid radius, or None."""
    want = (lo + hi) / 2
    best = None
    for a, b in zip(hang, hang[1:]):
        ra, rb = _radius(a, c), _radius(b, c)
        pts = [a, b]
        if (ra - want) * (rb - want) < 0:
            t0, t1 = 0.0, 1.0   # the radius runs monotonic along a radial segment: bisect for the mid radius
            for _ in range(60):
                tm = (t0 + t1) / 2
                pm = tuple(a[i] + (b[i] - a[i]) * tm for i in range(3))
                t0, t1 = (tm, t1) if (_radius(pm, c) - want) * (ra - want) > 0 else (t0, tm)
            pts.append(tuple(a[i] + (b[i] - a[i]) * t0 for i in range(3)))
        for p in pts:
            r = _radius(p, c)
            if lo - HANG_TOL <= r <= hi + HANG_TOL and (best is None or abs(r - want) < abs(_radius(best, c) - want)):
                best = p
    return best


def _hanger_ends(ring, spine, engage):
    c, lo, hi = ring["Centre"], ring["InnerR"], ring["OuterR"]
    foot = ring["ZMax"] - engage
    top = _over_band(spine[SPINE_HANG], c, lo, hi)
    if top is not None:
        return top, (top[0], top[1], foot)
    tip = spine[SPINE_HANG][-1]
    r = _radius(tip, c)
    mid = (lo + hi) / 2
    return tip, (c[0] + (tip[0] - c[0]) * mid / r, c[1] + (tip[1] - c[1]) * mid / r, foot)


def _nearest_archive(archive, tip):
    """The id of the archive hanger whose top end stands nearest tip in plan."""
    def gap(h):
        return math.dist(tip[:2], max((h["A"], h["B"]), key=lambda p: p[2])[:2])
    return min(archive, key=gap)["Id"]


def ring_hangers(rings, spines, archive, production_role, house_id):
    """Every ring's hangers, one per spine (module docstring). archive: the archive primary hanger rows (beams), which
    give the section, the reach into the ring and the production ring's ids; house_id: the house id format, numbered
    from 1 in ring then spine order."""
    production = next(r for r in rings if r["Role"] == production_role)
    first = archive[0]
    engage = production["ZMax"] - min(first["A"][2], first["B"][2])
    out, n, saddles = [], 0, 0
    for ring in rings:
        for spine in spines:
            a, b = _hanger_ends(ring, spine, engage)
            if ring is production:
                hid = _nearest_archive(archive, a)
            else:
                n += 1
                hid = house_id % n
            row = dict(Id=hid, A=a, B=b, W=first["W"], H=first["H"])
            saddle = _saddle(spine[SPINE_HANG], a, first["W"], saddles + 1)
            if saddle is not None:
                saddles += 1
                row[HANGER_SADDLE] = saddle
                row["A"] = (a[0], a[1], saddle[SADDLE_C][2] - saddle[SADDLE_SIZE][1] / 2)
            out.append(row)
    return out


def _slope_at(hang, point):
    """The Hang's segment nearest a plan point: (rise per plan stud uphill, the uphill plan unit direction)."""
    best, out = math.inf, (0.0, (1.0, 0.0))
    for a, b in zip(hang, hang[1:]):
        length = math.dist(a[:2], b[:2])
        if length <= 0.0:
            continue
        d = ((b[0] - a[0]) / length, (b[1] - a[1]) / length)
        t = max(0.0, min(length, (point[0] - a[0]) * d[0] + (point[1] - a[1]) * d[1]))
        gap = math.hypot(a[0] + d[0] * t - point[0], a[1] + d[1] * t - point[1])
        if gap < best:
            rise = (b[2] - a[2]) / length
            best, out = gap, (abs(rise), d if rise >= 0 else (-d[0], -d[1]))
    return out


def _saddle(hang, seat, width, number):
    """The saddle over a hanger whose top sits at `seat` on the Hang (module docstring), or None under a level Hang.
    Local +Z (the wedge's flat face) points down and local +Y downhill, so its upright face stands uphill."""
    from seoul_roof_ribs_layout import angles    # the row transform's angles from a part's local axes
    slope, up = _slope_at(hang, seat)
    if slope < SADDLE_SLOPE_MIN:
        return None
    side = width * math.sqrt(2.0)
    ey = (-up[0], -up[1], 0.0)
    ex = (-ey[1], ey[0], 0.0)
    return {SADDLE_ID: SADDLE_ID_FORMAT % number, SADDLE_SEAT: tuple(seat),
            SADDLE_C: (seat[0], seat[1], seat[2] - SADDLE_SET), SADDLE_SIZE: (side, slope * side, side),
            SADDLE_ANGLES: angles(ex, ey)}


# ---------------------------------------------------------------------------------------------------- geometry checks
def inside(point, poly):
    """Whether plan point lies inside poly by more than FIT_TOL (even-odd, then the edge distance)."""
    n, odd, edge = len(poly), False, math.inf
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        if (a[1] > point[1]) != (b[1] > point[1]):
            if point[0] < a[0] + (point[1] - a[1]) * (b[0] - a[0]) / (b[1] - a[1]):
                odd = not odd
        ex, ey = b[0] - a[0], b[1] - a[1]
        t = max(0.0, min(1.0, ((point[0] - a[0]) * ex + (point[1] - a[1]) * ey) / (ex * ex + ey * ey)))
        edge = min(edge, math.hypot(point[0] - a[0] - t * ex, point[1] - a[1] - t * ey))
    return odd and edge > FIT_TOL


def on_line(point, line):
    """The 3-D distance from point to the polyline line."""
    best = math.inf
    for a, b in zip(line, line[1:]):
        d = [b[i] - a[i] for i in range(3)]
        dd = sum(v * v for v in d)
        t = 0.0 if dd == 0 else max(0.0, min(1.0, sum((point[i] - a[i]) * d[i] for i in range(3)) / dd))
        best = min(best, math.dist(point, [a[i] + t * d[i] for i in range(3)]))
    return best


# ---------------------------------------------------------------------------------------------------- the loaders
def _sibling(name):
    """The module name, imported, or None while its file isn't here. An error inside a present module raises."""
    if importlib.util.find_spec(name) is None:
        return None
    return importlib.import_module(name)


def roof():
    """seoul_roof, or None while it isn't here (or has no roof_springs)."""
    mod = _sibling(ROOF["Stem"])
    return mod if mod is not None and hasattr(mod, ROOF["Springs"]) else None


def has_curves():
    """Whether the roof is here and exposes its spine curves (which replace the trusses, answer 123); calls nothing."""
    mod = roof()
    return mod is not None and hasattr(mod, ROOF["Curves"])


def tower_outlines(ctx):
    """outline_at(z) -> [polygon per tower, in seoul_towers_values.TOWERS order]: each tower's loft (its own SOURCE, as
    s4 builds it) interpolated at z, or None while the loft isn't here."""
    loft, facade, values = _sibling(LOFT["Stem"]), _sibling(LOFT["Facade"]), _sibling(LOFT["Values"])
    if loft is None or facade is None or values is None or not hasattr(loft, LOFT["Loft"]):
        return None
    records = [{LOFT["RecordKey"]: row[LOFT["KeyCol"]],
                LOFT["RecordRings"]: getattr(loft, LOFT["Loft"])(ctx, row[LOFT["KeyCol"]])[1]}
               for row in getattr(values, LOFT["Towers"])]
    envelope = getattr(facade, LOFT["Envelope"])
    return lambda z: [envelope(record, z) for record in records]


def _roof_seats(ctx, mod, trusses, centre):
    role = getattr(mod, ROOF["RoleSpine"])
    points = [tuple(s[ROOF["Point"]]) for s in getattr(mod, ROOF["Springs"])(ctx) if s[ROOF["Role"]] == role]
    out = []
    for truss in trusses:
        point = min(points, key=lambda p: seat_along(truss, centre, p)[1])
        out.append((seat_along(truss, centre, point)[0], point))
    return out


def box_polygon(box):
    """An envelope's plan outline (its 4 corners, CCW)."""
    t = math.radians(box["Yaw"])
    ux, uy = math.cos(t), math.sin(t)
    c, sz = box["C"], box["S"]
    return [(c[0] + a * sz[0] / 2 * ux - b * sz[1] / 2 * uy, c[1] + a * sz[0] / 2 * uy + b * sz[1] / 2 * ux)
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def beam_seat(truss, centre, beams):
    """The first s out along the axis where the truss's section meets the drum-facing face of a beam's envelope
    (rig.beam_envelope) whose z band holds the truss's mid height, within its outer face; or None."""
    mid = depth(truss)[3]
    boxes = [rig.beam_envelope(b) for b in beams]
    polys = [box_polygon(e) for e in boxes if abs(mid - e["C"][2]) <= e["S"][2] / 2]
    return outline_seat(truss, centre, lambda z: polys, (mid,)) if len(polys) > 0 else None


def _at(truss, centre, s, z):
    ax = axis(truss, centre)
    return (ax.inner[0] + s * ax.out[0], ax.inner[1] + s * ax.out[1], z)


def seats(ctx, trusses, centre, beams=()):
    """[(s, seat point, source)] per truss: the roof's spine springs when seoul_roof is here (SEAT_ROOF); else,
    PROVISIONAL, a truss whose section meets a kept collecting beam ends on its drum-facing face (SEAT_BEAM, answer
    142: SKY GATE's shoe sits on its exposed beam 002), else on a tower's loft outline over its depth (SEAT_OUTLINE, its
    underside, mid height and top) where the loft is here and it meets one, else at its own outer face (SEAT_END).
    beams: the Rig table's collecting beam rows."""
    mod = roof()
    if mod is not None:
        return [(s, point, SEAT_ROOF) for s, point in _roof_seats(ctx, mod, trusses, centre)]
    depths = [depth(t) for t in trusses]
    outlines = tower_outlines(ctx)
    out = []
    for truss, (under, top, _, mid, _) in zip(trusses, depths):
        s, source = beam_seat(truss, centre, beams), SEAT_BEAM
        if s is None and outlines is not None:
            s, source = outline_seat(truss, centre, outlines, (under, mid, top)), SEAT_OUTLINE
        if s is None:
            s, source = outer_face(truss, centre), SEAT_END
        out.append((s, _at(truss, centre, s, mid), source))
    return out


def curves(ctx, trusses, centre):
    """The roof's spine curves as spines, one per truss (the curve whose seat lies nearest the truss's axis), or None
    while the roof isn't here or exposes no curves."""
    mod = roof()
    if mod is None or not hasattr(mod, ROOF["Curves"]):
        return None
    found = getattr(mod, ROOF["Curves"])(ctx)
    out = []
    for truss in trusses:
        c = min(found, key=lambda c: seat_along(truss, centre, c[ROOF["Points"]][0])[1])
        out.append(curve_spine(truss[SPINE_AZIMUTH], c[ROOF["Points"]], c[ROOF["Section"]], SEAT_ROOF))
    return out
