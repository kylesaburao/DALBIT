#!/usr/bin/env python3
"""Offline test of studio/context/seoul_roof_geom.py (with seoul_roof_slot's tower edges and seoul_roof_window's outline
window at the return's corners and a tower edge's beaks) on three stand-in hexagonal towers round a root: the surface's
heights (the centre, the tower edges, the mouths' crowns), its continuity and its normals' continuity inside the
smoothing radius, the springs on the faces, the tower edges (their points and chords) slot off the towers and a tower
edge kept a gap off a member standing in front of its tower (slot_edge's keep_off), the rib families entering by their
own towers and crossing, the nodes on both ribs and on the surface, the convex pieces tiling the outline, the boxes, the
raised tiles' density and the prism distance; and a shell with an arrival axis (brief 59 item 4): its mouth symmetric
about the axis in R and Z, E at its clockwise end's radius, the level return from E to J on the next tower's edge, R and
S continuous across E and J (no crease beyond what the outline window leaves at an ordinary spring), the return's end
cut parallel to the landing member's arrival face, the outline, its convex pieces and the lattice with the return; and
the window's ease and bridge on their own (a corner's rise and fall, the bridge meeting R's value and slope at its ends,
the blend closing on the outline); and a tower edge that steps out on one ray, its beak bridged (S on the outline and
along the spine as without the bridge, the crease on the ray softer), with no bridge on tower edges without a beak.
Run from the repo root: python3 studio/context/tests/seoul_roof_geom_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
from __future__ import annotations

import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_roof_geom as geom  # noqa: E402
import seoul_roof_lattice as lattice  # noqa: E402
import seoul_roof_pieces as roof_pieces  # noqa: E402
import seoul_roof_slot as slot  # noqa: E402
import seoul_roof_window as window  # noqa: E402

ROOT = (100.0, -50.0)
TOWER_R, TOWER_SIZE, TOWER_SIDES = 380.0, 130.0, 6   # stand-in towers: hexagons this far out, this circumradius
BEARINGS = (0.0, 120.0, 240.0)
HALF_DEG = 17.0           # each face's half-angle about its bearing
SLOT, DECK = 2.0, 130.0
SAG = 1e-3                # the most a tower edge's chord may come inside the slot
STEP_DEG = 0.5
PARAMS = geom.Params(centre_z=220.0, mouth_crown_z=180.0, mouth_r=282.0, crown_power=2.0, arch_power=0.5,
                     arch_ease=0.01, smooth_max=math.pi, smooth_grid=720, normal_step=0.25, focus_back=120.0, rib_pitch=16.0,
                     fan_ref=360.0, fan_max=400)
TOL = 1e-6
SAMPLES = 400
DELTA = 1e-3              # a step for the continuity check
SLOPE_MAX = 2.0           # S's slope stays under this anywhere on the roof
NORMAL_DELTA = 0.05       # a step for the normals' continuity
OUTLINE_BAND, OUTLINE_SLOPE = 16.0, 2.0   # the outline window the test shell turns on (dims' sizes)
OUTLINE_DELTA = 0.5       # studs of arc either side of a ray the crease is measured over
NORMAL_TURN = 1e-2        # radians the normal may turn over NORMAL_DELTA inside the smoothing radius
PER_MOUTH = 48
SEED = 7
MEMBER_BACK, MEMBER_DEPTH, MEMBER_WIDTH = 6.0, 4.0, 10.0   # a member box this far in front of tower 0's nearest point
MEMBER_GAP = 2.5          # the tower edge keeps this off the member
ARRIVAL_MOUTH = 1         # the stand-in arrival mouth (towers 1 to 2): its axis is its middle bearing
ARRIVAL_PUSH = 40.0       # tower 2 stands this much further out for the arrival shell, so the mouth starts lopsided
LANDING_OFF_DEG = 6.65    # the landing member stands this far counter-clockwise of the mouth's end ray
LANDING_YAW_DEG = -20.0   # its front face turned this far off square to its bearing, so its sides lie oblique to rays
LANDING_SWEEP = 20.0      # its keep-off swept back this far from its front face (past the tower's face)
SYM_SAMPLES = 24          # bearings either side of the axis the mirror is checked on
RAY_EPS = 1e-7            # radians either side of E's and J's rays R's continuity is checked over
RAY_JUMP = 1e-4           # studs R may move over RAY_EPS there
CREASE_RADII = (0.25, 0.5, 0.75)   # shares of OUTLINE_BAND in from the outline the crease is measured at
CUT_DEPTH = 3.3           # the return's end stands this far off the landing member's arrival face (a shoe's depth)
BEAK_R, BEAK_RISE, BEAK_FALL = 270.0, 200.0, 1500.0   # the stand-in beak: R at its peak, its slope (per radian) before
BEAK_END, BEAK_HALF = 0.004, 0.04                     # and after; it falls this far past the peak; the bridge's half span
OPEN_DEPTHS = 16          # depths over the outline band the bridge's blend is read at
BEAK_STEP = 1e-7          # radians: the bridge's slope at its ends is read over this step
BEAK_SLOPE_TOL = 1e-2     # per radian: how far that slope may stand off R's (the step's own error is under a tenth)
STEP_OUT = 10.0           # the stand-in tower edge's step: its radius steps out this far on one ray
STEP_SHARE = 0.25         # that ray's share of the edge's bearing span from its clockwise end
STEP_TURN = 1e-5          # radians the step's chord turns about the root

failures = []


def check(ok, what):
    if not ok:
        failures.append(what)
        print("FAIL " + what)


def hexagon(deg, push=0.0):
    a = math.radians(deg)
    c = (ROOT[0] + (TOWER_R + push) * math.cos(a), ROOT[1] + (TOWER_R + push) * math.sin(a))
    return [(c[0] + TOWER_SIZE * math.cos(a + 2 * math.pi * k / TOWER_SIDES),
             c[1] + TOWER_SIZE * math.sin(a + 2 * math.pi * k / TOWER_SIDES)) for k in range(TOWER_SIDES)]


def build(pushes=(0.0,) * len(BEARINGS)):
    """The stand-in towers and their shell, each tower pushed out from TOWER_R by its push."""
    towers, seats = [], []
    for n, deg in enumerate(BEARINGS):
        poly = hexagon(deg, pushes[n])
        a, h = math.radians(deg), math.radians(HALF_DEG)
        face = geom.near_chain(ROOT, poly, a - h, a + h)
        edge = slot.slot_edge(ROOT, [poly], a - h, a + h, SLOT, math.radians(STEP_DEG), SAG)
        towers.append(poly)
        seats.append(geom.Seat("T%d" % n, face, edge, a, DECK))
    return towers, geom.Shell(ROOT, seats, PARAMS)


def test_heights(towers, s):
    check(abs(s.height(*ROOT) - PARAMS.centre_z) < TOL, "S at the root is centre_z")
    for i in range(len(towers)):
        for p in s.tower_edge(i):
            check(abs(s.height(*p) - DECK) < TOL, "S on tower %d's edge is its deck z (%r)" % (i, p))
        c = s.mouth_crown(i)
        check(abs(c[2] - PARAMS.mouth_crown_z) < TOL, "mouth %d's crown is mouth_crown_z" % i)
        check(abs(s.height(c[0], c[1]) - PARAMS.mouth_crown_z) < TOL, "S at mouth %d's crown is its edge height" % i)
        check(abs(math.dist(ROOT, c[:2]) - PARAMS.mouth_r) < TOL, "mouth %d's crown reaches mouth_r" % i)
        m = s.mouth(i, PER_MOUTH)
        check(all(abs(s.height(p[0], p[1]) - p[2]) < TOL for p in m), "S on mouth %d is its edge" % i)


def test_continuity(s):
    rng = random.Random(SEED)
    worst, turn = 0.0, 0.0
    for _ in range(SAMPLES):
        r, a = rng.uniform(0.0, 300.0), rng.uniform(0.0, 2 * math.pi)
        x, y = ROOT[0] + r * math.cos(a), ROOT[1] + r * math.sin(a)
        d = rng.uniform(0.0, 2 * math.pi)
        worst = max(worst, abs(s.height(x + DELTA * math.cos(d), y + DELTA * math.sin(d)) - s.height(x, y)) / DELTA)
        if r < s.r_in - 1.0:
            n0 = s.normal(x, y)
            n1 = s.normal(x + NORMAL_DELTA * math.cos(d), y + NORMAL_DELTA * math.sin(d))
            turn = max(turn, math.acos(max(-1.0, min(1.0, sum(u * v for u, v in zip(n0, n1))))))
    check(worst < SLOPE_MAX, "S is continuous: its slope stays under %g (worst %.3f)" % (SLOPE_MAX, worst))
    check(turn < NORMAL_TURN, "the normal is continuous inside the smoothing radius (worst turn %.5f)" % turn)
    n = s.normal(*ROOT)
    check(abs(n[2] - 1.0) < 1e-6, "the crown is level")


def test_outline_window(s):
    """The outline window keeps S on the outline and spreads what a tower edge's end projects inward along its ray."""
    w = geom.Shell(ROOT, s.seats, PARAMS._replace(outline_band=OUTLINE_BAND, outline_slope=OUTLINE_SLOPE))
    e = w.edges[0]
    a = e.a0 + e.span
    check(all(abs(w.height(*p) - DECK) < TOL for p in w.tower_edge(0)), "the window keeps S on the tower edge")
    c = w.mouth_crown(0)
    check(abs(w.height(c[0], c[1]) - PARAMS.mouth_crown_z) < TOL, "the window keeps S at the mouth's crown")
    r = w.edge_radius(a) - OUTLINE_BAND / 2

    def turn(shell):
        """S's slope change across the edge's end ray, OUTLINE_DELTA in arc either side of it."""
        t = OUTLINE_DELTA / r
        z = [shell.height(ROOT[0] + r * math.cos(a + k * t), ROOT[1] + r * math.sin(a + k * t)) for k in (-1, 0, 1)]
        return abs(z[0] - 2 * z[1] + z[2]) / OUTLINE_DELTA

    check(w._window(a, r) > s._window(a, r), "the window opens near the outline (%.4f)" % w._window(a, r))
    check(turn(w) < turn(s), "the window softens the crease on the ray (%.3f from %.3f)" % (turn(w), turn(s)))


