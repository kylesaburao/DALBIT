#!/usr/bin/env python3
"""Offline test of studio/context/seoul_roof_ribs.py (the stadium roof's oak lattice) on the real archive through
seoul_plan's ctx and the roof's facade (seoul_roof.inputs, with whatever towers the branch has): the row transform's
angles against seoul_rows.corners, the node's tenon ends clear of its bolt caps at every crossing angle, build writing
nothing without the spine curves and the whole lattice with them (models under the chunk cap, ids stable, every part
off the crown hub, inside the outline, every end on what it meets; seoul_roof_ribs_layout's lattice), the fit to S from
under (seoul_roof_ribs_follow, on synthetic surfaces), and the module's own checks all passing on the built rows.
Run from the repo root: python3 studio/context/tests/seoul_roof_ribs_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
from __future__ import annotations

import math
import os
import random
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)
import seoul_roof as roof  # noqa: E402
import seoul_roof_dims as dims  # noqa: E402
import seoul_roof_edges as edges  # noqa: E402
import seoul_roof_geom as geom  # noqa: E402
import seoul_roof_ribs as ribs  # noqa: E402
import seoul_roof_ribs_cross as cross  # noqa: E402
import seoul_roof_ribs_follow as follow  # noqa: E402
import seoul_roof_ribs_layout as layout  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402

TOL = 1e-6
SEED = 121                # the random frames' seed (answer 121's lattice)
FRAMES = 200
ANGLE_STEPS = 90          # crossing angles sampled from 0 to 90 degrees
QUARTER = 90.0
CREASE_X, CREASE_SLOPE = 13.0, 0.5   # test_follow's V hollow
INFO_PREFIX = "roof lattice"   # the start of the checks' part count line
META = "meta"             # a Parts row's Meta field (seoul_rows.FIELDS)

failures = []


def check(ok, what):
    if not ok:
        failures.append(what)
        print("FAIL " + what)


def make_ctx():
    plan = runpy.run_path(os.path.join(CONTEXT, "seoul_plan.py"), run_name="notmain")
    objects, constants, _ = plan["load_archive"]()
    return plan["Ctx"](objects, constants)


def _unit(v):
    n = math.sqrt(sum(c * c for c in v))
    return tuple(c / n for c in v)


def _cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def test_angles():
    rnd = random.Random(SEED)
    worst = 0.0
    for _ in range(FRAMES):
        ex = _unit([rnd.uniform(-1, 1) for _ in range(3)])
        ey = _unit(_cross(ex, _unit([rnd.uniform(-1, 1) for _ in range(3)])))
        ez = _cross(ex, ey)
        size = (rnd.uniform(1, 9), rnd.uniform(1, 9), rnd.uniform(1, 9))
        c = (rnd.uniform(-50, 50), rnd.uniform(-50, 50), rnd.uniform(-50, 50))
        p = layout.Part(rows.SHAPE_BOX, c, size[0], size[1], size[2], ex, ey, "", "", "", "", ("", 0, 0))
        got = rows.corners(layout.part_row(p))
        k = 0
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    want = [c[i] + sx * size[0] / 2 * ex[i] + sy * size[2] / 2 * ey[i] + sz * size[1] / 2 * ez[i]
                            for i in range(3)]
                    worst = max(worst, math.dist(want, got[k]))
                    k += 1
    check(worst < TOL, "angles() puts every corner where its frame does (worst %.2g)" % worst)


def test_node_clearance():
    sz = layout.sizes(dims)
    bolts = [(i * sz.bolt_at, j * sz.bolt_at) for i in (-1, 1) for j in (-1, 1)]
    reach = sz.node_tenon_w / math.sqrt(2)
    worst = math.inf
    for step in range(ANGLE_STEPS + 1):
        a = math.radians(QUARTER * step / ANGLE_STEPS)
        ends = [(-sz.node_tenon_off, 0.0), (sz.node_tenon_off * math.cos(a), sz.node_tenon_off * math.sin(a))]
        for e in ends:
            worst = min(worst, min(math.dist(e, b) - reach - sz.bolt_d / 2 for b in bolts))
            worst = min(worst, sz.node_w / 2 - max(abs(e[0]), abs(e[1])) - reach)
        worst = min(worst, math.dist(ends[0], ends[1]) - 2 * reach)
    check(worst > 0, "a node's tenon ends clear its bolt caps, each other and its edges at any crossing angle (least "
                     "clearance %.3f)" % worst)


def _crease(x, y):
    """A V hollow in x at CREASE_X, flat in y."""
    return abs(x - CREASE_X) * CREASE_SLOPE


def test_follow():
    along_x = lambda s: (s, 0.0)
    ss = follow.rise_split(_crease, along_x, 0.0, 40.0, 0.4, layout.RIB_RISE)
    check(len(ss) == 3 and abs(ss[1] - CREASE_X) < TOL * 1000,
          "a crease takes one station on its line (%s)" % ss)
    bowl = lambda x, y: (x - 20.0) ** 2 / 100.0
    ss = follow.rise_split(bowl, along_x, 0.0, 40.0, 0.4, layout.RIB_RISE)
    worst = max(z0 + (z1 - z0) * f - bowl(a + (b - a) * f, 0.0)
                for a, b in zip(ss, ss[1:]) for z0, z1 in [(bowl(a, 0.0), bowl(b, 0.0))]
                for f in (k / 8 for k in range(1, 8)))
    check(worst <= layout.RIB_RISE, "over a hollow no chord stands past the rise (%.4f)" % worst)
    dome = lambda x, y: -(x * x) / 100.0
    flat = lambda x, y: 0.0
    x, up, pivot = (1.0, 0.0, 0.0), (0.0, 0.0, 1.0), (0.0, 0.0, -3.0)
    tops = [(float(k), 0.0, 0.0) for k in range(1, 21)]
    check(follow.pitch_down(flat, tops, pivot, x, up, layout.RIB_RISE) == 0.0, "a run already under S doesn't turn")
    angle = follow.pitch_down(dome, tops, pivot, x, up, layout.RIB_RISE)
    moved = [follow.turned(q, pivot, x, up, angle) for q in tops]
    worst = max(q[2] - dome(q[0], q[1]) for q in moved[len(moved) // 8:])
    check(angle > 0.0 and worst <= 0.2, "a run past a dome turns tip down to keep under it (%.3f)" % worst)
    turn = follow.Turn(pivot, x, up, angle, 3.0)
    base = follow._at(turn.centre(10.0), (turn.along2(), -5.0), (turn.up2(), -1.5))
    want = follow._at(pivot, (x, -turn.back()))
    check(math.dist(base, want) < TOL, "a turned wedge's base bottom stays on the drawn back piece end")


def _piece_ends(parts):
    return [((p.c[0] + k * p.ex[0] * p.sx / 2, p.c[1] + k * p.ex[1] * p.sx / 2), geom.unit2((p.ex[0], p.ex[1])))
            for p in parts for k in (-1.0, 1.0)]


def test_uncrossed():
    """seoul_roof_ribs_cross.uncrossed finds a stretch with no crossing and takes its bearing from a steep one."""
    steep, shallow = (math.sqrt(0.5), math.sqrt(0.5)), (1.0, 0.0)
    limit = cross.UNCROSSED_PITCHES * dims.RIB_PITCH
    pts = [(10.0, steep), (10.0 + limit / 2, shallow), (10.0 + limit * 2, steep)]
    got = cross.uncrossed((0.0, 10.0 + limit * 3), pts, limit, (1.0, 0.0), 0.5)
    check(len(got) == 1 and got[0][2] == steep, "an uncrossed stretch is found, bearing from a steep crossing (%s)" % got)


def check_crossed(shell, lat):
    """No stretch of either family's ribs runs longer than UNCROSSED_PITCHES pitches with no crossing: a first
    family rib over its built extent, a second family rib within each of its runs (seoul_roof_ribs_cross.runs)."""
    by_sid = {}
    for p in lat.parts:
        if p.component == layout.C_RIB:
            by_sid.setdefault(p.sid, []).append(p)
    limit = cross.UNCROSSED_PITCHES * dims.RIB_PITCH
    reach = dims.RIB_W + dims.RIB_H
    bad = []
    for k, families in enumerate(geom.ribs(shell, dims.EDGE_SAMPLES)):
        for fam, lines in zip((layout.FIRST, layout.SECOND), families):
            prefix = "house.roof.rib.%d." % k
            others = _piece_ends([p for sid, ps in by_sid.items() if sid.startswith(prefix)
                                  and int(sid.split(".")[4]) != fam for p in ps])
            for line in lines:
                own = by_sid.get(layout.RIB_ID % (k, fam, line.index), [])
                if len(own) == 0:
                    continue
                r = layout.RibLine(k, fam, line.index, line, geom.unit2((line.b[0] - line.a[0], line.b[1] - line.a[1])),
                                   math.dist(line.a, line.b), None, None)
                extents = cross.runs(r, own, dims.RIB_W)
                if fam == layout.FIRST:
                    extents = [(extents[0][0], extents[-1][1])]
                found = cross.crossings(r, others, reach)
                for extent in extents:
                    bad += [(k, fam, line.index, round(a), round(b)) for a, b, _ in
                            cross.uncrossed(extent, found, limit, r.d, 0.0)]
    check(len(bad) == 0, "no rib of either family runs %g studs with no crossing (%d stretches: %s)"
          % (limit, len(bad), bad[:6]))


def test_build(ctx):
    ins = roof.inputs(ctx)
    w = ctx.rows()
    ribs.build(w, ins.shell, dims)
    check(w.count() == 0, "build without the spine curves writes nothing (%d parts)" % w.count())
    curves = roof.spine_curves_of(ins)
    check(ribs.sections(curves) == [tuple(x) for x in ins.spine_section], "the spine curves carry the sections")
    lat = layout.lattice(ins.shell, dims, ins.spine_section)
    built = ctx.rows()
    edges.emit(built, ins.shell, dims, None)
    fills = [layout.part_row(p) for p in lat.parts if p.component == layout.C_FILL]
    meet = sc.solids(fills + [built.part(i) for i in range(1, built.count() + 1)], rows.corners)["offenders"]
    check(not any(i <= len(fills) < j for i, j, _ in meet), "no fill meets an edge's built row: they're shortened clear")
    w = ctx.rows()
    ribs.build(w, ins.shell, dims, curves)
    check(w.count() == len(lat.parts) > 0, "build writes the whole lattice (%d of %d)" % (w.count(), len(lat.parts)))
    dec = w.decoded()
    sids = [dec[rows.KEY_META][r[rows.FIELDS[rows.KEY_PARTS].index(META)] - 1][0] for r in dec[rows.KEY_PARTS]]
    check(sids == [p.sid for p in lat.parts], "the lattice's ids come in a stable order (build against lattice)")
    models = w.decoded()[rows.KEY_MODELS]
    chunk = ribs._chunk()
    check(all(w.parts_in(i + 1) <= chunk for i in range(len(models))),
          "every Lattice model at most %d parts" % chunk)
    check(all(m[0] == layout.MODEL_LATTICE % (i + 1) for i, m in enumerate(models)), "the models are LatticeNN in order")
    kinds = {p.component for p in lat.parts}
    check(kinds == {layout.C_RIB, layout.C_FILL, layout.C_PLATE, layout.C_BOLT, layout.C_NODE_TENON},
          "every kind of lattice part is built (%s)" % sorted(kinds))
    root = ins.shell.root
    outside = [p.c for p in lat.parts if p.component == layout.C_RIB and not ins.shell.inside(p.c[0], p.c[1])]
    check(len(outside) == 0, "no rib stands outside the outline (%s)" % outside[:4])
    near = min(math.dist(c[:2], root) for p in lat.parts for c in rows.corners(layout.part_row(p)))
    check(near >= dims.HUB_CLEAR - layout.JOINT_TOL, "every lattice part stays dims.HUB_CLEAR off the root (%.3f)" % near)
    per_node = 1 + dims.NODE_BOLTS + layout.NODE_TENONS
    check(lat.counts[layout.N_NODE_PARTS] == per_node * lat.counts[layout.N_NODES] == dims.PARTS_PER_NODE * len(lat.nodes),
          "each node is a plate, its bolt caps and two tenon ends (dims.PARTS_PER_NODE)")
    check_crossed(ins.shell, lat)
    check(lat.counts[layout.N_CROSS] > 0 and lat.counts[layout.N_CROSS_LEFT] == 0,
          "the diamond-angle pieces are built, none left out (%d, %d)"
          % (lat.counts[layout.N_CROSS], lat.counts[layout.N_CROSS_LEFT]))
    for key in (layout.N_NO_STOP, layout.N_OFF_SOLID):
        check(lat.counts[key] == 0, "no rib end left off what it meets (%s: %d)" % (key, lat.counts[key]))
    print("INFO roof lattice counts: " + ribs._counts_line(lat.counts))
    tables = w.tables()
    tables[roof.MODULE_ROWS] = {ribs.OWN_MODULE: [1, w.count()]}
    lines = ribs.checks(ctx, tables, ins.shell, dims)
    check(len(lines) > 1, "the checks read the built rows (%d lines)" % len(lines))
    for ok, msg in lines:
        check(ok, msg)
        if ok and msg.startswith(INFO_PREFIX):
            print("INFO " + msg)


def main():
    test_angles()
    test_node_clearance()
    test_follow()
    test_uncrossed()
    test_build(make_ctx())
    if failures:
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
