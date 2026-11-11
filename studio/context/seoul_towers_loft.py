#!/usr/bin/env python3
"""The towers' lofts (brief 42, s4): each tower's rings and foundation raft, from the archive or from a parametric
design spec. seoul_towers reads it (tower_records, add_foundation, check_lofts, footprints); pure Python, no rows.
Placement only through ctx, the archive's centres and s2's drum (seoul_towers_drum_line); no world coordinates here.
Each tower stands on its pad (PADS: the archive tower whose bearing it takes, answer 109), slid PAD_SLIDE round the drum
away from the arrival axis (answer 112); its shape is measured on its own archive base and bearing, then turned onto the
pad's bearing.
The suite: python3 studio/context/tests/seoul_towers_loft_test.py.

API
    archive_rings(ctx, mass_id) -> [(z, [(x, y), ...]), ...]: the archive loft's rings in plan studs through ctx,
        each value rounded to FACADE_DIGITS (as the generated table holds them)
    archive_centre(rings) -> (x, y): the base ring's vertex mean, rounded (answer 39's spot)
    PADS {key: pad key}: the archive tower whose bearing each design tower stands on (answer 109)
    archive_pad(ctx, key) -> (x, y): the archive centre of PADS[key], before answer 112's slide
    pad_slide(ctx, key) -> degrees: answer 112's turn about ctx.root, PAD_SLIDE studs of arc on the radius of the
        unslid placed centre (design_centre with the archive pad), so each front tower's centre moves PAD_SLIDE and
        the two turn by slightly different angles; the sign takes the pad away from the arrival axis (round the drum
        toward NEEDLE); 0 for a pad on the axis (NEEDLE)
    pad_centre(ctx, key) -> (x, y): archive_pad turned by pad_slide about ctx.root, rounded (the bearing a design
        tower is placed on; archive_pad itself when the slide is 0)
    pad_turn(ctx, record_base) -> degrees: the pad's bearing less the tower's own, the turn that carries the shape
        measured on the tower's own archive base onto its pad
    design_centre(ctx, record_base, spec) -> (x, y): answer 88's spot: on the pad centre's bearing from ctx.root, at the
        least distance where the base ring clears the drum's outer line (s2's 120-gon) by SET (bisection to
        PLACE_TOL), rounded to FACADE_DIGITS
    design_rings(ctx, record_base, spec, centre=None) -> rings: the parametric loft of spec (DESIGN_SPECS' fields,
        below) about centre (design_centre's when None); record_base = {key, centre (the archive's), rings (the
        archive's)}
    design_top(ctx, record_base, spec) -> z: the loft's top (top_m, top_share or the archive's), rounded to
        FACADE_DIGITS: also where the tower's crown stands (seoul_towers_crown.crown_foot reads it, so the loft ends at
        the crown's foot)
    profile_fn(record_base, profile, top) -> f(z): a width profile as a function of z
    loft(ctx, key, source=None) -> (centre, rings): SOURCE[key] (or source) dispatched: ARCHIVE (the archive's centre
        and rings) or DESIGN (the placed centre and the design loft about it)
    loft_rings(ctx, key, source=None) -> rings: loft's rings
    reach(rings, centre) -> studs: the widest plan radius from centre of the shaft above the lobby band (the
        envelope at LOBBY_TOP and every ring above it: a radius along a straight member peaks at its ends)
    box_parts(ctx, obj) -> ((x, y, z), (sx, sy, sz), yaw): an archive box in plan studs
    foundation_box(ctx, key, rings, source=None) -> ((x, y), (sx, sy, sz), yaw): the raft's plan centre, size and yaw:
        the archive's; a design loft's on its axes, the base's extent plus the archive raft's own margin on the three
        outer sides (-u, +v, -v), stopping at the base's drum-side line (+u) or SET short of the drum's outer line
        across it, whichever is nearer, the archive's depth
    kit_foundation_box(ctx, key, base, collar) -> the same for a kit tower (brief 60, seoul_towers_kit): on axes toward
        the root, the base's extent plus the archive raft's margin on the three outer sides, stopping on +u at the
        collar's line or SET short of the drum's outer line, whichever is nearer
    convex_ccw(poly) -> bool: every corner turns left by more than MIN_TURN (strict: the inset helpers intersect
        neighbouring facets, so no two may be parallel)
    ring_twists(rings) -> [degrees]: per section, the largest turn of any vertex about its ring's vertex mean
    vertex_mean(poly), area(poly)   a polygon's vertex mean and signed area (CCW positive)
    record_base(ctx, key) -> {key, centre, rings, pad_centre}: the tower's own archive centre and rings and its
        pad_centre (the slid pad)
    size_axes(ctx, record_base, spec) -> degrees: the plan axes on the tower's own archive spot, where base_halves and
        the raft's margins measure its own archive base and raft
    design_axes(ctx, record_base, spec) -> degrees: the placed axes, size_axes turned by pad_turn
    axis_side(ctx, key, side) -> (x, y): a unit plan direction named by side, from the arrival axis (dims.ARRIVAL
        through ctx.root) and the tower's pad (pad_centre; the slide keeps its side): ALONG_AXIS the arrival
        direction, AWAY_FROM_AXIS the perpendicular to the axis toward the pad's side, TOWARD_AXIS its opposite (a
        tower on the axis has neither: raises)
    base_halves, archive_taper, design_zs: design_rings' steps (below)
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
    axes              the plan axes' yaw on the tower's own spot: PRINCIPAL (default: the archive base's long axis as
                      u; the archive raft's yaw when the base is isotropic) or TO_ROOT (u from the archive centre
                      toward ctx.root, the stadium); placed, both turn by pad_turn onto the pad
    width_scale       the base half-extents: width_scale times the archive base's half-extents along the axes
                      (half its extent along each axis)
    foot              optional, instead of width_scale: the base's width in studs on both axes
    aspect            optional: the half-extents reset to u half / v half = aspect, their product (the plan's size)
                      kept (below 1 the long axis is v)
    top_m, top_share  optional: the loft's top at ctx.z(top_m), or top_share of the archive's top; else the
                      archive's top
    ring_step         the target section height in studs (FROM_ARCHIVE: the archive's own mean section height); the
                      rings run z = 0 to the top in equal steps that divide it
    width             the width profile: control points (h, scale) on h = z / top; FROM_ARCHIVE (the archive
                      rings' linear scale at the same z: sqrt of each ring's area over the base's, so the archive's
                      taper, cut lower on a shorter loft); or {kind: POWER_LAW, drop, power}: 1 - drop (z / top)^power
    faces             optional: {PU, MU, PV, MV: profile} per half-extent (+u, -u, +v, -v), each replacing the width
                      profile for that face, so one face hollows in elevation while another bulges
    twist             total degrees base to top, CCW positive seen from above; twist_profile the share of it at h
                      (default linear)
    notes (crown steps' data, which the loft doesn't read: seoul_towers_crown reads them, their sides resolved by
                      axis_side): step_line and step_tall (GUST's stepped top: the half on step_tall's side of a line
                      through the centre running along step_line); frame_side (SKY GATE's open frame, opening on
                      frame_side)
The crowns (seoul_towers_crown) stand on each design loft's top (design_top): NEEDLE's room and point from 800 m,
GUST's stepped top (the half away from the arrival axis, step_tall resolved by axis_side, answers 93 and 109, rising
from the loft's top at 97% of the archive's to the archive's top), SKY GATE's open frame from the archive's top (700 m),
opening toward the axis (frame_side resolved by axis_side, answer 76).
Vertex k is the same parameter point on every ring (a fixed angle or a fixed (segment, fraction)), so the facade's
stitching (THE FACADE RULE, seoul_towers_facade) stays regular, and every ring is a strictly convex CCW polygon: the
curves are in elevation only. Profiles interpolate by monotone cubic, so a hollow or a bulge never overshoots its
control points (Catmull-Rom would lift a hollow face's neighbours past full).

Decisions
- SOURCE is DESIGN for every tower (iteration 2's shells-only trial): the committed plan builds the design lofts;
  the towers' modules that build for archive towers only skip them (seoul_towers.archive_towers).
- DESIGN_SPECS are the user's iteration-2 shapes (answers 69, 70, 73, 81, 82, 93, 94, 95; s4's values), every axis
  TO_ROOT. GUST: twice the archive's width at 1.3 to 1 with its long faces toward the stadium, the archive's taper,
  a quarter turn anticlockwise, the loft to 97% of the archive's top (the stepped top's lower half). NEEDLE: twice
  the archive's base, 24 sides, answer 95's width law up to the 800 m sky floor. SKY GATE: 24 sides, the foot,
  waist and crown widths of answer 94 on both axes, the stadium face taking two thirds of the depth's narrowing.
- Answer 88 places a design tower against the drum (design_centre); its raft is on the design axes, with the archive
  raft's depth and its margins on the outer sides, none on the drum side.
- Answer 109 swaps GUST's and SKY GATE's pads (PADS): seen from the boulevard toward the grand entrance GUST stands on
  the left (north, tower C's bearing) and SKY GATE on the right (south, tower B's), as in the reference image. Each
  keeps its own shape (measured on its own archive base, raft and bearing, then turned by pad_turn, not mirrored, so
  GUST still turns anticlockwise). Deviation from the archive: each tower's SourceObjectId and its foundation's
  source stay its own archive mass and foundation (the tower's identity) while it stands on the other's bearing; the
  archive source (SOURCE ARCHIVE) keeps each tower's own archive centre.
- Answer 112 slides GUST and SKY GATE PAD_SLIDE round the drum away from the arrival axis, as mirror images: the pad
  turns about ctx.root (pad_slide), and the placement (answer 88), the axes (pad_turn) and the raft follow it, so the
  whole tower turns rigidly round the drum and still stands against it. The arc is measured on each tower's own unslid
  radius, so both centres move PAD_SLIDE.
- The crown's sides are named from the arrival axis, not plan directions, and axis_side alone resolves them (the
  crown reads it): GUST's taller half is the one away from the axis (answers 93 and 109: outward, away from NEEDLE),
  SKY GATE's frame opens toward it (answer 76).
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_stadium_dims as dims  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
from seoul_towers_facade import envelope  # noqa: E402
from seoul_towers_values import FACADE_DIGITS, LOBBY_TOP, SET, TOWERS  # noqa: E402

# ---------------------------------------------------------------------------------------------------- names
ARCHIVE, DESIGN = "archive", "design"                  # a tower's loft source
SUPERELLIPSE, CHAMFERED_RECT = "superellipse", "chamfered_rect"
PRINCIPAL, TO_ROOT = "principal", "to_root"            # the plan axes' yaw
FROM_ARCHIVE = "from_archive"                          # a profile or ring step taken from the archive's loft
PU, MU, PV, MV = "+u", "-u", "+v", "-v"                # the four half-extents' faces
FACES = (PU, MU, PV, MV)
ALONG_AXIS, AWAY_FROM_AXIS, TOWARD_AXIS = (            # a crown line's run and a side, named from the arrival axis
    "along the arrival axis", "away from the arrival axis", "toward the arrival axis")
POWER_LAW = "power_law"                                # a width profile kind: 1 - drop (z / top)^power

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
PLACE_TOL = 1e-6       # studs: the placement's bisection stops this close, far under the tables' FACADE_DIGITS places
ON_AXIS = 1e-6         # studs: a pad centre this close to the arrival axis is on it (it has no side)
PAD_SLIDE = 8.0        # studs, answer 112: the front towers slide this far round the drum, away from the boulevard,
                       # so SKY GATE's west edge leaves Hanmadang-gil's T the room it needs (at least 7.7 studs more)


def _round(v):
    return round(v, FACADE_DIGITS)


def _row(key):
    for row in TOWERS:
        if row[0] == key:
            return row
    raise ValueError(f"seoul_towers_loft: {key} isn't one of seoul_towers_values.TOWERS")


# ---------------------------------------------------------------------------------------------------- the specs
SOURCE = dict(Needle=DESIGN, Gust=DESIGN, SkyGate=DESIGN)

# Answer 109: GUST and SKY GATE swap sides to match the reference image. Each design tower stands on the archive bearing
# of the tower named here (GUST on tower C's, north of the axis; SKY GATE on tower B's, south); NEEDLE keeps its own.
PADS = dict(Needle="Needle", Gust="SkyGate", SkyGate="Gust")

# The user's shapes (answers 69, 70, 73, 81, 82 and 93 to 95; s4's values): heights from the archive or the brief.
WIDTH_SCALE = 2.0            # answer 69: about twice as wide on each axis (GUST's and NEEDLE's feet)
GUST_ASPECT = 1.3            # answer 81: the box 1.3 times longer than wide, its long faces toward the stadium
GUST_CHAMFER = 0.15          # answer 81: each chamfer cuts 15% of the half side
GUST_TOP_SHARE = 0.97        # answer 93: the loft is the step's lower half, 97% of the archive top (100% less the step)
QUARTER_TURN = 90.0          # answer 73: a quarter turn, anticlockwise seen from above
NEEDLE_SKY_M = 800           # answers 52 and 82: the body ends at the 800 m sky floor; the point above is a crown step
NEEDLE_DROP, NEEDLE_POWER = 0.55, 1.6   # answer 95: width = foot (1 - 0.55 (z / z800)^1.6)
SKY_GATE_FOOT = 306.0        # answer 94: the foot about 306 studs across
SKY_GATE_WAIST = 190.0       # answer 94: the waist about 190 at two thirds of the height
SKY_GATE_CROWN = 190.0       # answer 94: the crown about 190
SKY_GATE_WAIST_H = 2 / 3     # answer 94: the waist's height share
SKY_GATE_HOLLOW = 2 / 3      # answer 94: the stadium side hollows most: its share of the depth's narrowing (the far
                             # face takes the rest; the v faces narrow symmetrically, half each)
SKY_GATE_STEP = 60.0         # studs: about half the archive's section, so the sail's curve reads
HALF = 0.5                   # a symmetric pair's share each


def _narrowing(share, width):
    """A face's scale when it takes share of the narrowing from SKY_GATE_FOOT to width (both axes' widths)."""
    return FULL - share * (SKY_GATE_FOOT - width) / (SKY_GATE_FOOT / 2)


def _sky_gate_face(share):
    return ((H_FOOT, FULL), (SKY_GATE_WAIST_H, _narrowing(share, SKY_GATE_WAIST)),
            (H_TOP, _narrowing(share, SKY_GATE_CROWN)))


DESIGN_SPECS = dict(
    Needle=dict(                       # answers 82 and 95: near round, 24 sides, the fuller bullet up to the sky floor
        sides=24, shape=SUPERELLIPSE, exponent=2, axes=TO_ROOT, width_scale=WIDTH_SCALE,
        ring_step=FROM_ARCHIVE, width=dict(kind=POWER_LAW, drop=NEEDLE_DROP, power=NEEDLE_POWER), twist=0.0,
        top_m=NEEDLE_SKY_M),
    Gust=dict(                         # answers 81, 93: a chamfered box, long faces to the stadium, a quarter turn
        sides=32, shape=CHAMFERED_RECT, chamfer=GUST_CHAMFER, face_edges=7, chamfer_edges=1, axes=TO_ROOT,
        width_scale=WIDTH_SCALE, aspect=1 / GUST_ASPECT, ring_step=FROM_ARCHIVE, width=FROM_ARCHIVE,
        twist=QUARTER_TURN, top_share=GUST_TOP_SHARE,
        step_line=ALONG_AXIS, step_tall=AWAY_FROM_AXIS),   # the stepped top (a crown step, notes): answers 93 and
                                                           # 109, the taller half outward, away from the axis and NEEDLE
    SkyGate=dict(                      # answer 94: 24 vertices, narrowing to a waist, the stadium side hollowing most
        sides=24, shape=SUPERELLIPSE, exponent=2, axes=TO_ROOT, foot=SKY_GATE_FOOT,
        ring_step=SKY_GATE_STEP, width=_sky_gate_face(HALF), twist=0.0,
        faces={PU: _sky_gate_face(SKY_GATE_HOLLOW), MU: _sky_gate_face(FULL - SKY_GATE_HOLLOW)},
        frame_side=TOWARD_AXIS),       # the open frame (a crown step, notes) opens on the tower's inner side, facing
                                       # the arrival axis (answer 76)
        # answer 84: the loft ends at the archive's top, 700 m, where the open frame starts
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


def _to_root(ctx, centre):
    """The plan yaw (degrees) from centre toward ctx.root, in (-180, 180]."""
    return DL.wrap(math.degrees(math.atan2(ctx.root.y - centre[1], ctx.root.x - centre[0])))


def pad_turn(ctx, record_base):
    """Answer 109: the pad's bearing less the tower's own (degrees, (-180, 180]); 0 on its own pad."""
    if record_base["pad_centre"] == record_base["centre"]:
        return 0.0
    return DL.wrap(_to_root(ctx, record_base["pad_centre"]) - _to_root(ctx, record_base["centre"]))


def size_axes(ctx, record_base, spec):
    """The plan axes' yaw (degrees, (-180, 180]) on the tower's own archive spot, where its own archive base and raft
    are measured. TO_ROOT reads the archive centre's bearing."""
    key, centre, base = record_base["key"], record_base["centre"], record_base["rings"][0][1]
    if spec.get("axes", PRINCIPAL) == TO_ROOT:
        return _to_root(ctx, centre)
    yaw = principal_yaw(base)
    if yaw is None:
        return box_parts(ctx, ctx.objects[_row(key)[5]])[2]
    return yaw


