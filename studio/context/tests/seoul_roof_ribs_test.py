#!/usr/bin/env python3
"""Offline test of studio/context/seoul_roof_ribs.py (the stadium roof's oak lattice) on the real archive through
seoul_plan's ctx and the roof's facade (seoul_roof.inputs, with whatever towers the branch has): the row transform's
angles against seoul_rows.corners, the node's tenon ends clear of its bolt caps at every crossing angle, build writing
nothing without the spine curves and the whole lattice with them (models under the chunk cap, ids stable, every part
off the crown hub, every end on what it meets; seoul_roof_ribs_layout's lattice), and the module's own checks all passing on the built rows.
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
import seoul_roof_ribs as ribs  # noqa: E402
import seoul_roof_ribs_layout as layout  # noqa: E402
import seoul_rows as rows  # noqa: E402

TOL = 1e-6
SEED = 121                # the random frames' seed (answer 121's lattice)
FRAMES = 200
ANGLE_STEPS = 90          # crossing angles sampled from 0 to 90 degrees
QUARTER = 90.0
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


def test_build(ctx):
    ins = roof.inputs(ctx)
    w = ctx.rows()
    ribs.build(w, ins.shell, dims)
    check(w.count() == 0, "build without the spine curves writes nothing (%d parts)" % w.count())
    curves = roof.spine_curves_of(ins)
    check(ribs.sections(curves) == [tuple(x) for x in ins.spine_section], "the spine curves carry the sections")
    lat = layout.lattice(ins.shell, dims, ins.spine_section)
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
    near = min(math.dist(c[:2], root) for p in lat.parts for c in rows.corners(layout.part_row(p)))
    check(near >= dims.HUB_CLEAR - layout.JOINT_TOL, "every lattice part stays dims.HUB_CLEAR off the root (%.3f)" % near)
    per_node = 1 + dims.NODE_BOLTS + layout.NODE_TENONS
    check(lat.counts[layout.N_NODE_PARTS] == per_node * lat.counts[layout.N_NODES] == dims.PARTS_PER_NODE * len(lat.nodes),
          "each node is a plate, its bolt caps and two tenon ends (dims.PARTS_PER_NODE)")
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
    test_build(make_ctx())
    if failures:
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
