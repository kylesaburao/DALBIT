#!/usr/bin/env python3
"""Offline test of studio/context/seoul_roof_skin.py (the stadium roof's shingle skin and raised tiles): the row angles
against seoul_rows' own transform (a box's and a wedge's corners where the layout means them), the levels inside dims'
layers, the head-joint cuts, two chained plates' end gaps as the joints gate reads them, and on the real archive
through seoul_plan's ctx (with whatever towers the branch has) the Roof section's skin: every part P:Stainless in a
Skin chunk, the raised tiles on cells lattice.raised picks, and every one of the module's checks passing (layout match,
on S, coverage, no coplanar overlap or interpenetration, the tiles' count and spread, the chunks), printing its lines.
Run from the repo root: python3 studio/context/tests/seoul_roof_skin_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last; a check failure roof_accepted lists for
this suite prints ACCEPTED instead and isn't counted.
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
import seoul_roof_lattice as lattice  # noqa: E402
import seoul_roof_skin as skin  # noqa: E402
import seoul_roof_skin_checks as skin_checks  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import roof_accepted  # noqa: E402

TOL = 1e-6
SEED = 7
TRIALS = 50
FINISH = rows.FINISH_PALETTE + dims.SKIN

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


def _sub(a, b):
    return tuple(x - y for x, y in zip(a, b))


def test_angles():
    """A box's local X and Y, read back from seoul_rows.corners, are the axes angles() was given."""
    rnd = random.Random(SEED)
    w = rows.RowWriter()
    model = w.model("T")
    worst = 0.0
    for _ in range(TRIALS):
        x = _unit([rnd.uniform(-1, 1) for _ in range(3)])
        y = _unit(skin._cross(x, _unit([rnd.uniform(-1, 1) for _ in range(3)])))
        yaw, pitch, roll = skin.angles(x, y)
        cs = w.corners(w.box(0.0, 0.0, 0.0, 2.0, 3.0, 4.0, yaw, pitch, roll, finish=FINISH, model=model))
        gx, gy = _unit(_sub(cs[4], cs[0])), _unit(_sub(cs[2], cs[0]))   # local (+X) and (+Y) of the first corner
        worst = max(worst, 1 - sum(a * b for a, b in zip(gx, x)), 1 - sum(a * b for a, b in zip(gy, y)))
    check(worst < TOL, "angles() turns local X and Y onto the given axes (worst %.2e)" % worst)


def test_wedge():
    """A plate's end triangle lands on its corners: seoul_rows.corners of the wedge row hold the triangle on the
    plate's mid-plane less and more half its thickness."""
    pl = skin._Plate((10.0, 20.0, 30.0), (1.0, 0.0, 0.0), (0.0, 0.0, 1.0), (0.0, -1.0, 0.0), (1.0, 0.0), (0.0, 1.0),
                     1.0, 0.0)
    t = 0.2
    tri = ((1.0, 0.5), (4.0, 0.5), (1.0, -1.5))
    part = skin._wedge(pl, tri[0], tri[1], tri[2], t, ("s", 0, 0, 0))
    w = rows.RowWriter()
    model = w.model("T")
    yaw, pitch, roll = skin.angles(part.x_axis, part.y_axis)
    cs = w.corners(w.wedge(*part.centre, *part.size, yaw, pitch, roll, finish=FINISH, model=model))
    want = [skin._add(pl.at(*c), pl.y, s * t / 2) for c in tri for s in (-1, 1)]
    miss = max(min(math.dist(p, q) for q in cs) for p in want)
    check(miss < TOL, "an end wedge's corners are its triangle's (worst miss %.2e)" % miss)


def test_corner():
    """seoul_roof_skin_corner's split: a triangle as two right-angled wedges meeting on the foot from the corner facing
    its longest side, their areas summing to the triangle's."""
    import seoul_roof_skin_corner as corner

    pl = skin._Plate((0.0, 0.0, 0.0), (1.0, 0.0, 0.0), (0.0, 0.0, 1.0), (0.0, 1.0, 0.0), (1.0, 0.0), (0.0, 1.0), 1.0,
                     0.0)
    tri = [(0.0, 0.0), (4.0, 0.0), (1.0, 2.0)]
    parts = corner._right_pair(pl, tri, dims.SHINGLE_T, ("t", 0, 0, 0))
    area = sum(p.size[1] * p.size[2] / 2 for p in parts)
    check(len(parts) == 2 and abs(area - 4.0) < 1e-9 and all(p.kind == skin.K_END for p in parts),
          "a corner triangle is two right-angled wedges of its area (%.6f)" % area)


def test_levels():
    top = dims.DECK_T + skin.cap_lift(dims) + dims.SHINGLE_T + skin.crown_t(dims)
    check(skin.high_lift(dims) > dims.SHINGLE_T, "a high course clears a low course's top")
    check(skin.crown_t(dims) > 0 and abs(top - dims.skin_up()) < TOL, "the crown cap tops out at skin_up")
    tile_top = dims.DECK_T + skin.high_lift(dims) + dims.SHINGLE_T + dims.RAISED_PROUD
    check(tile_top <= dims.skin_up() + TOL, "a raised tile on a high course stays under skin_up")