def design_axes(ctx, record_base, spec):
    """The placed plan axes' yaw (degrees, (-180, 180]): size_axes turned onto the pad (answer 109), so TO_ROOT reads
    the pad centre's bearing, which the placed centre shares (answer 88)."""
    return DL.wrap(size_axes(ctx, record_base, spec) + pad_turn(ctx, record_base))


def _arrival(ctx):
    """The arrival direction: a unit plan vector along dims.ARRIVAL."""
    r = math.radians(DL.archive_dir(ctx, dims.ARRIVAL[1]))
    return (math.cos(r), math.sin(r))


def _off_axis(ctx, point):
    """(ox, oy, off): point's offset from the arrival axis through ctx.root, perpendicular to it, and its length."""
    a = _arrival(ctx)
    cx, cy = point[0] - ctx.root.x, point[1] - ctx.root.y
    along = cx * a[0] + cy * a[1]
    ox, oy = cx - along * a[0], cy - along * a[1]
    return ox, oy, math.hypot(ox, oy)


def axis_side(ctx, key, side):
    """A unit plan direction named from the arrival axis (dims.ARRIVAL through ctx.root) and key's pad: ALONG_AXIS the
    arrival direction, AWAY_FROM_AXIS the axis's perpendicular toward the pad's side, TOWARD_AXIS its opposite."""
    if side == ALONG_AXIS:
        return _arrival(ctx)
    ox, oy, off = _off_axis(ctx, pad_centre(ctx, key))
    if off <= ON_AXIS:
        raise ValueError(f"seoul_towers_loft: {key}'s pad is on the arrival axis, so it has no side {side}")
    if side == AWAY_FROM_AXIS:
        return (ox / off, oy / off)
    if side == TOWARD_AXIS:
        return (-ox / off, -oy / off)
    raise ValueError(f"seoul_towers_loft: {side} isn't {ALONG_AXIS}, {AWAY_FROM_AXIS} or {TOWARD_AXIS}")


