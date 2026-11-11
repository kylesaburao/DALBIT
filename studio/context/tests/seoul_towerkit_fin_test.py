#!/usr/bin/env python3
"""The shared tower kit's buttress fin (studio/context/seoul_towerkit_fin.py) on NEEDLE's leaning shaft face, and its
pilaster housing a rig column on GUST's block 1. Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_fin_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import math
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_rows as SR  # noqa: E402
import seoul_stadium_checks as SC  # noqa: E402
import seoul_towerkit_fin as FN  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

PREFIX = "FinTest"
TOL = 1e-6                       # studs: float agreement
SAMPLES = 13                     # heights sampled up a fin
# a NEEDLE-like case (brief 60 item 7): the shaft 550 square at its foot to 430 at 3,000, its chamfer growing from 15%
# to a regular octagon; the arrival's fin 120 thick, 140 out at the foot, 0 at its top 2,600
SHAFT = ((0.0, 0.0), 550.0, 430.0, 0.15, F.CHAMFER_OCTAGON, 0.0, 3000.0)
FIN = (0.0, 2600.0, 120.0, 140.0, 0.0)


def needle_face(turn=0.0):
    centre, w0, w1, c0, c1, z0, z1 = SHAFT
    block = F.Block(F.chamfered(centre, w0, w0, c0, turn), F.chamfered(centre, w1, w1, c1, turn), z0, z1)
    return F.Form((block,)).faces(0)[0]


def build(face, fin=FIN):
    rows = SR.RowWriter()
    parent = rows.model(PREFIX, stream=SR.STREAM_PERSISTENT)
    sink = SK.Sink(rows, TR.HouseIds(), parent, PREFIX, SR.STREAM_PERSISTENT)
    return rows, sink, FN.fin(sink, face, *fin)


def plane(face):
    """The face plane: a point on it and its outward unit normal (3D)."""
    p0 = (face.a0[0], face.a0[1], face.z0)
    e = TR.sub((face.b0[0], face.b0[1], face.z0), p0)
    up = TR.sub((face.a1[0], face.a1[1], face.z1), p0)
    return p0, TR.unit(TR.cross(e, up))


def line_distance(p, a, b):
    """Signed plan distance of p from the line a -> b, positive on its right (outside a CCW outline)."""
    n = F.edge_normal(a, b)
    return (p[0] - a[0]) * n[0] + (p[1] - a[1]) * n[1]


def heights(out):
    return [out.z0 + (out.z1 - out.z0) * k / (SAMPLES - 1) for k in range(SAMPLES)]


def check_back_on_face():
    """Catches a fin whose back leaves the face plane on a leaning face (floating off it or buried in it)."""
    face = needle_face(17.0)
    rows, _, out = build(face)
    p0, n = plane(face)
    worst = 0.0
    for z in heights(out):
        a, b = FN.face_line(face, z)
        fp = out.footprint(z)
        worst = max(worst, abs(line_distance(fp[2], a, b)), abs(line_distance(fp[3], a, b)))
    inside = min(TR.dot(TR.sub(c, p0), n) for i in out.parts for c in rows.corners(i))
    return worst <= TOL and inside >= -TOL, (
        "the fin's back on the face plane at every height (worst %.2g), no part behind it (least %.2g)" % (worst, inside))


def check_projection():
    """Catches a projection that isn't proj0 at the foot and proj1 at the top, linear between, or parts past it."""
    face = needle_face()
    rows, _, out = build(face)
    z0, z1, _, p0, p1 = FIN
    worst = 0.0
    for z in heights(out):
        a, b = FN.face_line(face, z)
        fp = out.footprint(z)
        want = p0 + (p1 - p0) * (z - z0) / (z1 - z0)
        worst = max(worst, abs(line_distance(fp[0], a, b) - want), abs(line_distance(fp[1], a, b) - want))
    beyond = 0.0
    for i in out.parts:
        for c in rows.corners(i):
            z = min(out.z1, max(out.z0, c[2]))     # a corner at the fin's end, within float noise
            a, b = FN.face_line(face, z)
            beyond = max(beyond, line_distance(c, a, b) - out.proj_at(z))
    return worst <= TOL and beyond <= TOL, (
        "projection linear from %r to %r (worst %.2g), no part past it (%.2g)" % (p0, p1, worst, beyond))


def check_width():
    """Catches a fin off the face's middle or not `thick` wide."""
    face = needle_face()
    rows, _, out = build(face)
    _, _, thick, _, _ = FIN
    worst = 0.0
    for i in out.parts:
        for c in rows.corners(i):
            a, b = FN.face_line(face, c[2])
            mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
            u = TR.unit((b[0] - a[0], b[1] - a[1], 0.0))
            worst = max(worst, abs(abs((c[0] - mid[0]) * u[0] + (c[1] - mid[1]) * u[1]) - thick / 2))
    return worst <= TOL, "every part corner %r either side of the face's middle (worst %.2g)" % (thick / 2, worst)


