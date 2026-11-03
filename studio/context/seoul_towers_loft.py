#!/usr/bin/env python3
"""The towers' lofts (brief 42, s4): each tower's rings and foundation raft, from the archive or from a parametric
design spec. seoul_towers reads it (tower_records, add_foundation, check_lofts, footprints); pure Python, no rows.
Placement only through ctx and the archive's centres; no world coordinates here. The suite:
python3 studio/context/tests/seoul_towers_loft_test.py.

API
    archive_rings(ctx, mass_id) -> [(z, [(x, y), ...]), ...]: the archive loft's rings in plan studs through ctx,
        each value rounded to FACADE_DIGITS (as the generated table holds them)
    archive_centre(rings) -> (x, y): the base ring's vertex mean, rounded (answer 39's spot)
    design_rings(ctx, record_base, spec) -> rings: the parametric loft of spec (DESIGN_SPECS' fields, below) about
        record_base's centre; record_base = {key, centre, rings (the archive's)}
    loft_rings(ctx, key, source=None) -> rings: SOURCE[key] (or source) dispatched: ARCHIVE or DESIGN
    reach(rings, centre) -> studs: the widest plan radius from centre of the shaft above the lobby band (the
        envelope at LOBBY_TOP and every ring above it: a radius along a straight member peaks at its ends)
    box_parts(ctx, obj) -> ((x, y, z), (sx, sy, sz), yaw): an archive box in plan studs
    foundation_box(ctx, key, rings, source=None) -> ((x, y), (sx, sy, sz), yaw): the raft's plan centre, size and yaw
    convex_ccw(poly) -> bool: every corner turns left by more than MIN_TURN (strict: the inset helpers intersect
        neighbouring facets, so no two may be parallel)
    ring_twists(rings) -> [degrees]: per section, the largest turn of any vertex about its ring's vertex mean
    vertex_mean(poly), area(poly)   a polygon's vertex mean and signed area (CCW positive)
    record_base(ctx, key), design_axes, base_halves, archive_taper, design_zs: design_rings' steps (below)
    principal_yaw(poly) -> degrees or None: the plan direction of a polygon's long axis (None when isotropic)
    monotone(points, h) -> value: the monotone cubic (Fritsch-Carlson) through control points (h, value)

The design spec (a dict per tower, data only; DESIGN_SPECS)
    sides             the vertex count of every ring
    shape             SUPERELLIPSE (exponent: 2 an ellipse, higher squarer; vertex k at angle 2 pi k / sides in
                      the plan axes, vertex 0 on +u) or CHAMFERED_RECT (chamfer: the share of a face's half side
                      each corner cuts; face_edges per broad face, chamfer_edges per chamfer, 4 * (face_edges +
                      chamfer_edges) = sides; vertex 0 at the +u face's -v end, CCW: +u face, its +v chamfer, +v
                      face and so on). A broad face's or chamfer's interior vertices bow out by CAMBER of its half
                      length (a parabola), so no two facets are parallel.
    axes              the plan axes' yaw: PRINCIPAL (default: the archive base's long axis as u; the archive raft's
                      yaw when the base is isotropic) or TO_ROOT (u from the archive centre toward ctx.root, the
                      stadium)
    width_scale       the base half-extents: width_scale times the archive base's half-extents along the axes
                      (half its extent along each axis)
    aspect            optional: the half-extents reset to long u / short v = aspect, their product (the plan's size)
                      kept
    ring_step         the target section height in studs (FROM_ARCHIVE: the archive's own mean section height); the
                      rings run z = 0 to the archive's top (heights kept) in equal steps that divide it
    width             the width profile: control points (h, scale) on h = z / top, or FROM_ARCHIVE (the archive
                      rings' linear scale over z: sqrt of each ring's area over the base's, so the archive's taper)
    faces             optional: {PU, MU, PV, MV: profile} per half-extent (+u, -u, +v, -v), each replacing the width
                      profile for that face, so one face hollows in elevation while another bulges
    twist             total degrees base to top, CCW positive seen from above; twist_profile the share of it at h
                      (default linear)
    notes (data the loft doesn't read; later crown steps): body_top_m, frame_foot_m, top_step, step_side
Vertex k is the same parameter point on every ring (a fixed angle or a fixed (segment, fraction)), so the facade's
stitching (THE FACADE RULE, seoul_towers_facade) stays regular, and every ring is a strictly convex CCW polygon: the
curves are in elevation only. Profiles interpolate by monotone cubic, so a hollow or a bulge never overshoots its
control points (Catmull-Rom would lift a hollow face's neighbours past full).

Decisions
- SOURCE is ARCHIVE for every tower: the committed plan is the archive's until s4 switches a tower (the generated
  rows stay byte-identical).
- DESIGN_SPECS are the user's iteration-2 shapes (answers 69, 81, 82, 83; s4's values): twice the archive's width,
  heights kept. GUST's long axis (PRINCIPAL) is the archive base's long axis: plan +y (yaw 90, north-south),
  across the arrival axis; NEEDLE's is plan y too (its base is 1.14 times longer north-south).
- The design raft keeps the archive raft's yaw and depth; its plan size is the design base's extent in the raft's
  frame plus, per raft axis, the archive raft's own margin over the archive base along that axis (derived).
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from seoul_towers_facade import envelope  # noqa: E402
from seoul_towers_values import FACADE_DIGITS, LOBBY_TOP, TOWERS  # noqa: E402

# ---------------------------------------------------------------------------------------------------- names
ARCHIVE, DESIGN = "archive", "design"                  # a tower's loft source
SUPERELLIPSE, CHAMFERED_RECT = "superellipse", "chamfered_rect"
PRINCIPAL, TO_ROOT = "principal", "to_root"            # the plan axes' yaw
FROM_ARCHIVE = "from_archive"                          # a profile or ring step taken from the archive's loft
PU, MU, PV, MV = "+u", "-u", "+v", "-v"                # the four half-extents' faces
FACES = (PU, MU, PV, MV)
PLAN_MINUS_X = "plan -x"                               # a side named by plan direction (the boulevard's, west)

# ---------------------------------------------------------------------------------------------------- decisions
CAMBER = 0.01          # a broad face's or chamfer's interior vertices bow out by this share of its half length: 1%
                       # reads flat, and keeps each corner's turn far above MIN_TURN after FACADE_DIGITS rounding
MIN_TURN = 1e-3        # radians: the least turn a ring's corner may make (the inset helpers divide by its sine)
ISOTROPIC = 0.01       # a base whose principal second moments differ by less than this share of their sum has no
                       # long axis (a regular polygon); its axes fall back to the archive raft's yaw
LINEAR = ((0.0, 0.0), (1.0, 1.0))   # the default twist profile: the share of the total twist at h
FULL = 1.0             # a profile's untouched scale
H_FOOT, H_TOP = 0.0, 1.0      # a profile's ends on h = z / top
HALF_TURN = 180.0      # degrees: an axis and its opposite are one axis


def _round(v):
    return round(v, FACADE_DIGITS)


def _row(key):
    for row in TOWERS:
        if row[0] == key:
            return row
    raise ValueError(f"seoul_towers_loft: {key} isn't one of seoul_towers_values.TOWERS")


# ---------------------------------------------------------------------------------------------------- the specs
SOURCE = dict(Needle=ARCHIVE, Gust=ARCHIVE, SkyGate=ARCHIVE)

# The user's shapes (s4's values from answers 69 and 81-83): twice the archive's width, heights kept.
WIDTH_SCALE = 2.0            # answer 69: about twice as wide on each axis
FOOT_FLARE = 1.15            # answer 83: SKY GATE's foot flares about 15%
FOOT_H = 0.1                 # answer 83: over the lowest tenth
SAIL_IN = 0.88               # answer 83: the face toward the stadium hollows about 12% at mid height
SAIL_H = 0.5                 # answer 83: the hollow's deepest at mid height, full again at the foot and crown
BULGE = 1.10                 # answer 83: the far face bulges about 10% in its upper third
BULGE_FROM, BULGE_H = 2 / 3, 5 / 6   # the bulge starts at the upper third's foot and peaks at its middle
DESIGN_SPECS = dict(
    Needle=dict(                       # answer 82: near round, 24 sides, on the archive's taper
        sides=24, shape=SUPERELLIPSE, exponent=2, axes=PRINCIPAL, width_scale=WIDTH_SCALE,
        ring_step=FROM_ARCHIVE, width=FROM_ARCHIVE, twist=0.0,
        body_top_m=800),               # the body ends at the 800 m sky floor's top; the glass point is a crown step
    Gust=dict(                         # answer 81: a chamfered box 1.3 times longer than wide, a quarter turn
        sides=32, shape=CHAMFERED_RECT, chamfer=0.15, face_edges=7, chamfer_edges=1, axes=PRINCIPAL,
        width_scale=WIDTH_SCALE, aspect=1.3, ring_step=FROM_ARCHIVE, width=FROM_ARCHIVE, twist=90.0,
        top_step=0.03, step_side=PLAN_MINUS_X),   # the stepped top: the boulevard half 3% taller (a crown step)
    SkyGate=dict(                      # answer 83: 24 vertices, no taper; the sail toward the stadium
        sides=24, shape=SUPERELLIPSE, exponent=2, axes=TO_ROOT, width_scale=WIDTH_SCALE,
        ring_step=FROM_ARCHIVE, width=((H_FOOT, FOOT_FLARE), (FOOT_H, FULL), (H_TOP, FULL)), twist=0.0,
        faces={
            PU: ((H_FOOT, FOOT_FLARE), (FOOT_H, FULL), (SAIL_H, SAIL_IN), (H_TOP, FULL)),
            MU: ((H_FOOT, FOOT_FLARE), (FOOT_H, FULL), (BULGE_FROM, FULL), (BULGE_H, BULGE), (H_TOP, FULL)),
        },
        frame_foot_m=700),             # the open frame (700 m to 800 m) is a crown step on the loft's top
)


# ---------------------------------------------------------------------------------------------------- plan helpers
def area(poly):
    n = len(poly)
    return sum(poly[k][0] * poly[(k + 1) % n][1] - poly[(k + 1) % n][0] * poly[k][1] for k in range(n)) / 2


def convex_ccw(poly):
    n = len(poly)
    for k in range(n):
        a, b, c = poly[k - 1], poly[k], poly[(k + 1) % n]
        e1, e2 = (b[0] - a[0], b[1] - a[1]), (c[0] - b[0], c[1] - b[1])
        l1, l2 = math.hypot(*e1), math.hypot(*e2)
        if l1 <= 0 or l2 <= 0 or (e1[0] * e2[1] - e1[1] * e2[0]) / (l1 * l2) <= math.sin(MIN_TURN):
            return False
    return area(poly) > 0


def principal_yaw(poly):
    """The polygon's long axis (its area's largest second moment about the centroid), plan degrees in (-90, 90]
    rounded to FACADE_DIGITS (an axis has no sign), or None."""
    n, a = len(poly), area(poly)
    cx = sum((p[0] + q[0]) * (p[0] * q[1] - q[0] * p[1]) for p, q in zip(poly, poly[1:] + poly[:1])) / (6 * a)
    cy = sum((p[1] + q[1]) * (p[0] * q[1] - q[0] * p[1]) for p, q in zip(poly, poly[1:] + poly[:1])) / (6 * a)
    sxx = syy = sxy = 0.0
    for k in range(n):
        (x0, y0), (x1, y1) = (poly[k][0] - cx, poly[k][1] - cy), (poly[(k + 1) % n][0] - cx, poly[(k + 1) % n][1] - cy)
        c = x0 * y1 - x1 * y0
        sxx += c * (x0 * x0 + x0 * x1 + x1 * x1) / 12
        syy += c * (y0 * y0 + y0 * y1 + y1 * y1) / 12
        sxy += c * (x0 * y1 + 2 * x0 * y0 + 2 * x1 * y1 + x1 * y0) / 24
    if math.hypot(sxx - syy, 2 * sxy) < ISOTROPIC * (sxx + syy):
        return None
    yaw = _round(math.degrees(math.atan2(2 * sxy, sxx - syy) / 2))
    return yaw + HALF_TURN if yaw <= -HALF_TURN / 2 else yaw


def ring_twists(rings):
    out = []
    for (_, a), (_, b) in zip(rings, rings[1:]):
        ca, cb = vertex_mean(a), vertex_mean(b)
        turn = 0.0
        for p, q in zip(a, b):
            d = math.degrees(math.atan2(q[1] - cb[1], q[0] - cb[0]) - math.atan2(p[1] - ca[1], p[0] - ca[0]))
            turn = max(turn, abs((d + 180) % 360 - 180))
        out.append(turn)
    return out


def vertex_mean(poly):
    return (sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly))


def monotone(points, h):
    """The Fritsch-Carlson monotone cubic through points [(h, value)] (h rising) at h, held flat past either end."""
    xs, ys = [p[0] for p in points], [p[1] for p in points]
    if h <= xs[0]:
        return ys[0]
    if h >= xs[-1]:
        return ys[-1]
    n = len(xs)
    dx = [xs[i + 1] - xs[i] for i in range(n - 1)]
    sec = [(ys[i + 1] - ys[i]) / dx[i] for i in range(n - 1)]
    slope = [sec[0]] + [0.0] * (n - 2) + [sec[-1]]
    for i in range(1, n - 1):
        if sec[i - 1] * sec[i] > 0:
            w1, w2 = 2 * dx[i] + dx[i - 1], dx[i] + 2 * dx[i - 1]
            slope[i] = (w1 + w2) / (w1 / sec[i - 1] + w2 / sec[i])
    i = max(j for j in range(n - 1) if xs[j] <= h)
    t = (h - xs[i]) / dx[i]
    t2, t3 = t * t, t * t * t
    return ((2 * t3 - 3 * t2 + 1) * ys[i] + (t3 - 2 * t2 + t) * dx[i] * slope[i]
            + (-2 * t3 + 3 * t2) * ys[i + 1] + (t3 - t2) * dx[i] * slope[i + 1])


# ---------------------------------------------------------------------------------------------------- the archive
def archive_rings(ctx, mass_id):
    rings = []
    for ring in ctx.objects[mass_id]["geometry"]["rings_m"]:
        z = _round(ctx.z(ring[0][2]))
        pts = []
        for x, y, _ in ring:
            px, py = ctx.xy(x, y)
            pts.append((_round(px), _round(py)))
        rings.append((z, pts))
    return rings


def archive_centre(rings):
    base = rings[0][1]
    return (_round(sum(p[0] for p in base) / len(base)), _round(sum(p[1] for p in base) / len(base)))


def box_parts(ctx, obj):
    """(centre (x, y, z), size (sx, sy, sz), yaw) of an archive box in plan studs."""
    g = obj["geometry"]
    x, y = ctx.xy(g["center"][0], g["center"][1])
    sx, sy, sz = (ctx.studs(s) for s in g["size"])
    return (x, y, ctx.z(g["center"][2])), (sx, sy, sz), ctx.yaw(g["rotation_z_deg"])


# ---------------------------------------------------------------------------------------------------- the design loft
def _frame(yaw):
    r = math.radians(yaw)
    return (math.cos(r), math.sin(r)), (-math.sin(r), math.cos(r))


def _extent(poly, yaw, centre):
    """(u0, u1, v0, v1): the polygon's extent in the frame at yaw about centre."""
    d, n = _frame(yaw)
    us = [(p[0] - centre[0]) * d[0] + (p[1] - centre[1]) * d[1] for p in poly]
    vs = [(p[0] - centre[0]) * n[0] + (p[1] - centre[1]) * n[1] for p in poly]
    return min(us), max(us), min(vs), max(vs)


