#!/usr/bin/env python3
"""Offline test of studio/context/seoul_roof_ribs.py (the stadium roof's oak lattice) on the real archive through
seoul_plan's ctx and the roof's facade (seoul_roof.inputs, with whatever towers the branch has): the row transform's
angles against seoul_rows.corners, the node's tenon ends clear of its bolt caps at every crossing angle, build writing
nothing without the spine curves and the whole lattice with them (models under the chunk cap, ids stable, every part
off the crown hub, inside the outline, every end on what it meets; seoul_roof_ribs_layout's lattice), the fit to S from
under (seoul_roof_ribs_follow, on synthetic surfaces), a run end past its station over S (seoul_roof_ribs_stations
.past_end, on a synthetic piece), and the module's own checks all passing on the built rows.
Run from the repo root: python3 studio/context/tests/seoul_roof_ribs_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last; a check failure roof_accepted lists for
this suite prints ACCEPTED instead and isn't counted.
"""
from __future__ import annotations

import math
import os
import random
import runpy
import sys
from typing import Callable, NamedTuple

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)
import seoul_roof as roof  # noqa: E402
import seoul_roof_dims as dims  # noqa: E402
import seoul_roof_edges as edges  # noqa: E402
import seoul_roof_geom as geom  # noqa: E402
import seoul_roof_lattice as lattice  # noqa: E402
import seoul_roof_ribs as ribs  # noqa: E402
import seoul_roof_ribs_corner as corner  # noqa: E402
import seoul_roof_ribs_cross as cross  # noqa: E402
import seoul_roof_ribs_follow as follow  # noqa: E402
import seoul_roof_ribs_layout as layout  # noqa: E402
import seoul_roof_ribs_stations as stations  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import roof_accepted  # noqa: E402
from seoul_plan_luau import DIGITS  # noqa: E402

TOL = 1e-6
SEED = 121                # the random frames' seed (answer 121's lattice)
FRAMES = 200
ANGLE_STEPS = 90          # crossing angles sampled from 0 to 90 degrees
QUARTER = 90.0
CREASE_X, CREASE_SLOPE = 13.0, 0.5   # test_follow's V hollow
END_LEN, END_PAST = 10.0, 2.0        # test_past_end: the end piece's length, and its face this far past its station
END_DROOP = 0.05          # S falls away past the station as this times the square of the distance (a dome's edge)
END_SKEW = 0.3            # the face turned this much (its normal's sideways share), so the end's fill has a leg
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
    # Catches a run end carried straight on past its station over a dome without the rise test (stations.past_end).
    level = (0.0, 0.0, 0.0)
    check(follow.stands_over(dome, level, x, (0.0, 20.0), layout.RIB_RISE)
          and not follow.stands_over(flat, (0.0, 0.0, -layout.RIB_RISE), x, (0.0, 20.0), layout.RIB_RISE),
          "a straight top line stands over a dome past the rise, and not over a plane it lies under")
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


class _Dome(NamedTuple):
    """test_past_end's shell: S level to the station, then falling away past it."""
    height: Callable[[float, float], float]


def test_past_end():
    """stations.past_end on one level piece whose face lies END_PAST past its station, S falling away past it: the run
    ends at the stop when the piece's top would stand past RIB_RISE over S out to where it ends (the stop less its
    fill's draw-back), and keeps its station when the draw-back leaves it within the rise or the face is square."""
    sh = _Dome(lambda x, y: -END_DROOP * max(0.0, x - END_LEN) ** 2)
    sz = layout.sizes(dims)
    f = layout.Frame((0.0, 0.0, 0.0), (1.0, 0.0, 0.0), (0.0, 0.0, 1.0), (0.0, -1.0, 0.0), END_LEN)
    m = _unit((-1.0, END_SKEW, 0.0))
    face = layout.Face(layout.Plane((END_LEN + END_PAST, 0.0, 0.0), m), None, layout.KIND_RIB, 0)
    run = layout.Run(0.0, END_LEN, layout.End(None), layout.End(face), [])
    near, pieces = ([], 0.0), ([0.0, END_LEN], [f])
    moved = stations.past_end(sh, sz, near, run, pieces, lambda fr, stop, high: 0.0)
    check(moved is not None and moved.b > END_LEN and moved.a == run.a,
          "an end piece standing over S past its station ends at its stop (%s)" % (None if moved is None else moved.b,))
    # Catches the rule reading the top out to the stop when the fill draws the piece back short of the overstand: such
    # an end already stays within RIB_RISE and keeps its station (seoul_roof_ribs_layout.end_at cuts it there).
    within = math.sqrt(layout.RIB_RISE / END_DROOP) / 2
    kept = stations.past_end(sh, sz, near, run, pieces, lambda fr, stop, high: stop.s - END_LEN - within)
    check(kept is None, "an end piece drawn back by its fill to within the rise keeps its station")
    square = face._replace(near=layout.Plane(face.near.q, (-1.0, 0.0, 0.0)))
    flat = _Dome(lambda x, y: 0.0)
    check(stations.past_end(flat, sz, near, run._replace(end=layout.End(square)), pieces,
                            lambda fr, stop, high: 0.0) is None, "an end over a level S keeps its station")


