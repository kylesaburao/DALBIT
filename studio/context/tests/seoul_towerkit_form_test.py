#!/usr/bin/env python3
"""The shared tower kit's form (studio/context/seoul_towerkit_form.py): chamfered outlines, blocks, faces, the form's
covering rule and its checks. Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_form_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import math
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402

TOL = 1e-9
CENTRE = (100.0, -40.0)   # an arbitrary plan centre
W, D = 560.0, 430.0       # a test block (GUST's first, brief 60 item 6)
SHARE = 0.15              # a test chamfer share (GUST's)
TURN = 30.0               # a test turn
Z0, Z1, Z2 = 0.0, 680.0, 1340.0
PROBE = 1.0               # studs: a probe this far along an outward normal lies outside


def inside(points, p):
    """Point in a convex CCW polygon."""
    n = len(points)
    return all((points[(i + 1) % n][0] - points[i][0]) * (p[1] - points[i][1])
               - (points[(i + 1) % n][1] - points[i][1]) * (p[0] - points[i][0]) > 0 for i in range(n))


def edges(points):
    n = len(points)
    return [math.dist(points[i], points[(i + 1) % n]) for i in range(n)]


def check_chamfered():
    """Catches a wrong cut leg, a clockwise outline, mislabelled chamfer edges or a lost turn."""
    s = F.chamfered(CENTRE, W, D, SHARE, 0)
    leg = SHARE * min(W, D)
    e = edges(s.points)
    want = [W - 2 * leg, leg * math.sqrt(2), D - 2 * leg, leg * math.sqrt(2)] * 2
    ok = len(s.points) == 8 and all(abs(a - b) < TOL for a, b in zip(e, want))
    ok = ok and F.signed_area(s.points) > 0 and s.kinds == (F.FACE_MAIN, F.FACE_CHAMFER) * 4
    t = F.chamfered(CENTRE, W, D, SHARE, TURN)
    c, si = math.cos(math.radians(TURN)), math.sin(math.radians(TURN))
    turned = [(CENTRE[0] + (x - CENTRE[0]) * c - (y - CENTRE[1]) * si,
               CENTRE[1] + (x - CENTRE[0]) * si + (y - CENTRE[1]) * c) for x, y in s.points]
    ok = ok and all(math.dist(p, q) < TOL for p, q in zip(t.points, turned))
    return ok, "chamfered: 8 CCW points, cut legs chamfer * min(w, d), kinds alternate, turned CCW about centre"


def check_square_and_octagon():
    """Catches chamfer 0 not giving a rectangle, the octagon share not regular, or an out-of-range share accepted."""
    r = F.chamfered(CENTRE, W, D, 0, 0)
    ok = len(r.points) == 4 and r.kinds == (F.FACE_MAIN,) * 4 and abs(F.signed_area(r.points) - W * D) < TOL
    o = F.chamfered(CENTRE, W, W, F.CHAMFER_OCTAGON, 0)
    ok = ok and max(edges(o.points)) - min(edges(o.points)) < 1e-6
    try:
        F.chamfered(CENTRE, W, D, F.CHAMFER_MAX, 0)
        ok = False
    except ValueError:
        pass
    return ok, "chamfer 0 a rectangle; CHAMFER_OCTAGON a regular octagon; CHAMFER_MAX refused"


def two_blocks():
    a = F.chamfered(CENTRE, W, D, SHARE, 0)
    b = F.chamfered(CENTRE, W - 30, D - 20, SHARE, TURN)
    return F.Form((F.Block(a, a, Z0, Z1), F.Block(b, b, Z1, Z2)))


def check_covering():
    """Catches two blocks both answering at a shared height, a dropped top, or a gap returning an outline."""
    f = two_blocks()
    shared = f.shapes_at(Z1)
    ok = len(shared) == 1 and shared[0] == f.blocks[1].bottom
    ok = ok and len(f.outlines_at(Z2)) == 1 and f.top == Z2 and f.bottom == Z0
    ok = ok and f.outlines_at(Z2 + PROBE) == [] and len(f.outlines_at(Z0)) == 1
    legs = F.Form((F.Block(F.chamfered((0, 0), 100, 100, 0, 0), F.chamfered((0, 0), 100, 100, 0, 0), Z0, Z1),
                   F.Block(F.chamfered((300, 0), 100, 100, 0, 0), F.chamfered((300, 0), 100, 100, 0, 0), Z0, Z1)))
    ok = ok and len(legs.outlines_at(Z1 / 2)) == 2
    gap = F.Form((f.blocks[0], F.Block(f.blocks[1].bottom, f.blocks[1].top, Z1 + PROBE, Z2)))
    ok = ok and gap.outlines_at(Z1 + PROBE / 2) == []
    return ok, "a shared height answers by the block above, the top is inclusive, legs give two, a gap none"


def check_frustum():
    """Catches a block that doesn't interpolate linearly between its outlines."""
    a = F.chamfered(CENTRE, 550, 550, SHARE, 0)
    b = F.chamfered(CENTRE, 430, 430, F.CHAMFER_OCTAGON, 0)
    blk = F.Block(a, b, Z0, Z2)
    mid = blk.outline_at((Z0 + Z2) / 2)
    want = [((p[0] + q[0]) / 2, (p[1] + q[1]) / 2) for p, q in zip(a.points, b.points)]
    ok = all(math.dist(p, q) < TOL for p, q in zip(mid, want))
    return ok and blk.outline_at(Z0) == a.points and blk.outline_at(Z2) == b.points, "a frustum interpolates linearly"