def design_axes(ctx, record_base, spec):
    """The plan axes' yaw (degrees) of a design spec."""
    key, centre, base = record_base["key"], record_base["centre"], record_base["rings"][0][1]
    if spec.get("axes", PRINCIPAL) == TO_ROOT:
        return math.degrees(math.atan2(ctx.root.y - centre[1], ctx.root.x - centre[0]))
    yaw = principal_yaw(base)
    if yaw is None:
        return box_parts(ctx, ctx.objects[_row(key)[5]])[2]
    return yaw


def base_halves(ctx, record_base, spec, yaw):
    """{face: half-extent} at the base before the profiles: width_scale times the archive base's halves along the
    axes, then reset to the spec's aspect (long u over short v, their product kept)."""
    u0, u1, v0, v1 = _extent(record_base["rings"][0][1], yaw, record_base["centre"])
    hu, hv = spec["width_scale"] * (u1 - u0) / 2, spec["width_scale"] * (v1 - v0) / 2
    if spec.get("aspect") is not None:
        g = math.sqrt(hu * hv)
        hu, hv = g * math.sqrt(spec["aspect"]), g / math.sqrt(spec["aspect"])
    return {PU: hu, MU: hu, PV: hv, MV: hv}


def archive_taper(record_base):
    """The archive loft's linear scale over h: (z / top, sqrt(area / base area)) per ring."""
    rings = record_base["rings"]
    a0, top = area(rings[0][1]), rings[-1][0]
    return tuple((z / top, math.sqrt(area(pts) / a0)) for z, pts in rings)