def test_springs_and_edges(towers, s):
    for i, poly in enumerate(towers):
        for side, p in s.spring_points(i).items():
            check(abs(geom.polygon_distance(poly, p)) < TOL, "tower %d's %s spring is on its face" % (i, side))
        for p in s.tower_edge(i):
            check(abs(geom.polygon_distance(poly, p) - SLOT) < 1e-5, "tower %d's edge is the slot off it" % i)
        edge = s.tower_edge(i)
        least = min(slot.chord_clear([poly], a, b) for a, b in zip(edge, edge[1:]))
        check(least >= SLOT - SAG, "tower %d's edge chords stay the slot off it (least %.5f)" % (i, least))
        d = s.mouth_dir(i, geom.LEFT)
        check(abs(math.hypot(*d) - 1.0) < TOL, "the mouth direction is a unit vector")
        foot = s.spine_foot(i)
        check(abs(s.bearing(foot) - geom.wrap(s.seats[i].spine_angle)) < 1e-9, "tower %d's spine foot is on its "
              "bearing" % i)
        sp = s.spine(i, 8)
        check(all(b[2] > a[2] for a, b in zip(sp, sp[1:])), "tower %d's spine rises to the crown" % i)


def test_keep_off(towers):
    """A member box in front of tower 0's nearest point: the tower edge stays MEMBER_GAP off it (its points and
    chords), touches that gap, and stays the slot off the tower everywhere."""
    poly, a, h = towers[0], math.radians(BEARINGS[0]), math.radians(HALF_DEG)
    near = geom.nearest_hit(ROOT, poly, a) - MEMBER_BACK
    box = roof_pieces.rect_corners((ROOT[0] + near * math.cos(a), ROOT[1] + near * math.sin(a)), MEMBER_DEPTH, MEMBER_WIDTH,
                            math.degrees(a))
    edge = slot.slot_edge(ROOT, [poly], a - h, a + h, SLOT, math.radians(STEP_DEG), SAG, [(box, MEMBER_GAP)])
    to_box = [geom.polygon_distance(box, p) for p in edge]
    check(min(to_box) >= MEMBER_GAP - 1e-5 and abs(min(to_box) - MEMBER_GAP) < 1e-5,
          "keep_off: the tower edge's points stay at least the member's gap off it and touch it (least %.5f)"
          % min(to_box))
    least = min(slot.chord_clear([box], p, q) for p, q in zip(edge, edge[1:]))
    check(least >= MEMBER_GAP - SAG, "keep_off: the chords stay the member's gap off it (least %.5f)" % least)
    to_tower = [geom.polygon_distance(poly, p) for p in edge]
    check(min(to_tower) >= SLOT - 1e-5, "keep_off: the edge stays the slot off the tower (least %.5f)" % min(to_tower))
    check(sum(1 for d in to_tower if abs(d - SLOT) < 1e-5) > 0, "keep_off: away from the member the edge is the slot "
          "off the tower")


