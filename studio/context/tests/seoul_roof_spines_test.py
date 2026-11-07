#!/usr/bin/env python3
"""Offline test of studio/context/seoul_roof_spines.py (the stadium roof's three main spines).
Run from the repo root: python3 studio/context/tests/seoul_roof_spines_test.py

It checks the boxes and wedges land where the rows' transform puts them (seoul_rows.corners), a synthetic spine (a
steep, rising, falling and level centre line) for plumb ends, flush joints and no interpenetration, its web (each
diagonal cut square on its vertical's side with a wedge to the face, its work point clear of the vertical's end for the
joints gate's angled T, the verticals on the chords' faces, the gussets flush with the oak), hang_point, build writing
nothing without curves, and on the real archive (seoul_plan's ctx, with the Production section's tables) the
spines built from seoul_roof.spine_curves and every one of the module's checks passing, on a fresh build and on the
built tables. Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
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
import seoul_roof_spines as spines  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium_checks as house  # noqa: E402

TOL = 1e-6
SEED = 7
TRIALS = 50
SYN_ROOT = (120.0, 0.0)
SYN_SPRING = (0.0, 0.0, 30.0)
SYN_SECTION = (4.0, 16.0)
SYN_EDGE = 2.0              # the synthetic record starts this far in from the spring, as the roof's edge does
SYN_POINTS = ((2.0, 30.0), (10.0, 38.0), (20.0, 44.0), (32.0, 46.0), (44.0, 45.0), (60.0, 41.0), (80.0, 41.0),
              (100.0, 43.0), (120.0, 43.0))   # (t, z): steep, rising, crowning, falling, level and rising again

failures = []


def check(ok, what):
    if not ok:
        failures.append(what)
        print("FAIL " + what)


def _close(a, b, tol=TOL):
    return all(abs(x - y) <= tol for x, y in zip(a, b))


def _same_points(got, want, tol=TOL):
    return len(got) == len(want) and all(any(_close(g, w, tol) for g in got) for w in want)


def _row(sol):
    w = rows.RowWriter()
    m = w.model("T")
    make = w.box if sol.shape == rows.SHAPE_BOX else w.wedge
    return w.part(make(*sol.args, finish=rows.FINISH_PALETTE + dims.BRONZE, model=m))


def _rand_unit(rng):
    v = (rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))
    n = math.sqrt(sum(c * c for c in v))
    return tuple(c / n for c in v)


def test_transforms():
    rng = random.Random(SEED)
    for _ in range(TRIALS):
        c = (rng.uniform(-50, 50), rng.uniform(-50, 50), rng.uniform(0, 100))
        e1 = _rand_unit(rng)
        e2 = spines._unit3(spines._cross3(e1, _rand_unit(rng)))
        la, lb, th = rng.uniform(0.1, 9), rng.uniform(0.1, 9), rng.uniform(0.1, 2)
        a = tuple(c[k] + la * e1[k] for k in range(3))
        b = tuple(c[k] + lb * e2[k] for k in range(3))
        x = spines._unit3(spines._cross3(e1, e2))
        want = [tuple(p[k] + s * th / 2 * x[k] for k in range(3)) for p in (c, a, b) for s in (-1, 1)]
        got = rows.corners(_row(spines.wedge_solid(c, a, b, th)))
        check(_same_points(got, want, 1e-6), "wedge_solid lands on its triangle (%r, %r, %r)" % (c, a, b))
        sx, sy, sz = rng.uniform(0.1, 9), rng.uniform(0.1, 9), rng.uniform(0.1, 9)
        want = [tuple(c[k] + i * sx / 2 * e1[k] + j * sy / 2 * x[k] + m * sz / 2 * e2[k] for k in range(3))
                for i in (-1, 1) for j in (-1, 1) for m in (-1, 1)]
        got = rows.corners(_row(spines.box_solid(c, e1, e2, sx, sy, sz)))
        check(_same_points(got, want, 1e-6), "box_solid lands on its box at %r" % (c,))


def _synthetic():
    pts = [(t, 0.0, z) for t, z in SYN_POINTS]
    return {roof.K_TOWER: "Syn", roof.K_SPRING: SYN_SPRING, roof.K_POINTS: pts, roof.K_SECTION: SYN_SECTION}


def _web(sp, w, m, fin):
    """Writes the synthetic spine's web and checks its joints (module docstring)."""
    points = spines.work_points(sp)
    nodes = spines._nodes(sp)
    hw = spines.DIAGONAL_D / 2
    for bay in sp.bays:
        a, b = points[bay.index - 1], points[bay.index]
        cos_ = abs(math.cos(spines._pitch(a, b)))
        for p, node in ((a, nodes[bay.index - 1]), (b, nodes[bay.index])):
            clear = abs(node.edge - p[1]) * cos_
            check(clear >= hw + spines.COPLANAR_SET - TOL, "bay %d's diagonal: its work point at t %.2f is %.4f clear of "
                  "the vertical's end across it (at least %g)" % (bay.index, p[0], clear, hw + spines.COPLANAR_SET))
        sols = spines.diagonal_solids(sp, bay, points)
        idx = [w.box(*s.args, finish=fin, model=m) if s.shape == rows.SHAPE_BOX else w.wedge(*s.args, finish=fin, model=m)
               for s in sols]
        check(len(sols) == 3, "bay %d's diagonal is a box and a wedge an end" % bay.index)
        faces = (a[0] + nodes[bay.index - 1].hv, b[0] - nodes[bay.index].hv)
        box = w.corners(idx[0])
        for face in faces:
            check(any(abs(p[0] - face) <= TOL for p in box), "bay %d's diagonal touches its face at t %.2f"
                  % (bay.index, face))
        pts = [p for i in idx for p in w.corners(i)]
        check(all(faces[0] - TOL <= p[0] <= faces[1] + TOL for p in pts), "bay %d's diagonal stays between its faces"
              % bay.index)
        if bay.inner_b:
            idx = [w.box(*s.args, finish=fin, model=m) if s.shape == rows.SHAPE_BOX
                   else w.wedge(*s.args, finish=fin, model=m) for s in spines.vertical_solids(sp, bay.tb)]
            pts = [p for i in idx for p in w.corners(i)]
            chord = sp.section.ht - spines.CHORD_H
            top = max(p[2] - spines.centre(sp, p[0]) for p in pts)
            low = min(p[2] - spines.centre(sp, p[0]) for p in pts)
            check(top <= chord + TOL and low >= -chord - TOL, "the vertical at t %.2f stays between the chords' faces"
                  % bay.tb)
            straight = abs(spines.centre(sp, bay.tb) - (spines.centre(sp, bay.ta) + spines.centre(sp, sp.bays[
                bay.index].tb)) / 2) <= TOL and math.isclose(bay.tb - bay.ta, sp.bays[bay.index].tb - bay.tb)
            check(not straight or (math.isclose(top, chord, abs_tol=TOL) and math.isclose(low, -chord, abs_tol=TOL)),
                  "the vertical at t %.2f, where the centre line runs straight on, reaches both chords' faces" % bay.tb)