def test_cuts():
    """A head joint closer than MIN_PIECE to the last joint is dropped (no sliver shingle), and one leaving an end
    piece shorter than the end's least piece; an end piece under END_PIECE_MIN is kept where its neighbour would grow
    by half the strip's width or more."""
    near = skin.MIN_PIECE / 2
    least = (skin.END_PIECE_MIN, skin.END_PIECE_MIN)
    joints = [(near, 1), (5.0, 2), (5.0 + near, 3), (10.0 - near, 4)]
    cuts = [t for t, _ in skin._cuts(0.0, 10.0, joints, 100.0, least)]
    check(cuts == [0.0, 5.0, 10.0], "cuts keep MIN_PIECE apart and off the ends (%s)" % cuts)
    half = skin.END_PIECE_MIN / 4
    strip = skin._Strip((((0.0, -half), (1.0, 0.0)), ((0.0, half), (1.0, 0.0))), 0.0, 0.0, ("s", 0, 0, 0),
                        skin.K_SHINGLE, True, None)
    ends = skin._end_pieces(strip, 0.0, 10.0)
    short = (ends[0] + skin.END_PIECE_MIN) / 2
    cuts = [t for t, _ in skin._cuts(0.0, 10.0, [(short, 1), (5.0, 2)], 100.0, ends)]
    check(cuts == [0.0, short, 5.0, 10.0], "on a strip %.2f wide an end piece %.2f long (under END_PIECE_MIN) is kept "
          "(%s)" % (2 * half, short, cuts))
    cuts = [t for t, _ in skin._cuts(0.0, 10.0, [(short, 1), (5.0, 2)], 100.0, least)]
    check(cuts == [0.0, 5.0, 10.0], "on a wide strip an end piece under END_PIECE_MIN has its cut dropped (%s)" % cuts)


def _half_along(spec, t, u):
    """A plate box's half extent along u (the joints gate's halfAlong)."""
    pl = spec.pl
    return (abs(skin._dot(pl.x, u)) * (spec.x1 - spec.x0) / 2 + abs(skin._dot(pl.y, u)) * t / 2
            + abs(skin._dot(pl.z, u)) * spec.hz)


def test_joints():
    """Two chained plates turned apart (along and across) meet in line: read as the joints gate reads an end joint,
    each end stops within JOINT_TOL of the other plate's near face either way, and their centre lines meet."""
    t, half, hz, tol = dims.SHINGLE_T, 4.0, 1.5, sc.kit_detail("JOINT_TOL")
    j = (0.0, 0.0, 0.0)
    worst = 0.0
    for turn in (0.01, 0.03):
        xa = skin._unit((1.0, 0.0, -turn))
        xb = skin._unit((1.0, turn / 2, turn))
        frames = []
        for x, s in ((xa, -1.0), (xb, 1.0)):
            y = skin._unit(skin._add((turn / 3, -turn / 3, 1.0), x, -skin._dot((turn / 3, -turn / 3, 1.0), x)))
            frames.append(skin._Plate(skin._add(j, x, s * half), x, y, skin._cross(x, y), (1.0, 0.0), (0.0, 1.0),
                                      half, 0.0))
        specs = [skin._Spec(f, -half, half, hz, (None, None)) for f in frames]
        lay = skin._Lay(None, dims, [], None, lambda p, r: True, [], [], [], [], [])
        a, b = skin._joints(lay, specs)
        for m, n, end in ((a, b, a.x1), (b, a, b.x0)):
            u = m.pl.x if end == m.x1 else tuple(-c for c in m.pl.x)
            e = m.pl.at(end, 0.0)
            gap = skin._dot(skin._add(n.pl.at((n.x0 + n.x1) / 2, 0.0), e, -1.0), u) - _half_along(n, t, u)
            worst = max(worst, abs(gap))
    check(worst <= tol, "chained plates' end gaps, read as the joints gate does, within %g (worst %.4f)" % (tol, worst))


def test_section(ctx):
    sh = roof.shell(ctx)
    tables = roof.section(ctx)
    got = skin_checks.skin_rows(tables)
    check(len(got.parts) > 0, "the Roof section holds the skin's parts")
    finish = rows.FIELDS[rows.KEY_PARTS].index("finish")
    check(all(r[finish] == FINISH for r in got.parts), "every skin part is %s" % FINISH)
    check(all(name == skin.CHUNK_NAME % (n + 1) for n, name in enumerate(sorted(got.chunks))),
          "the skin's chunks are numbered in order: %s" % sorted(got.chunks)[:3])
    edge = sh.tower_edge(0)
    moved = skin._off_towers(sh, dims, edge)
    gap = min(math.dist(a, b) for a, b in zip(edge, moved))
    check(abs(gap - skin.tower_set(dims)) < TOL, "a tower edge's points stand tower_set off it (%.3f)" % gap)
    crown = sh.mouth_crown(0)[:2]
    check(skin._off_towers(sh, dims, [crown]) == [crown], "a mouth's points stay where they are")
    lay = skin.layout(sh, dims)
    check(max(g for g, _ in lay.joints) == lay.joint_max, "the joints' list holds the widest")
    tiles = [p for p in lay.parts if p.kind == skin.K_RAISED]
    picked = all(lattice.raised(p.course, p.cell, dims.TILE_A, dims.TILE_B, dims.TILE_MOD) for p in tiles)
    check(len(tiles) > 0 and picked,
          "every raised tile sits on a cell lattice.raised picks (%d)" % len(tiles))
    accepted = roof_accepted.Ledger(roof_accepted.SUITE_SKIN)
    for ok, msg in skin.checks(ctx, tables, sh, dims):
        if ok:
            print(msg)
        accepted.check(ok, msg, check)
    accepted.close(check)


def main():
    test_angles()
    test_wedge()
    test_corner()
    test_levels()
    test_cuts()
    test_joints()
    test_section(make_ctx())
    if failures:
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
