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


# ---------------------------------------------------------------------------------------------------- Luau's decode
# The part as SeoulRows.build makes it, worked out here apart from seoul_rows.corners: the encoded tables read back
# (seoul_rows.reader, as SeoulRowsRead reads SeoulPlan), Size = (sx, sz, sy), CFrame = CFrame.new(Kit.world(cx, cy,
# cz)) * Kit.yaw(yaw) * CFrame.Angles(0, 0, pitch) * CFrame.Angles(roll, 0, 0) as matrices (Kit.world (x, y, z) ->
# (x, z, -y); Kit.yaw = CFrame.Angles(0, yaw, 0)), and a WedgePart's solid: its bottom face and its full-height face at
# local +Z, the slope falling to the bottom edge at local -Z (docs/detail-notes/seoul/rows.md "The exact transform").
PART_FIELDS = SR.FIELDS[SR.KEY_PARTS]


def _rx(a):
    c, s = math.cos(a), math.sin(a)
    return ((1, 0, 0), (0, c, -s), (0, s, c))


def _ry(a):
    c, s = math.cos(a), math.sin(a)
    return ((c, 0, s), (0, 1, 0), (-s, 0, c))


def _rz(a):
    c, s = math.cos(a), math.sin(a)
    return ((c, -s, 0), (s, c, 0), (0, 0, 1))


def _mul(a, b):
    return tuple(tuple(sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)) for i in range(3))


def luau_corners(reader, index):
    """A box's or wedge's plan corners as the Luau builder places the decoded row."""
    row = dict(zip(PART_FIELDS, reader.part(index)))
    m = _mul(_mul(_ry(math.radians(row["yaw"])), _rz(math.radians(row["pitch"]))), _rx(math.radians(row["roll"])))
    hx, hy, hz = row["sx"] / 2, row["sz"] / 2, row["sy"] / 2
    if row["shape"] == SR.SHAPE_WEDGE:
        local = [(x, -hy, z) for x in (-hx, hx) for z in (-hz, hz)] + [(x, hy, hz) for x in (-hx, hx)]
    else:
        local = [(x, y, z) for x in (-hx, hx) for y in (-hy, hy) for z in (-hz, hz)]
    centre = (row["cx"], row["cz"], -row["cy"])
    out = []
    for v in local:
        w = [centre[i] + sum(m[i][k] * v[k] for k in range(3)) for i in range(3)]
        out.append((w[0], -w[2], w[1]))
    return out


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
    """Catches a part past the part limits (a 2,600 fin in one piece), two parts' faces z-fighting, or a fin part
    not in the palette's FIN role."""
    face = needle_face()
    rows, sink, out = build(face)
    parts = rows.decoded()[SR.KEY_PARTS]
    sizes = [rows.part(i)[k] for i in out.parts for k in (4, 5, 6)]
    fits = all(V.MIN_SIZE <= s <= V.MAX_SIZE for s in sizes)
    flat = SC.coplanar(parts, SR.corners)["offenders"]
    counted = sink.counts() == {V.PIECE_FIN: len(out.parts)}
    fin_role = all(rows.part(i)[PART_FIELDS.index("finish")] == V.FIN for i in out.parts)
    return fits and flat == [] and counted and fin_role, (
        "%d parts within %r..%r (largest %.1f), coplanar overlaps %s, counted as the fin, all FIN"
        % (len(out.parts), V.MIN_SIZE, V.MAX_SIZE, max(sizes), flat))