def check_faces():
    """Catches an inward normal, a face out of edge order or a wrong kind."""
    f = two_blocks()
    s = f.blocks[1].bottom
    fs = f.faces(1)
    ok = len(fs) == len(s.points)
    for i, fc in enumerate(fs):
        mid = ((fc.a0[0] + fc.b0[0]) / 2, (fc.a0[1] + fc.b0[1]) / 2)
        out = (mid[0] + fc.normal[0] * PROBE, mid[1] + fc.normal[1] * PROBE)
        back = (mid[0] - fc.normal[0] * PROBE, mid[1] - fc.normal[1] * PROBE)
        ok = ok and fc.index == i and fc.kind == s.kinds[i] and fc.a0 == s.points[i]
        ok = ok and not inside(s.points, out) and inside(s.points, back) and abs(math.hypot(*fc.normal) - 1) < TOL
        ok = ok and (fc.z0, fc.z1) == (Z1, Z2)
    return ok, "faces in edge order, outward unit normals, kinds from the shape"


def check_checks():
    """Catches the checks passing a clockwise outline, a sinking block, mismatched vertex counts or an edge past
    MAX_SIZE; and failing a good form."""
    good = all(p for p, _ in F.checks(two_blocks()))
    a = F.chamfered(CENTRE, W, D, SHARE, 0)
    cw = F.Shape(tuple(reversed(a.points)), a.kinds)
    rect = F.chamfered(CENTRE, W, D, 0, 0)
    huge = F.chamfered(CENTRE, V.MAX_SIZE + PROBE, D, 0, 0)
    bad_forms = [F.Form((F.Block(cw, cw, Z0, Z1),)), F.Form((F.Block(a, a, Z1, Z0),)),
                 F.Form((F.Block(a, rect, Z0, Z1),)), F.Form((F.Block(huge, huge, Z0, Z1),))]
    caught = [not all(p for p, _ in F.checks(f)) for f in bad_forms]
    return good and all(caught), f"checks pass a good form and catch each bad one {caught}"


def check_place_stub():
    """Catches place returning a made-up centre before it is implemented."""
    try:
        F.place(None, two_blocks(), 0.0, "collar")
    except NotImplementedError:
        return True, "place raises NotImplementedError until implemented"
    return False, "place returned without an implementation"


def main():
    results = [check_chamfered(), check_square_and_octagon(), check_covering(), check_frustum(), check_faces(),
               check_checks(), check_place_stub()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
