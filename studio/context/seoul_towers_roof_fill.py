#!/usr/bin/env python3
"""The facade inside a roof seat's window (brief 42, s4; answer 127), for seoul_towers_roof_seat: on each facet the
window holds, between its z0 and z1, the glass round the shoes' holes with the lit glass slot let into it, the
mullions and facet edges cut at the holes, and the floor lines' slab edges and spandrels cut at the holes and the
slot. The facade rule (seoul_towers_facade "Windows") builds nothing there; these are its parts' geometry, as the rule
builds them, so the window's edges meet the rule's facade. Pure Python on a tower record.

API (plan studs; z above the street; facet k 0-based, from vertex k to k + 1; u a fraction along facet k of the glass
line at that z, the loft's polygon GLASS_IN inside the outline; a facet's holes [(u0, u1, z0, z1)]; a facet's slot the
roof edge's line on it [(u, z), ...] by rising u, the slot's lit band SLOT_H tall centred on it)
    Lines(tower): the facade's lines, cached: at(z, depth) -> the loft's polygon at z, depth inside the outline
    u_on(line, k, p) -> u: plan point p's fraction along facet k of line
    cells(tower, lines, k, z0, z1, holes, slot) -> [(kind, u0, u1, lo0, lo1, hi0, hi1)]: facet k between z0 and z1
        cut into trapezoids: kind GLASS or SLOT (a hole's are left out), from u0 to u1, the bottom line from lo0 (at
        u0) to lo1 (at u1), the top from hi0 to hi1; cut points within MERGE merge (a hole's side kept)
    build_cells(rows, tower, lines, k, cells, z0, z1, put) -> (parts, slivers): two triangles a cell (one where it
        closes to a point), each two wedges, on the glass line (GLASS) or SLOT_RECESS behind it (SLOT), the facet
        straight between the window's edges z0 and z1; slivers the triangles left out under MIN_LEG
    kink(tower, z0, z1) -> studs: the loft's bend at the rings between z0 and z1 off that straight facet
    build_members(rows, tower, lines, facets, z0, z1, holes, put) -> parts: the mullions of every facet held and the
        facet edge at every vertex inside the window (both its facets held), between z0 and z1, each left out over a
        hole's z0..z1 where the hole meets it
    build_floor_lines(rows, tower, lines, k, z0, z1, holes, slot, put) -> parts: each floor line whose parts overlap
        z0..z1 (seoul_towers_facade.floor_extent), its slab edge and spandrel on facet k cut at each hole and at the
        slot where their heights meet
    slot_spans(slot, lo, hi) -> [(u0, u1)]: where the slot's band meets heights lo..hi
`put(role)` gives a part's meta, flags and model (the caller's).
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towers as ST  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

# ---------------------------------------------------------------------------------------------------- names
GLASS, SLOT, HOLE = "glass", "slot", "hole"   # a cell's kind
ROLE = dict(glass="roofseat_glass", slot="roofseat_slot", mullion="roofseat_mullion", edge="roofseat_edge",
            slab="roofseat_slab_edge", spandrel="roofseat_spandrel")   # the fill's house roles and Meta components

# ---------------------------------------------------------------------------------------------------- the facade's
SET = ST.SET
GLASS_IN, GLASS_T = ST.TIER["glass_in"], ST.KIT_GLASS_T
FIN_W, FIN_D, FIN2_W, FIN2_D = ST.TIER["fin_w"], ST.TIER["fin_d"], ST.TIER["fin2_w"], ST.TIER["fin2_d"]
SLAB_OUT, SPANDREL = ST.TIER["slab_out"], ST.TIER["spandrel"]
EDGE, SPANDREL_OUT = ST.DETAIL["floor"]["edge"], ST.DETAIL["floor"]["spandrel_out"]
DEEP = GLASS_IN + GLASS_T                    # the glass's inner face, in from the outline
MULLION_IN = GLASS_IN + SET - FIN2_D / 2     # the mullions' centre line (the rule's)
EDGE_IN = SET + FIN_D / 2                    # the facet edges' centre line (the rule's)

# ---------------------------------------------------------------------------------------------------- decisions
SLOT_H = 3.0          # answer 127's slot: a lit band a few studs tall, centred on the roof edge's line (s4's decision)
SLOT_RECESS = GLASS_T  # the slot's glass sits a glass thickness behind the facade's, so it reads let in (s4's decision)
MERGE = 0.3           # studs: cut points along a facet nearer than this merge, so every glass triangle's halves keep
                      # a side over MIN_LEG (a pane w wide and h tall needs w * w / h over it)
WINDOW_PAD = 1.0      # studs: the window reaches this far past the slot's band and the shoes (no glass sliver between)
STRAIGHT_TOL = SET    # studs: the window's straight glass off the loft's bend at a ring between its edges, at most


# ---------------------------------------------------------------------------------------------------- lines
class Lines:
    """The loft's polygon at z, depth inside the outline (seoul_towers.inset of envelope), cached."""

    def __init__(self, tower):
        self.tower = tower
        self._c = {}

    def at(self, z, depth):
        key = (z, depth)
        if key not in self._c:
            self._c[key] = ST.inset(ST.envelope(self.tower, z), depth)
        return self._c[key]

    def point(self, k, u, z, depth=GLASS_IN):
        line = self.at(z, depth)
        a, b = line[k], line[(k + 1) % len(line)]
        return (a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u, z)

    def chord(self, k, z, depth=GLASS_IN):
        line = self.at(z, depth)
        a, b = line[k], line[(k + 1) % len(line)]
        return math.hypot(b[0] - a[0], b[1] - a[1])


