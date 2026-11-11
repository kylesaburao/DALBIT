#!/usr/bin/env python3
"""The towers' joint block (studio/context/seoul_stadium_joint_block.py, brief 60's collar meeting the drum) on the
real plan core's ctx and a made-up NEEDLE: a 550 square shaft with a 15% chamfer at the drum's GalleryA bearing, its
COLLAR_PROUD collar's flat drum face placed on the joint line (the design note's centre 2255.80 is the bowed loft's;
a flat face meets the joint line nearer, so the test derives its centre). Run from the repo root:
    python3 studio/context/tests/seoul_stadium_joint_block_test.py
Every expected number is derived here from the joint line's apothem, the half-angle and the collar's depth. Prints PASS
or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Any

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_plan  # noqa: E402
import seoul_roof_dims as rdims  # noqa: E402
import seoul_rows as SR  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_joint_block as JB  # noqa: E402
import seoul_stadium_joints as SJ  # noqa: E402
import seoul_stadium_wall_dims as WD  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
from seoul_towers_layout import area  # noqa: E402

SHAFT_W = 550.0           # NEEDLE's square shaft (the design note's loft stand-in)
CHAMFER = 0.15
TOL = 1e-6
AREA_TOL = 1e-3           # square studs: the crescent's area against its numeric integral
STEPS = 20000             # the integral's steps across the span
GALLERY = "GalleryA"      # NEEDLE's joint
NOTCH = 5.0               # studs: a notch pushed into the shaft's outline, making it not convex
FIN_W, FIN_D = 60.0, 40.0  # a stand-in wrapped fin's width along its face and its reach out
AXIS_TOL = 0.01           # a face whose outward normal is this near the bearing or square to it is a main face
CORNER_TURN = 30.0        # degrees: the shaft turned so its chamfer's corners face the drum between the end rays
SHOE_H = 3.0              # a stand-in shoe's height: any band inside the block's height

failures: list[str] = []


def check(ok: bool, msg: str) -> None:
    print("%s %s" % ("PASS" if ok else "FAIL", msg))
    if not ok:
        failures.append(msg)


def needle(ctx: Any, gap: float = 0.0, turn: float = 0.0) -> JB.Joint:
    """The made-up NEEDLE at its joint, its collar's face `gap` off the joint line along the bearing."""
    bearing = DL.archive_dir(ctx, dict((g[0], g[1]) for g in dims.GALLERIES)[GALLERY])
    reach = WD.joint_line_apothem(ctx) + gap + V.COLLAR_PROUD + SHAFT_W / 2
    a = math.radians(bearing)
    centre = (ctx.root.x + reach * math.cos(a), ctx.root.y + reach * math.sin(a))
    shaft = list(F.chamfered(centre, SHAFT_W, SHAFT_W, CHAMFER, turn).points)
    return JB.Joint(DL.offset(shaft, V.COLLAR_PROUD), shaft, centre, bearing)


def local(ctx: Any, j: JB.Joint, p: tuple[float, float]) -> tuple[float, float]:
    """p in the joint's frame: (out along the bearing from the drum's centre, across it counter-clockwise)."""
    a = math.radians(j.bearing)
    dx, dy = p[0] - ctx.root.x, p[1] - ctx.root.y
    return dx * math.cos(a) + dy * math.sin(a), -dx * math.sin(a) + dy * math.cos(a)


def check_rays_and_z(ctx: Any, j: JB.Joint) -> None:
    """Catches end rays off the drum opening's half-angle, or the block's soffit or top off the neck's top and the
    drum's top."""
    lo, hi = JB.end_rays(j)
    check(abs(hi - j.bearing - dims.JOINT_HALF_DEG) < TOL and abs(j.bearing - lo - dims.JOINT_HALF_DEG) < TOL,
          "end rays %.3f and %.3f, JOINT_HALF_DEG %.3f either side of the bearing" % (lo, hi, dims.JOINT_HALF_DEG))
    z0, z1 = JB.block_z(ctx)
    check(abs(z0 - ctx.z(dims.JOINT_HEAD) - ctx.studs(dims.OPENING_FRAME)) < TOL and abs(z1 - ctx.z(dims.DRUM_TOP))
          < TOL and abs(JB.joint_head(ctx) - ctx.z(dims.JOINT_HEAD)) < TOL,
          "the block from the neck's top %.2f to the drum's top %.2f over the passage's head %.2f"
          % (z0, z1, JB.joint_head(ctx)))


