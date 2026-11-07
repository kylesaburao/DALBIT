#!/usr/bin/env python3
"""Holes and lit bands in a facade fill (brief 42, s4; answer 127): the shared cutting of a fill's glass, members and
floor-line parts round the roof seat's shoes (holes) and along its lit glass slot (a band), for the two fills that
build a facade cell where the roof seats: seoul_towers_roof_fill (a seat window on the loft's own facets) and
seoul_towers_facade_recess (the recess's stepped outline, which takes the seat's cuts where its window holds them).
Pure Python on plan polygons; no tower geometry beyond what the caller passes.

API (an edge is one straight run of a closed CCW plan polygon, from point i to i + 1; u a fraction along edge i of
the polygon's glass line at that z; a hole (u0, u1, z0, z1); a slot the roof edge's line on an edge [(u, z), ...] by
rising u, its lit band SLOT_H tall centred on it; a point whose z is SLOT_GAP breaks the line: no band between its
neighbours, where the roof edge stands off the glass)
    GLASS, SLOT, HOLE           a cell's kinds
    SLOT_GAP                    a slot line's break point's z
    SLOT_H, MERGE               the slot band's height; cut points nearer than MERGE studs along an edge merge
    CUT_CLEAR                   a floor-line part or panel cut at a gone span stops this far short of it (the fills')
    u_on(line, i, p) -> u: plan point p's fraction along edge i of line
    merge_spans(spans) -> [(a, b)]: sorted and merged
    slot_at(slot, u) -> z or None: the roof edge's z at u on its edge (None in a break)
    slot_spans(slot, lo, hi) -> [(u0, u1)]: where the slot's band meets heights lo..hi
    gone(holes, slot, lo, hi) -> [(u0, u1)]: the u spans a part between heights lo and hi loses (each hole its heights
        meet, and the slot's band)
    cells(chord, z0, z1, holes, slot) -> [(kind, u0, u1, lo0, lo1, hi0, hi1)]: an edge chord studs long between z0 and
        z1 cut into trapezoids: kind GLASS or SLOT (a hole's are left out), from u0 to u1, the bottom line from lo0 (at
        u0) to lo1 (at u1), the top from hi0 to hi1; only the holes whose heights meet z0..z1, and the slot when its
        band does (slot_spans), cut it; a slot end dropped within MERGE of a kept cut point runs on to that point
    member_spans(p0, p1, cuts, w, d) -> [(a, b)]: the member p0-p1 (w by d) less each cut (z0, z1), each cut grown by
        how far the member's square end dips across its section and SET: its pieces' end points, each MIN_LEG tall
    hole_cuts(line_at, i, p0, p1, half, holes) -> [(z0, z1)]: the holes edge i's upright member p0-p1 (half wide along
        the edge) meets; line_at(z) the glass line at z
    Oak(chain, z0, z1, reach): the roof's oak along a tower: its edge line in plan, its heights, and how near that line a
        floor line's outer face stands flush (brief 46 item 15: the slab edges keep the slot's gap along the oak)
    oak_meets(oak, lo, hi) -> bool: oak (or None) overlaps heights lo..hi
    flush_ends(a, b, oak, depth=0.0) -> (p, q) or None: the plan points on the outer line a-b (a CCW polygon's edge)
        between which it, or the part's back face depth in from it, comes within reach; a step past the last such
        sample, past a line's end too, so no sliver of the proud part stays
    back_clear(a, b, oak, depth) -> (p, q) or None: the plan points on the outline edge a-b between which a part's back
        face depth in from it stays out of reach (a flush part's square end at a pocket's corner stops there)
    along(line, i, p) -> studs: plan point p's distance along edge i of line from its start
    within(pieces, d0, d1) / beyond(pieces, d0, d1) -> [(a, b)]: the spans inside / outside d0..d1, at least MIN_LEG long
    corner_margin(poly, v) -> studs: how far along an edge from point v its corner's facet edge member reaches (its
        half width on the bisector, the shell's depth across the mitre, SET)
    shell_cut(poly, i, rect, margins) -> plan polygon: a convex plan rectangle's part in edge i's facade shell (SLAB_OUT
        outside the edge to the glass's inner face DEEP, along the edge grown by margins (m0, m1) at its ends)
    shell_band_misses(poly, i, rect) -> bool: whether rect lies wholly outside edge i's depth band, where shell_cut is
        empty whatever its margins
    nearest(line, p) -> (i, u): the edge and fraction of a closed line's point nearest plan point p, u clamped
    slot_lines(lines, n, edge, on=None, keep=None, laid=None) -> {i: [(u, z), ...]}: a roof edge [(x, y, z), ...] on
        the glass line per edge, by rising u (lines.at(z, depth) the closed line at z, lines.chord(i, z) its edge's
        length, n its edge count), the edge's z shared out by plan length between its points (a point at each corner
        passed, the shorter way round); a pair of consecutive points is laid only when on(point) holds for both
        (every pair without on) and laid(a, b) holds for the pair (every pair without laid), and where a pair left out
        lies between laid ones on an edge the line breaks there (a SLOT_GAP point: one line an edge, in pieces);
        pieces at least MERGE long only, on edges keep(i) holds (every edge without keep)
"""
import math
import sys
from pathlib import Path
from typing import NamedTuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towers as ST  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

