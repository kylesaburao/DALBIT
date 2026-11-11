#!/usr/bin/env python3
"""The white band round a tower's collar where it meets the drum (studio/context/seoul_stadium_joint_band.py, brief
60) on the real plan core's ctx and seoul_stadium_joint_block_test's made-up NEEDLE (a 550 square shaft, 15% chamfer,
its collar's flat drum face on the joint line), with the drum's real grade piers' front strips. Run from the repo root:
    python3 studio/context/tests/seoul_stadium_joint_band_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Any

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
sys.path.insert(0, str(CONTEXT / "tests"))
import seoul_plan  # noqa: E402
import seoul_rows as SR  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_geom as geom  # noqa: E402
import seoul_stadium_joint_band as JBD  # noqa: E402
import seoul_stadium_joint_block as JB  # noqa: E402
import seoul_stadium_joint_block_test as BT  # noqa: E402
import seoul_stadium_wall_dims as WD  # noqa: E402
import seoul_stadium_wall_lines as WL  # noqa: E402
import seoul_stadium_wall_strips as WS  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
from seoul_towers_layout import area, ccw, vdot, vsub  # noqa: E402

TOL = 1e-6
PROBES = 720              # points round the collar's band at mid-depth, for its cover
RING = 1                  # NEEDLE's joint is GalleryA's, the first ring

failures: list[str] = []


def check(ok: bool, msg: str) -> None:
    print("%s %s" % ("PASS" if ok else "FAIL", msg))
    if not ok:
        failures.append(msg)


def _overlap(p: list, q: list) -> float:
    out = geom.clip_convex(p, q)
    return area(out) if len(out) >= 3 else 0.0


def neck_of(ctx: Any, j: JB.Joint) -> list:
    """A stand-in neck roof: from the drum's seam to the shaft, end ray to end ray."""
    root = (ctx.root.x, ctx.root.y)
    seam = DL.seam_line(ctx)
    pts = []
    for a in JB.end_rays(j):
        d = (math.cos(math.radians(a)), math.sin(math.radians(a)))
        for r in (DL.ray_hits(seam, root, a)[1], DL.ray_hits(list(j.shaft), root, a)[0]):
            pts.append((root[0] + d[0] * r, root[1] + d[1] * r))
    return ccw([pts[0], pts[1], pts[3], pts[2]])


def _in_cone(ctx: Any, j: JB.Joint, p: tuple) -> bool:
    """p on the joint's side: within LINE_T of the span between the end rays, nearer the drum than the centre."""
    root = (ctx.root.x, ctx.root.y)
    u = vsub(j.centre, root)
    return all(vdot(n, vsub(p, root)) <= JBD.LINE_T for _, n in JBD._away(j)) and vdot(u, vsub(p, j.centre)) < 0


def check_z(ctx: Any) -> None:
    """Catches the band off the drum's band height."""
    z0, z1 = JBD.band_z(ctx)
    w0, w1 = WS.band_z(ctx)
    check(abs(z0 - ctx.z(w0)) < TOL and abs(z1 - ctx.z(w1)) < TOL and abs(z1 - z0 - WL.BAND_H) < TOL,
          "the band from %.2f to %.2f, the drum's band" % (z0, z1))


def check_face(ctx: Any, j: JB.Joint, fronts: list) -> None:
    """Catches the face band missing a stretch the long way round, running across the joint's span, or doubled:
    every probe round the collar's band at mid-depth lies in exactly one face piece outside the joint's side, in none
    on it."""
    faces = [p for p in JBD.pieces(ctx, j, None, fronts) if p.front is None]
    mid = DL.offset(list(j.collar), JBD.LINE_T / 2)
    n = len(mid)
    perimeter = sum(math.dist(mid[k], mid[(k + 1) % n]) for k in range(n))
    bad = 0
    for i in range(PROBES):
        s = (i + 0.5) * perimeter / PROBES
        k = 0
        while s > math.dist(mid[k], mid[(k + 1) % n]):
            s -= math.dist(mid[k], mid[(k + 1) % n])
            k += 1
        a, b = mid[k], mid[(k + 1) % n]
        f = s / math.dist(a, b)
        p = (a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f)
        hits = sum(1 for q in faces if DL.inside(q.poly, p))
        bad += hits != (0 if _in_cone(ctx, j, p) else 1)
    check(bad == 0, "the face band covers the collar once the long way round, end ray to end ray, and not the joint "
          "(%d of %d probes wrong)" % (bad, PROBES))