def _crescent_area(ctx: Any, j: JB.Joint) -> float:
    root = (ctx.root.x, ctx.root.y)
    line = WD.joint_line(ctx)
    lo, hi = JB.end_rays(j)
    step = (hi - lo) / STEPS
    total = 0.0
    for k in range(STEPS):
        a = lo + (k + 0.5) * step
        r0, r1 = DL.ray_hits(line, root, a)[1], DL.ray_hits(j.shaft, root, a)[0]
        total += (r1 * r1 - r0 * r0) / 2 * math.radians(step)
    return total


def check_pieces(ctx: Any, j: JB.Joint) -> list[list[tuple[float, float]]]:
    """Catches a slice missed or doubled (the area against the crescent's integral), a non-convex or clockwise piece
    (plate needs convex CCW), or two pieces overlapping."""
    pieces = JB.block_pieces(ctx, j)
    total = sum(area(p) for p in pieces)
    want = _crescent_area(ctx, j)
    convex = all(all((b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0]) >= -TOL
                     for a, b, c in zip(p, p[1:] + p[:1], p[2:] + p[:2])) for p in pieces)
    overlap = max((area(sc_clip(p, q)) for i, p in enumerate(pieces) for q in pieces[i + 1:]), default=0.0)
    check(abs(total - want) < AREA_TOL and convex and all(area(p) > 0 for p in pieces) and overlap < sc.SLIVER_AREA,
          "the block's %d convex CCW pieces cover the crescent from the joint line to the shaft, end ray to end ray "
          "(area %.3f against %.3f; worst overlap %.2e)" % (len(pieces), total, want, overlap))
    return pieces


def sc_clip(p: list[tuple[float, float]], q: list[tuple[float, float]]) -> list[tuple[float, float]]:
    import seoul_stadium_geom as geom

    out = geom.clip_convex(p, q)
    return out if len(out) >= 3 else [(0.0, 0.0)] * 3


def check_cheeks(ctx: Any, j: JB.Joint) -> None:
    """Catches a cheek measured to the shaft or the outer line instead of the collar, or on the wrong ray: each runs
    on its end ray from the joint line's facet (centred on the next pier bearing) to the collar's flat face."""
    ap = WD.joint_line_apothem(ctx)
    ok = True
    widths = []
    for cheek, sign in zip(JB.cheeks(ctx, j), (-1, 1)):
        off = sign * dims.JOINT_HALF_DEG
        facet = sign * WD.PIER_PITCH_DEG * round(dims.JOINT_HALF_DEG / WD.PIER_PITCH_DEG)   # the nearest pier bearing
        inner = ap / math.cos(math.radians(off - facet))
        outer = ap / math.cos(math.radians(off))
        for p, r in ((cheek.inner, inner), (cheek.outer, outer)):
            x, y = local(ctx, j, p)
            ok = ok and abs(math.hypot(x, y) - r) < TOL and abs(math.degrees(math.atan2(y, x)) - off) < TOL
        widths.append(math.dist(cheek.inner, cheek.outer))
    check(ok, "the cheeks on the end rays from the joint line to the collar's corner, %.3f and %.3f wide" % tuple(
        widths))