# ---------------------------------------------------------------------------------------------------- names
GLASS, SLOT, HOLE = "glass", "slot", "hole"   # a cell's kind
SLOT_GAP = None                               # a slot line's break: no lit band between the points either side

# ---------------------------------------------------------------------------------------------------- the facade's
SET = ST.SET
GLASS_IN, GLASS_T = ST.TIER["glass_in"], ST.KIT_GLASS_T
FIN_W = ST.TIER["fin_w"]
SLAB_OUT = ST.TIER["slab_out"]
DEEP = GLASS_IN + GLASS_T                    # the glass's inner face, in from the outline

# ---------------------------------------------------------------------------------------------------- decisions
SLOT_H = 3.0          # answer 127's slot: a lit band a few studs tall, centred on the roof edge's line (s4's decision)
MERGE = 0.3           # studs: cut points along an edge nearer than this merge, so every glass triangle's halves keep
                      # a side over MIN_LEG (a pane w wide and h tall needs w * w / h over it)
FLUSH_STEP = 0.25     # studs: an outer line is sampled this often against the oak's line (finer than any part's end)
FLAT_EPS = 1e-12      # a slot run this level (dz per unit u) is treated as level
CUT_CLEAR = MERGE     # studs: a floor-line part or panel cut at a hole or the slot stops this far short of it (its
                      # span is taken on the glass line at one height; the loft's taper and an oblique shoe shift it)


# ---------------------------------------------------------------------------------------------------- lines
def u_on(line, i, p):
    a, b = line[i], line[(i + 1) % len(line)]
    dx, dy = b[0] - a[0], b[1] - a[1]
    return ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / (dx * dx + dy * dy)


def merge_spans(spans):
    out = []
    for a, b in sorted(spans):
        if out and a <= out[-1][1]:
            out[-1] = (out[-1][0], max(out[-1][1], b))
        else:
            out.append((a, b))
    return out


# ---------------------------------------------------------------------------------------------------- the slot
def _runs(slot):
    """The slot line's runs between consecutive points, its breaks (SLOT_GAP) left out: [((ua, za), (ub, zb))]."""
    return [(a, b) for a, b in zip(slot, slot[1:]) if a[1] is not SLOT_GAP and b[1] is not SLOT_GAP]


def slot_at(slot, u):
    if len(slot) < 2 or not slot[0][0] <= u <= slot[-1][0]:
        return None
    for (ua, za), (ub, zb) in _runs(slot):
        if ua <= u <= ub:
            return za if ub - ua <= 0 else za + (zb - za) * (u - ua) / (ub - ua)
    return None


def slot_spans(slot, lo, hi):
    out = []
    for (ua, za), (ub, zb) in _runs(slot):
        if ub - ua <= 0:
            continue
        # the band meets lo..hi where its line lies strictly between lo - SLOT_H / 2 and hi + SLOT_H / 2
        a, b = lo - SLOT_H / 2, hi + SLOT_H / 2
        t0, t1 = 0.0, 1.0
        dz = zb - za
        for bound, sign in ((a, 1), (b, -1)):     # sign * (z(t) - bound) > 0
            g0, g = sign * (za - bound), sign * dz
            if abs(g) < FLAT_EPS:
                if g0 <= 0:
                    t0, t1 = 1.0, 0.0
                continue
            tc = -g0 / g
            if g > 0:
                t0 = max(t0, tc)
            else:
                t1 = min(t1, tc)
        if t1 > t0:
            out.append((ua + (ub - ua) * t0, ua + (ub - ua) * t1))
    return merge_spans(out)


def gone(holes, slot, lo, hi):
    return merge_spans([(h[0], h[1]) for h in holes if h[2] < hi and h[3] > lo] + slot_spans(slot, lo, hi))


# ---------------------------------------------------------------------------------------------------- the oak
class Oak(NamedTuple):
    chain: list
    z0: float
    z1: float
    reach: float


