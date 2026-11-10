#!/usr/bin/env python3
"""Seoul 2100 (brief 51 items 43, 44, 46, 49, 58, 62, 70 and 84): the stadium's new laser sets and the shapes'
anchors, as geometry. Pure Python over values passed in (plan studs, plan degrees counter-clockwise from +x, z over the
street); the glue that reads the plan and Kit is seoul_production_laserrows.layout (the sets) and
seoul_production_client (the anchors).

The rules
- A set stands evenly round a ring about the floor's centre, numbered counter-clockwise from its first azimuth, so a
  set's half-turn partners follow its numbers; or on the given azimuths of a ring (at_azimuths), in their order. A lens
  faces OUTWARD (its yaw its azimuth) or INWARD.
- Slots: a grid of step degrees round the turn through phase; a slot is free when its centre stands outside every
  span (bearing, half), more than half degrees off the bearing (by ANGLE_TOL).
- A side: the azimuths counter-clockwise from bearing a0 up to a1 are side 1, the rest side 2.
- A rising lens's lowest tilt: the elevation from the lens (r, z) to a plane's height at an edge radius, along the
  radius (an outward ray's radius grows fastest along it, so it is the lowest crossing).
- A lens that moves with its tilt (a unit standing on a post lifts its lens as it tilts up): tilt_to_plane(t) is the
  lowest tilt at the lens the unit at t has, which falls as t rises, so t - tilt_to_plane(t) rises; the lowest tilt on
  a grid is the least grid tilt t with tilt_to_plane(t) <= t, found by walking the grid from start up, then down.
- A set's neighbour group keys: GROUP_KEY % (the set's name in lower case, the group's number), the number its Cluster
  rule gives (seoul_production_laserrows: 1 for a set on one mount, the ring sector for a side).
- The ring rig's gaps: each radial band between two neighbouring ring bands, cut at every azimuth a cross member or a
  hanger stands over; what is left is the band's clear windows. A member's footprint is its plan rectangle (a level
  member A to B, W wide); a hanging member (A over B) is the square that holds its section turned any way (side the
  section's diagonal). A window's Z: Built is the higher of its two rings' tops as built (ZMax), the plane a beam has
  cleared both rings at; Lowest is that less the ripple's travel, both rings at the wave's trough. A window that would
  cross azimuth 0 is cut there, so every window runs From < To inside one turn.
- The stage point: over the floor's centre, midway up the clear volume from the clearance plane to the rings' lowest
  reach (the lowest underside, ZMin, at the ripple's trough).
- The stands: the concourse roof's band about the floor's centre, from the first inner wall out to the glazing and
  from the roof's top to the drum's top; a band that doesn't run outward and upward is refused.

API
    OUTWARD, INWARD                       a lens's yaw off its azimuth
    share_between(a, b, share) -> float   a + share of the way to b
    azimuth(centre, p) -> degrees in [0, 360)
    ring(centre, radius, z, first, count, facing, tilt) -> [emitter]   {Position (x, y, z), Azimuth, Yaw, Tilt}
    at_azimuths(centre, radius, z, azimuths, facing, tilt) -> [emitter]   as ring, one per azimuth in order
    free_slots(step, phase, spans) -> [degrees]   the free slots' centres in [0, 360), ascending; spans
                                          [(bearing, half)]
    side(azimuth, a0, a1) -> 1 or 2       azimuth's side of the axis a0..a1
    lowest_tilt(lens_r, lens_z, edge_r, plane_z) -> degrees   the rising lens's lowest tilt (ValueError when the edge
                                          isn't beyond the lens)
    lowest_on_grid(tilt_to_plane, start, places) -> degrees   the least tilt on the grid of places decimals whose ray
                                          meets the plane, the lens moving with the tilt (rounded up, never to
                                          nearest: a nearest-rounded tilt can fall under the plane)
    grid_phase(azimuths, count, tol) -> degrees in [0, step): the grid every azimuth stands on, within tol degrees
                                          (ValueError when one is off)
    group_key(name, number) -> key        a neighbour group's key
    unit_footprint(emitter, size) -> polygon   a unit's plan rectangle (size x along its yaw)
    member_footprint(member) -> polygon   a cross member's or hanger's plan footprint {A, B, W, H}
    angular_extent(poly, centre, r0, r1) -> (lo, hi) or None   the azimuths poly covers inside the band r0..r1
    free_windows(blocked) -> [(from, to)]   the azimuths of a turn left by blocked (lo, hi) intervals
    ring_gaps(rings, members, travel) -> [gap]   {InnerR, OuterR, From, To, Z {Built, Lowest}}: every clear window
    sector_overlaps(centre, r0, r1, a0, a1, poly) -> bool   whether a convex polygon overlaps the annular sector r0..r1,
                                          a0..a1 (degrees counter-clockwise, a0 < a1 within a turn's span) with a
                                          positive area: exact, up to the float epsilons of seoul_stadium_geom
    segment_gap(poly, a, b) -> studs      a convex polygon to a segment's distance, 0 when they meet
    stage_z(ceiling_z, rings, travel) -> z
    stands(wall_r, glazing_r, roof_z, drum_z) -> {InnerR, OuterR, ZMin, ZMax}   (ValueError when it inverts)
Run its test from the repo root: python3 studio/context/tests/seoul_production_emitters_test.py
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seoul_production_monitors as monitors  # noqa: E402  (its convex gap)
import seoul_stadium_geom as geom  # noqa: E402

MODULE = "seoul_production_emitters"
FULL_TURN = 360.0
HALF_TURN = 180.0
OUTWARD, INWARD = 0.0, HALF_TURN
GROUP_KEY = "%s.%d"
HALF = 0.5         # the middle of an interval
ANGLE_TOL = 1e-6   # degrees: a slot this close to a span's end is in the span
SIDES = (1, 2)     # side's numbers: counter-clockwise from a0 to a1, then the rest


def share_between(a, b, share):
    """The module docstring's share_between."""
    return a + share * (b - a)