def u_on(line, k, p):
    a, b = line[k], line[(k + 1) % len(line)]
    dx, dy = b[0] - a[0], b[1] - a[1]
    return ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / (dx * dx + dy * dy)


def centroid(poly):
    return sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly)


# ---------------------------------------------------------------------------------------------------- the slot
def slot_at(slot, u):
    """The roof edge's z at u on its facet, or None where the slot doesn't reach."""
    if len(slot) < 2 or not slot[0][0] <= u <= slot[-1][0]:
        return None
    for (ua, za), (ub, zb) in zip(slot, slot[1:]):
        if ua <= u <= ub:
            return za if ub - ua <= 0 else za + (zb - za) * (u - ua) / (ub - ua)
    return None


def slot_spans(slot, lo, hi):
    """Where the slot's band (its line +- SLOT_H / 2) overlaps lo..hi: [(u0, u1)], merged."""
    out = []
    for (ua, za), (ub, zb) in zip(slot, slot[1:]):
        if ub - ua <= 0:
            continue
        # the band meets lo..hi where its line lies strictly between lo - SLOT_H / 2 and hi + SLOT_H / 2
        a, b = lo - SLOT_H / 2, hi + SLOT_H / 2
        t0, t1 = 0.0, 1.0
        dz = zb - za
        for bound, sign in ((a, 1), (b, -1)):     # sign * (z(t) - bound) > 0
            g0, g = sign * (za - bound), sign * dz
            if abs(g) < 1e-12:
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
    return _merge(out)


def _merge(spans):
    out = []
    for a, b in sorted(spans):
        if out and a <= out[-1][1]:
            out[-1] = (out[-1][0], max(out[-1][1], b))
        else:
            out.append((a, b))
    return out