def base_halves(ctx, record_base, spec, yaw):
    """{face: half-extent} at the base before the profiles: half the spec's foot on both axes when given, else
    width_scale times the tower's own archive base's halves along the axes at yaw (size_axes', about its own archive
    centre), reset to the spec's aspect (u half over v half, their product kept; below 1 the long axis is v)."""
    if spec.get("foot") is not None:
        return {f: spec["foot"] / 2 for f in FACES}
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


def design_top(ctx, record_base, spec):
    """The loft's top: ctx.z(top_m), top_share of the archive's top, or the archive's top."""
    if spec.get("top_m") is not None:
        return _round(ctx.z(spec["top_m"]))
    top = record_base["rings"][-1][0]
    if spec.get("top_share") is not None:
        return _round(top * spec["top_share"])
    return top


def design_zs(ctx, record_base, spec):
    rings = record_base["rings"]
    top = design_top(ctx, record_base, spec)
    step = spec["ring_step"]
    if step == FROM_ARCHIVE:
        step = rings[-1][0] / (len(rings) - 1)
    n = max(1, round(top / step))
    return [_round(top * i / n) for i in range(n)] + [top]


def profile_fn(record_base, profile, top):
    """A width profile as a function of z: control points (h, scale) on h = z / top; FROM_ARCHIVE the archive's scale
    at the same z (h on the archive's own top, so a shorter loft is the archive's taper cut lower); POWER_LAW
    1 - drop (z / top)^power."""
    if profile == FROM_ARCHIVE:
        taper, archive_top = archive_taper(record_base), record_base["rings"][-1][0]
        return lambda z: monotone(taper, z / archive_top)
    if isinstance(profile, dict):
        if profile.get("kind") != POWER_LAW:
            raise ValueError(f"seoul_towers_loft: {record_base['key']}'s profile {profile} has no known kind")
        return lambda z: FULL - profile["drop"] * (z / top) ** profile["power"]
    return lambda z: monotone(profile, z / top)