def test_uncrossed():
    """seoul_roof_ribs_cross.uncrossed finds a stretch with no crossing and takes its bearing from a steep one."""
    steep, shallow = (math.sqrt(0.5), math.sqrt(0.5)), (1.0, 0.0)
    limit = cross.UNCROSSED_PITCHES * dims.RIB_PITCH
    pts = [(10.0, steep), (10.0 + limit / 2, shallow), (10.0 + limit * 2, steep)]
    got = cross.uncrossed((0.0, 10.0 + limit * 3), pts, limit, (1.0, 0.0), 0.5)
    check(len(got) == 1 and got[0][2] == steep, "an uncrossed stretch is found, bearing from a steep crossing (%s)" % got)


def check_crossed(shell, lat):
    """Every rib of either family is crossed (the user's "Continue the diamonds" and "Close everything"): over its built
    extent (seoul_roof_ribs_cross.runs) it meets at least one piece end of the other family or a diamond-angle piece."""
    by_sid = {}
    for p in lat.parts:
        if p.component == layout.C_RIB:
            by_sid.setdefault(p.sid, []).append(p)
    reach = dims.RIB_W + dims.RIB_H
    bad = []
    for k, families in enumerate(lattice.ribs(shell, dims.EDGE_SAMPLES)):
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
                a, b = extents[0][0], extents[-1][1]
                if not any(a <= s <= b for s, _ in cross.crossings(r, others, reach)):
                    bad.append((k, fam, line.index, round(a), round(b)))
    check(len(bad) == 0, "every rib of either family is crossed (%d ribs with no crossing: %s)" % (len(bad), bad[:6]))


CAP_SINE = 0.04          # test_caps' turn (a slight one, as the lattice's are)
CAP_ROLL = 0.05          # radians: the second bar's roll about its run, so the two reaches across the turn differ
BAR = (12.0, 1.6, 3.2)   # test_caps' bars: length, width, depth (the rib's section)
CELL = 8.0               # studs: test_stations' hash cell


def test_caps():
    """A slight turn whose two bars' reaches across it differ: the larger's end pokes past the other's outer face
    (corner.pokes); corner.caps draws it back by the poke over the turn's sine, after which neither end pokes and a cap
    of the bar's section over the length drawn back holds that end's shortfall probe (the gate's corner gap 0)."""
    t1, t2 = (1.0, 0.0, 0.0), _unit((1.0, 0.0, -CAP_SINE))
    up1 = (0.0, 0.0, 1.0)
    up2 = _unit(_cross(_cross(t2, up1), t2))
    b2 = _cross(t2, up2)
    up2 = _unit(tuple(u * math.cos(CAP_ROLL) + b * math.sin(CAP_ROLL) for u, b in zip(up2, b2)))
    length, w, h = BAR
    M = corner.box(tuple(-length / 2 * c for c in t1), t1, up1, length, w, h)
    N = corner.box(tuple(length / 2 * c for c in t2), t2, up2, length, w, h)
    g = corner.corner(M, N, layout.JOINT_TOL, corner.BACK_SHARE)
    check(g is not None and max(corner.pokes(g)[:2]) > layout.JOINT_TOL, "test_caps' turn pokes before its cap")
    cuts = corner.caps(M, N, layout.JOINT_TOL, corner.BACK_SHARE)
    check(sum(1 for c in cuts if c > 0.0) == 1, "one end draws back (%s)" % (cuts,))
    k = 0 if cuts[0] > 0.0 else 1
    bar, cut = (M, N)[k], cuts[k]
    run = bar.axes[0] if k == 0 else tuple(-c for c in bar.axes[0])
    short = corner.Box(tuple(c - r * cut / 2 for c, r in zip(bar.c, run)), bar.axes, (bar.size[0] - cut,) + bar.size[1:])
    cap = corner.Box(tuple(c + r * (bar.size[0] - cut) / 2 for c, r in zip(bar.c, run)), bar.axes, (cut,) + bar.size[1:])
    M2, N2 = (short, N) if k == 0 else (M, short)
    pad = sc.kit_detail("COPLANAR_SET")
    closers = corner.closers(M, N, layout.JOINT_TOL, corner.BACK_SHARE, pad, (M2, N2), [cap])
    solids = [cap] + [(corner.box(c, ex, ey, *size), True) for c, ex, ey, size in closers]
    for g2 in (corner.corner(M2, N2, layout.JOINT_TOL, corner.BACK_SHARE),
               corner.corner(N2, M2, layout.JOINT_TOL, corner.BACK_SHARE)):
        check(g2 is not None and max(corner.pokes(g2)[:2]) <= layout.JOINT_TOL + TOL, "no end pokes once capped")
        check(g2 is not None and g2.gap(solids) <= layout.JOINT_TOL, "the cap and the mitre's closers close the turn "
              "(gap %.4f)" % (-1.0 if g2 is None else g2.gap(solids)))


