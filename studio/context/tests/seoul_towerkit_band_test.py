#!/usr/bin/env python3
"""The shared tower kit's band (studio/context/seoul_towerkit_band.py) on GUST's first block, 560 by 430 with the 0.15
chamfer, every part read back from its emitted row. Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_band_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.

The band's surfaces are sampled on a grid per segment: a point PROBE inside each visible surface must lie in a part of
its finish (no gap), and a point PROBE outside it in no part (nothing proud of the stone). PROBE is half the skin, so a
probe inside lands in the skin slab and one outside clears every part that keeps to the surface.
"""
import math
import sys
from pathlib import Path

TESTS = Path(__file__).resolve().parent
sys.path.insert(0, str(TESTS.parent))
sys.path.insert(0, str(TESTS))
import seoul_stadium_checks as SC  # noqa: E402
import seoul_towerkit_band as B  # noqa: E402
import seoul_towerkit_eave as E  # noqa: E402
import seoul_towerkit_eave_test as G  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

TOP = 100.0                         # studs: the test band's level top (any height)
PROBE = V.BAND_LINE_SET / 2         # half the band's skin
GRID = (0.25, 0.5, 0.75)            # sample shares across a surface
ARRIS = 0.01                        # share of a face's height just over its bottom arris (where the soffit meets it)
TRI_W = ((1 / 3, 1 / 3), (0.6, 0.2), (0.2, 0.6), (0.2, 0.2))   # barycentric samples in a triangle
NEAR_JOINT = 0.02                   # share of a segment from its joint where the lines are probed
COPLANAR_TOL = SC.kit_number("Detail", "SEAM_W") / 10   # Kit.Detail.COPLANAR_TOL (SEAM_W / 10): the joints gate's
COL = G.COL
ACCENT = V.accent_metal(V.TOWER_GUST)   # the test band's tower accent metal (its edge)


def build(shape=None):
    shape = G.shape() if shape is None else shape
    rows, sink, _ = G.fresh()
    out = B.band(sink, shape, TOP, accent=ACCENT)
    ring = B.band_eave(shape, TOP)
    parts = [rows.part(i + 1) for i in range(rows.count())]
    return sink, out, ring, parts


def lerp(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(len(a)))


def hits(parts, p, finish=None):
    return [r for r in parts if (finish is None or r[COL["finish"]] == finish) and G.inside(r, p)]


def groove(seg, u):
    lo, hi = B._groove(seg)
    return lo[0] + (lo[1] - lo[0]) * u, hi[0] + (hi[1] - hi[0]) * u


def face_samples(seg):
    """(point on the outer face, outward normal) over both courses, the face's own heights."""
    n = (seg.normal[0], seg.normal[1], 0.0)
    out = []
    for u in GRID:
        o = lerp(seg.bottom[0], seg.bottom[1], u)
        top = seg.top[0][2] + (seg.top[1][2] - seg.top[0][2]) * u
        g_lo, g_hi = groove(seg, u)
        for lo, hi in ((o[2], g_lo), (g_hi, top)):
            out += [((o[0], o[1], lo + (hi - lo) * s), n) for s in GRID]
    return out


def arris_finish(seg):
    """The finish just over the bottom arris: the face's where the soffit slopes up to it, else the soffit plate's (it
    owns the bottom skin of a flat soffit's face, seoul_towerkit_eave.stone)."""
    return V.BAND if max(seg.lift) > 0 else V.SOFFIT


def arris_samples(seg):
    """(point, outward normal, finish) on the outer face just over its bottom arris (where a slab lifting by
    thickening, or a soffit plate leaning off the face, would leave it open)."""
    n = (seg.normal[0], seg.normal[1], 0.0)
    out = []
    for u in GRID:
        o = lerp(seg.bottom[0], seg.bottom[1], u)
        top = seg.top[0][2] + (seg.top[1][2] - seg.top[0][2]) * u
        out.append(((o[0], o[1], o[2] + (top - o[2]) * ARRIS), n, arris_finish(seg)))
    return out