def _profiles(record_base, spec, top):
    faces = spec.get("faces") or {}
    return {f: profile_fn(record_base, faces.get(f, spec["width"]), top) for f in FACES}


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


def _design(ctx, record_base, spec):
    """The loft's fixed parts: its placed axes' yaw, base halves (measured on its own spot), face profiles, twist
    profile, ring heights and top."""
    yaw = design_axes(ctx, record_base, spec)
    zs = design_zs(ctx, record_base, spec)
    halves = base_halves(ctx, record_base, spec, size_axes(ctx, record_base, spec))
    return dict(yaw=yaw, halves=halves, profiles=_profiles(record_base, spec, zs[-1]),
                twist=spec.get("twist_profile", LINEAR), zs=zs, top=zs[-1])


def _offsets(record_base, spec, design, z):
    """The ring at z as plan offsets from the centre (unrounded)."""
    h = {f: design["halves"][f] * design["profiles"][f](z) for f in FACES}
    local = SHAPES[spec["shape"]](spec, h)
    if len(local) != spec["sides"]:
        raise ValueError(f"seoul_towers_loft: {record_base['key']}'s spec gives {len(local)} vertices, "
                         f"not its {spec['sides']} sides")
    d, n = _frame(design["yaw"] + spec["twist"] * monotone(design["twist"], z / design["top"]))
    return [(u * d[0] + v * n[0], u * d[1] + v * n[1]) for u, v in local]


