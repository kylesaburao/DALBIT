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
    u_on(line, k, p) -> u: plan point p's fraction along facet k of line (seoul_towers_fill_cuts')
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
        slot where their heights meet; with oak (seoul_towers_fill_cuts.Oak) a slab edge within its heights and reach
        stands flush with the outline there (brief 46 item 15)
    slot_at, slot_spans: seoul_towers_fill_cuts' (re-exported)
The cutting round holes and along the slot is seoul_towers_fill_cuts' (cells, member_spans, gone). `put(role)` gives
a part's meta, flags and model (the caller's).
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towers as ST  # noqa: E402
import seoul_towers_fill_cuts as FC  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

u_on, slot_at, slot_spans = FC.u_on, FC.slot_at, FC.slot_spans   # re-exported for the roof seat and its checks

# ---------------------------------------------------------------------------------------------------- names
GLASS, SLOT, HOLE = FC.GLASS, FC.SLOT, FC.HOLE   # a cell's kind (seoul_towers_fill_cuts')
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
SLOT_H, MERGE = FC.SLOT_H, FC.MERGE   # the slot's band and the cut points' merge (seoul_towers_fill_cuts')
SLOT_RECESS = GLASS_T  # the slot's glass sits a glass thickness behind the facade's, so it reads let in (s4's decision)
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


def centroid(poly):
    return sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly)


def cells(tower, lines, k, z0, z1, holes, slot):
    return FC.cells(min(lines.chord(k, z) for z in (z0, z1)), z0, z1, holes, slot)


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
def _lerp3(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def _member(rows, p0, p1, cuts, w, d, up, role, put):
    """The member p0-p1 less each cut (FC.member_spans)."""
    n = 0
    for a, b in FC.member_spans(p0, p1, cuts, w, d):
        TR.member(rows, a, b, w, d, up=up, finish=ST.FIN_FIN, **put(role))
        n += 1
    return n


def _hit_cuts(lines, k, p0, p1, half, holes):
    return FC.hole_cuts(lambda z: lines.at(z, GLASS_IN), k, p0, p1, half, holes)


def vertex_margin(tower, v, z):
    """How far along a facet from vertex v its facet edge reaches (FC.corner_margin on the loft at z)."""
    return FC.corner_margin(ST.envelope(tower, z), v)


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
def _facet_box(rows, lines, k, line_z, depth_in, z_end, full_w, depth, gone, finish, put, ends=None, inside=False):
    """The rule's facetBox for a floor-line part on facet k (its lines at line_z = (bottom, top), depth_in inside the
    outline, full_w wide centred on the facet, depth deep, rising to z_end), less the u spans gone (on the glass line
    at the bottom; a span reaching a facet end runs on past it), and with ends (seoul_towers_fill_cuts.flush_ends) kept
    only between them (inside) or only outside them."""
    lo, hi = lines.at(line_z[0], depth_in), lines.at(line_z[1], depth_in)
    n = len(lo)
    k1 = (k + 1) % n
    c = math.hypot(lo[k1][0] - lo[k][0], lo[k1][1] - lo[k][1])
    cuts = []
    for u0, u1 in gone:
        d0 = -math.inf if u0 <= 0 else u_on(lo, k, lines.point(k, u0, line_z[0])) * c - FC.CUT_CLEAR
        d1 = math.inf if u1 >= 1 else u_on(lo, k, lines.point(k, u1, line_z[0])) * c + FC.CUT_CLEAR
        cuts.append((d0, d1))
    pieces = [(c / 2 - full_w / 2, c / 2 + full_w / 2)]
    for d0, d1 in FC.merge_spans(cuts):
        pieces = [p for a, b in pieces for p in ((a, min(b, d0)), (max(a, d1), b))]
    if ends is not None:
        span = sorted(FC.along(lo, k, p) for p in ends)
        pieces = (FC.within if inside else FC.beyond)(pieces, *span)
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


def build_floor_lines(rows, tower, lines, k, z0, z1, holes, slot, put, oak=None):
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
        gone = FC.gone(holes, slot, z - EDGE, z + EDGE)
        back = lines.at(z, GLASS_IN + SET)
        ends = (FC.flush_ends(outer[k], outer[k1], oak, (back[k], back[k1]))
                if FC.oak_meets(oak, z - EDGE, z + EDGE) else None)
        parts += _facet_box(rows, lines, k, (z - EDGE, z + EDGE), slab_in, z + EDGE,
                            math.hypot(outer[k1][0] - outer[k][0], outer[k1][1] - outer[k][1]),
                            GLASS_IN + SET + SLAB_OUT, gone, ST.FIN_SLAB, put(ROLE["slab"]), ends)
        if ends is not None:   # brief 46 item 15: along the oak the slab edge stands flush with the outline
            flush = lines.at(z, 0.0)
            parts += _facet_box(rows, lines, k, (z - EDGE, z + EDGE), (GLASS_IN + SET) / 2, z + EDGE,
                                math.hypot(flush[k1][0] - flush[k][0], flush[k1][1] - flush[k][1]), GLASS_IN + SET, gone,
                                ST.FIN_SLAB, put(ROLE["slab"]), ends, inside=True)
        zb, zt = z - EDGE - SPANDREL + SET, z - EDGE + SET
        parts += _facet_box(rows, lines, k, (zb, zt), spandrel_in, zt,
                            math.hypot(face[k1][0] - face[k][0], face[k1][1] - face[k][1]),
                            SET + SPANDREL_OUT, FC.gone(holes, slot, zb, zt), ST.FIN_FIN, put(ROLE["spandrel"]))
    return parts