def test_lattice(s):
    lobes = lattice.ribs(s, PER_MOUTH)
    n = len(s.seats)
    for k, (first, second) in enumerate(lobes):
        check(len(first) > 0 and len(second) > 0, "lobe %d has both families" % k)
        for fam, tower in ((first, k), (second, (k + 1) % n)):
            entries = ((geom.TOWER_KIND, tower), (geom.MOUTH_KIND, k), (geom.RETURN_KIND, k))
            check(all(ln.start in entries for ln in fam),
                  "lobe %d's family from tower %d starts on its edge, its return or the mouth" % (k, tower))
            check(fam[0].start == (geom.TOWER_KIND, tower), "lobe %d's family from tower %d starts by its edge"
                  % (k, tower))
            check(all(s.inside(*ln.a) and s.inside(*ln.b) for ln in fam), "lobe %d's ribs stay on the roof" % k)
        nodes = lattice.crossings(k, first, second)
        check(len(nodes) > len(first), "lobe %d's families cross into a lattice (%d nodes)" % (k, len(nodes)))
        for nd in nodes:
            for ln in (first[nd.first], second[nd.second]):
                check(abs(geom.polygon_distance([ln.a, ln.b], nd.xy)) < 1e-6, "node %r lies on its ribs" % (nd.xy,))
            z = s.point(*nd.xy)[2]
            check(abs(z - s.height(*nd.xy)) < TOL, "node lifted onto S")
    courses = lattice.courses(s, 4, PER_MOUTH)
    check(sum(len(f) for lobe in courses for f in lobe) > 3 * sum(len(f) for lobe in lobes for f in lobe),
          "the courses subdivide the ribs' pencils")