def check_opening(ctx: Any, j: JB.Joint, pieces: list[list[tuple[float, float]]]) -> None:
    """Catches an opening off the collar's corners (the X lattice would stop short of or past them), its sides off the
    end rays or its inner edge off the shaft, and the block overlapping a stand-in collar built with the quad removed
    (the collar band less the shaft and the quad) or leaving the lintel inside the quad unfilled."""
    ap = WD.joint_line_apothem(ctx)
    quad = JB.opening(ctx, j)
    tan = math.tan(math.radians(dims.JOINT_HALF_DEG))
    want = ((quad.face_a, ap, -ap * tan), (quad.face_b, ap, ap * tan),
            (quad.shaft_a, ap + V.COLLAR_PROUD, -(ap + V.COLLAR_PROUD) * tan),
            (quad.shaft_b, ap + V.COLLAR_PROUD, (ap + V.COLLAR_PROUD) * tan))
    at = all(abs(local(ctx, j, p)[0] - x) < TOL and abs(local(ctx, j, p)[1] - y) < TOL for p, x, y in want)
    check(at and quad.z0 == JB.STREET and abs(quad.z1 - ctx.z(dims.DRUM_TOP)) < TOL,
          "the opening corner to corner on the collar's face (%.3f wide), along the end rays to the shaft (%.3f wide), "
          "from the street to %.2f" % (math.dist(quad.face_a, quad.face_b), math.dist(quad.shaft_a, quad.shaft_b),
                                       quad.z1))
    poly = JB.quad_poly(quad)
    in_collar = sum(_overlap(p, list(j.collar)) for p in pieces)
    in_shaft = sum(_overlap(p, list(j.shaft)) for p in pieces)
    in_quad = sum(_overlap(p, poly) for p in pieces)
    stone = in_collar - in_shaft - in_quad
    check(abs(stone) < AREA_TOL and abs(in_quad - area(poly)) < AREA_TOL and in_shaft < AREA_TOL,
          "the block overlaps no stand-in collar stone (%.4f sq studs) and fills the quad as the lintel (%.3f against "
          "%.3f)" % (stone, in_quad, area(poly)))


def _overlap(p: list[tuple[float, float]], q: list[tuple[float, float]]) -> float:
    return area(sc_clip(p, q))


def check_bad_placements(ctx: Any) -> None:
    """Catches a tower whose shaft reaches the joint line passing silently, and an opening silently cut across a
    corner of the collar when the end rays cross it on two edges."""
    try:
        JB.block_pieces(ctx, needle(ctx, -V.COLLAR_PROUD - 1.0))
        raised = False
    except ValueError:
        raised = True
    check(raised, "a shaft inside the joint line raises")
    try:
        JB.opening(ctx, needle(ctx, 0.0, CORNER_TURN))
        raised = False
    except ValueError:
        raised = True
    check(raised, "end rays crossing the collar on two edges raise")
    j = needle(ctx)
    notched = list(j.shaft)
    mid = ((notched[0][0] + notched[1][0]) / 2, (notched[0][1] + notched[1][1]) / 2)
    inward = math.dist(mid, j.centre)
    notched.insert(1, (mid[0] + (j.centre[0] - mid[0]) * NOTCH / inward,
                       mid[1] + (j.centre[1] - mid[1]) * NOTCH / inward))
    try:
        JB.block_pieces(ctx, j._replace(shaft=notched))
        raised = False
    except ValueError:
        raised = True
    check(raised, "a shaft outline that isn't convex raises")


def wrapped(j: JB.Joint) -> JB.Joint:
    """NEEDLE-like: its collar wrapping three outer fins, a FIN_W by FIN_D bump midway along each main face but the
    drum's (so its outline is not convex)."""
    a = math.radians(j.bearing)
    away = (math.cos(a), math.sin(a))
    out = []
    n = len(j.collar)
    for k in range(n):
        p, q = j.collar[k], j.collar[(k + 1) % n]
        out.append(p)
        length = math.dist(p, q)
        t = ((q[0] - p[0]) / length, (q[1] - p[1]) / length)
        nrm = (t[1], -t[0])
        share = nrm[0] * away[0] + nrm[1] * away[1]
        if not (share > 1.0 - AXIS_TOL or abs(share) < AXIS_TOL):
            continue   # the drum face and the chamfers keep no fin
        m = ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2)
        for s, d in ((-1, 0.0), (-1, FIN_D), (1, FIN_D), (1, 0.0)):
            out.append((m[0] + t[0] * s * FIN_W / 2 + nrm[0] * d, m[1] + t[1] * s * FIN_W / 2 + nrm[1] * d))
    return j._replace(collar=out)


