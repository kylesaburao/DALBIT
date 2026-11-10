#!/usr/bin/env python3
"""Offline test of studio/context/seoul_roof_edges.py (the stadium roof's mouth edge beams, tower edges and their
lights) on the real archive through seoul_plan's ctx and seoul_roof's shell: the rows' transform of angles() against
seoul_rows.corners, the springers' wedges on their planned corners, each end plate's outer top edge on the mouth's
edge line and square to Shell.mouth_dir, the models and their parts (the spines' uplights built from
seoul_roof.spine_curves), a repeat build writing the same tables, the tower edges' chords (a rounded corner's slivers
joined, every chord at least TOWER_CHORD_MIN, the line within TOWER_CHORD_SHIFT, the vertices outside the slot), the
mouths' light lines unbroken between the wall's shoes (each strip's centre line meeting the next one's, the strips
never overlapping, a pair of glow wedges at each bend the joints gate reads as a corner; with no shoes, one strip per
length), the breaks at the shoes (brief 56 item 41: each shoe on its pier bearing's radial, no strip within the shoe's
half-length plus LINE_REVEAL of its centre, the Soffit and uplight counts kept, every housing clear of every shoe),
and every line of the module's checks passing on its own rows.
Run from the repo root: python3 studio/context/tests/seoul_roof_edges_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
from __future__ import annotations

import math
import os
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)
import seoul_roof as roof  # noqa: E402
import seoul_roof_edge_breaks as breaks  # noqa: E402
import seoul_roof_dims as dims  # noqa: E402
import seoul_roof_edges as edges  # noqa: E402
import seoul_roof_edges_checks as edges_checks  # noqa: E402
import seoul_roof_geom as geom  # noqa: E402
import seoul_roof_ribs_corner as corner  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_plan  # noqa: E402
import seoul_stadium_checks as schecks  # noqa: E402
from seoul_plan_luau import DIGITS  # noqa: E402

TOL = 1e-6
FRAMES = (((1.0, 0.0, 0.0), (0.0, 0.0, 1.0)), ((0.0, 1.0, 0.0), (0.0, 0.0, 1.0)),
          ((0.6, 0.0, 0.8), (-0.8, 0.0, 0.6)), ((0.0, 0.0, 1.0), (1.0, 0.0, 0.0)),
          ((0.48, 0.64, 0.6), (-0.36, -0.48, 0.8)))   # unit local X and Y axes in plan, square to each other
BOX = (2.0, 3.0, 5.0)   # a test box's sx, sy, sz
PIER_STEP = 6               # without the wall's dims, test shoes on every 6 archive degrees (brief 56 item 13's grid)
SHOE_HALF = 3.0             # and a test shoe's half-length along the beam, studs

failures = []


def check(ok, what):
    if not ok:
        failures.append(what)
        print("FAIL " + what)


def make_ctx():
    plan = runpy.run_path(os.path.join(CONTEXT, "seoul_plan.py"), run_name="notmain")
    objects, constants, _ = plan["load_archive"]()
    return plan["Ctx"](objects, constants)


def _near_all(got, want):
    return len(got) == len(want) and all(min(math.dist(g, p) for g in got) < TOL for p in want)


def test_angles():
    for x, y in FRAMES:
        z = edges._cross(x, y)
        yaw, pitch, roll = edges.angles(x, y)
        w = rows.RowWriter()
        i = w.box(0.0, 0.0, 0.0, BOX[0], BOX[1], BOX[2], yaw, pitch, roll, finish=rows.FINISH_PALETTE + dims.OAK,
                  model=0)
        want = [tuple(x[k] * sx * BOX[0] / 2 + y[k] * sy * BOX[2] / 2 + z[k] * sz * BOX[1] / 2 for k in range(3))
                for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
        check(_near_all(w.corners(i), want), "angles(%s, %s) puts a box's corners on its axes" % (x, y))


def test_springers(w, rec, p):
    for m in p.mouths:
        idx = rec.parts[m.name][edges.C_SPRINGER]
        wedges = [wd for e in m.ends for wd in e.wedges]
        check(len(idx) == len(wedges), "%s: a row per springer wedge" % m.name)
        for i, wd in zip(idx, wedges):
            y, z = edges._unit(edges._sub(wd.u, wd.r)), edges._unit(edges._sub(wd.r, wd.f))
            x = edges._mul(edges._cross(y, z), wd.thick / 2)
            want = [edges._add(q, edges._mul(x, s)) for q in (wd.r, wd.u, wd.f) for s in (-1, 1)]
            check(_near_all(w.corners(i), want), "%s: springer row %d on its triangle" % (m.name, i))


def test_ends(shell, p):
    n = dims.EDGE_SAMPLES
    for m in p.mouths:
        k = m.k
        line = shell.mouth(k, n)
        sides = ((line[0], shell.mouth_dir(k, geom.LEFT)),
                 (line[n], shell.mouth_dir((k + 1) % len(shell.seats), geom.RIGHT)))
        for e, (edge_pt, d) in zip(m.ends, sides):
            out = (e.face[0] - e.inward[0] * dims.EDGE_W / 2, e.face[1] - e.inward[1] * dims.EDGE_W / 2,
                   e.face[2] + dims.EDGE_H / 2)
            check(math.dist(out, edge_pt) < TOL, "%s %s: the end face's outer top edge on the mouth's edge line "
                  "(%.6f off)" % (e.tower, e.role, math.dist(out, edge_pt)))
            check(math.dist(e.dir, d) < TOL, "%s %s: the end square to Shell.mouth_dir" % (e.tower, e.role))
            check(abs(e.inward[0] * e.dir[0] + e.inward[1] * e.dir[1]) < TOL, "%s %s: inward is square to the dir"
                  % (e.tower, e.role))
    frames = edges.end_frames(shell, dims)
    order = [(f.tower, f.role) for f in frames]
    want = [(s.key, role) for s in shell.seats for role in (edges.ROLE_EDGE_L, edges.ROLE_EDGE_R)]
    check(order == want, "end_frames in the springs' order: %s" % order)


def test_models(w, rec, shell, curves):
    keys = [s.key for s in shell.seats]
    n = len(keys)
    want = [edges.MODEL_MOUTH % (keys[k], keys[(k + 1) % n]) for k in range(n)] + [edges.MODEL_TOWER % key
                                                                                  for key in keys]
    want += [edges.MODEL_SPINE % c[roof.K_TOWER] for c in curves]
    check(list(rec.models) == want, "the models: %s" % list(rec.models))
    for name, comps in rec.parts.items():
        total = sum(len(v) for v in comps.values())
        check(0 < total <= edges_chunk(), "%s holds %d parts" % (name, total))
    again = rows.RowWriter()
    edges.emit(again, shell, dims, curves)
    check(again.tables() == w.tables(), "a second build writes the same tables")


def edges_chunk():
    plan = runpy.run_path(os.path.join(CONTEXT, "seoul_plan.py"), run_name="notmain")
    return plan["CHUNK"]


def test_checks(ctx, shell, w):
    lines = edges.checks(ctx, w.tables(), shell, dims)
    check(len(lines) > 0, "the module's checks report lines")
    for ok, msg in lines:
        check(ok, msg)


def test_piece_slivers():
    """A mitred quad that barely turns fills as boxes and full wedges only: the sliver wedge (a leg under the coplanar
    tolerance) is left out."""
    tiny = edges.schecks.COPLANAR_TOL / 10
    kw = {"finish": rows.FINISH_PALETTE + dims.OAK, "model": 0}
    w = rows.RowWriter()
    got = edges._piece_rows(w, [(0.0, 0.0), (10.0, 0.0), (10.0 + tiny, 3.0), (0.0, 3.0)], 0.0, 8.0, kw)
    kinds = [row[0] for row in rows.reader(w.tables()).decoded()[rows.KEY_PARTS]]
    check(len(got) == 1 and kinds == ["box"], "a barely-turning quad is one box, no sliver wedge (%s)" % kinds)
    w = rows.RowWriter()
    edges._piece_rows(w, [(0.0, 0.0), (10.0, 0.0), (11.0, 3.0), (0.0, 3.0)], 0.0, 8.0, kw)
    kinds = [row[0] for row in rows.reader(w.tables()).decoded()[rows.KEY_PARTS]]
    check(sorted(kinds) == ["box", "wedge"], "a turning quad keeps its wedge (%s)" % kinds)


ARC_R = 2.0          # a test corner's radius about its centre (the slot's width off a tower corner)
ARC_STEP = 2.0       # degrees between a test corner's sliver points
RUN = 20.0           # a test corner's straight chords either side


def _rounded(turn):
    """A chain turning right by turn degrees round (0, 0) at ARC_R in ARC_STEP slivers, RUN straight either side."""
    pts = []
    n = max(1, round(turn / ARC_STEP))
    for k in range(n + 1):
        a = math.radians(90.0 - turn * k / n)
        pts.append((ARC_R * math.cos(a), ARC_R * math.sin(a)))
    d0 = (1.0, 0.0)
    a1 = math.radians(-turn)
    d1 = (math.cos(a1), math.sin(a1))
    return [(pts[0][0] - d0[0] * RUN, pts[0][1])] + pts + [(pts[-1][0] + d1[0] * RUN, pts[-1][1] + d1[1] * RUN)]


def test_chords(shell):
    for turn in (12.0, 60.0, 90.0):
        chain = _rounded(turn)
        out = edges.chords(chain)
        lengths = [math.dist(a, b) for a, b in zip(out, out[1:])]
        check(min(lengths) >= edges.TOWER_CHORD_MIN - TOL, "a %g degree corner's chords at least %g (%s)" % (
            turn, edges.TOWER_CHORD_MIN, ["%.2f" % x for x in lengths]))
        check(out[0] == chain[0] and out[-1] == chain[-1], "a %g degree corner keeps the chain's ends" % turn)
        check(edges._shift(chain, out) <= edges.TOWER_CHORD_SHIFT, "a %g degree corner moves the line %.3f (at most "
              "%g)" % (turn, edges._shift(chain, out), edges.TOWER_CHORD_SHIFT))
        check(min(math.hypot(v[0], v[1]) for v in out) >= ARC_R - TOL, "a %g degree corner's vertices stay outside "
              "its arc" % turn)
    for i, seat in enumerate(shell.seats):
        out = edges.chords(shell.tower_edge(i))
        inner = [math.dist(a, b) for a, b in zip(out[1:-1], out[2:-1])]
        least = min(inner, default=math.inf)
        check(least >= edges.TOWER_CHORD_MIN - TOL, "%s's tower edge: its inner chords at least %g (least %.3f)" % (
            seat.key, edges.TOWER_CHORD_MIN, least))


def _fill_solid(wd):
    """A glow wedge or pad (edges.Wedge) as the joints gate reads it: its box and that it is a wedge."""
    y, z = edges._unit(edges._sub(wd.u, wd.r)), edges._unit(edges._sub(wd.r, wd.f))
    c = edges._mul(edges._add(wd.u, wd.f), 0.5)
    return (corner.box(c, edges._cross(y, z), y, wd.thick, math.dist(wd.r, wd.f), math.dist(wd.r, wd.u)), True)


def _strip_row(ab):
    w = rows.RowWriter()
    i = w.member(*ab[0], *ab[1], dims.EDGE_LIGHT_W, dims.EDGE_LIGHT_T, finish=rows.FINISH_PALETTE + dims.GLOW, model=0)
    return w.part(i)


def test_light_lines(p, half):
    """Each mouth's light line is unbroken between the shoes' breaks (two strips further apart than a shoe's half-length
    half stand either side of a break): at every station the strips' centre lines meet and the two strips don't
    overlap; on a bend the joints gate reads as straight on neither passes the bisector; at a corner bend the gate's
    gap (Kit.Joint.audit's corner, seoul_roof_ribs_corner) is within JOINT_TOL with the glow wedges and pads as solids.
    With no shoes (half 0) the line has a strip under every length and a corner bend."""
    for m in p.mouths:
        corners = 0
        solids = [_fill_solid(wd) for wd in m.fills]
        if half == 0.0:
            check(len(m.strips) == len(m.lengths), "%s: no shoes, a strip under each length" % m.name)
        for j, (sa, sb) in enumerate(zip(m.strips, m.strips[1:])):
            if half > 0.0 and math.dist(sa[1], sb[0]) > half:
                continue
            a, b = edges._unit(edges._sub(sa[1], sa[0])), edges._unit(edges._sub(sb[1], sb[0]))
            gap, meet = edges_checks._line_gap(sa[0], a, sb[0], b)
            pair = [_strip_row(sa), _strip_row(sb)]
            apart = len(schecks.solids(pair, rows.corners, tol=edges.JOINT_TOL)["offenders"]) == 0
            check(gap <= edges.JOINT_TOL and apart, "%s station %d: the strips' centre lines meet (%.5f apart) and the "
                  "strips don't overlap (%s)" % (m.name, j + 1, gap, apart))
            if edges._straight_on(a, b, dims):
                nb = edges._unit(edges._add(a, b))
                past = max(edges._dot(edges._sub(sa[1], meet), nb) + edges._half(a, nb, dims),
                           -edges._dot(edges._sub(sb[0], meet), nb) + edges._half(b, nb, dims))
                check(past <= TOL, "%s station %d: neither strip past the bisector (%.6f)" % (m.name, j + 1, past))
                continue
            corners += 1
            boxes = [corner.read(r, rows.corners, DIGITS) for r in pair]
            seen = [g for g in (corner.corner(boxes[0], boxes[1], edges.JOINT_TOL, edges.JOINT_SECTION),
                                corner.corner(boxes[1], boxes[0], edges.JOINT_TOL, edges.JOINT_SECTION)) if g is not None]
            worst = max((g.gap(solids) for g in seen), default=0.0)
            check(worst <= edges.JOINT_TOL, "%s station %d: the gate's corner gap %.4f within JOINT_TOL"
                  % (m.name, j + 1, worst))
        check(len(m.fills) >= corners and (corners > 0 or half > 0.0), "%s: %d glow wedges and pads at its %d corner "
              "bends" % (m.name, len(m.fills), corners))


def _beam(m):
    """A mouth's axis as seoul_roof_edges lays the shoes on it, and its marks."""
    axis = [m.ends[0].face, m.lengths[0][0]] + [jt.at for jt in m.joints] + [m.lengths[-1][1], m.ends[1].face]
    return axis, breaks.marks(axis)


def _span(axis, at, ab):
    """A strip's or housing's two ends along the beam, both read on the segment nearest its middle in plan (as the
    module reads each on its own length's segment), in order."""
    mid = [(ab[0][c] + ab[1][c]) / 2 for c in range(3)]

    def plan_gap(i):
        p = mid
        a, b = axis[i], axis[i + 1]
        d = (b[0] - a[0], b[1] - a[1])
        t = max(0.0, min(1.0, ((p[0] - a[0]) * d[0] + (p[1] - a[1]) * d[1]) / (d[0] ** 2 + d[1] ** 2)))
        return math.hypot(p[0] - a[0] - t * d[0], p[1] - a[1] - t * d[1])
    i = min(range(len(axis) - 1), key=plan_gap)
    return tuple(sorted((breaks.along(axis, at, i, ab[0]), breaks.along(axis, at, i, ab[1]))))


def test_wall_shoes():
    """wall_shoes reads the wall's dims (its pier bearings turned to plan, its SHOE_HALF_ALONG) when they are written;
    without them the shoes are NO_SHOES and these tests lay their own."""
    wall = edges.stadium.sibling(edges.WALL_DIMS, log=None)
    got = edges.wall_shoes()
    if wall is None:
        check(got == breaks.NO_SHOES, "no wall dims: no shoes")
        return breaks.Shoes(tuple(b + seoul_plan.PLAN_FROM_ARCHIVE for b in range(0, 360, PIER_STEP)), SHOE_HALF)
    want = tuple(b + seoul_plan.PLAN_FROM_ARCHIVE for b in wall.pier_bearings())
    check(got == breaks.Shoes(want, wall.SHOE_HALF_ALONG), "wall_shoes reads the wall's pier bearings and shoe")
    return got


def test_breaks(shell, shoes, whole, p):
    """The line breaks at each shoe and the housings slide clear of them (brief 56 item 41)."""
    reach = shoes.half + edges.LINE_REVEAL
    for m0, m in zip(whole.mouths, p.mouths):
        axis, at = _beam(m)
        check(len(m.shoes) > 0, "%s: shoes on the beam (%d)" % (m.name, len(m.shoes)))
        for s in m.shoes:
            i = max(k for k in range(len(at) - 1) if at[k] <= s)
            t = (s - at[i]) / (at[i + 1] - at[i])
            q = [axis[i][c] + (axis[i + 1][c] - axis[i][c]) * t for c in range(2)]
            deg = math.degrees(math.atan2(q[1] - shell.root[1], q[0] - shell.root[0]))
            off = min(abs((deg - a + 180.0) % 360.0 - 180.0) for a in shoes.angles)
            check(off < TOL, "%s: the shoe at %.2f along stands on a pier bearing's radial (%.2g degrees off)"
                  % (m.name, s, off))
        worst = math.inf
        for ab in m.strips:
            lo, hi = _span(axis, at, ab)
            for s in m.shoes:
                worst = min(worst, max(lo - s, s - hi))
        check(worst >= reach - TOL, "%s: every strip at least %.3f along the beam from a shoe's centre (the shoe's "
              "half-length plus LINE_REVEAL %.3f)" % (m.name, worst, reach))
        check(len(m.lit) == len(m0.lit), "%s: %d Soffit lights, as unbroken (%d)" % (m.name, len(m.lit), len(m0.lit)))
        check(len(m.uplights) == len(m0.uplights), "%s: %d uplights, as unbroken" % (m.name, len(m.uplights)))
        clear = math.inf
        for ab in m.uplights:
            lo, hi = _span(axis, at, ab)
            for s in m.shoes:
                clear = min(clear, max(lo - s, s - hi) - shoes.half)
        check(clear >= edges.LINE_REVEAL - TOL, "%s: every uplight housing at least %.3f along the beam off a shoe "
              "(LINE_REVEAL %g)" % (m.name, clear, edges.LINE_REVEAL))
    gone = edges.plan(shell, dims, None, breaks.Shoes(shoes.angles, 0.0))
    check(all(len(m.strips) > len(m.lengths) for m in gone.mouths), "a shoe with no length still breaks the line")


def main():
    test_piece_slivers()
    ctx = make_ctx()
    shell = roof.shell(ctx)
    w = rows.RowWriter()
    curves = roof.spine_curves(ctx)
    rec, built = edges.emit(w, shell, dims, curves)
    shoes = test_wall_shoes()
    p = edges.plan(shell, dims, curves, shoes)
    whole = edges.plan(shell, dims, curves, breaks.NO_SHOES)
    test_angles()
    test_springers(w, rec, built)
    test_ends(shell, built)
    test_chords(shell)
    test_light_lines(whole, 0.0)
    test_light_lines(p, shoes.half)
    test_breaks(shell, shoes, whole, p)
    test_models(w, rec, shell, curves)
    test_checks(ctx, shell, w)
    if failures:
        print("%d FAILED" % len(failures))
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