def design_centre(ctx, record_base, spec):
    """Answer 88: the centre on the bearing of record_base's pad_centre from ctx.root (answers 109 and 112) at the
    least distance where the base ring clears the drum's outer line (seoul_towers_drum_line.outer_line: s2's 120-gon,
    not a circle) by SET, found by bisection between the drum's centre and the pad centre; rounded to FACADE_DIGITS."""
    base = _offsets(record_base, spec, _design(ctx, record_base, spec), 0.0)
    drum = DL.outer_line(ctx)
    (cx, cy), root = record_base["pad_centre"], ctx.root
    far = math.hypot(cx - root.x, cy - root.y)
    ex, ey = (cx - root.x) / far, (cy - root.y) / far

    def clear(s):
        x, y = root.x + s * ex, root.y + s * ey
        return DL.clears([(x + p[0], y + p[1]) for p in base], drum, SET)

    if not clear(far):
        raise ValueError(f"seoul_towers_loft: {record_base['key']}'s design base doesn't clear the drum even at its "
                         f"pad's archive spot, {far:.1f} from the root")
    near = 0.0
    while far - near > PLACE_TOL:
        mid = (near + far) / 2
        near, far = (near, mid) if clear(mid) else (mid, far)
    return (_round(root.x + far * ex), _round(root.y + far * ey))