def check_cheeks(ctx: Any, j: JB.Joint, fronts: list, neck: list) -> list:
    """Catches a cheek off its end ray's outer side, not reaching the collar or the front plane, landing on another
    pier than the flank pier next to the ray, or not standing over the neck's roof."""
    root = (ctx.root.x, ctx.root.y)
    cheeks = [p for p in JBD.pieces(ctx, j, neck, fronts) if p.front is not None]
    flank = WD.PIER_PITCH_DEG * math.ceil(dims.JOINT_HALF_DEG / WD.PIER_PITCH_DEG)
    ok = len(cheeks) == 2
    for p, (deg, nrm), sign in zip(cheeks, JBD._away(j), (-1, 1)):
        side = [vdot(nrm, vsub(q, root)) for q in p.poly]
        on_collar = sum(1 for q in p.poly if abs(DL.ray_hits(list(j.collar), q, deg)[0]) < TOL)
        on_plane = sum(1 for q in p.poly if abs(JBD.front_local(root, p.front, q)[1] - p.front.face) < TOL)
        pier = math.degrees(math.atan2(p.front.u[1], p.front.u[0]))
        ok = ok and min(side) > -TOL and max(side) < JBD.LINE_T + TOL and on_collar == 2 and on_plane == 2
        ok = ok and abs(DL.wrap(pier - j.bearing) - sign * flank) < TOL
        ok = ok and abs(p.z0 - JB.block_z(ctx)[0] - JB.SET) < TOL and abs(p.z1 - JBD.band_z(ctx)[1]) < TOL
    check(ok, "the cheeks LINE_T outside the end rays from the collar to the front plane of the flank piers at +-%g, "
          "standing COPLANAR_SET over the neck's roof" % flank)
    level = [p for p in JBD.pieces(ctx, j, None, fronts) if p.front is not None]
    check(all(abs(p.z0 - JBD.band_z(ctx)[0]) < TOL for p in level), "with no neck the cheeks keep the band's height")
    return cheeks


def check_returns(ctx: Any, j: JB.Joint, fronts: list, neck: list, cheeks: list) -> None:
    """Catches a return off the front's plane, short of the front strip's end or of the cheek's landing, or
    overlapping the cheek: each closes the band from the cheek to the drum's band."""
    root = (ctx.root.x, ctx.root.y)
    rets = JBD.returns(ctx, j, neck, fronts)
    ok = len(rets) == 2
    for r, c in zip(rets, cheeks):
        f = r.front
        local = [JBD.front_local(root, f, q) for q in r.poly]
        alongs = sorted(abs(a) for a, _ in local)
        landing = max(abs(JBD.front_local(root, f, q)[0]) for q in c.poly
                      if abs(JBD.front_local(root, f, q)[1] - f.face) < TOL)
        ok = ok and all(f.face - JBD.LINE_T - TOL <= o <= f.face + TOL for _, o in local)
        ok = ok and abs(alongs[0] - f.half) < TOL and abs(alongs[-1] - landing) < TOL
        ok = ok and _overlap(r.poly, c.poly) < sc.SLIVER_AREA and DL.clearance(r.poly, c.poly) < TOL
        ok = ok and r.z0 == c.z0 and r.z1 == c.z1
    check(ok, "the returns on the front planes from the front strips' ends to the cheeks' landings, touching them")


def check_arch_side(ctx: Any, j: JB.Joint, fronts: list, neck: list) -> None:
    """Catches a cheek with no grade pier on its side (an arch tower's arch side) taking a pier's front across the
    joint (running out into the collar, its return crossing the joint block) instead of stopping flush on the arch
    beam's outer face with no return. The hi side's piers are left out to stand in for the arch's side."""
    root = (ctx.root.x, ctx.root.y)
    lo_side = [f for f in fronts if DL.wrap(math.degrees(math.atan2(f.u[1], f.u[0])) - j.bearing) < 0]
    lo, hi = [p for p in JBD.pieces(ctx, j, neck, lo_side) if p.front is not None]
    deg = JB.end_rays(j)[1]
    face = JBD.arch_face(ctx, deg)
    corner = math.dist(root, JB.cheeks(ctx, j)[1].outer)
    on_face = [q for q in hi.poly if abs(JBD.front_local(root, face, q)[1] - face.face) < TOL]
    inward = max(math.dist(root, q) for q in hi.poly) <= corner + JBD.LINE_T
    rets = JBD.returns(ctx, j, neck, lo_side)
    check(hi.front == face and len(on_face) == 2 and inward and len(rets) == 1 and rets[0].front == lo.front,
          "with no grade pier on its side the cheek runs in from the collar (%.2f) to the arch beam's face (%.2f) "
          "with no return; the other keeps its pier and return" % (corner, face.face))


