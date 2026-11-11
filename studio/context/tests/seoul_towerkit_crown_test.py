#!/usr/bin/env python3
"""The shared tower kit's crown pieces (studio/context/seoul_towerkit_crown.py): NEEDLE's three pagoda tiers and its
bronze finial, stacked as brief 60 item 7 gives them. A tier's roof stone runs through seoul_towerkit_roofstone on the
real eave law (seoul_towerkit_eave.eave_ring). Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_crown_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import math
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
sys.path.insert(0, str(CONTEXT / "tests"))
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_band_test as BT  # noqa: E402
import seoul_towerkit_crown as CR  # noqa: E402
import seoul_towerkit_eave_test as G  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_roofstone as RS  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

# parts as SeoulRows.build places them, decoded apart from seoul_rows.corners (the fin suite's luau_corners)
luau_corners = runpy.run_path(str(Path(__file__).resolve().parent / "seoul_towerkit_fin_test.py"),
                              run_name="decode")["luau_corners"]

PREFIX = "CrownTest"
ACCENT = V.accent_metal(V.TOWER_NEEDLE)   # the roof stones' lips and the finial ring: NEEDLE's accent metal
TOL = 1e-6                    # studs: float agreement
CENTRE = (120.0, -40.0)
TURN = 17.0                   # degrees: a turned shaft
TIERS = ((470.0, 3000.0, 3100.0), (400.0, 3100.0, 3200.0), (320.0, 3200.0, 3290.0))   # brief 60 item 7
FINIAL = (140.0, 3290.0, 3333.0, 170.0)   # 140 across from 3,290 to NEEDLE's top (1,000 m), the ring 170 across
OCTAGON_PARTS = 7             # crown.octagon: three boxes and four corner wedges


def fresh():
    rows = SR.RowWriter()
    parent = rows.model(PREFIX, stream=SR.STREAM_PERSISTENT)
    return rows, SK.Sink(rows, TR.HouseIds(), parent, PREFIX, SR.STREAM_PERSISTENT)


def plan_hull(points):
    pts = sorted(set((round(p[0], 9), round(p[1], 9)) for p in points))

    def half(seq):
        h = []
        for p in seq:
            while len(h) >= 2 and ((h[-1][0] - h[-2][0]) * (p[1] - h[-2][1])
                                   - (h[-1][1] - h[-2][1]) * (p[0] - h[-2][0])) <= TOL:
                h.pop()
            h.append(p)
        return h
    return half(pts)[:-1] + half(pts[::-1])[:-1]


def regular(rows, parts, centre, w):
    """Whether the parts' plan hull, as Roblox builds them, is a regular octagon w across its flats about centre, and
    its error."""
    reader = SR.reader(rows.tables())
    hull = plan_hull([c for i in parts for c in luau_corners(reader, i)])
    if len(hull) != 8:
        return False, len(hull)
    side = w * math.tan(math.pi / 8)
    err = 0.0
    for k in range(8):
        a, b = hull[k], hull[(k + 1) % 8]
        n = F.edge_normal(a, b)
        err = max(err, abs(math.dist(a, b) - side), abs((a[0] - centre[0]) * n[0] + (a[1] - centre[1]) * n[1] - w / 2))
    return err <= TOL, err


def zs(rows, parts):
    reader = SR.reader(rows.tables())
    pts = [c[2] for i in parts for c in luau_corners(reader, i)]
    return min(pts), max(pts)


def check_tier():
    """Catches a tier that isn't a regular octagon w across, or a roof stone outside the tier's own height (which would
    bury the piece standing on it): its underside at z1 - ROOF_STONE_T, its inner edge on the octagon, the octagon and
    the stone's flat top both at z1, TierOut.top z1."""
    rows, sink = fresh()
    w, z0, z1 = TIERS[0]
    out = CR.tier(sink, CENTRE, w, z0, z1, accent=ACCENT, turn_deg=TURN)
    body, roof = out.parts[:OCTAGON_PARTS], out.parts[OCTAGON_PARTS:]
    ok_oct, err = regular(rows, body, CENTRE, w)
    outline = F.chamfered(CENTRE, w, w, F.CHAMFER_OCTAGON, TURN).points
    sides = [RS.Side.of(outline, i) for i in range(len(outline))]
    inside = max(-max(s.d(c) for s in sides) for i in roof for c in rows.corners(i))
    seated = (abs(zs(rows, roof)[0] - (z1 - V.ROOF_STONE_T)) <= TOL and zs(rows, body) == (z0, z1)
              and out.top == z1)
    # within the roof stone's skin: its sloping plates (seoul_towerkit_eave.stone, roofstone.SKIN thick, square to the
    # slope) lap that far at most behind its back, into the tier
    ok = ok_oct and seated and inside <= RS.SKIN and len(out.corners) == 8
    return ok, ("tier %r: a regular octagon (err %.2g) to z1 %r, the roof stone within its height (from %r), its inner "
                "edge on the octagon (%.2g)" % (w, err, z1, z1 - V.ROOF_STONE_T, inside))


