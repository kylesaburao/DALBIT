#!/usr/bin/env python3
"""The shared tower kit's cap (studio/context/seoul_towerkit_cap.py): GUST's step, 560 by 430 less a 530 by 410 turned
30 degrees (the upper block overhangs the lower at its corners), every part read back from its emitted row. Run from
the repo root:
    python3 studio/context/tests/seoul_towerkit_cap_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import sys
from pathlib import Path

TESTS = Path(__file__).resolve().parent
sys.path.insert(0, str(TESTS.parent))
sys.path.insert(0, str(TESTS))
import seoul_towerkit_cap as C  # noqa: E402
import seoul_towerkit_eave_test as G  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402

Z = 680.0               # studs: GUST's first step (any height)
TURN = 30.0             # degrees: GUST's block turn
STEP = 7.3              # studs: the sampling grid (off the outlines' round numbers)
EDGE = 1e-6             # studs: grid points this close to an outline aren't judged (either side is right)
PAIRS = {               # name: (outer, inner), each with and without the 0.15 chamfer
    "plain": (F.chamfered((0, 0), 560, 430, 0, 0).points, F.chamfered((0, 0), 530, 410, 0, TURN).points),
    "chamfered": (F.chamfered((0, 0), 560, 430, 0.15, 0).points, F.chamfered((0, 0), 530, 410, 0.15, TURN).points),
}


def area(poly):
    return abs(F.signed_area(tuple(poly)))


def clip_inside(poly, outline):
    """poly cut to inside a convex counter-clockwise outline: the test's own clip, apart from the module's."""
    for i in range(len(outline)):
        a, b = outline[i], outline[(i + 1) % len(outline)]
        side = [(b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0]) for p in poly]
        out = []
        for j, p in enumerate(poly):
            q, sp, sq = poly[(j + 1) % len(poly)], side[j], side[(j + 1) % len(poly)]
            if sp >= 0:
                out.append(p)
            if (sp >= 0) != (sq >= 0):
                t = sp / (sp - sq)
                out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
        poly = out
        if len(poly) < 3:
            return []
    return poly


def margin(p, outline):
    """Signed distance inside a convex outline (negative outside)."""
    best = float("inf")
    for i in range(len(outline)):
        a, b = outline[i], outline[(i + 1) % len(outline)]
        length = ((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2) ** 0.5
        best = min(best, ((b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])) / length)
    return best


def built(outer, inner, soffit=False, finish=None):
    rows, sink, _ = G.fresh()
    role = finish if finish is not None else (V.SOFFIT if soffit else V.STONE)
    parts = [rows.part(i) for i in C.cap(sink, outer, inner, Z, soffit=soffit, finish=role)]
    return sink, parts


def footprint(parts, z):
    """The parts' face area lying in the plane at z, read from their rows."""
    total = 0.0
    for row in parts:
        for n, pts in G.part_faces(row):
            if abs(abs(n[2]) - 1) <= G.TOL and all(abs(p[2] - z) <= G.TOL for p in pts):
                total += G.polygon_area(pts)
    return total


def check_area():
    """Catches a cap whose stone, read back from its rows, doesn't cover exactly area(outer) - area(outer and inner)
    (a missed or doubled piece)."""
    out = []
    ok = True
    for name, (outer, inner) in PAIRS.items():
        sink, parts = built(outer, inner)
        want = area(outer) - area(clip_inside(list(outer), inner))
        got = footprint(parts, Z)
        ok = ok and abs(got - want) <= G.AREA_TOL and sink.counts() == {V.PIECE_CAP: len(parts)}
        out.append(f"{name} {len(parts)} parts, {got:.6f} of {want:.6f}")
    return ok, "cap area exact; " + "; ".join(out)


def check_once():
    """Catches an overlap (a point in two parts) or a hole (a point of the region in none), and stone outside the
    region, on a grid through the slab's middle."""
    bad = []
    for name, (outer, inner) in PAIRS.items():
        _, parts = built(outer, inner)
        xs = [p[0] for p in outer]
        ys = [p[1] for p in outer]
        x = min(xs) - STEP
        while x < max(xs) + STEP:
            y = min(ys) - STEP
            while y < max(ys) + STEP:
                mo, mi = margin((x, y), outer), margin((x, y), inner)
                if abs(mo) > EDGE and abs(mi) > EDGE:
                    want = 1 if mo > 0 and mi < 0 else 0
                    got = sum(1 for r in parts if G.inside(r, (x, y, Z + C.CAP_T / 2)))
                    if got != want:
                        bad.append((name, round(x, 1), round(y, 1), got, want))
                y += STEP
            x += STEP
    return len(bad) == 0, f"every grid point of the region in exactly one part, none outside ({bad[:4]})"


def check_faces():
    """Catches the stone on the wrong side of z: sitting on z, or with soffit hanging below it, CAP_T thick."""
    outer, inner = PAIRS["chamfered"]
    _, below = built(outer, inner, soffit=True)
    _, above = built(outer, inner)
    zs_below = [c[2] for r in below for _, f in G.part_faces(r) for c in f]
    zs_above = [c[2] for r in above for _, f in G.part_faces(r) for c in f]
    ok = abs(max(zs_below) - Z) <= G.TOL and abs(min(zs_below) - (Z - C.CAP_T)) <= G.TOL
    ok = ok and abs(min(zs_above) - Z) <= G.TOL and abs(max(zs_above) - (Z + C.CAP_T)) <= G.TOL
    return ok, f"bottom face on z, or the top with soffit; CAP_T {C.CAP_T} thick"


def check_whole():
    """Catches inner=None not covering the whole of outer, or a nested inner that isn't cut out."""
    outer = PAIRS["chamfered"][0]
    _, parts = built(outer, None)
    whole = footprint(parts, Z)
    inset = F.chamfered((0, 0), 500, 380, 0.15, 0).points
    _, ring = built(outer, inset)
    ring_area = footprint(ring, Z)
    ok = abs(whole - area(outer)) <= G.AREA_TOL and abs(ring_area - (area(outer) - area(inset))) <= G.AREA_TOL
    _, none = built(inset, outer)
    return ok and none == [], (
        f"inner None covers outer ({len(parts)} parts); a nested ring ({len(ring)} parts); a covered outer builds none")


def check_refusals():
    """Catches a clockwise or non-convex outline accepted (the half-plane peeling needs convex outlines)."""
    outer = PAIRS["plain"][0]
    dent = ((0.0, 0.0), (10.0, 0.0), (5.0, 2.0), (10.0, 10.0), (0.0, 10.0))
    refused = 0
    for o, i in ((tuple(reversed(outer)), None), (outer, dent)):
        try:
            C.pieces(o, i)
        except ValueError:
            refused += 1
    return refused == 2, f"{refused} of 2 bad outlines refused"


def check_finish():
    """Catches a cap written in another finish than the role its caller gives (STONE, SOFFIT, FIN)."""
    bad = []
    for finish in (V.STONE, V.SOFFIT, V.FIN):
        _, parts = built(*next(iter(PAIRS.values())), finish=finish)
        bad += [finish for r in parts if r[G.COL["finish"]] != finish]
    return len(bad) == 0, f"every part in the caller's finish ({len(bad)} off)"


def main():
    results = [check_area(), check_once(), check_faces(), check_whole(), check_refusals(), check_finish()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