def azimuth(centre, p):
    """The module docstring's azimuth."""
    return math.degrees(math.atan2(p[1] - centre[1], p[0] - centre[0])) % FULL_TURN


def _signed(deg):
    """An angle in [-HALF_TURN, HALF_TURN)."""
    return (deg + HALF_TURN) % FULL_TURN - HALF_TURN


def ring(centre, radius, z, first, count, facing, tilt):
    """The module docstring's ring."""
    out = []
    for k in range(count):
        a = (first + k * FULL_TURN / count) % FULL_TURN
        p = (centre[0] + radius * math.cos(math.radians(a)), centre[1] + radius * math.sin(math.radians(a)), z)
        out.append(dict(Position=p, Azimuth=a, Yaw=(a + facing) % FULL_TURN, Tilt=tilt))
    return out


def at_azimuths(centre, radius, z, azimuths, facing, tilt):
    """The module docstring's at_azimuths."""
    out = []
    for a in azimuths:
        p = (centre[0] + radius * math.cos(math.radians(a)), centre[1] + radius * math.sin(math.radians(a)), z)
        out.append(dict(Position=p, Azimuth=a % FULL_TURN, Yaw=(a + facing) % FULL_TURN, Tilt=tilt))
    return out


def free_slots(step, phase, spans):
    """The module docstring's free_slots."""
    count = round(FULL_TURN / step)
    if abs(count * step - FULL_TURN) > ANGLE_TOL:
        raise ValueError("%s: a %g-degree slot doesn't divide the turn" % (MODULE, step))
    centres = sorted((phase + k * step) % FULL_TURN for k in range(count))
    return [a for a in centres if all(abs(_signed(a - b)) > half + ANGLE_TOL for b, half in spans)]


def side(azimuth_deg, a0, a1):
    """The module docstring's side."""
    return SIDES[int((azimuth_deg - a0) % FULL_TURN >= (a1 - a0) % FULL_TURN)]


def lowest_tilt(lens_r, lens_z, edge_r, plane_z):
    """The module docstring's lowest_tilt."""
    if edge_r <= lens_r:
        raise ValueError("%s: the edge (r %r) isn't beyond the lens (r %r)" % (MODULE, edge_r, lens_r))
    return math.degrees(math.atan2(plane_z - lens_z, edge_r - lens_r))