# ---------------------------------------------------------------------------------------------------- the cells
def _holes_on(holes, chord):
    """A facet's holes for its cells: an edge within MERGE of a facet end runs to it, and holes nearer each other than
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
    """The cut points along a facet: its ends and the holes' sides (fixed), then the slot's ends and bends and wherever
    its band edges cross a level, each dropped within MERGE of one kept."""
    fixed = {0.0, 1.0} | {min(1.0, max(0.0, u)) for h in holes for u in (h[0], h[1])}
    more = [u for u, _ in slot]
    for (ua, za), (ub, zb) in zip(slot, slot[1:]):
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


def cells(tower, lines, k, z0, z1, holes, slot):
    chord = min(lines.chord(k, z) for z in (z0, z1))
    holes = _holes_on(holes, chord)
    hz = sorted({z for h in holes for z in (h[2], h[3]) if z0 < z < z1})
    us = _breaks(holes, slot, [z0, z1] + hz, chord)
    out = []
    for u0, u1 in zip(us, us[1:]):
        um = (u0 + u1) / 2
        bounds = [(z0, z0), (z1, z1)]
        for h in holes:
            if h[0] <= um <= h[1]:
                bounds += [(z, z) for z in (h[2], h[3]) if z0 < z < z1]
        e0, e1, em = slot_at(slot, u0), slot_at(slot, u1), slot_at(slot, um)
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


def _kind(u, z, holes, e):
    if any(h[0] <= u <= h[1] and h[2] <= z <= h[3] for h in holes):
        return HOLE
    if e is not None and abs(z - e) < SLOT_H / 2:
        return SLOT
    return GLASS


def kink(tower, z0, z1):
    """How far the loft's vertices at the rings between z0 and z1 stand off the straight line between its polygons at
    z0 and z1 (the window's glass runs straight between its edges, STRAIGHT_TOL)."""
    lo, hi = ST.envelope(tower, z0), ST.envelope(tower, z1)
    worst = 0.0
    for zr, ring in tower["rings"]:
        if z0 < zr < z1:
            f = (zr - z0) / (z1 - z0)
            for a, b, r in zip(lo, hi, ring):
                worst = max(worst, math.hypot(a[0] + (b[0] - a[0]) * f - r[0], a[1] + (b[1] - a[1]) * f - r[1]))
    return worst


def build_cells(rows, tower, lines, k, cs, z0, z1, put):
    """The window's glass and slot on facet k: each cell's corners on the straight glass line between the window's
    edges z0 and z1, so the glass meets the rule's at both (a ring between bends it by at most kink())."""
    parts, slivers = 0, 0
    for kind, u0, u1, lo0, lo1, hi0, hi1 in cs:
        depth = GLASS_IN if kind == GLASS else GLASS_IN + SLOT_RECESS
        finish = ST.FIN_GLASS if kind == GLASS else ST.FIN_GLOW

        def at(u, z, depth=depth):
            a, b = lines.point(k, u, z0, depth), lines.point(k, u, z1, depth)
            return _lerp3(a, b, (z - z0) / (z1 - z0))

        a, b, c, d = at(u0, lo0), at(u1, lo1), at(u1, hi1), at(u0, hi0)
        inside = (*centroid(lines.at(z0, depth)), lo0)
        tris = []
        if hi1 - lo1 >= TR.MIN_LEG:
            tris.append((a, b, c))
        if hi0 - lo0 >= TR.MIN_LEG:
            tris.append((a, c, d) if hi1 - lo1 >= TR.MIN_LEG else (a, b, d))
        for tri in tris:
            try:
                TR.triangle(rows, *tri, GLASS_T, finish=finish, inside=inside, **put(ROLE[kind]))
                parts += 2
            except ValueError:
                slivers += 1
    return parts, slivers


# ---------------------------------------------------------------------------------------------------- members
def _span_cut(za, zb, cuts):
    """za..zb less each cut z0..z1: the spans at least MIN_LEG tall."""
    return ST.window_spans(za, zb, [dict(z0=c0, z1=c1) for c0, c1 in cuts])


def _lerp3(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def _member(rows, p0, p1, cuts, w, d, up, role, put):
    """The member p0-p1 less each cut, each cut grown by how far the member's square end dips across its section
    (the member leans with the loft) and SET, so no end corner reaches into the hole."""
    axis = TR.unit(TR.sub(p1, p0))
    dip = math.hypot(w, d) / 2 * math.sqrt(max(0.0, 1 - axis[2] * axis[2])) / max(abs(axis[2]), TR.UNIT_EPS) + SET
    cuts = [(c0 - dip, c1 + dip) for c0, c1 in cuts]
    n = 0
    for za, zb in _span_cut(p0[2], p1[2], cuts):
        a = _lerp3(p0, p1, (za - p0[2]) / (p1[2] - p0[2]))
        b = _lerp3(p0, p1, (zb - p0[2]) / (p1[2] - p0[2]))
        TR.member(rows, a, b, w, d, up=up, finish=ST.FIN_FIN, **put(role))
        n += 1
    return n


def _hit_cuts(lines, k, p0, p1, half, holes):
    """The holes' z ranges facet k's member p0-p1 (half wide along the facet) meets: its u at the hole's two heights
    within the hole's u range grown by its half width."""
    out = []
    for u0, u1, z0, z1 in holes:
        for z in (z0, z1):
            t = min(1.0, max(0.0, (z - p0[2]) / (p1[2] - p0[2])))
            p = _lerp3(p0, p1, t)
            line = lines.at(p[2], GLASS_IN)
            grow = half / lines.chord(k, p[2])
            if u0 - grow < u_on(line, k, p) < u1 + grow:
                out.append((z0, z1))
                break
    return out


def vertex_margin(tower, v, z):
    """How far along a facet from vertex v its facet edge reaches: the edge's half width on the bisector, the
    shell's depth across the mitre, and SET."""
    poly = ST.envelope(tower, z)
    n = len(poly)
    a, b, c = poly[v - 1], poly[v], poly[(v + 1) % n]
    u1 = TR.unit((b[0] - a[0], b[1] - a[1], 0.0))
    u2 = TR.unit((c[0] - b[0], c[1] - b[1], 0.0))
    half = math.acos(max(-1.0, min(1.0, TR.dot(u1, u2)))) / 2
    return FIN_W / 2 / math.cos(half) + DEEP * math.tan(half) + SET


def build_members(rows, tower, lines, facets, z0, z1, holes, put):
    n, parts = tower["sides"], 0
    for s0, s1, _ in ST.facade_sections(tower):
        za, zb = max(s0, z0), min(s1, z1)
        if zb - za < TR.MIN_LEG:
            continue
        raw_lo = ST.envelope(tower, s0)
        for k in facets:
            k1 = (k + 1) % n
            normal = TR.unit((raw_lo[k1][1] - raw_lo[k][1], -(raw_lo[k1][0] - raw_lo[k][0]), 0.0))
            lo, hi = lines.at(s0, MULLION_IN), lines.at(s1, MULLION_IN)
            m = ST.mullions(math.hypot(raw_lo[k1][0] - raw_lo[k][0], raw_lo[k1][1] - raw_lo[k][1]))
            for q in range(1, m + 1):
                t = q / (m + 1)
                p0 = (lo[k][0] + (lo[k1][0] - lo[k][0]) * t, lo[k][1] + (lo[k1][1] - lo[k][1]) * t, s0)
                p1 = (hi[k][0] + (hi[k1][0] - hi[k][0]) * t, hi[k][1] + (hi[k1][1] - hi[k][1]) * t, s1)
                a, b = _lerp3(p0, p1, (za - s0) / (s1 - s0)), _lerp3(p0, p1, (zb - s0) / (s1 - s0))
                cuts = _hit_cuts(lines, k, a, b, FIN2_W / 2 + SET, holes.get(k, []))
                parts += _member(rows, a, b, cuts, FIN2_W, FIN2_D, normal, ROLE["mullion"], put)
        for v in range(n):
            if v not in facets or (v - 1) % n not in facets:
                continue
            lo, hi = lines.at(s0, EDGE_IN), lines.at(s1, EDGE_IN)
            p0, p1 = (*lo[v], s0), (*hi[v], s1)
            up = (raw_lo[v][0] - lo[v][0], raw_lo[v][1] - lo[v][1], 0.0)
            a, b = _lerp3(p0, p1, (za - s0) / (s1 - s0)), _lerp3(p0, p1, (zb - s0) / (s1 - s0))
            cuts = _vertex_cuts(tower, lines, v, holes)
            parts += _member(rows, a, b, cuts, FIN_W, FIN_D, up, ROLE["edge"], put)
    return parts


def _vertex_cuts(tower, lines, v, holes):
    """The holes' z ranges that reach within vertex v's margin on either facet beside it."""
    n = tower["sides"]
    out = []
    for k, near_end in (((v - 1) % n, True), (v, False)):
        for u0, u1, z0, z1 in holes.get(k, []):
            margin = max(vertex_margin(tower, v, z) / lines.chord(k, z) for z in (z0, z1))
            if (near_end and u1 > 1 - margin) or (not near_end and u0 < margin):
                out.append((z0, z1))
    return out


# ---------------------------------------------------------------------------------------------------- floor lines
def _facet_box(rows, lines, k, line_z, depth_in, z_end, full_w, depth, gone, finish, put):
    """The rule's facetBox for a floor-line part on facet k (its lines at line_z = (bottom, top), depth_in inside the
    outline, full_w wide centred on the facet, depth deep, rising to z_end), less the u spans gone (on the glass line
    at the bottom; a span reaching a facet end runs on past it)."""
    lo, hi = lines.at(line_z[0], depth_in), lines.at(line_z[1], depth_in)
    n = len(lo)
    k1 = (k + 1) % n
    c = math.hypot(lo[k1][0] - lo[k][0], lo[k1][1] - lo[k][1])
    cuts = []
    for u0, u1 in gone:
        d0 = -math.inf if u0 <= 0 else u_on(lo, k, lines.point(k, u0, line_z[0])) * c
        d1 = math.inf if u1 >= 1 else u_on(lo, k, lines.point(k, u1, line_z[0])) * c
        cuts.append((d0, d1))
    pieces = [(c / 2 - full_w / 2, c / 2 + full_w / 2)]
    for d0, d1 in _merge(cuts):
        pieces = [p for a, b in pieces for p in ((a, min(b, d0)), (max(a, d1), b))]
    parts = 0
    for d0, d1 in pieces:
        if d1 - d0 < TR.MIN_LEG:
            continue
        frac = (d0 + d1) / 2 / c
        b = (lo[k][0] + (lo[k1][0] - lo[k][0]) * frac, lo[k][1] + (lo[k1][1] - lo[k][1]) * frac, line_z[0])
        t = (hi[k][0] + (hi[k1][0] - hi[k][0]) * frac, hi[k][1] + (hi[k1][1] - hi[k][1]) * frac, line_z[1])
        x = (lo[k1][0] - lo[k][0], lo[k1][1] - lo[k][1], 0.0)
        yaw, pitch, roll = TR.angles(x, TR.sub(t, b))
        y = TR.axes(yaw, pitch, roll)[1]
        h = (z_end - b[2]) / y[2]
        m = TR.add(b, TR.scale(y, h / 2))
        rows.box(m[0], m[1], m[2], d1 - d0, depth, h, yaw, pitch, roll, finish=finish, **put)
        parts += 1
    return parts


def _gone(holes, slot, lo, hi):
    """The u spans a floor-line part between heights lo and hi loses: each hole its heights meet, and the slot."""
    return _merge([(h[0], h[1]) for h in holes if h[2] < hi and h[3] > lo] + slot_spans(slot, lo, hi))


def build_floor_lines(rows, tower, lines, k, z0, z1, holes, slot, put):
    slab_in = (GLASS_IN + SET - SLAB_OUT) / 2
    spandrel_in = GLASS_IN + (SET - SPANDREL_OUT) / 2
    parts = 0
    for _, z in ST.floor_lines(tower):
        flo, fhi = ST.floor_extent(z)
        if not (flo < z1 and fhi > z0):
            continue
        outer = lines.at(z, -SLAB_OUT)
        face = lines.at(z, GLASS_IN - SPANDREL_OUT)
        n = len(outer)
        k1 = (k + 1) % n
        parts += _facet_box(rows, lines, k, (z - EDGE, z + EDGE), slab_in, z + EDGE,
                            math.hypot(outer[k1][0] - outer[k][0], outer[k1][1] - outer[k][1]),
                            GLASS_IN + SET + SLAB_OUT, _gone(holes, slot, z - EDGE, z + EDGE), ST.FIN_SLAB,
                            put(ROLE["slab"]))
        zb, zt = z - EDGE - SPANDREL + SET, z - EDGE + SET
        parts += _facet_box(rows, lines, k, (zb, zt), spandrel_in, zt,
                            math.hypot(face[k1][0] - face[k][0], face[k1][1] - face[k][1]),
                            SET + SPANDREL_OUT, _gone(holes, slot, zb, zt), ST.FIN_FIN, put(ROLE["spandrel"]))
    return parts