def _tri_samples(tri, up):
    """Points in a plane triangle, with its unit normal facing up (up True) or down."""
    normal = TR.unit(TR.cross(TR.sub(tri[1], tri[0]), TR.sub(tri[2], tri[0])))
    normal = normal if (normal[2] > 0) == up else TR.scale(normal, -1.0)
    out = []
    for w in TRI_W:
        p = TR.add(TR.add(TR.scale(tri[0], w[0]), TR.scale(tri[1], w[1])), TR.scale(tri[2], 1 - w[0] - w[1]))
        out.append((p, normal))
    return out


def soffit_samples(seg):
    """(point, outward normal) on the underside: the module's split of it (seoul_towerkit_eave.soffit)."""
    return [s for tri in E.soffit(seg) for s in _tri_samples(tri, False)]


def under_samples(seg):
    """Points on the underside clear of the warm line (it hangs under the outer GLOW_LINE_W)."""
    o0, o1 = seg.bottom[0][:2], seg.bottom[1][:2]
    along = math.dist(o0, o1)

    def depth(p):
        return abs((o1[0] - o0[0]) * (p[1] - o0[1]) - (o1[1] - o0[1]) * (p[0] - o0[0])) / along
    return [(p, n) for p, n in soffit_samples(seg) if depth(p) > V.GLOW_LINE_W]


def top_samples(seg):
    """Points on the top plate (the module's documented split of its quad), clear of the bronze edge."""
    inset = [(seg.top[e][0] - seg.mitre[e][0] * V.BAND_LINE_SET, seg.top[e][1] - seg.mitre[e][1] * V.BAND_LINE_SET,
              seg.top[e][2]) for e in (0, 1)]
    a, b, c, d = seg.top_inner[0], inset[0], inset[1], seg.top_inner[1]
    tris = ((a, b, c), (a, c, d)) if TR.length(TR.sub(c, a)) <= TR.length(TR.sub(d, b)) else ((a, b, d), (b, c, d))
    return [s for tri in tris for s in _tri_samples(tri, True)]


def check_count(sink, out, ring, parts):
    """Reports the part count (the estimate); catches parts outside the part size limits."""
    sizes = [r[COL[k]] for r in parts for k in ("sx", "sy", "sz")]
    ok = all(V.MIN_SIZE <= s <= V.MAX_SIZE for s in sizes) and sink.counts() == {V.PIECE_BAND: len(parts)}
    return ok, (f"band(): {len(parts)} parts over {len(ring)} segments, sizes "
                f"{min(sizes):.3f}..{max(sizes):.3f}")


def check_surfaces(sink, out, ring, parts):
    """Catches a gap in the fascia's face, underside or top (a probe inside finds no stone of its finish: BAND, the
    underside SOFFIT) or stone proud of them (a probe outside lands in a part)."""
    gaps, proud = [], []
    for k, seg in enumerate(ring):
        samples = [(p, n, V.BAND) for p, n in face_samples(seg) + top_samples(seg)]
        samples += [(p, n, V.SOFFIT) for p, n in under_samples(seg)] + arris_samples(seg)
        for p, n, finish in samples:
            if not hits(parts, TR.add(p, TR.scale(n, -PROBE)), finish):
                gaps.append((k, tuple(round(x, 2) for x in p)))
            if hits(parts, TR.add(p, TR.scale(n, PROBE))):
                proud.append((k, tuple(round(x, 2) for x in p)))
    return len(gaps) == 0 and len(proud) == 0, (
        f"fascia surfaces closed and nothing proud ({len(gaps)} gaps, {len(proud)} proud; first {(gaps + proud)[:3]})")


def check_groove(sink, out, ring, parts):
    """Catches a brass line missing from its groove, not BAND_LINE_SET back, or not at the face's mid-height (it must
    rise with the lifted corners)."""
    bad = []
    for k, seg in enumerate(ring):
        n = (seg.normal[0], seg.normal[1], 0.0)
        for u in GRID:
            o = lerp(seg.bottom[0], seg.bottom[1], u)
            mid = sum(groove(seg, u)) / 2
            face = (o[0], o[1], mid)
            open_ = TR.add(face, TR.scale(n, -V.BAND_LINE_SET / 2))        # in the groove, in front of the brass
            brass = TR.add(face, TR.scale(n, -V.BAND_LINE_SET * 1.5))      # in the brass
            if hits(parts, open_) or not hits(parts, brass, V.BAND_LINE):
                bad.append((k, u))
    return len(bad) == 0, f"the brass line BAND_LINE_SET back at the face's mid-height ({len(bad)} off)"