def oak_meets(oak, lo, hi):
    return oak is not None and lo < oak.z1 and hi > oak.z0


def _chain_dist(chain, p):
    best = math.inf
    for a, b in zip(chain, chain[1:]):
        dx, dy = b[0] - a[0], b[1] - a[1]
        ll = dx * dx + dy * dy
        t = 0.0 if ll <= 0 else max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / ll))
        best = min(best, math.hypot(p[0] - a[0] - dx * t, p[1] - a[1] - dy * t))
    return best


def _lerp2(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def flush_ends(a, b, oak, depth=0.0):
    ln = math.dist(a, b)
    n = max(1, math.ceil(ln / FLUSH_STEP))
    inward = (-(b[1] - a[1]) / ln * depth, (b[0] - a[0]) / ln * depth)
    near = [j for j in range(n + 1)
            if _chain_dist(oak.chain, p := _lerp2(a, b, j / n)) < oak.reach
            or _chain_dist(oak.chain, (p[0] + inward[0], p[1] + inward[1])) < oak.reach]
    if not near:
        return None
    return _lerp2(a, b, (near[0] - 1) / n), _lerp2(a, b, (near[-1] + 1) / n)


def back_clear(a, b, oak, depth):
    ln = math.dist(a, b)
    n = max(1, math.ceil(ln / FLUSH_STEP))
    inward = (-(b[1] - a[1]) / ln * depth, (b[0] - a[0]) / ln * depth)
    clear = [j for j in range(n + 1)
             if _chain_dist(oak.chain, ((p := _lerp2(a, b, j / n))[0] + inward[0], p[1] + inward[1])) >= oak.reach]
    return (_lerp2(a, b, clear[0] / n), _lerp2(a, b, clear[-1] / n)) if clear else None


def along(line, i, p):
    a, b = line[i], line[(i + 1) % len(line)]
    return u_on(line, i, p) * math.hypot(b[0] - a[0], b[1] - a[1])


def within(pieces, d0, d1):
    return [(max(a, d0), min(b, d1)) for a, b in pieces if min(b, d1) - max(a, d0) >= TR.MIN_LEG]


def beyond(pieces, d0, d1):
    return [q for a, b in pieces for q in ((a, min(b, d0)), (max(a, d1), b)) if q[1] - q[0] >= TR.MIN_LEG]


# ---------------------------------------------------------------------------------------------------- the cells
def _holes_on(holes, chord):
    """An edge's holes for its cells: a side within MERGE of an edge end runs to it, and holes nearer each other than
    MERGE (in their heights' overlap) join, so no sliver of glass lies between them."""
    near = MERGE / chord
    out = []
    for u0, u1, z0, z1 in sorted(holes):
        u0, u1 = (0.0 if u0 < near else u0), (1.0 if u1 > 1 - near else u1)
        if out and u0 - out[-1][1] < near and z0 < out[-1][3] and z1 > out[-1][2]:
            a = out.pop()
            out.append((min(a[0], u0), max(a[1], u1), min(a[2], z0), max(a[3], z1)))
        else:
            out.append((u0, u1, z0, z1))
    return out


def _breaks(holes, slot, levels, chord):
    """The cut points along an edge: its ends and the holes' sides (fixed), then the slot's ends and bends and wherever
    its band edges cross a level, each dropped within MERGE of one kept."""
    fixed = {0.0, 1.0} | {min(1.0, max(0.0, u)) for h in holes for u in (h[0], h[1])}
    more = [u for u, z in slot if z is not SLOT_GAP]
    for (ua, za), (ub, zb) in _runs(slot):
        for off in (-SLOT_H / 2, SLOT_H / 2):
            for lv in levels:
                if (za + off - lv) * (zb + off - lv) < 0:
                    more.append(ua + (ub - ua) * (lv - za - off) / (zb - za))
    kept = sorted(fixed)
    for u in sorted(more):
        if 0 < u < 1 and all(abs(u - k) * chord >= MERGE for k in kept):
            kept.append(u)
            kept.sort()
    return kept


def _kind(u, z, holes, e):
    if any(h[0] <= u <= h[1] and h[2] <= z <= h[3] for h in holes):
        return HOLE
    if e is not None and abs(z - e) < SLOT_H / 2:
        return SLOT
    return GLASS


def _slot_end(slot, u, near):
    """The slot's z at a cut point u: slot_at, else the z of a slot point within near (MERGE as a fraction) of u, the
    end _breaks dropped there (its run reaches u), else None."""
    e = slot_at(slot, u)
    if e is not None:
        return e
    return next((z for v, z in slot if z is not SLOT_GAP and abs(v - u) < near), None)


def cells(chord, z0, z1, holes, slot):
    holes = _holes_on([h for h in holes if h[2] < z1 and h[3] > z0], chord)
    slot = slot if slot_spans(slot, z0, z1) else []
    hz = sorted({z for h in holes for z in (h[2], h[3]) if z0 < z < z1})
    us = _breaks(holes, slot, [z0, z1] + hz, chord)
    out = []
    for u0, u1 in zip(us, us[1:]):
        um = (u0 + u1) / 2
        bounds = [(z0, z0), (z1, z1)]
        for h in holes:
            if h[0] <= um <= h[1]:
                bounds += [(z, z) for z in (h[2], h[3]) if z0 < z < z1]
        near = MERGE / chord
        e0, e1, em = _slot_end(slot, u0, near), _slot_end(slot, u1, near), slot_at(slot, um)
        if em is not None and e0 is not None and e1 is not None:
            for off in (-SLOT_H / 2, SLOT_H / 2):
                if z0 < em + off < z1:
                    bounds.append((min(z1, max(z0, e0 + off)), min(z1, max(z0, e1 + off))))
        bounds = sorted(set(bounds), key=lambda b: (b[0] + b[1]) / 2)
        for lo, hi in zip(bounds, bounds[1:]):
            zm = (lo[0] + lo[1] + hi[0] + hi[1]) / 4
            kind = _kind(um, zm, holes, em)
            if kind != HOLE:
                out.append((kind, u0, u1, lo[0], lo[1], hi[0], hi[1]))
    return out


# ---------------------------------------------------------------------------------------------------- members
def _lerp3(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def member_spans(p0, p1, cuts, w, d):
    axis = TR.unit(TR.sub(p1, p0))
    dip = math.hypot(w, d) / 2 * math.sqrt(max(0.0, 1 - axis[2] * axis[2])) / max(abs(axis[2]), TR.UNIT_EPS) + SET
    grown = [dict(z0=c0 - dip, z1=c1 + dip) for c0, c1 in cuts]
    out = []
    for za, zb in ST.window_spans(p0[2], p1[2], grown):
        out.append((_lerp3(p0, p1, (za - p0[2]) / (p1[2] - p0[2])), _lerp3(p0, p1, (zb - p0[2]) / (p1[2] - p0[2]))))
    return out


def hole_cuts(line_at, i, p0, p1, half, holes):
    out = []
    for u0, u1, z0, z1 in holes:
        for z in (z0, z1):
            t = min(1.0, max(0.0, (z - p0[2]) / (p1[2] - p0[2])))
            p = _lerp3(p0, p1, t)
            line = line_at(p[2])
            a, b = line[i], line[(i + 1) % len(line)]
            grow = half / math.hypot(b[0] - a[0], b[1] - a[1])
            if u0 - grow < u_on(line, i, p) < u1 + grow:
                out.append((z0, z1))
                break
    return out


# ---------------------------------------------------------------------------------------------------- the shell
def corner_margin(poly, v):
    n = len(poly)
    a, b, c = poly[v - 1], poly[v], poly[(v + 1) % n]
    u1 = TR.unit((b[0] - a[0], b[1] - a[1], 0.0))
    u2 = TR.unit((c[0] - b[0], c[1] - b[1], 0.0))
    half = math.acos(max(-1.0, min(1.0, TR.dot(u1, u2)))) / 2
    return FIN_W / 2 / math.cos(half) + DEEP * math.tan(half) + SET


def _clip(poly, f):
    """The part of a convex plan polygon where f(p) >= 0 (f linear)."""
    out = []
    for i, a in enumerate(poly):
        b = poly[(i + 1) % len(poly)]
        fa, fb = f(a), f(b)
        if fa >= 0:
            out.append(a)
        if (fa >= 0) != (fb >= 0):
            t = fa / (fa - fb)
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    return out


def shell_cut(poly, i, rect, margins):
    o, b = poly[i], poly[(i + 1) % len(poly)]
    ln = math.hypot(b[0] - o[0], b[1] - o[1])
    d = ((b[0] - o[0]) / ln, (b[1] - o[1]) / ln)
    nin = (-d[1], d[0])

    def s_of(p):
        return (p[0] - o[0]) * d[0] + (p[1] - o[1]) * d[1]

    def depth_of(p):
        return (p[0] - o[0]) * nin[0] + (p[1] - o[1]) * nin[1]

    cut = list(rect)
    for f in (lambda p: depth_of(p) + SLAB_OUT, lambda p: DEEP - depth_of(p),
              lambda p: s_of(p) + margins[0], lambda p: ln + margins[1] - s_of(p)):
        cut = _clip(cut, f) if cut else []
    return cut


def shell_band_misses(poly, i, rect):
    """Whether shell_cut(poly, i, rect, margins) is empty by its depth clips alone. Exact, no slack: these are the clips'
    own values; every corner below 0 on the first clip leaves nothing, and every corner below 0 on the second has the
    first keep them all (DEEP is over -SLAB_OUT), so it leaves nothing; rounding keeps max(d) + c the largest d + c."""
    o, b = poly[i], poly[(i + 1) % len(poly)]
    ln = math.hypot(b[0] - o[0], b[1] - o[1])
    nx, ny = -((b[1] - o[1]) / ln), (b[0] - o[0]) / ln
    depths = [(p[0] - o[0]) * nx + (p[1] - o[1]) * ny for p in rect]
    return max(depths) + SLAB_OUT < 0 or DEEP - min(depths) < 0


# ---------------------------------------------------------------------------------------------------- the slot's line
def nearest(line, p):
    best = None
    n = len(line)
    for i in range(n):
        u = min(1.0, max(0.0, u_on(line, i, p)))
        a, b = line[i], line[(i + 1) % n]
        q = (a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u)
        d = math.hypot(p[0] - q[0], p[1] - q[1])
        if best is None or d < best[0]:
            best = (d, i, u)
    return best[1], best[2]


def _walk(lines, n, a, b):
    """The edge's line from glass-line position a (i, u, z) to b along the edges between (the shorter way round),
    z shared out by plan length: [(i, u, z)] with a point at each corner passed."""
    (ka, ua, za), (kb, ub, zb) = a, b
    if ka == kb:
        return [a, b]
    step = 1 if (kb - ka) % n <= n // 2 else -1
    zm = (za + zb) / 2
    pts = [(ka, ua)]
    k = ka
    while k != kb:
        end = 1.0 if step == 1 else 0.0
        pts.append((k, end))
        k = (k + step) % n
        pts.append((k, 1.0 - end))
    pts.append((kb, ub))
    lens = [0.0]
    for (k0, u0), (k1, u1) in zip(pts, pts[1:]):
        lens.append(lens[-1] + (abs(u1 - u0) * lines.chord(k0, zm) if k0 == k1 else 0.0))
    total = lens[-1]
    return [(k, u, za + (zb - za) * (s / total if total > 0 else 0.0)) for (k, u), s in zip(pts, lens)]


def slot_lines(lines, n, edge, on=None, keep=None, laid=None):
    placed = []
    for x, y, z in edge:
        k, u = nearest(lines.at(z, GLASS_IN), (x, y))
        placed.append((k, u, z))
    out, dropped = {}, []
    for (pa, a), (pb, b) in zip(zip(edge, placed), zip(edge[1:], placed[1:])):
        if (on is not None and not (on(pa) and on(pb))) or (laid is not None and not laid(pa, pb)):
            dropped.append((a, b))
            continue
        for k, u, z in _walk(lines, n, a, b):
            out.setdefault(k, {})[u] = z
    gaps = {}
    for a, b in dropped:
        for k, us in _spans_by_edge(_walk(lines, n, a, b)).items():
            gaps.setdefault(k, []).append(us)
    slot = {}
    for k, pts in out.items():
        if keep is not None and not keep(k):
            continue
        laid = sorted(pts.items())
        line = _pieces(laid, merge_spans(gaps.get(k, [])), lines.chord(k, laid[0][1]))
        if line:
            slot[k] = line
    return slot


def _spans_by_edge(walk):
    """{k: (u0, u1)}: a walk's (i, u, z) points' span on each edge."""
    out = {}
    for k, u, _ in walk:
        lo, hi = out.get(k, (u, u))
        out[k] = (min(lo, u), max(hi, u))
    return out


def _pieces(line, gaps, chord):
    """An edge's laid points [(u, z)] broken at the gaps (u spans no pair was laid over) between them: the pieces at
    least MERGE long, a SLOT_GAP point between two; [] when none is."""
    pieces = [[]]
    for u, z in line:
        if pieces[-1] and any(pieces[-1][-1][0] <= lo and hi <= u and hi > lo for lo, hi in gaps):
            pieces.append([])
        pieces[-1].append((u, z))
    out = []
    for piece in pieces:
        if len(piece) >= 2 and (piece[-1][0] - piece[0][0]) * chord >= MERGE:
            if out:
                out.append(((out[-1][0] + piece[0][0]) / 2, SLOT_GAP))
            out += piece
    return out