def test_synthetic():
    curve = _synthetic()
    sp = spines.layout(curve, SYN_ROOT, dims.SPINE_CLAD)
    check(math.isclose(sp.t_first, SYN_EDGE) and math.isclose(sp.t_end, SYN_ROOT[0] - spines.HUB_R),
          "the synthetic spine runs from the roof's edge to the hub's face")
    check(all(b.tb - b.ta <= spines.PANEL_PITCH + TOL for b in sp.bays), "no bay longer than PANEL_PITCH")
    knots = {t for t, _ in SYN_POINTS if sp.t_first < t < sp.t_end}
    stations = {round(b.ta, 9) for b in sp.bays}
    check(all(round(t, 9) in stations for t in knots), "every record point inside the spine is a panel point")
    fin, oak = rows.FINISH_PALETTE + dims.BRONZE, rows.FINISH_PALETTE + dims.OAK
    w = rows.RowWriter()
    m = w.model("T")
    for bay in sp.bays:
        for pc in spines.bay_pieces(sp, bay, fin, oak):
            idx = [w.box(*s.args, finish=pc.finish, model=m) if s.shape == rows.SHAPE_BOX
                   else w.wedge(*s.args, finish=pc.finish, model=m) for s in spines.piece_solids(sp, pc)]
            pts = [p for i in idx for p in w.corners(i)]
            for t in (pc.t0, pc.t1):
                face = [p[2] for p in pts if abs(p[0] - t) <= spines.JOINT_TOL]
                c = spines.centre(sp, t)
                ok = len(face) > 0 and abs(min(face) - (c + pc.z0)) <= TOL and abs(max(face) - (c + pc.z1)) <= TOL
                check(ok, "bay %d %s: its plumb end at t %.2f spans the section's band" % (bay.index, pc.component, t))
            out = [p for p in pts if not pc.t0 - TOL <= p[0] <= pc.t1 + TOL]
            check(len(out) == 0, "bay %d %s stays between its plumb ends" % (bay.index, pc.component))
    for bay in sp.bays:
        for pc in spines.bay_pieces(sp, bay, fin, oak):
            if pc.component == spines.C_GUSSET:
                check(math.isclose(max(abs(pc.v0), abs(pc.v1)), sp.section.wh) and pc.t1 - pc.t0 <= spines.JOINT_W / 2
                      + TOL, "bay %d's gusset reaches the side face, flush with the oak, in its joint band" % bay.index)
    _web(sp, w, m, fin)
    parts = w.decoded()[rows.KEY_PARTS]
    check(len(house.solids(parts, rows.corners)["offenders"]) == 0, "the synthetic spine's layers don't interpenetrate")
    check(len(house.coplanar(parts, rows.corners)["offenders"]) == 0, "the synthetic spine's layers share no face")
    under = spines.hang_point(curve, 0.0)
    check(_close(under, (SYN_SPRING[0], SYN_SPRING[1], SYN_SPRING[2] - SYN_SECTION[1] / 2)),
          "hang_point at 0 is under the spring, h / 2 below its centre")
    half = spines.hang_point(curve, 0.5)
    t = SYN_ROOT[0] / 2
    check(_close(half, (t, 0.0, spines.centre(sp, t) - SYN_SECTION[1] / 2)), "hang_point at 1/2 on the underside")