def check_lines(sink, out, ring, parts):
    """Catches a gap in the brass, bronze or warm line at a joint (each probed just either side of every joint), or a
    line in the wrong place (the bronze on the lifted top's outer edge, the warm line under the soffit's outer edge,
    its centre clear of the stone: not buried where the soffit slopes)."""
    bad = []
    for k, seg in enumerate(ring):
        n = (seg.normal[0], seg.normal[1], 0.0)
        along = TR.unit(TR.sub(seg.top[1], seg.top[0]))
        rise = TR.unit(TR.cross(n, along))
        rise = rise if rise[2] > 0 else TR.scale(rise, -1.0)
        for u in (NEAR_JOINT, 0.5, 1 - NEAR_JOINT):
            edge = lerp(seg.top[0], seg.top[1], u)
            bronze = TR.add(TR.add(edge, TR.scale(rise, V.EDGE_BRONZE_H / 2)), TR.scale(n, -V.EDGE_BRONZE_D / 2))
            o = lerp(seg.bottom[0], seg.bottom[1], u)
            glow = lerp(B._glow_point(seg, 0), B._glow_point(seg, 1), u)
            if hits(parts, glow, V.SOFFIT) or hits(parts, glow, V.BAND):
                bad.append((k, u, "glow buried"))
            mid = sum(groove(seg, u)) / 2
            brass = TR.add((o[0], o[1], mid), TR.scale(n, -V.BAND_LINE_SET * 1.5))
            for p, finish in ((bronze, ACCENT), (glow, V.GLOW), (brass, V.BAND_LINE)):
                if not hits(parts, p, finish):
                    bad.append((k, u, finish))
    glow_flags = all(r[COL["flags"]] == B.GLOW_FLAGS for r in parts if r[COL["finish"]] == V.GLOW)
    return len(bad) == 0 and glow_flags, f"brass, bronze and warm lines continuous through every joint ({bad[:4]})"


def _flat(normal, f, g):
    """Two faces in one plane as 2D polygons in the plane's (u, v) axes, both counter-clockwise."""
    u = TR.unit(TR.sub(f[1], f[0]))
    v = TR.cross(normal, u)
    out = []
    for face in (f, g):
        poly = [(TR.dot(p, u), TR.dot(p, v)) for p in face]
        if _area2(poly) < 0:
            poly = poly[::-1]
        out.append(poly)
    return out, u, v


def _area2(poly):
    return sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1]
               for i in range(len(poly)))


def _width(poly):
    """A convex polygon's least width (over its edges, the farthest point from the edge's line)."""
    best = 0.0 if all(math.dist(p, poly[0]) == 0 for p in poly) else math.inf
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        length = math.dist(a, b)
        if length > 0:
            best = min(best, max(abs((b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])) for p in poly)
                       / length)
    return best


def _clip(poly, clip):
    """Convex poly cut by convex clip (Sutherland-Hodgman), both counter-clockwise."""
    for i in range(len(clip)):
        a, b = clip[i], clip[(i + 1) % len(clip)]
        side = [((b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])) for p in poly]
        nxt = []
        for j, p in enumerate(poly):
            q, sp, sq = poly[(j + 1) % len(poly)], side[j], side[(j + 1) % len(poly)]
            if sp >= 0:
                nxt.append(p)
            if (sp >= 0) != (sq >= 0):
                t = sp / (sp - sq)
                nxt.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
        poly = nxt
        if len(poly) < 3:
            return []
    return poly