def _read(p):
    """A lattice part as the plan holds it and the gate reads it: its box (rounded) and whether it is a wedge."""
    row = layout.part_row(p)
    if p.shape == rows.SHAPE_BOX:
        return corner.read(row, rows.corners, DIGITS), False
    return corner.box(p.c, p.ex, p.ey, p.sx, p.sy, p.sz), True


def test_stations(lat):
    """Every station between two pieces the joints gate reads as members (bars JOINT_ASPECT times their section) is
    closed under the gate's corner measure on the rows as written (corner.corner: its gap with the lattice's other
    parts as solids, and its poke), or reads as straight on."""
    aspect = sc.kit_detail("JOINT_ASPECT")
    cells = {}
    for i, p in enumerate(lat.parts):
        cells.setdefault(tuple(int(c // CELL) for c in p.c), []).append(i)
    bad, n = [], 0
    for j1, j2 in zip(lat.joints, lat.joints[1:]):
        if j1.point is None or j2.point is None or not j1.high or j2.high or j1.point != j2.point:
            continue
        pa, pb = lat.parts[j1.part], lat.parts[j2.part]
        if min(pa.sx, pb.sx) < aspect * max(pa.sy, pa.sz):
            continue
        M, N = _read(pa)[0], _read(pb)[0]
        seen = [g for g in (corner.corner(M, N, layout.JOINT_TOL, corner.BACK_SHARE),
                            corner.corner(N, M, layout.JOINT_TOL, corner.BACK_SHARE)) if g is not None]
        if len(seen) == 0:
            continue
        n += 1
        at = tuple(int(c // CELL) for c in seen[0].P)
        near = [_read(lat.parts[i]) for d in [(x, y, z) for x in (-1, 0, 1) for y in (-1, 0, 1) for z in (-1, 0, 1)]
                for i in cells.get(tuple(a + b for a, b in zip(at, d)), []) if i not in (j1.part, j2.part)]
        worst = max(max(g.gap(near), max(corner.pokes(g)[:2])) for g in seen)
        if worst > layout.JOINT_TOL:
            bad.append((j1.part, j2.part, round(worst, 4)))
    check(n > 0 and len(bad) == 0, "every member station of the lattice closes under the gate's corner (%d stations, "
          "%d open: %s)" % (n, len(bad), bad[:6]))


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
    test_stations(lat)
    kinds = {p.component for p in lat.parts}
    check(kinds == {layout.C_RIB, layout.C_FILL, layout.C_CAP, layout.C_PLATE, layout.C_BOLT, layout.C_NODE_TENON},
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
    accepted = roof_accepted.Ledger(roof_accepted.SUITE_RIBS)
    for ok, msg in lines:
        accepted.check(ok, msg, check)
        if ok and msg.startswith(INFO_PREFIX):
            print("INFO " + msg)
    accepted.close(check)


def main():
    test_angles()
    test_node_clearance()
    test_follow()
    test_past_end()
    test_uncrossed()
    test_caps()
    test_build(make_ctx())
    if failures:
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