def make_ctx():
    plan = runpy.run_path(os.path.join(CONTEXT, "seoul_plan.py"), run_name="notmain")
    objects, constants, _ = plan["load_archive"]()
    ctx = plan["Ctx"](objects, constants)
    ctx.tables["Production"] = runpy.run_path(os.path.join(CONTEXT, "seoul_production.py"),
                                              run_name="notmain")["section"](ctx)
    return ctx


def test_real(ctx):
    shell = roof.shell(ctx)
    w = rows.RowWriter()
    spines.build(w, shell, dims)
    check(w.count() == 0, "build without curves writes nothing")
    curves = roof.spine_curves(ctx)
    built = spines.build_curves(w, shell, dims, curves)
    check(len(built.spines) == len(curves), "one spine per spine_curves record")
    check(w.count() > 0, "the spines write parts")
    print("spines: %d parts, %s" % (w.count(), ", ".join("%s %d bays" % (s.tower, len(s.bays)) for s in built.spines)))
    for ok, msg in spines.checks(ctx, {}, shell, dims):
        check(ok, msg)
    for ok, msg in spines.checks(ctx, w.tables(), shell, dims):
        check(ok, "on the built tables: " + msg)


def main():
    test_transforms()
    test_synthetic()
    test_real(make_ctx())
    if failures:
        print("%d FAILED" % len(failures))
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