def zfights(parts):
    """Face pairs that z-fight by the joints gate's rule (Kit.Joint.coplanar), wedges' faces included: the same
    outward normal within COPLANAR_TOL, one face's centre within COPLANAR_TOL of the other's plane, overlapping by more
    than COPLANAR_TOL both ways (its least width), and not buried (no other part just outside the overlap's centre)."""
    faces = []
    buckets = {}
    for idx, row in enumerate(parts):
        for normal, pts in G.part_faces(row):
            key = tuple(round(c / COPLANAR_TOL) for c in normal)
            off = TR.dot(normal, pts[0])
            centre = TR.scale(tuple(map(sum, zip(*pts))), 1 / len(pts))
            faces.append((idx, normal, pts, off, centre))
            buckets.setdefault((key, math.floor(off / COPLANAR_TOL)), []).append(len(faces) - 1)
    found = []
    for (key, cell), members in buckets.items():
        near = [j for c in (cell - 1, cell, cell + 1) for j in buckets.get((key, c), ())]
        for fi in members:
            idx, normal, pts, off, centre = faces[fi]
            for gj in near:
                jdx, gn, gpts, _, gc = faces[gj]
                if gj <= fi or jdx == idx or max(abs(a - b) for a, b in zip(normal, gn)) > COPLANAR_TOL:
                    continue
                if abs(TR.dot(TR.sub(gc, pts[0]), normal)) > COPLANAR_TOL:
                    continue
                (pf, pg), u, v = _flat(normal, pts, gpts)
                shared = _clip(pf, pg)
                if len(shared) < 3:
                    continue
                if _width(shared) <= COPLANAR_TOL:
                    continue
                xs, ys = [p[0] for p in shared], [p[1] for p in shared]
                cx, cy = sum(xs) / len(xs), sum(ys) / len(ys)
                at = TR.add(TR.add(TR.scale(u, cx), TR.scale(v, cy)), TR.scale(normal, off))
                probe = TR.add(at, TR.scale(normal, 2 * COPLANAR_TOL))
                if any(G.inside(r, probe) for k, r in enumerate(parts) if k not in (idx, jdx)):
                    continue
                found.append((idx, jdx, round(abs(_area2(shared)) / 2, 6)))
    return found


def check_zfight(sink, out, ring, parts):
    """Catches two band parts with faces facing the same way in one plane and overlapping (z-fighting)."""
    found = zfights(parts)
    return len(found) == 0, f"no coplanar overlapping faces among the band's parts ({len(found)}: {found[:3]})"


def check_out(sink, out, ring, parts):
    """Catches an eave line that isn't the closed ring of top-outer points from vertex 0 with unit level normals, or
    corners that aren't the lifted tips."""
    pts = G.outline()
    nodes = out.eave_line
    ok = len(nodes) == len(ring) + 1 and nodes[0] == nodes[-1] and nodes[0][0] == ring[0].top[0]
    ok = ok and all(nodes[k][0] == ring[k].top[0] for k in range(len(ring)))
    ok = ok and all(abs(TR.length(n) - 1) <= G.TOL and n[2] == 0 for _, n in nodes)
    ok = ok and len(out.corners) == len(pts)
    ok = ok and all(abs(c[2] - (TOP + V.BAND_LIFT)) <= G.TOL for c in out.corners)
    ok = ok and all(abs(c[0] - pts[i][0]) > 0 for i, c in enumerate(out.corners))
    level = [s for s in ring if s.level]
    ok = ok and all(s.top[0][2] == TOP and s.bottom[0][2] == TOP - V.BAND_H for s in level)
    return ok, f"eave line: {len(nodes)} nodes, closed from vertex 0; {len(out.corners)} tips at TOP + BAND_LIFT"


def main():
    state = build()
    results = [check(*state) for check in (check_count, check_surfaces, check_groove, check_lines, check_zfight,
                                           check_out)]
    w, d = G.LEG     # SKY GATE's leg: a plain rectangle, every corner square
    leg = build(((0.0, 0.0), (w, 0.0), (w, d), (0.0, d)))
    for check in (check_count, check_surfaces, check_groove, check_lines, check_zfight):
        passed, msg = check(*leg)
        results.append((passed, f"{w:g} x {d:g} rectangle: {msg}"))
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
