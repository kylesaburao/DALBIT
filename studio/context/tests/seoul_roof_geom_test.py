#!/usr/bin/env python3
"""Offline test of studio/context/seoul_roof_geom.py on three stand-in hexagonal towers round a root: the surface's
heights (the centre, the tower edges, the mouths' crowns), its continuity and its normals' continuity inside the
smoothing radius, the springs on the faces, the tower edges (their points and chords) slot off the towers and a tower
edge kept a gap off a member standing in front of its tower (slot_edge's keep_off), the rib families entering by their
own towers and crossing, the nodes on both ribs and on the surface, the convex pieces tiling the outline, the boxes, the
raised tiles' density and the prism distance.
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

failures = []


def check(ok, what):
    if not ok:
        failures.append(what)
        print("FAIL " + what)


def hexagon(deg):
    a = math.radians(deg)
    c = (ROOT[0] + TOWER_R * math.cos(a), ROOT[1] + TOWER_R * math.sin(a))
    return [(c[0] + TOWER_SIZE * math.cos(a + 2 * math.pi * k / TOWER_SIDES),
             c[1] + TOWER_SIZE * math.sin(a + 2 * math.pi * k / TOWER_SIDES)) for k in range(TOWER_SIDES)]


def build():
    towers, seats = [], []
    for n, deg in enumerate(BEARINGS):
        poly = hexagon(deg)
        a, h = math.radians(deg), math.radians(HALF_DEG)
        face = geom.near_chain(ROOT, poly, a - h, a + h)
        edge = geom.slot_edge(ROOT, [poly], a - h, a + h, SLOT, math.radians(STEP_DEG), SAG)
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
        least = min(geom.chord_clear([poly], a, b) for a, b in zip(edge, edge[1:]))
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
    box = geom.rect_corners((ROOT[0] + near * math.cos(a), ROOT[1] + near * math.sin(a)), MEMBER_DEPTH, MEMBER_WIDTH,
                            math.degrees(a))
    edge = geom.slot_edge(ROOT, [poly], a - h, a + h, SLOT, math.radians(STEP_DEG), SAG, [(box, MEMBER_GAP)])
    to_box = [geom.polygon_distance(box, p) for p in edge]
    check(min(to_box) >= MEMBER_GAP - 1e-5 and abs(min(to_box) - MEMBER_GAP) < 1e-5,
          "keep_off: the tower edge's points stay at least the member's gap off it and touch it (least %.5f)"
          % min(to_box))
    least = min(geom.chord_clear([box], p, q) for p, q in zip(edge, edge[1:]))
    check(least >= MEMBER_GAP - SAG, "keep_off: the chords stay the member's gap off it (least %.5f)" % least)
    to_tower = [geom.polygon_distance(poly, p) for p in edge]
    check(min(to_tower) >= SLOT - 1e-5, "keep_off: the edge stays the slot off the tower (least %.5f)" % min(to_tower))
    check(sum(1 for d in to_tower if abs(d - SLOT) < 1e-5) > 0, "keep_off: away from the member the edge is the slot "
          "off the tower")


def test_lattice(s):
    lobes = geom.ribs(s, PER_MOUTH)
    for k, (first, second) in enumerate(lobes):
        check(len(first) > 0 and len(second) > 0, "lobe %d has both families" % k)
        n = len(s.seats)
        for fam, tower in ((first, k), (second, (k + 1) % n)):
            check(all(ln.start in ((geom.TOWER_KIND, tower), (geom.MOUTH_KIND, k)) for ln in fam),
                  "lobe %d's family from tower %d starts on its edge or the mouth" % (k, tower))
            check(fam[0].start == (geom.TOWER_KIND, tower), "lobe %d's family from tower %d starts by its edge"
                  % (k, tower))
            check(all(s.inside(*ln.a) and s.inside(*ln.b) for ln in fam), "lobe %d's ribs stay on the roof" % k)
        nodes = geom.crossings(k, first, second)
        check(len(nodes) > len(first), "lobe %d's families cross into a lattice (%d nodes)" % (k, len(nodes)))
        for nd in nodes:
            for ln in (first[nd.first], second[nd.second]):
                check(abs(geom.polygon_distance([ln.a, ln.b], nd.xy)) < 1e-6, "node %r lies on its ribs" % (nd.xy,))
            z = s.point(*nd.xy)[2]
            check(abs(z - s.height(*nd.xy)) < TOL, "node lifted onto S")
    courses = geom.courses(s, 4, PER_MOUTH)
    check(sum(len(f) for lobe in courses for f in lobe) > 3 * sum(len(f) for lobe in lobes for f in lobe),
          "the courses subdivide the ribs' pencils")


def test_pieces_and_boxes(s):
    outline = s.outline(PER_MOUTH)
    pieces = geom.convex_pieces(ROOT, outline)
    area = sum(geom.polygon_area(p) for p in pieces)
    check(abs(area - geom.polygon_area(outline)) < 1e-6 * area, "the convex pieces tile the outline")
    check(all(len(p) >= 3 and geom.convex_ccw(p) for p in pieces), "every piece is convex and CCW")
    pts = [(1.0, 2.0, 3.0), (5.0, -1.0, 7.0), (-2.0, 4.0, 0.0)]
    c, size = geom.box_around(pts, 30.0, (0.5, 0.5, 0.5))
    corners = geom.rect_corners((c[0], c[1]), size[0], size[1], 30.0)
    check(all(geom.polygon_distance(corners, p[:2]) < 0 and abs(p[2] - c[2]) < size[2] / 2 for p in pts),
          "box_around holds its points")
    a = (geom.rect_corners((0.0, 0.0), 2.0, 2.0, 0.0), 0.0, 1.0)
    b = (geom.rect_corners((5.0, 0.0), 2.0, 2.0, 0.0), 4.0, 5.0)
    check(abs(geom.prism_distance(a, b) - math.hypot(3.0, 3.0)) < TOL, "prism distance: plan and height gaps")
    check(geom.prism_distance(a, a) == 0.0, "prism distance: overlap is 0")
    m = 7
    hits = sum(geom.raised(i, j, 1, 3, m) for i in range(70) for j in range(70))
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


def main():
    towers, s = build()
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