def check_wrapped(ctx: Any, j: JB.Joint) -> None:
    """Catches a wrapped (non-convex) collar refused or read wrongly: three fins wrapped, the drum face's cheeks,
    opening and block stay the plain collar's."""
    w = wrapped(j)
    fins = (len(w.collar) - len(j.collar)) // 4
    same = (JB.cheeks(ctx, w) == JB.cheeks(ctx, j) and JB.opening(ctx, w) == JB.opening(ctx, j)
            and JB.block_pieces(ctx, w) == JB.block_pieces(ctx, j))
    check(fins == 3 and same, "a collar wrapping %d outer fins gives the plain collar's cheeks, opening and block"
          % fins)


def _shoe(ctx: Any, j: JB.Joint, out: float) -> SJ.Solid:
    """A stand-in shoe on the bearing's pier, its outer face `out` past the pier's face (the real one's margin)."""
    r0, r1 = WD.pier_r(ctx)
    half = WD.PIER_W / 2 + WD.PIER_SHOE_MARGIN
    a = math.radians(j.bearing)
    u, t = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
    pts = [(ctx.root.x + u[0] * r + t[0] * w, ctx.root.y + u[1] * r + t[1] * w)
           for r, w in ((r0, -half), (r1 + out, -half), (r1 + out, half), (r0, half))]
    z0 = JB.block_z(ctx)[0] + SHOE_H
    return SJ.Solid(1, pts, z0, z0 + SHOE_H, "test.shoe")


def check_checks(ctx: Any, j: JB.Joint) -> None:
    """Catches the checks passing a part that clips the block, a part inside the COPLANAR_SET reveal, or failing one
    below the block's soffit or at the real shoe's margin (exactly COPLANAR_SET off the joint line)."""
    ok = JB.checks(ctx, j, [_shoe(ctx, j, WD.PIER_SHOE_MARGIN)], "NEEDLE")
    check(all(o for o, _ in ok), "a shoe at its margin passes: " + "; ".join(m for _, m in ok))
    near = JB.checks(ctx, j, [_shoe(ctx, j, WD.PIER_SHOE_MARGIN + JB.SET - JB.JOINT_TOL / 2)], "NEEDLE")
    check(near[0][0] and not near[1][0], "a shoe inside the reveal fails the reveal: " + near[1][1])
    deep = JB.checks(ctx, j, [_shoe(ctx, j, WD.PIER_SHOE_MARGIN + 1.0)], "NEEDLE")
    check(not deep[0][0] and not deep[1][0], "a shoe into the block fails both: " + deep[0][1])
    low = _shoe(ctx, j, WD.PIER_SHOE_MARGIN + 1.0)
    low = low._replace(z0=JB.STREET, z1=JB.STREET + SHOE_H)
    under = JB.checks(ctx, j, [low], "NEEDLE")
    check(all(o for o, _ in under), "a part under the block's soffit, in the passage, passes")


def _cap_rows(ctx: Any, j: JB.Joint) -> tuple[SR.RowWriter, int, int]:
    """A stand-in bolt cap (a plumb cylinder, seoul_stadium_wall_piers' place and size) in the middle of the bearing's
    pier shoe's outer margin, and a level cylinder beside it: the writer and the two rows."""
    w = SR.RowWriter()
    model = w.model("Test", stream=SR.STREAM_PERSISTENT)
    a = math.radians(j.bearing)
    r = WD.pier_r(ctx)[1] + WD.PIER_SHOE_MARGIN / 2
    x, y = ctx.root.x + r * math.cos(a), ctx.root.y + r * math.sin(a)
    z = JB.block_z(ctx)[0] + SHOE_H
    plumb = w.member(x, y, z, x, y, z + rdims.BOLT_CAP_H, rdims.BOLT_CAP_D, rdims.BOLT_CAP_D, shape=SR.SHAPE_CYL,
                     finish=V.STONE, model=model)
    level = w.member(x, y, z, x + rdims.BOLT_CAP_H, y, z, rdims.BOLT_CAP_D, rdims.BOLT_CAP_D, shape=SR.SHAPE_CYL,
                     finish=V.STONE, model=model)
    return w, plumb, level