def check_limits_and_joints():
    """Catches a part past the part limits (a 2,600 fin in one piece) or two parts' faces z-fighting."""
    face = needle_face()
    rows, sink, out = build(face)
    parts = rows.decoded()[SR.KEY_PARTS]
    sizes = [rows.part(i)[k] for i in out.parts for k in (4, 5, 6)]
    fits = all(V.MIN_SIZE <= s <= V.MAX_SIZE for s in sizes)
    flat = SC.coplanar(parts, SR.corners)["offenders"]
    counted = sink.counts() == {V.PIECE_FIN: len(out.parts)}
    return fits and flat == [] and counted, (
        "%d parts within %r..%r (largest %.1f), coplanar overlaps %s, counted as the fin"
        % (len(out.parts), V.MIN_SIZE, V.MAX_SIZE, max(sizes), flat))


def check_refusals():
    """Catches a footprint asked outside the fin or a fin outside its face accepted."""
    face = needle_face()
    _, _, out = build(face)
    bad = 0
    for call in (lambda: out.footprint(FIN[1] + 1), lambda: build(face, (-1.0,) + FIN[1:]),
                 lambda: build(face, FIN[:3] + (0.0, 0.0))):
        try:
            call()
        except ValueError:
            continue
        bad += 1
    return bad == 0, "out-of-range heights and empty fins refused (%d accepted)" % bad


# GUST's block 1 (brief 60 item 6: 560 x 430, chamfered 15%), turned; a rig column's square envelope standing off its
# face, housed from the collar's top to just over the column's top
GUST = ((40.0, 25.0), 560.0, 430.0, 0.15, 30.0, 0.0, 680.0)
COLUMN = (6.0, 12.0)          # the column's envelope: its side, and how far its back stands off the face
COLUMN_AT = 0.3               # the column's centre along the face, a share of its length
HOUSED = (67.0, 123.0)


def gust_face():
    centre, w, d, chamfer, turn, z0, z1 = GUST
    sh = F.chamfered(centre, w, d, chamfer, turn)
    return F.Form((F.Block(sh, sh, z0, z1),)).faces(0)[0]


def column(face):
    side, gap = COLUMN
    a, b = face.a0, face.b0
    u = TR.unit((b[0] - a[0], b[1] - a[1], 0.0))
    n = F.edge_normal(a, b)
    s = math.dist(a, b) * COLUMN_AT
    pts = [(s + du, gap + dn) for du, dn in ((0, 0), (side, 0), (side, side), (0, side))]
    return tuple((a[0] + u[0] * p + n[0] * q, a[1] + u[1] * p + n[1] * q) for p, q in pts)


def check_pilaster():
    """Catches a pilaster that doesn't cover its column by PILASTER_COVER on every side but the face's, stands off
    the face plane, or whose cut doesn't span its width and height."""
    face = gust_face()
    env = column(face)
    rows = SR.RowWriter()
    parent = rows.model(PREFIX, stream=SR.STREAM_PERSISTENT)
    sink = SK.Sink(rows, TR.HouseIds(), parent, PREFIX, SR.STREAM_PERSISTENT)
    out = FN.pilaster(sink, face, env, *HOUSED)
    a, b = face.a0, face.b0
    u = TR.unit((b[0] - a[0], b[1] - a[1], 0.0))

    def along(p):
        return (p[0] - a[0]) * u[0] + (p[1] - a[1]) * u[1]
    cover = (min(along(p) for p in env) - min(along(p) for p in out.outline),
             max(along(p) for p in out.outline) - max(along(p) for p in env),
             max(line_distance(p, a, b) for p in out.outline) - max(line_distance(p, a, b) for p in env))
    back = max(abs(line_distance(p, a, b)) for p in out.outline[2:])
    corners = rows.corners(out.parts[0])
    plan = all(any(math.dist(c[:2], p) <= TOL for p in out.outline) for c in corners)
    heights = sorted({round(c[2], 9) for c in corners}) == list(HOUSED)
    width = math.dist(out.outline[2], out.outline[3])
    cut = (abs(math.dist(out.cut.a, out.cut.b) - width) <= TOL and (out.cut.z0, out.cut.z1) == HOUSED
           and all(abs(line_distance(p, a, b)) <= TOL for p in (out.cut.a, out.cut.b)))
    ok = all(abs(c - V.PILASTER_COVER) <= TOL for c in cover) and back <= TOL and plan and heights and cut
    ok = ok and out.top == HOUSED[1] and V.PILASTER_COVER >= TV.SET
    try:
        FN.pilaster(sink, face, tuple((p[0] - 30 * F.edge_normal(a, b)[0], p[1] - 30 * F.edge_normal(a, b)[1])
                                      for p in env), *HOUSED)
        ok = False
    except ValueError:
        pass
    return ok, "pilaster covers its column by %s, its back on the face (%.2g), one box, cut %.1f wide %s" % (
        cover, back, width, (out.cut.z0, out.cut.z1))


def main():
    results = [check_back_on_face(), check_projection(), check_width(), check_limits_and_joints(), check_refusals(),
               check_pilaster()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