def design_rings(ctx, record_base, spec, centre=None):
    """The design loft about centre (default design_centre's)."""
    design = _design(ctx, record_base, spec)
    cx, cy = design_centre(ctx, record_base, spec) if centre is None else centre
    return [(z, [(_round(cx + p[0]), _round(cy + p[1])) for p in _offsets(record_base, spec, design, z)])
            for z in design["zs"]]


# ---------------------------------------------------------------------------------------------------- dispatch
def archive_pad(ctx, key):
    return archive_centre(archive_rings(ctx, _row(PADS[key])[4]))


def _archive_base(ctx, key):
    """record_base on the archive pad, before answer 112's slide."""
    rings = archive_rings(ctx, _row(key)[4])
    centre = archive_centre(rings)
    pad = centre if PADS[key] == key else archive_pad(ctx, key)
    return dict(key=key, centre=centre, rings=rings, pad_centre=pad)


def pad_slide(ctx, key):
    """Answer 112: the pad's turn about ctx.root (degrees), PAD_SLIDE of arc on the unslid placed centre's radius, the
    sign moving the pad away from the arrival axis; 0 for a pad on the axis."""
    pad = archive_pad(ctx, key)
    ox, oy, off = _off_axis(ctx, pad)
    if off <= ON_AXIS:
        return 0.0
    cx, cy = design_centre(ctx, _archive_base(ctx, key), DESIGN_SPECS[key])
    radius = math.hypot(cx - ctx.root.x, cy - ctx.root.y)
    tangent = (-(pad[1] - ctx.root.y), pad[0] - ctx.root.x)     # an anticlockwise turn's direction at the pad
    sign = 1.0 if tangent[0] * ox + tangent[1] * oy > 0 else -1.0
    return sign * math.degrees(PAD_SLIDE / radius)


