#!/usr/bin/env python3
"""The megaframe's node levels and vertex lines (brief 42, s4; answers 69 to 74): the heights and the loft vertices
seoul_towers_frame.py sets its nodes on, decided per tower in its SPEC and apart from the loft's rings, so a finer
loft (a smooth twist, curves) doesn't make every loft ring a node level. Pure: a tower record
(seoul_towers.tower_records: centre, sides, rings, top) and the frame's per-tower spec in, numbers out.

A spec's levels (its LEVELS entry):
    RINGS: a level at every loft ring's z, in order (each ring section a frame section);
    a step in studs (a number above 0): levels from the first ring's z to the loft's top, the height divided evenly
        into the fewest sections no taller than the step; the first level is the first ring's z and the last the
        top's, exactly.
A spec's vertices (its VERTICES entry), the loft vertices that carry frame lines, as the frame's vertices 0..n - 1
in the loft's order:
    a stride (an int dividing the loft's sides): every stride-th loft vertex from vertex 0 (EVERY_VERTEX: all);
    a tuple of loft vertex indices, rising, each once (for example a 32-vertex loft's 4 chamfer corners).

API
    levels(record, spec) -> [z, ...]
    steps(z0, z1, step) -> [z0, ..., z1]: z0 to z1 divided evenly into the fewest sections no taller than step (a
        step's levels, and any line's own levels between two heights)
    level_polygon(record, z) -> [(x, y), ...]: the loft's polygon at z: a ring's own vertices when z is a ring's z,
        else seoul_towers.envelope(record, z) (the archive's stitching between the rings round z)
    polygons(record, zs) -> [level_polygon(record, z) for z in zs]
    frame_vertices(record, spec) -> [loft vertex index, ...]
    loft_span(vertices, sides, span) -> the most loft facets a frame member crosses that spans `span` frame facets
    foot_level(zs, clear, every) -> the frame's lowest level: the first index that is a multiple of `every` whose z
        is above `clear`
    chord_bulges(record, zs, polys, vertices) -> [(bulge, turn), ...]: per loft ring strictly between two levels and
        per frame vertex, how far the loft's vertex line stands out past the straight chord between the levels'
        vertices (along the ring vertex's radial off the tower's axis, studs), and `turn`, 1 less the dot of that
        radial with the chord's mix of the levels' radials, so a node offset `off` out stands bulge + off * turn
        past the chord there (the vertex line is straight between rings, so its rings are where it stands out
        most). Empty with levels on the rings.
    chord_offset(base, bulges) -> the least offset at or above base at which every vertex line's chord stands at
        least base past the loft at each ring between its levels: the largest fixed point (base + bulge) /
        (1 - turn); base without bulges

The suite: python3 studio/context/tests/seoul_towers_frame_test.py
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towers as ST  # noqa: E402

LEVELS = "levels"              # a spec's levels entry
VERTICES = "vertices"          # a spec's vertices entry
RINGS = "rings"                # levels on every loft ring
EVERY_VERTEX = 1               # the stride that keeps every loft vertex
MIN_VERTICES = 3               # a frame needs at least a triangle of vertex lines to stand round its tower


def _fail(what):
    raise ValueError("seoul_towers_frame_levels: " + what)


def levels(record, spec):
    rings = record["rings"]
    choice = spec[LEVELS]
    if choice == RINGS:
        return [z for z, _ in rings]
    if isinstance(choice, bool) or not isinstance(choice, (int, float)) or not choice > 0:
        _fail("%s's %s is %r: %r or a step in studs above 0" % (record["key"], LEVELS, choice, RINGS))
    return steps(rings[0][0], rings[-1][0], choice)


def steps(z0, z1, step):
    n = max(1, math.ceil((z1 - z0) / step))
    return [z0] + [z0 + (z1 - z0) * j / n for j in range(1, n)] + [z1]


def level_polygon(record, z):
    for zr, pts in record["rings"]:
        if zr == z:
            return pts
    return ST.envelope(record, z)


def polygons(record, zs):
    return [level_polygon(record, z) for z in zs]


def frame_vertices(record, spec):
    sides, choice = record["sides"], spec[VERTICES]
    if isinstance(choice, int) and not isinstance(choice, bool):
        if choice < 1 or sides % choice != 0 or sides // choice < MIN_VERTICES:
            _fail("%s's stride %d doesn't divide its %d sides into at least %d lines"
                  % (record["key"], choice, sides, MIN_VERTICES))
        return list(range(0, sides, choice))
    out = list(choice)
    if (len(out) < MIN_VERTICES or any(not isinstance(v, int) for v in out) or out != sorted(set(out))
            or out[0] < 0 or out[-1] >= sides):
        _fail("%s's %s %r: at least %d rising loft vertex indices below %d"
              % (record["key"], VERTICES, choice, MIN_VERTICES, sides))
    return out


def loft_span(vertices, sides, span):
    n = len(vertices)
    return max((vertices[(k + span) % n] - vertices[k]) % sides for k in range(n))


def _radial(centre, p):
    dx, dy = p[0] - centre[0], p[1] - centre[1]
    d = math.hypot(dx, dy)
    if d == 0:
        _fail("a loft vertex on the tower's axis has no radial")
    return dx / d, dy / d


def chord_bulges(record, zs, polys, vertices):
    c = record["centre"]
    out = []
    for i in range(len(zs) - 1):
        za, zb = zs[i], zs[i + 1]
        for zr, ring in record["rings"]:
            if not za < zr < zb:
                continue
            t = (zr - za) / (zb - za)
            for v in vertices:
                a, b, r = polys[i][v], polys[i + 1][v], ring[v]
                ra, rb, rr = _radial(c, a), _radial(c, b), _radial(c, r)
                chord = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
                mix = (ra[0] + (rb[0] - ra[0]) * t, ra[1] + (rb[1] - ra[1]) * t)
                bulge = (r[0] - chord[0]) * rr[0] + (r[1] - chord[1]) * rr[1]
                out.append((bulge, 1 - (mix[0] * rr[0] + mix[1] * rr[1])))
    return out


def chord_offset(base, bulges):
    off = base
    for bulge, turn in bulges:
        if turn >= 1:
            _fail("a vertex line turns a quarter or more between two levels: the levels are too far apart")
        off = max(off, (base + bulge) / (1 - turn))
    return off


def foot_level(zs, clear, every):
    for i in range(0, len(zs), every):
        if zs[i] > clear:
            return i
    _fail("no level above %s at a multiple of %d (levels %d)" % (clear, every, len(zs)))