def check_decoded():
    """Catches a fin part that Roblox builds outside the fin (a wedge's slope facing the wrong way or its axes
    swapped): each corner of each of NEEDLE's four fins, decoded as SeoulRows.build places it, lies on or behind the
    fin's outer plane, on or in front of the face plane, and within the fin's width."""
    centre, w0, w1, c0, c1, z0, z1 = SHAFT
    block = F.Block(F.chamfered(centre, w0, w0, c0, 0.0), F.chamfered(centre, w1, w1, c1, 0.0), z0, z1)
    faces = [f for f in F.Form((block,)).faces(0) if f.kind == F.FACE_MAIN]
    rows = SR.RowWriter()
    parent = rows.model(PREFIX, stream=SR.STREAM_PERSISTENT)
    sink = SK.Sink(rows, TR.HouseIds(), parent, PREFIX, SR.STREAM_PERSISTENT)
    fins = [(face, FN.fin(sink, face, *FIN)) for face in faces]
    reader = SR.reader(rows.tables())
    worst = [0.0, 0.0, 0.0]
    for face, out in fins:
        p0, n = plane(face)
        o_l, o_r, _, _ = out.footprint(out.z0)
        top_l = out.footprint(out.z1)[0]
        outer_n = TR.unit(TR.cross(TR.sub((*o_r, out.z0), (*o_l, out.z0)), TR.sub((*top_l, out.z1), (*o_l, out.z0))))
        outer_n = outer_n if TR.dot(outer_n, (face.normal[0], face.normal[1], 0.0)) > 0 else TR.scale(outer_n, -1)
        a, b = face.a0, face.b0
        mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        u = TR.unit((b[0] - a[0], b[1] - a[1], 0.0))
        for i in out.parts:
            for c in luau_corners(reader, i):
                worst[0] = max(worst[0], TR.dot(TR.sub(c, (*o_l, out.z0)), outer_n))
                worst[1] = max(worst[1], -TR.dot(TR.sub(c, p0), n))
                worst[2] = max(worst[2], abs((c[0] - mid[0]) * u[0] + (c[1] - mid[1]) * u[1]) - out.thick / 2)
    return max(worst) <= TOL, ("four fins as Roblox builds them: past the outer plane %.2g, behind the face %.2g, "
                               "outside the width %.2g" % tuple(worst))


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
    the face plane, lacks its cap (CAP_T on z1), whose cut doesn't span its width and height, or whose plan
    (pilaster_plan, no sink) differs from what pilaster() builds."""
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
    plan = FN.pilaster_plan(face, env, *HOUSED)
    same = (plan.outline, plan.top, plan.cut, plan.parts) == (out.outline, out.top, out.cut, ())
    capped = same and out.top == HOUSED[1] + V.CAP_T and len(out.parts) > 1 and sink.counts().get(V.PIECE_CAP, 0) > 0
    capped = capped and rows.part(out.parts[0])[PART_FIELDS.index("finish")] == V.FIN
    ok = ok and capped and V.PILASTER_COVER >= TV.SET
    try:
        FN.pilaster(sink, face, tuple((p[0] - 30 * F.edge_normal(a, b)[0], p[1] - 30 * F.edge_normal(a, b)[1])
                                      for p in env), *HOUSED)
        ok = False
    except ValueError:
        pass
    return ok, "pilaster covers its column by %s, its back on the face (%.2g), capped to %.1f, cut %.1f wide %s" % (
        cover, back, out.top, width, (out.cut.z0, out.cut.z1))


# a fake stadium trim (brief 60, NEEDLE through the stadium roof): a stub TRIM_STUB (run, top) and a foot rising
# through TRIM_FOOT's (run, z) stations, runs from the face's middle at the fin's foot; TRIM_GRID points a side over the
# section for the coverage check
TRIM_STUB = (30.0, 150.0)
TRIM_FOOT = ((10.0, 300.0), (70.0, 360.0), (140.0, 400.0))
TRIM_GRID = 97


def _trimmed():
    face = needle_face()
    a, b = FN.face_line(face, FIN[0])
    trim = FN.Trim(((a[0] + b[0]) / 2, (a[1] + b[1]) / 2), TRIM_FOOT, *TRIM_STUB)
    rows = SR.RowWriter()
    parent = rows.model(PREFIX, stream=SR.STREAM_PERSISTENT)
    sink = SK.Sink(rows, TR.HouseIds(), parent, PREFIX, SR.STREAM_PERSISTENT)
    tris = []
    real = sink.triangle

    def record(piece, p, q, r, thick, **kw):
        tris.append((p, q, r))
        return real(piece, p, q, r, thick, **kw)
    sink.triangle = record
    return face, trim, rows, FN.fin(sink, face, *FIN, trim), tris


def _in_triangle(p, tri):
    (ax, ay), (bx, by), (cx, cy) = tri
    d = [(bx - ax) * (p[1] - ay) - (by - ay) * (p[0] - ax), (cx - bx) * (p[1] - by) - (cy - by) * (p[0] - bx),
         (ax - cx) * (p[1] - cy) - (ay - cy) * (p[0] - cx)]
    return all(v >= -TOL for v in d) or all(v <= TOL for v in d)


def check_trim():
    """Catches a trimmed fin (a Trim: the stadium's keep-out) building stone outside what the trim keeps (under the
    foot, or past the stub's run or top), leaving out stone it keeps, past the part limits (the trim cuts each stacked
    piece), or with sections(z) off its runs."""
    face, trim, rows, out, tris = _trimmed()
    n = F.edge_normal(*FN.face_line(face, FIN[0]))

    def qz(c):
        return ((c[0] - trim.origin[0]) * n[0] + (c[1] - trim.origin[1]) * n[1], c[2])

    outside = 0
    for i in out.parts:
        for c in rows.corners(i):
            q, z = qz(c)
            stub = q <= trim.stub_run + TOL and z <= trim.stub_top + TOL
            outside += 0 if stub or z >= trim.foot_at(q) - TOL else 1
    flat = [tuple(qz(c) for c in t) for t in tris]
    missed = 0
    for i in range(TRIM_GRID):
        for j in range(TRIM_GRID):
            z = out.z0 + (out.z1 - out.z0) * (i + 0.5) / TRIM_GRID
            a, b = FN.face_line(face, z)
            back = qz((((a[0] + b[0]) / 2), (a[1] + b[1]) / 2, z))[0]
            q = back + out.proj_at(z) * (j + 0.5) / TRIM_GRID
            kept = any(q0 < q < q1 for q0, q1 in trim.runs(back, back + out.proj_at(z), z))
            covered = any(_in_triangle((q, z), t) for t in flat)
            missed += 0 if kept == covered else 1
    sizes = [rows.part(i)[k] for i in out.parts for k in (4, 5, 6)]
    fits = all(V.MIN_SIZE <= s <= V.MAX_SIZE for s in sizes)
    z = TRIM_FOOT[1][1]
    a, b = FN.face_line(face, z)
    back = qz(((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, z))[0]
    reach = [max(line_distance(p, a, b) for p in o) for o in out.sections(z)]
    want = [q1 - back for _, q1 in trim.runs(back, back + out.proj_at(z), z)]
    return outside == 0 and missed == 0 and fits and all(abs(r - w) <= TOL for r, w in zip(reach, want)), (
        "a trimmed fin: %d part corners outside the trim, %d of %d section points kept and not built or built and not "
        "kept, %d parts within the limits %s, sections at z %g reaching %s (the runs %s)"
        % (outside, missed, TRIM_GRID ** 2, len(out.parts), fits, z, reach, want))


def check_trim_refusals():
    """Catches a Trim whose stub reaches its foot (stone built twice) or whose foot falls (the fin's kept section no
    longer one stretch from the face), let through."""
    bad = 0
    for stub_top, foot in ((TRIM_FOOT[0][1], TRIM_FOOT), (TRIM_STUB[1], ((0.0, 300.0), (10.0, 290.0)))):
        try:
            FN.Trim((0.0, 0.0), foot, TRIM_STUB[0], stub_top)
            bad += 1
        except ValueError:
            pass
    return bad == 0, "a Trim refuses a stub reaching its foot and a falling foot (%d let through)" % bad


def main():
    results = [check_back_on_face(), check_projection(), check_width(), check_decoded(), check_limits_and_joints(),
               check_refusals(), check_pilaster(), check_trim(), check_trim_refusals()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