def pad_centre(ctx, key):
    pad, turn = archive_pad(ctx, key), pad_slide(ctx, key)
    if turn == 0.0:
        return pad
    c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    dx, dy = pad[0] - ctx.root.x, pad[1] - ctx.root.y
    return (_round(ctx.root.x + dx * c - dy * s), _round(ctx.root.y + dx * s + dy * c))


def record_base(ctx, key):
    base = _archive_base(ctx, key)
    if PADS[key] != key:
        base["pad_centre"] = pad_centre(ctx, key)
    return base


def loft(ctx, key, source=None):
    """(centre, rings) of SOURCE[key] (or source): the archive's centre and rings, or the design's placed centre and
    its loft about it."""
    source = SOURCE[key] if source is None else source
    base = record_base(ctx, key)
    if source == ARCHIVE:
        return base["centre"], base["rings"]
    if source == DESIGN:
        centre = design_centre(ctx, base, DESIGN_SPECS[key])
        return centre, design_rings(ctx, base, DESIGN_SPECS[key], centre)
    raise ValueError(f"seoul_towers_loft: {key}'s source {source} is neither {ARCHIVE} nor {DESIGN}")


def loft_rings(ctx, key, source=None):
    return loft(ctx, key, source)[1]


def reach(rings, centre):
    shaft = [envelope(dict(key="", rings=rings), LOBBY_TOP)] + [pts for z, pts in rings if z > LOBBY_TOP]
    return max(math.hypot(p[0] - centre[0], p[1] - centre[1]) for pts in shaft for p in pts)