def lowest_on_grid(tilt_to_plane, start, places):
    """The module docstring's lowest_on_grid: both walks end because t - tilt_to_plane(t) rises with t."""
    step = 10 ** -places
    low = round(tilt_to_plane(start), places)
    while tilt_to_plane(low) > low:
        low = round(low + step, places)
    while tilt_to_plane(round(low - step, places)) <= round(low - step, places):
        low = round(low - step, places)
    return low


def grid_phase(azimuths, count, tol):
    """The module docstring's grid_phase: tol the degrees an azimuth may stand off the grid."""
    step = FULL_TURN / count
    phase = azimuths[0] % step
    off = [a for a in azimuths if min((a - phase) % step, step - (a - phase) % step) > tol]
    if len(off) > 0:
        raise ValueError("%s: %d azimuths off the %g-degree grid at %g: %r" % (MODULE, len(off), step, phase, off[:3]))
    return phase


def group_key(name, number):
    """The module docstring's group_key."""
    return GROUP_KEY % (name.lower(), number)


def unit_footprint(emitter, size):
    """The module docstring's unit_footprint."""
    p = emitter["Position"]
    return geom.rect(p[0], p[1], size[0], size[1], emitter["Yaw"])


def member_footprint(member):
    """The module docstring's member_footprint."""
    a, b = member["A"], member["B"]
    run = math.hypot(b[0] - a[0], b[1] - a[1])
    if run <= geom.LENGTH_EPS:
        side = math.hypot(member["W"], member["H"])
        return geom.rect(a[0], a[1], side, side, 0.0)
    yaw = math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
    return geom.rect((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, run, member["W"], yaw)


def _circle_hits(p, q, centre, r):
    """Where the segment p..q crosses the circle of radius r about centre."""
    dx, dy = q[0] - p[0], q[1] - p[1]
    fx, fy = p[0] - centre[0], p[1] - centre[1]
    a, b, c = dx * dx + dy * dy, 2 * (fx * dx + fy * dy), fx * fx + fy * fy - r * r
    disc = b * b - 4 * a * c
    if a <= 0 or disc < 0:
        return []
    root = math.sqrt(disc)
    ts = ((-b - root) / (2 * a), (-b + root) / (2 * a))
    return [(p[0] + t * dx, p[1] + t * dy) for t in ts if 0 <= t <= 1]


def angular_extent(poly, centre, r0, r1):
    """The module docstring's angular_extent: lo in [0, 360), hi past lo by under a half turn."""
    points = [p for p in poly if r0 <= math.hypot(p[0] - centre[0], p[1] - centre[1]) <= r1]
    for i, p in enumerate(poly):
        q = poly[(i + 1) % len(poly)]
        points += _circle_hits(p, q, centre, r0) + _circle_hits(p, q, centre, r1)
    if len(points) == 0:
        return None
    mx = sum(p[0] for p in poly) / len(poly)
    my = sum(p[1] for p in poly) / len(poly)
    ref = azimuth(centre, (mx, my))
    offs = [_signed(azimuth(centre, p) - ref) for p in points]
    lo = (ref + min(offs)) % FULL_TURN
    return lo, lo + max(offs) - min(offs)


def free_windows(blocked):
    """The module docstring's free_windows: intervals (lo, hi), lo in [0, 360), hi past lo; each cut at 360."""
    parts = []
    for lo, hi in blocked:
        if hi > FULL_TURN:
            parts += [(lo, FULL_TURN), (0.0, hi - FULL_TURN)]
        else:
            parts.append((lo, hi))
    out, at = [], 0.0
    for lo, hi in sorted(parts):
        if lo > at:
            out.append((at, lo))
        at = max(at, hi)
    if at < FULL_TURN:
        out.append((at, FULL_TURN))
    return out


def ring_gaps(rings, members, travel):
    """The module docstring's ring_gaps, band by band outward, each band's windows counter-clockwise."""
    bands = sorted(rings, key=lambda r: r["InnerR"])
    feet = [member_footprint(m) for m in members]
    out = []
    for a, b in zip(bands, bands[1:]):
        r0, r1 = a["OuterR"], b["InnerR"]
        if r1 <= r0:
            continue
        centre = a["Centre"]
        blocked = [e for e in (angular_extent(f, centre, r0, r1) for f in feet) if e is not None]
        built = max(a["ZMax"], b["ZMax"])
        for lo, hi in free_windows(blocked):
            out.append(dict(InnerR=r0, OuterR=r1, From=lo, To=hi, Z=dict(Built=built, Lowest=built - travel)))
    return out


def _polar(centre, r, deg):
    return centre[0] + r * math.cos(math.radians(deg)), centre[1] + r * math.sin(math.radians(deg))


def _point_segment(point, p, q):
    """point's distance to the segment p..q."""
    dx, dy = q[0] - p[0], q[1] - p[1]
    run = dx * dx + dy * dy
    t = 0.0 if run <= 0 else min(1.0, max(0.0, ((point[0] - p[0]) * dx + (point[1] - p[1]) * dy) / run))
    return math.hypot(p[0] + t * dx - point[0], p[1] + t * dy - point[1])


def _wedge_overlaps(centre, r0, r1, b0, b1, poly):
    """sector_overlaps on one piece b0..b1 of at most a quarter turn. The wedge out to r1 is the quadrilateral of the
    centre, the arc's ends and the meeting of the arc's end tangents, so poly clipped to it is poly inside the wedge
    (convex and counter-clockwise, as clip_convex gives it, its radii a closed interval); it meets the open band with an
    area exactly when that interval does."""
    half = (b1 - b0) / 2
    tip = r1 / math.cos(math.radians(half))
    wedge = [centre, _polar(centre, r1, b0), _polar(centre, tip, b0 + half), _polar(centre, r1, b1)]
    piece = geom.clip_convex(poly, wedge)
    if geom.polygon_area(piece) <= geom.AREA_EPS:
        return False
    most = max(math.hypot(p[0] - centre[0], p[1] - centre[1]) for p in piece)
    edges = [(piece[i], piece[(i + 1) % len(piece)]) for i in range(len(piece))]
    inside = all((q[0] - p[0]) * (centre[1] - p[1]) - (q[1] - p[1]) * (centre[0] - p[0]) >= 0 for p, q in edges)
    least = 0.0 if inside else min(_point_segment(centre, p, q) for p, q in edges)
    return least < r1 - geom.LENGTH_EPS and most > r0 + geom.LENGTH_EPS


def sector_overlaps(centre, r0, r1, a0, a1, poly):
    """The module docstring's sector_overlaps: the window cut into equal pieces of at most a quarter turn, each convex."""
    if a1 <= a0:
        return False
    n = math.ceil((a1 - a0) / geom.QUARTER_TURN_DEG)
    cuts = [a0 + (a1 - a0) * k / n for k in range(n + 1)]
    return any(_wedge_overlaps(centre, r0, r1, cuts[k], cuts[k + 1], poly) for k in range(n))


def _crosses(p, q, a, b):
    def side(o, s, t):
        return (s[0] - o[0]) * (t[1] - o[1]) - (s[1] - o[1]) * (t[0] - o[0])
    return side(p, q, a) * side(p, q, b) <= 0 and side(a, b, p) * side(a, b, q) <= 0


def segment_gap(poly, a, b):
    """The module docstring's segment_gap."""
    if geom.inside_convex(poly, a, 0.0) or any(_crosses(poly[i], poly[(i + 1) % len(poly)], a, b)
                                                for i in range(len(poly))):
        return 0.0
    return monitors.gap(poly, [a, b])


def stage_z(ceiling_z, rings, travel):
    """The module docstring's stage_z."""
    return share_between(ceiling_z, min(r["ZMin"] for r in rings) - travel, HALF)


def stands(wall_r, glazing_r, roof_z, drum_z):
    """The module docstring's stands: wall_r the first inner wall's radius, glazing_r the glazing's, roof_z the
    concourse roof's top, drum_z the drum's top."""
    if wall_r >= glazing_r or roof_z >= drum_z:
        raise ValueError("seoul_production_emitters: the stands' band inverts (r %r to %r, z %r to %r)"
                         % (wall_r, glazing_r, roof_z, drum_z))
    return dict(InnerR=wall_r, OuterR=glazing_r, ZMin=roof_z, ZMax=drum_z)