def design_zs(record_base, spec):
    rings = record_base["rings"]
    top = rings[-1][0]
    step = spec["ring_step"]
    if step == FROM_ARCHIVE:
        step = top / (len(rings) - 1)
    n = max(1, round(top / step))
    return [_round(top * i / n) for i in range(n)] + [top]


def _profiles(record_base, spec):
    width = spec["width"]
    if width == FROM_ARCHIVE:
        width = archive_taper(record_base)
    faces = spec.get("faces") or {}
    return {f: faces.get(f, width) for f in FACES}


def _bow(a, b, t, sag):
    """The point at t from a to b, moved 4 t (1 - t) sag to the right of a -> b (outward on a CCW outline)."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    ln = math.hypot(dx, dy)
    s = 4 * t * (1 - t) * sag
    return (a[0] + dx * t + dy / ln * s, a[1] + dy * t - dx / ln * s)


def _chamfer_corners(h, c):
    """The chamfered rectangle's eight corners, CCW from the +u face's -v end."""
    pu, mu, pv, mv = h[PU], h[MU], h[PV], h[MV]
    return [(pu, -(1 - c) * mv), (pu, (1 - c) * pv), ((1 - c) * pu, pv), (-(1 - c) * mu, pv),
            (-mu, (1 - c) * pv), (-mu, -(1 - c) * mv), (-(1 - c) * mu, -mv), ((1 - c) * pu, -mv)]


def chamfer_points(spec, h):
    corners = _chamfer_corners(h, spec["chamfer"])
    out = []
    for s in range(len(corners)):
        a, b = corners[s], corners[(s + 1) % len(corners)]
        edges = spec["face_edges"] if s % 2 == 0 else spec["chamfer_edges"]
        sag = CAMBER * math.hypot(b[0] - a[0], b[1] - a[1]) / 2
        out.extend(_bow(a, b, j / edges, sag) for j in range(edges))
    return out


def superellipse_points(spec, h):
    out = []
    e = spec["exponent"]
    for k in range(spec["sides"]):
        th = 2 * math.pi * k / spec["sides"]
        c, s = math.cos(th), math.sin(th)
        a = h[PU] if c >= 0 else h[MU]
        b = h[PV] if s >= 0 else h[MV]
        out.append((a * math.copysign(abs(c) ** (2 / e), c), b * math.copysign(abs(s) ** (2 / e), s)))
    return out


SHAPES = {SUPERELLIPSE: superellipse_points, CHAMFERED_RECT: chamfer_points}


def design_rings(ctx, record_base, spec):
    yaw = design_axes(ctx, record_base, spec)
    halves = base_halves(ctx, record_base, spec, yaw)
    profiles = _profiles(record_base, spec)
    twist = spec.get("twist_profile", LINEAR)
    cx, cy = record_base["centre"]
    zs = design_zs(record_base, spec)
    top = zs[-1]
    rings = []
    for z in zs:
        hz = z / top
        h = {f: halves[f] * monotone(profiles[f], hz) for f in FACES}
        local = SHAPES[spec["shape"]](spec, h)
        if len(local) != spec["sides"]:
            raise ValueError(f"seoul_towers_loft: {record_base['key']}'s spec gives {len(local)} vertices, "
                             f"not its {spec['sides']} sides")
        d, n = _frame(yaw + spec["twist"] * monotone(twist, hz))
        rings.append((z, [(_round(cx + u * d[0] + v * n[0]), _round(cy + u * d[1] + v * n[1])) for u, v in local]))
    return rings


# ---------------------------------------------------------------------------------------------------- dispatch
def record_base(ctx, key):
    rings = archive_rings(ctx, _row(key)[4])
    return dict(key=key, centre=archive_centre(rings), rings=rings)


def loft_rings(ctx, key, source=None):
    source = SOURCE[key] if source is None else source
    base = record_base(ctx, key)
    if source == ARCHIVE:
        return base["rings"]
    if source == DESIGN:
        return design_rings(ctx, base, DESIGN_SPECS[key])
    raise ValueError(f"seoul_towers_loft: {key}'s source {source} is neither {ARCHIVE} nor {DESIGN}")


def reach(rings, centre):
    shaft = [envelope(dict(key="", rings=rings), LOBBY_TOP)] + [pts for z, pts in rings if z > LOBBY_TOP]
    return max(math.hypot(p[0] - centre[0], p[1] - centre[1]) for pts in shaft for p in pts)


def foundation_box(ctx, key, rings, source=None):
    source = SOURCE[key] if source is None else source
    (x, y, _), (sx, sy, sz), yaw = box_parts(ctx, ctx.objects[_row(key)[5]])
    if source == ARCHIVE:
        return (x, y), (sx, sy, sz), yaw
    archive = record_base(ctx, key)["rings"][0][1]
    a = _extent(archive, yaw, (x, y))
    margin_u, margin_v = (sx - (a[1] - a[0])) / 2, (sy - (a[3] - a[2])) / 2
    u0, u1, v0, v1 = _extent(rings[0][1], yaw, (x, y))
    d, n = _frame(yaw)
    mu, mv = (u0 + u1) / 2, (v0 + v1) / 2
    return ((x + mu * d[0] + mv * n[0], y + mu * d[1] + mv * n[1]),
            (u1 - u0 + 2 * margin_u, v1 - v0 + 2 * margin_v, sz), yaw)