def _raft_margins(ctx, key, yaw):
    """The tower's own archive raft's margin past its own archive base on each side in the frame at yaw (size_axes',
    on its own spot): {face: studs}."""
    (x, y, _), (sx, sy, _), ryaw = box_parts(ctx, ctx.objects[_row(key)[5]])
    d, n = _frame(ryaw)
    raft = [(x + a * sx / 2 * d[0] + b * sy / 2 * n[0], y + a * sx / 2 * d[1] + b * sy / 2 * n[1])
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    r = _extent(raft, yaw, (x, y))
    a = _extent(record_base(ctx, key)["rings"][0][1], yaw, (x, y))
    return {PU: r[1] - a[1], MU: a[0] - r[0], PV: r[3] - a[3], MV: a[2] - r[2]}


def foundation_box(ctx, key, rings, source=None):
    """The raft ((x, y), (sx, sy, sz), yaw): the archive's; or, for a design loft, on the placed design axes, the base's
    extent plus the tower's own archive raft's margin (measured on its own spot) on the three outer sides (-u, +v,
    -v), stopping at the base's drum-side line or SET short of the drum's outer line, whichever is nearer (+u:
    nothing under the drum; off a drum vertex, the 120-gon's vertex beside the bearing reaches past the base's
    line), the archive raft's depth."""
    source = SOURCE[key] if source is None else source
    archive = box_parts(ctx, ctx.objects[_row(key)[5]])
    (x, y, _), (sx, sy, sz), yaw = archive
    if source == ARCHIVE:
        return (x, y), (sx, sy, sz), yaw
    base = record_base(ctx, key)
    yaw = design_axes(ctx, base, DESIGN_SPECS[key])
    margin = _raft_margins(ctx, key, size_axes(ctx, base, DESIGN_SPECS[key]))
    origin = vertex_mean(rings[0][1])
    u0, u1, v0, v1 = _extent(rings[0][1], yaw, origin)
    u1 = min(u1, _extent(DL.outer_line(ctx), yaw, origin)[0] - SET)
    u0, v0, v1 = u0 - margin[MU], v0 - margin[MV], v1 + margin[PV]
    d, n = _frame(yaw)
    mu, mv = (u0 + u1) / 2, (v0 + v1) / 2
    return ((origin[0] + mu * d[0] + mv * n[0], origin[1] + mu * d[1] + mv * n[1]), (u1 - u0, v1 - v0, sz), yaw)


def kit_foundation_box(ctx, key, base, collar):
    """A kit tower's raft ((x, y), (sx, sy, sz), yaw) (brief 60; seoul_towers_kit): on axes from the base's vertex mean
    toward ctx.root (+u the drum side), the base's extent plus the tower's own archive raft's margin on the three outer
    sides (-u, +v, -v; measured on its own spot in the same frame, toward the root from there), and on +u the collar's
    line or SET short of the drum's outer line, whichever is nearer (the collar stands proud of the base, so the raft
    reaches under it, and the Below's slots through the raft on that side keep their room); the archive raft's
    depth. base the tower's outline at grade, collar the collar's (seoul_towers_kit.grade_outline, collar_outline)."""
    _, (_, _, sz), _ = box_parts(ctx, ctx.objects[_row(key)[5]])
    origin = vertex_mean(base)
    yaw = _to_root(ctx, origin)
    margin = _raft_margins(ctx, key, _to_root(ctx, record_base(ctx, key)["centre"]))
    u0, _, v0, v1 = _extent(base, yaw, origin)
    u1 = min(_extent(collar, yaw, origin)[1], _extent(DL.outer_line(ctx), yaw, origin)[0] - SET)
    u0, v0, v1 = u0 - margin[MU], v0 - margin[MV], v1 + margin[PV]
    d, n = _frame(yaw)
    mu, mv = (u0 + u1) / 2, (v0 + v1) / 2
    return ((origin[0] + mu * d[0] + mv * n[0], origin[1] + mu * d[1] + mv * n[1]), (u1 - u0, v1 - v0, sz), yaw)