def check_samples(ctx: Any, j: JB.Joint, fronts: list, neck: list) -> list:
    """Catches a strip longer than a drum bay, strips lost or doubled in the split (their lengths against the pieces'),
    or the samples out of clockwise order about the tower."""
    found = JBD.samples(ctx, j, neck, fronts)
    faces = JBD.pieces(ctx, j, neck, fronts) + JBD.returns(ctx, j, neck, fronts)
    total = sum(JBD.face_box(p.poly, JBD.normal_of(p.poly))[2] for p in faces)
    root = (ctx.root.x, ctx.root.y)
    ref = math.atan2(root[1] - j.centre[1], root[0] - j.centre[0])
    turns = [(math.atan2(c[1] - j.centre[1], c[0] - j.centre[0]) - ref) % (2 * math.pi) for c, *_ in found]
    check(all(s[2] <= JBD.sample_len(ctx) + TOL for s in found) and abs(sum(s[2] for s in found) - total) < TOL
          and turns == sorted(turns, reverse=True),
          "%d strips at most a drum bay (%.3f) long, %.2f studs in all, clockwise about the tower"
          % (len(found), JBD.sample_len(ctx), total))
    return found


def check_unbroken(ctx: Any, j: JB.Joint, fronts: list, neck: list) -> None:
    """Catches a gap in the band: in sample order each piece touches the next, from one return to the other."""
    root = (ctx.root.x, ctx.root.y)
    every = JBD.pieces(ctx, j, neck, fronts) + JBD.returns(ctx, j, neck, fronts)

    def centre(p: Any) -> tuple:
        return (sum(q[0] for q in p.poly) / len(p.poly), sum(q[1] for q in p.poly) / len(p.poly))

    order = JBD.clockwise(j.centre, root, every, centre)
    gaps = [DL.clearance(a.poly, b.poly) for a, b in zip(order, order[1:])]
    check(max(gaps) < TOL and order[0] in JBD.returns(ctx, j, neck, fronts),
          "the band unbroken from return to return through %d pieces (widest gap %.2e)" % (len(order), max(gaps)))


def check_build(ctx: Any, j: JB.Joint, neck: list, found: list) -> None:
    """Catches strips written outside the ring's line model, not white and lit, or not one a sample."""
    rows = SR.RowWriter()
    parent = rows.model("Tower", stream=SR.STREAM_PERSISTENT)
    count = JBD.build(rows, ctx, j, neck, parent, RING)
    dec = rows.decoded()
    m = SR.FIELDS[SR.KEY_MODELS].index("name")
    p = SR.FIELDS[SR.KEY_PARTS]
    models = [k + 1 for k, row in enumerate(dec[SR.KEY_MODELS]) if row[m] == WL.line_model(WL.RING_BAND, RING)]
    parts = dec[SR.KEY_PARTS]
    names = {n[0]: n[1] for n in dec[SR.KEY_PART_NAMES]}
    ok = (count == len(found) == len(parts) and len(models) == 1
          and all(r[p.index("model")] == models[0] and r[p.index("finish")] == WL.WHITE
                  and r[p.index("flags")] == WL.LIT for r in parts)
          and all(names.get(i) == JBD.NAME_STRIP for i in range(1, len(parts) + 1)))
    check(ok, "%d white lit strips, one a sample, in %s" % (count, WL.line_model(WL.RING_BAND, RING)))


def main() -> int:
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    j = BT.needle(ctx)
    fronts = JBD.band_fronts(ctx)
    neck = neck_of(ctx, j)
    check_z(ctx)
    check_face(ctx, j, fronts)
    cheeks = check_cheeks(ctx, j, fronts, neck)
    check_returns(ctx, j, fronts, neck, cheeks)
    check_arch_side(ctx, j, fronts, neck)
    found = check_samples(ctx, j, fronts, neck)
    check_unbroken(ctx, j, fronts, neck)
    check_build(ctx, j, neck, found)
    w = BT.wrapped(j)   # NEEDLE-like, its collar wrapping three outer fins: catches a wrapped collar refused or broken
    check_face(ctx, w, fronts)
    check_unbroken(ctx, w, fronts, neck)
    check([p for p in JBD.pieces(ctx, w, neck, fronts) if p.front is not None] == cheeks,
          "the wrapped collar's cheeks are the plain collar's")
    if failures:
        print("%d FAILED" % len(failures))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