def test_pieces_and_boxes(s):
    outline = s.outline(PER_MOUTH)
    pieces = roof_pieces.convex_pieces(ROOT, outline)
    area = sum(geom.polygon_area(p) for p in pieces)
    check(abs(area - geom.polygon_area(outline)) < 1e-6 * area, "the convex pieces tile the outline")
    check(all(len(p) >= 3 and roof_pieces.convex_ccw(p) for p in pieces), "every piece is convex and CCW")
    pts = [(1.0, 2.0, 3.0), (5.0, -1.0, 7.0), (-2.0, 4.0, 0.0)]
    c, size = roof_pieces.box_around(pts, 30.0, (0.5, 0.5, 0.5))
    corners = roof_pieces.rect_corners((c[0], c[1]), size[0], size[1], 30.0)
    check(all(geom.polygon_distance(corners, p[:2]) < 0 and abs(p[2] - c[2]) < size[2] / 2 for p in pts),
          "box_around holds its points")
    a = (roof_pieces.rect_corners((0.0, 0.0), 2.0, 2.0, 0.0), 0.0, 1.0)
    b = (roof_pieces.rect_corners((5.0, 0.0), 2.0, 2.0, 0.0), 4.0, 5.0)
    check(abs(geom.prism_distance(a, b) - math.hypot(3.0, 3.0)) < TOL, "prism distance: plan and height gaps")
    check(geom.prism_distance(a, a) == 0.0, "prism distance: overlap is 0")
    m = 7
    hits = sum(lattice.raised(i, j, 1, 3, m) for i in range(70) for j in range(70))
    check(hits == 70 * 70 // m, "raised tiles: one cell in %d" % m)
    check(s.inside(*s.mouth_crown(0)[:2]) and not s.inside(ROOT[0] + 400.0, ROOT[1] + 1.0), "inside the outline")


FAN_RAYS = 4000           # bearings the fan's candidates are checked on, a full turn plus each chain vertex's


def _scan_radius(s, chain, theta):
    """The nearest crossing of the ray at theta with every chord of the chain (what Fan's candidates must give)."""
    d = (math.cos(theta), math.sin(theta))
    hits = [h[0] for a, b in zip(chain, chain[1:]) for h in [geom.ray_hit(s.root, d, a, b)] if h is not None and h[0] > 0]
    return min(hits) if hits else None


def test_fan(s):
    """The tower edges' fans pick the chords a ray meets: _chain_radius equals the whole scan on every ray."""
    rng = random.Random(SEED)
    for i, e in enumerate(s.edges):
        fan = geom.Fan(s.root, e.chain)
        check(fan.steady, "tower %d's edge turns steadily about the root (its fan filters)" % i)
        thetas = [rng.uniform(e.a0 - 0.01, e.a0 + e.span + 0.01) for _ in range(FAN_RAYS)]
        thetas += [s.bearing(p) for p in e.chain]
        same = True
        for t in thetas:
            want = _scan_radius(s, e.chain, geom.wrap(t))
            try:
                got = s._chain_radius(e.chain, geom.wrap(t))
            except ValueError:
                got = None
            same = same and got == want
        check(same, "tower %d's edge: the fan's radius equals the whole chain's on %d rays" % (i, len(thetas)))
    check(not geom.Fan(s.root, [(s.root[0] + 10.0, s.root[1]), (s.root[0], s.root[1] + 10.0),
                                (s.root[0] + 5.0, s.root[1] + 1.0)]).steady, "a chain turning back scans whole")


def test_distances():
    """boundary_distance is polygon_distance's size, and polygon_distance keeps its sign inside."""
    rng = random.Random(SEED)
    poly = hexagon(0.0)
    same = True
    for _ in range(SAMPLES):
        p = (rng.uniform(-600.0, 600.0) + ROOT[0], rng.uniform(-600.0, 600.0) + ROOT[1])
        d = geom.polygon_distance(poly, p)
        same = same and abs(d) == geom.boundary_distance(poly, p) and (d < 0) == geom.point_in_polygon(poly, p)
    check(same, "boundary_distance is polygon_distance's size; its sign is point_in_polygon")


def _ray_xy(s, a, r):
    return (ROOT[0] + r * math.cos(a), ROOT[1] + r * math.sin(a))


def _crease(s, a, r):
    """S's slope change across the ray at bearing a, OUTLINE_DELTA in arc either side of it at radius r."""
    t = OUTLINE_DELTA / r
    z = [s.height(*_ray_xy(s, a + k * t, r)) for k in (-1, 0, 1)]
    return abs(z[0] - 2 * z[1] + z[2]) / OUTLINE_DELTA


def landing_member(poly, ray):
    """A stand-in exposed member in front of a tower: its front face (a, b, outward normal) LANDING_OFF_DEG
    counter-clockwise of the ray, MEMBER_BACK in front of the tower, turned LANDING_YAW_DEG, and its keep-off polygon
    swept LANDING_SWEEP back."""
    a = ray + math.radians(LANDING_OFF_DEG)
    r = geom.nearest_hit(ROOT, poly, a) - MEMBER_BACK
    c = (ROOT[0] + r * math.cos(a), ROOT[1] + r * math.sin(a))
    t = a + math.pi / 2 + math.radians(LANDING_YAW_DEG)
    out = (math.cos(t + math.pi / 2), math.sin(t + math.pi / 2))
    if out[0] * (ROOT[0] - c[0]) + out[1] * (ROOT[1] - c[1]) < 0:
        out = (-out[0], -out[1])
    p, q = ((c[0] + sg * MEMBER_WIDTH / 2 * math.cos(t), c[1] + sg * MEMBER_WIDTH / 2 * math.sin(t)) for sg in (-1, 1))
    keep = [p, q, (q[0] - out[0] * LANDING_SWEEP, q[1] - out[1] * LANDING_SWEEP),
            (p[0] - out[0] * LANDING_SWEEP, p[1] - out[1] * LANDING_SWEEP)]
    if geom.polygon_area(keep) < 0:
        keep.reverse()
    return (p, q, out), keep


def arrival_shell():
    """A shell with tower 2 pushed out (ARRIVAL_PUSH) and the outline window, plain and with the arrival mouth and its
    return landing on a member in front of tower 2 (its edge kept MEMBER_GAP off it); and the member's keep-off."""
    k, nxt = ARRIVAL_MOUTH, (ARRIVAL_MOUTH + 1) % len(BEARINGS)
    towers, s = build(tuple(ARRIVAL_PUSH if n == nxt else 0.0 for n in range(len(BEARINGS))))
    a, h = math.radians(BEARINGS[nxt]), math.radians(HALF_DEG)
    member, keep = landing_member(towers[nxt], s.edges[nxt].a0)
    edge = slot.slot_edge(ROOT, [towers[nxt]], a - h, a + h, SLOT, math.radians(STEP_DEG), SAG, [(keep, MEMBER_GAP)])
    seats = [seat._replace(edge=edge, members=(member,)) if n == nxt else seat for n, seat in enumerate(s.seats)]
    windowed = PARAMS._replace(outline_band=OUTLINE_BAND, outline_slope=OUTLINE_SLOPE)
    w = geom.Shell(ROOT, seats, windowed)
    start = w.edges[k].a0 + w.edges[k].span
    axis = start + geom.ccw_from(start, w.edges[nxt].a0) / 2
    return w, geom.Shell(ROOT, seats, windowed._replace(arrival_axis=geom.wrap(axis), landing_gap=MEMBER_GAP)), keep


def test_arrival(w, a, keep):
    """The arrival mouth mirrored about its axis, E at its clockwise end's radius, the level return to J."""
    k, nxt = ARRIVAL_MOUTH, (ARRIVAL_MOUTH + 1) % len(a.seats)
    axis, ray = a.params.arrival_axis, w.edges[nxt].a0
    half = geom.ccw_from(axis, ray)
    sym = [(a.edge_radius(axis + half * q / SYM_SAMPLES), a.edge_radius(axis - half * q / SYM_SAMPLES),
            a.edge_height(axis + half * q / SYM_SAMPLES), a.edge_height(axis - half * q / SYM_SAMPLES))
           for q in range(SYM_SAMPLES + 1)]
    check(all(abs(r0 - r1) < TOL and abs(z0 - z1) < TOL for r0, r1, z0, z1 in sym),
          "the arrival mouth is symmetric about its axis in R and Z")
    check(abs(w.edge_radius(axis + half / 2) - w.edge_radius(axis - half / 2)) > 1.0,
          "the stand-in's plain mouth is lopsided (the mirror moves it)")
    crown = a.mouth_crown(k)
    check(abs(a.bearing(crown) - axis) < 1e-9 and abs(math.dist(ROOT, crown[:2]) - PARAMS.mouth_r) < TOL,
          "the arrival mouth's crown is on the axis at mouth_r")
    ra = math.dist(ROOT, a.tower_edge(k)[-1])
    ends = a.return_edge(k)
    check(ends is not None and all(a.return_edge(m) is None for m in range(len(a.seats)) if m != k),
          "only the arrival mouth has a return")
    e, j = ends
    end = a.mouth(k, PER_MOUTH)[-1]
    check(math.dist(end[:2], e) < TOL and abs(math.dist(ROOT, e) - ra) < TOL and abs(a.bearing(e) - ray) < 1e-9,
          "the mouth ends at E: its clockwise end's radius on the next tower edge's start ray")
    full = list(a.seats[nxt].edge)
    at = len(full) - len(a.tower_edge(nxt)) + 1
    on = geom._point_segment(j, full[at - 1], full[at]) if at > 0 else math.inf
    check(a.tower_edge(nxt) == [j] + full[at:] and on < TOL, "the tower edge starts at J, cut on its chord (%.2e off)"
          % on)
    check(abs(geom.polygon_distance(keep, j) - MEMBER_GAP) < 1e-5, "J stands the landing gap off the member (%.5f)"
          % geom.polygon_distance(keep, j))
    m = a.seats[nxt].members[0]
    corner = min(m[:2], key=lambda c: math.dist(c, e))
    first = next(q for q in range(1, len(full)) if abs(math.dist(full[q], corner) - MEMBER_GAP) < 1e-3)
    mid = ((full[first - 1][0] + full[first][0]) / 2, (full[first - 1][1] + full[first][1]) / 2)
    check(first == at and math.dist(mid, j) < TOL, "J is the middle of the chord arriving where the edge rounds the "
          "member's corner toward E")
    deck = a.seats[nxt].deck_z
    run = [(e[0] + (j[0] - e[0]) * q / PER_MOUTH, e[1] + (j[1] - e[1]) * q / PER_MOUTH) for q in range(PER_MOUTH + 1)]
    check(all(abs(a.height(*p) - deck) < TOL for p in run), "the return is level at the tower's deck z")
    check(all(a.sector(a.bearing(p))[:2] == (geom.RETURN_KIND, k) for p in run[1:-1]), "the return is its own sector")
    check(all(abs(math.dist(ROOT, p) - a.edge_radius(a.bearing(p))) < TOL for p in run), "R on the return is its chord")
    spring = a.mouth_dir(nxt, geom.RIGHT)
    into = geom.unit2(geom._sub(a.mouth(k, PER_MOUTH)[-2][:2], e))
    check(spring[0] * into[0] + spring[1] * into[1] > 0.99, "mouth_dir at the return's tower leaves E into the mouth")
    springs = a.mouth_springs()
    check(any(math.dist(e, q) < TOL for q in springs) and any(math.dist(j, q) < TOL for q in springs),
          "the mouth springs hold E and J")
    rebuilt = geom.Shell(ROOT, a.seats, a.params)
    check(rebuilt.tower_edge(nxt) == a.tower_edge(nxt), "a shell rebuilt from the seats cuts the same edge")


def test_return_smooth(a):
    """R and S continuous across E's and J's rays: no jump in R, S's slope bounded, and the crease the corner leaves
    spread by the outline window (softer than the same shell's without it)."""
    e, j = a.return_edge(ARRIVAL_MOUTH)
    bare = geom.Shell(ROOT, a.seats, a.params._replace(outline_band=0.0, outline_slope=0.0))
    for name, ray in (("E", a.bearing(e)), ("J", a.bearing(j))):
        jump = abs(a.edge_radius(ray + RAY_EPS) - a.edge_radius(ray - RAY_EPS))
        check(jump < RAY_JUMP, "R is continuous across %s's ray (%.2e)" % (name, jump))
        worst = 0.0
        for share in CREASE_RADII:
            r = a.edge_radius(ray) - OUTLINE_BAND * share
            p, q = _ray_xy(a, ray - DELTA / r, r), _ray_xy(a, ray + DELTA / r, r)
            worst = max(worst, abs(a.height(*q) - a.height(*p)) / math.dist(p, q))
            got, without = _crease(a, ray, r), _crease(bare, ray, r)
            check(got < without, "the window spreads S's crease across %s's ray %.2f of the band in (%.4f, %.4f "
                  "without it)" % (name, share, got, without))
        check(worst < SLOPE_MAX, "S is continuous across %s's ray (slope %.3f)" % (name, worst))


def test_cut(a):
    """The return's end cut parallel to the landing member's arrival face, CUT_DEPTH off it: J on the line from E
    through the uncut landing, return_cut across the beam's width along that plane; and the outline window bridged
    across a corner E that points away from the root."""
    k, nxt = ARRIVAL_MOUTH, (ARRIVAL_MOUTH + 1) % len(a.seats)
    c = geom.Shell(ROOT, a.seats, a.params._replace(landing_depth=CUT_DEPTH))
    e, j0 = a.return_edge(k)
    _, j = c.return_edge(k)
    corner, normal = c.return_face(k)
    member = a.seats[nxt].members[0]
    check((corner, normal) == geom.arrival_face(member, e) and abs(math.hypot(*normal) - 1.0) < TOL
          and abs(normal[0] * member[2][0] + normal[1] * member[2][1]) < TOL,
          "the arrival face is the member's side on its corner toward E, its normal along the front face")
    off = (j[0] - corner[0]) * normal[0] + (j[1] - corner[1]) * normal[1]
    line = geom.unit2(geom._sub(j0, e))
    check(abs(off - CUT_DEPTH) < TOL and abs(geom._cross(line, geom._sub(j, e))) < TOL,
          "J lies on the line E J0, CUT_DEPTH off the arrival face (%.6f)" % off)
    check(c.tower_edge(nxt)[0] == j and c.tower_edge(nxt)[1:] == a.tower_edge(nxt)[1:], "the tower edge starts at J")
    w = 4.0
    outer, inner = c.return_cut(k, w)
    across = abs(geom._cross(geom.unit2(geom._sub(e, j)), geom._sub(inner, j)))
    toward = geom.stage_side(j, geom.unit2(geom._sub(e, j)), ROOT)
    check(outer == j and abs((inner[0] - corner[0]) * normal[0] + (inner[1] - corner[1]) * normal[1] - CUT_DEPTH) < TOL
          and abs(across - w) < TOL and geom._sub(inner, j)[0] * toward[0] + geom._sub(inner, j)[1] * toward[1] > 0,
          "the cut runs from J along the plane to the beam's inner side, its width across on the stage's side")
    ray, h = c.bearing(e), geom.TANGENT_STEP
    r = c.edge_radius(ray) - OUTLINE_BAND * CREASE_RADII[0]

    def turn(window):
        return abs(window(ray + h) - 2.0 * window(ray) + window(ray - h)) / h

    bridged, raw = turn(lambda t: c._window(t, r)), turn(lambda t: c._window_in(c.edge_radius(t), r))
    check(c._eases[k] == 0.0 and k in c._e_bridges and bridged < raw, "where E's corner points away from the root (the "
          "stand-in's) the outline window is bridged across it, not eased, turning less than following R would "
          "(%.2e, %.2e)" % (bridged, raw))


def test_window_bridge():
    """seoul_roof_window on a stand-in beak (R rising to a peak at bearing 0, then falling faster, then flat): the
    corner's rise and fall by its sign, the bridge meeting R's value and slope at both ends, the blend R on the outline
    and the bridge a band in, and E's ease nothing at its span's end."""
    def beak(a):
        return BEAK_R + BEAK_RISE * a if a < 0.0 else BEAK_R - BEAK_FALL * min(a, BEAK_END)
    h = geom.TANGENT_STEP
    check(window.corner_fall(beak, 0.0, h) > 0.0 and window.corner_rise(beak, 0.0, h) == 0.0,
          "a beak's corner falls across its ray and doesn't rise")
    b = window.bridge_of(beak, -BEAK_HALF, BEAK_HALF, h)
    ends = (abs(b.radius(0.0) - beak(-BEAK_HALF)), abs(b.radius(b.width) - beak(BEAK_HALF)))
    q = BEAK_STEP
    slopes = (abs((b.radius(q) - b.radius(0.0)) / q - BEAK_RISE), abs((b.radius(b.width) - b.radius(b.width - q)) / q))
    # Catches a bridge that jumps or turns at its ends (the window would crease S where it hands back to R).
    check(max(ends) < TOL and max(slopes) < BEAK_SLOPE_TOL, "the bridge meets R and its slope at both ends (%.2e, %.2e)"
          % (max(ends), max(slopes)))
    r, br = beak(0.0), b.radius(BEAK_HALF)
    check(window.blended(r, br, 0.0, OUTLINE_BAND) == r and window.blended(r, br, OUTLINE_BAND, 0.0) == r,
          "the blend reads R on the outline (and without a band)")
    depths = [OUTLINE_BAND * q / OPEN_DEPTHS for q in range(1, OPEN_DEPTHS + 1)]
    taken = [r - window.blended(r, br, d, OUTLINE_BAND) for d in depths]
    # Catches a blend that shuts the window short of the outline (takes back the whole depth in) or runs past the bridge.
    check(all(0.0 < t < min(d, r - br) for t, d in zip(taken, depths)) and taken == sorted(taken),
          "the blend takes back less than the depth in and the bridge's depth under R, more the deeper in (%s)"
          % ", ".join("%.3f" % t for t in taken))
    check(r - br - taken[-1] <= (r - br) * math.exp(-OUTLINE_BAND / (r - br)) + TOL,
          "a band in, the blend reads the bridge within e^(-band / its depth under R) of that depth (%.2e)"
          % (r - br - taken[-1]))
    check(window.eased(r, 1.0, BEAK_HALF, BEAK_HALF) == r and window.eased(r, 1.0, BEAK_HALF / 2, BEAK_HALF) < r,
          "E's ease takes R back inside its span and nothing at its end")


def stepped_shell(s):
    """Shell s's seats with tower 0's edge two straight stretches square to its spine's bearing, the outer STEP_OUT
    further out, stepping out on the ray at STEP_SHARE of the edge's span (a beak where the step meets the outer
    stretch, as SKY GATE's edge has), with the outline window; and the step's beak's bearing."""
    e, spine = s.edges[0], s.seats[0].spine_angle
    near = min(math.dist(ROOT, p) for p in e.chain)
    at = e.a0 + e.span * STEP_SHARE
    n = math.ceil(e.span / math.radians(STEP_DEG))
    rays = sorted({e.a0 + e.span * q / n for q in range(n + 1)} | {at, at + STEP_TURN})
    edge = [_ray_xy(s, b, (near if b <= at else near + STEP_OUT) / math.cos(b - spine)) for b in rays]
    seats = [seat._replace(edge=edge) if i == 0 else seat for i, seat in enumerate(s.seats)]
    windowed = PARAMS._replace(outline_band=OUTLINE_BAND, outline_slope=OUTLINE_SLOPE)
    return geom.Shell(ROOT, seats, windowed), at + STEP_TURN


def test_tower_bridge(s):
    """A beak inside a tower edge bridged as a return's corners are: one bridge centred on its ray, OUTLINE_BAND of arc
    each side, short of the spine; S on the outline and along the spine as without it, the crease on the ray softer;
    no bridge on tower edges without a beak."""
    check(len(s._tower_bridges) == 0, "no tower bridge where no tower edge has a beak")
    t, beak = stepped_shell(s)
    bare = stepped_shell(s)[0]
    bare._tower_bridges = []
    bs = t._tower_bridges
    half = OUTLINE_BAND / t.edge_radius(beak)
    check(len(bs) == 1 and abs(bs[0].start + bs[0].width / 2 - beak) < TOL and abs(bs[0].width - 2 * half) < TOL,
          "one bridge across the step's beak, OUTLINE_BAND of arc each side (%r)" % bs)
    spine = t.spine(0, PER_MOUTH)
    check(all(abs(t.height(*p) - DECK) < TOL for p in t.tower_edge(0)), "S on the stepped tower edge is its deck z")
    check(spine == bare.spine(0, PER_MOUTH), "the bridge leaves S along the spine as it was")
    for share in CREASE_RADII:
        r = t.edge_radius(beak - STEP_TURN) - OUTLINE_BAND * share
        got, without = _crease(t, beak, r), _crease(bare, beak, r)
        check(got < without, "the bridge spreads S's crease across the beak's ray %.2f of the band in (%.4f, %.4f "
              "without it)" % (share, got, without))


def test_arrival_outline(a):
    outline = a.outline(PER_MOUTH)
    e, j = a.return_edge(ARRIVAL_MOUTH)
    at = [m for m, p in enumerate(outline) if math.dist(p, e) < TOL]
    check(len(at) == 1 and math.dist(outline[(at[0] + 1) % len(outline)], j) < TOL, "the outline runs E then J")
    test_pieces_and_boxes(a)
    test_lattice(a)


def main():
    towers, s = build()
    w, a, keep = arrival_shell()
    test_arrival(w, a, keep)
    test_return_smooth(a)
    test_cut(a)
    test_arrival_outline(a)
    test_window_bridge()
    test_tower_bridge(s)
    test_fan(s)
    test_distances()
    test_heights(towers, s)
    test_continuity(s)
    test_outline_window(s)
    test_springs_and_edges(towers, s)
    test_keep_off(towers)
    test_lattice(s)
    test_pieces_and_boxes(s)
    if failures:
        print("%d FAILED" % len(failures))
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