def check_discs(ctx: Any, j: JB.Joint) -> None:
    """Catches a plumb cylinder measured by its yaw-0 bounding square (whose corner, on a bearing off the plan's axes,
    reaches past the round cap into the reveal or the block) instead of its disc, or a level cylinder or a box taken
    for a disc. The cap's square is stood on a corner toward the block, as on a bearing 45 degrees off the axes."""
    w, plumb, level = _cap_rows(ctx, j)
    discs = JB.plumb_discs(w.decoded())
    disc = discs.get(plumb)
    check(set(discs) == {plumb} and disc is not None and abs(disc.radius - rdims.BOLT_CAP_D / 2) < TOL,
          "plumb_discs finds the plumb cap (radius %s) and not the level one" % (disc.radius if disc else None))
    if disc is None:
        return
    a = math.radians(j.bearing)
    corner = disc.radius * math.sqrt(2)
    turns = [a + k * math.pi / 2 for k in range(4)]
    hull = [(disc.centre[0] + corner * math.cos(t), disc.centre[1] + corner * math.sin(t)) for t in turns]
    z0 = JB.block_z(ctx)[0] + SHOE_H
    cap = SJ.Solid(plumb, hull, z0, z0 + rdims.BOLT_CAP_H, "test.cap")
    as_square = JB.checks(ctx, j, [cap], "NEEDLE")
    as_disc = JB.checks(ctx, j, [cap], "NEEDLE", discs)
    check(not all(o for o, _ in as_square) and all(o for o, _ in as_disc),
          "the cap's square on its corner fails, its disc passes: " + "; ".join(m for _, m in as_disc))
    pushed = JB.Disc((disc.centre[0] + WD.PIER_SHOE_MARGIN * math.cos(a),
                      disc.centre[1] + WD.PIER_SHOE_MARGIN * math.sin(a)), disc.radius)
    into = JB.checks(ctx, j, [cap], "NEEDLE", {plumb: pushed})
    check(not into[0][0] and not into[1][0], "a disc pushed into the block fails both: " + into[0][1])


def check_build(ctx: Any, j: JB.Joint, pieces: list[list[tuple[float, float]]]) -> None:
    """Catches the block written outside its footprint or height, in another finish, piece or name, or
    not structural."""
    rows = SR.RowWriter()
    parent = rows.model("Test", stream=SR.STREAM_PERSISTENT)
    sink = SK.Sink(rows, TR.HouseIds(), parent, "Test", SR.STREAM_PERSISTENT)
    parts = JB.build(sink, ctx, j)
    dec = rows.decoded()
    p = SR.FIELDS[SR.KEY_PARTS]
    names = {n[0]: n[1] for n in dec[SR.KEY_PART_NAMES]}
    z0, z1 = JB.block_z(ctx)
    bad = []
    for i in parts:
        row = dec[SR.KEY_PARTS][i - 1]
        name = names.get(i)
        polys, lo = pieces, z0
        corners = SR.corners(row)
        inside = all(any(all((b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]) >= -TOL * math.dist(a, b)
                             for a, b in zip(q, q[1:] + q[:1])) for q in polys) for c in corners)
        if (not inside or min(c[2] for c in corners) < lo - TOL or max(c[2] for c in corners) > z1 + TOL
                or row[p.index("finish")] != V.STONE or row[p.index("flags")] != JB.FLAGS
                or name != JB.NAME_BLOCK):
            bad.append(i)
    check(len(parts) > 0 and len(bad) == 0 and sink.counts() == {V.PIECE_COLLAR: len(parts)},
          "%d stone parts inside the block's footprint and height, counted as the collar (wrong: %s)"
          % (len(parts), bad[:5]))


def main() -> int:
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    j = needle(ctx)
    check_rays_and_z(ctx, j)
    pieces = check_pieces(ctx, j)
    check_cheeks(ctx, j)
    check_opening(ctx, j, pieces)
    check_bad_placements(ctx)
    check_wrapped(ctx, j)
    check_checks(ctx, j)
    check_discs(ctx, j)
    check_build(ctx, j, pieces)
    if failures:
        print("%d FAILED" % len(failures))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