def check_finial():
    """Catches a finial or ring that isn't its width across, or a ring off the finial's centre or mid-height."""
    rows, sink = fresh()
    d, z0, z1, ring_d = FINIAL
    parts = CR.finial(sink, CENTRE, d, z0, z1, ring_d, accent=ACCENT, turn_deg=TURN)
    stem, ring = parts[:OCTAGON_PARTS], parts[OCTAGON_PARTS:]
    ok_stem, e1 = regular(rows, stem, CENTRE, d)
    ok_ring, e2 = regular(rows, ring, CENTRE, ring_d)
    lo, hi = zs(rows, ring)
    mid = (lo + hi) / 2
    ok = ok_stem and ok_ring and abs(mid - (z0 + z1) / 2) <= TOL and abs(hi - lo - V.FINIAL_RING_H) <= TOL
    finish = SR.FIELDS[SR.KEY_PARTS].index("finish")
    ok = ok and zs(rows, stem) == (z0, z1) and all(rows.part(i)[finish] == V.BRONZE for i in stem) \
        and all(rows.part(i)[finish] == ACCENT for i in ring)
    return ok, "finial %r and ring %r regular about the centre (err %.2g, %.2g), the ring %.1f tall at %.1f" % (
        d, ring_d, e1, e2, hi - lo, mid)


def check_stack():
    """Catches z-fighting in the stacked crown (each tier and the finial standing on the top below) by the joints
    gate's rule (seoul_towerkit_band_test.zfights: a shared face buried in another part isn't seen, as where a roof
    stone's corner prism and its sloping soffit plate meet on a joint's mitre, sandwiched by the next segment), or a
    part past the limits."""
    rows, sink = fresh()
    for w, z0, z1 in TIERS:
        CR.tier(sink, CENTRE, w, z0, z1, accent=ACCENT, turn_deg=TURN)
    d, z0, z1, ring_d = FINIAL
    CR.finial(sink, CENTRE, d, z0, z1, ring_d, accent=ACCENT, turn_deg=TURN)
    parts = rows.decoded()[SR.KEY_PARTS]
    flat = BT.zfights([rows.part(i + 1) for i in range(rows.count())])
    sizes = [r[k] for r in parts for k in (4, 5, 6)]
    fits = all(V.MIN_SIZE <= s <= V.MAX_SIZE for s in sizes)
    return flat == [] and fits, "crown of %d parts %s: coplanar overlaps %s, within the limits %s" % (
        len(parts), sink.counts(), flat, fits)


def check_refusals():
    """Catches a ring no wider than its finial or a tier upside down accepted."""
    _, sink = fresh()
    bad = 0
    for call in (lambda: CR.finial(sink, CENTRE, 140.0, 0.0, 50.0, 140.0, accent=ACCENT),
                 lambda: CR.tier(sink, CENTRE, 300, 10, 5, accent=ACCENT)):
        try:
            call()
        except ValueError:
            continue
        bad += 1
    return bad == 0, "bad finials and tiers refused (%d accepted)" % bad


def check_corner_thickness():
    """Catches a tier's roof stone lifting by thickening, read back from its rows: at each chamfer face's middle (a
    corner, lifted whole) the stone just behind the outer face must be ROOF_STONE_T thick, from z1 - ROOF_STONE_T +
    ROOF_LIFT up to the lifted tip (TierOut.corners)."""
    rows, sink = fresh()
    w, z0, z1 = TIERS[0]
    out = CR.tier(sink, CENTRE, w, z0, z1, accent=ACCENT, turn_deg=TURN)
    parts = [rows.part(i) for i in out.parts]
    shape = F.chamfered(CENTRE, w, w, F.CHAMFER_OCTAGON, TURN)
    n_pts = len(shape.points)
    bad, seen = [], 0
    for k, kind in enumerate(shape.kinds):
        if kind != F.FACE_CHAMFER:
            continue
        a, b = out.corners[k], out.corners[(k + 1) % n_pts]
        n = F.edge_normal(shape.points[k], shape.points[(k + 1) % n_pts])
        at = ((a[0] + b[0]) / 2 - n[0] * G.SCAN_IN, (a[1] + b[1]) / 2 - n[1] * G.SCAN_IN)
        got = G.stone_span(parts, at, z0, a[2] + V.ROOF_STONE_T)
        seen += 1
        want = (z1 - V.ROOF_STONE_T + V.ROOF_LIFT, a[2])
        if got is None or any(abs(g - h) > G.THICK_TOL for g, h in zip(got, want)):
            bad.append((k, got, want))
    return len(bad) == 0 and seen == 4, ("a tier's %d lifted corners read ROOF_STONE_T thick from the lift up (off %s)"
                                         % (seen, bad))


def main():
    results = [check_tier(), check_finial(), check_stack(), check_refusals(), check_corner_thickness()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
