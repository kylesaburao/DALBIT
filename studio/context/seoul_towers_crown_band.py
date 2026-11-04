#!/usr/bin/env python3
"""The towers' crowns' geometry and their glazed bands (brief 42, s4): the convex solids the crowns are made of and
the band builder that dresses one in the facade's look (seoul_towers_facade's THE FACADE RULE: glass glassIn inside
the outline, facet edges and mullions in P:Fin, slab edges on the house's floor lines), written through the section's
row writer. seoul_towers_crown.py (the crowns) uses it; pure Python, no ctx.

API
    Solid(poly, z0, z1, cuts=()) -> a convex solid: the vertical prism of the convex CCW plan polygon poly from z0 to
        z1, less every cut. A cut is (n, d, role): it keeps the points p with n . p <= d (n a unit 3-vector), role
        GLAZED (its face is glazed, as a facet is), ROOF (a roof slab ROOF_T thick lies under its face) or BARE (nothing
        is built on it: the glass meets it).
        .facet(k) -> the vertical facet k (vertex k to k + 1) as a 3D polygon clipped by the cuts ([] when cut away)
        .cut_face(i) -> cut i's face as a 3D polygon; .section(z) -> the plan polygon at z
        .span(p) -> (z_lo, z_hi) of the vertical line at plan p inside z0..z1 and the cuts (the polygon not tested),
            or None when empty
        .glass_solid(top_role) -> the solid the glass bounds: poly GLASS_IN in, a GLAZED cut GLASS_IN in, a ROOF cut
            (and z1 when top_role is ROOF) ROOF_T down; .under_roofs(top_role) the same with only the roofs moved
    Writer: what the band builder writes through, a protocol: .put(component, n) -> (model, meta) reserving n parts in
        a chunk model, and .rows (the section's seoul_rows.RowWriter).
    band(w, solid, *, glass=FIN_GLASS, top=ROOF, lines=FLOOR_GRID, on_ring=False, cut_glass=None) -> parts written:
        the solid dressed as the facade: glass on every facet and GLAZED cut (a rectangle as one box, else a fan of
        triangles, seoul_towers_rows.triangle on the inside of the plane; a GLAZED cut's through cut_glass(w, i, face,
        inside, glass) -> parts when given, for a face with an opening in it); a facet edge on every vertex line and the
        facade's
        mullions on every facet, both over the glass solid's span (with on_ring from a slab ring's top at z0, so their
        ends stand clear of the facade's members ending at the loft's top); with lines FLOOR_GRID a slab edge (the
        facade's section and reach) on every house floor line strictly inside the band, on every facet with glass
        behind it, under the roofs; and the roofs: a plate over the polygon SLAB_OUT out (top ROOF) and a slab under
        every ROOF cut's face.
    plate(w, poly, z0, z1, component, finish) -> parts: a flat convex plate (seoul_towers_layout.plate)
    slab_ring(w, poly, z) -> parts: the facade's slab edge on every facet of poly at floor line z (a band's joint),
        JOINT_DEPTH deep: the facade's mullions ending at the loft's top stop inside it
    slab(w, face, t, inside, component, finish) -> parts: a planar convex 3D polygon as a slab t thick on the side of
        its plane toward `inside` (a fan of triangles)
    floor_lines(z0, z1) -> [z]: the house's floor lines (seoul_towers LOBBY_TOP + j FLOOR) strictly inside z0..z1 with a
        slab edge's half height to spare at both ends
    clip3(poly, n, d), plane_basis(n), fan(poly), chord_span(poly, origin, along, across, s), scaled(poly, k, about):
        the polygon helpers below
The suite: python3 studio/context/tests/seoul_towers_crown_test.py
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towers as ST  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

# ---------------------------------------------------------------------------------------------------- names
GLAZED, ROOF, BARE = "glazed", "roof", "bare"          # a cut's role
FLOOR_GRID = "floor_grid"                               # a band's slab edges on the house's floor lines
NO_LINES = "no_lines"                                   # a band with no slab edges (a room's view)
C_GLASS, C_EDGE, C_MULLION, C_SLAB_EDGE, C_ROOF = "crown_glass", "crown_edge", "crown_mullion", "crown_slab_edge", \
    "crown_roof"

# ------------------------------------------------------------------------------------------------- the facade's values
FIN_GLASS, FIN_FIN, FIN_SLAB = ST.FIN_GLASS, ST.FIN_FIN, ST.FIN_SLAB
GLASS_IN, GLASS_T = ST.TIER["glass_in"], ST.KIT_GLASS_T
FIN_W, FIN_D, FIN2_W, FIN2_D = ST.TIER["fin_w"], ST.TIER["fin_d"], ST.TIER["fin2_w"], ST.TIER["fin2_d"]
SLAB_OUT = ST.TIER["slab_out"]
EDGE = ST.DETAIL["floor"]["edge"]                       # a slab edge's half height
SET = ST.SET
EDGE_IN = SET + FIN_D / 2                               # the facet edges' centre line in from the outline
MULLION_IN = GLASS_IN + SET - FIN2_D / 2                # the mullions' centre line
SLAB_IN = (GLASS_IN + SET - SLAB_OUT) / 2               # a slab edge's centre line
SLAB_DEPTH = GLASS_IN + SET + SLAB_OUT                  # its depth: SET into the glass out to SLAB_OUT past the outline
JOINT_DEPTH = SLAB_DEPTH + SET                          # a slab ring's: SET deeper, so the facade's mullions ending in it
                                                        # (their inner face SET into the glass too) stop inside it, no
                                                        # face shared
ROOF_T = ST.ROOF_SLAB_T                                 # the towers' slab (the galleries' roof, the lobby's ceiling)
STRUCT = ST.SR.FLAG_STRUCTURAL
UP = TR.UP

# ---------------------------------------------------------------------------------------------------- decisions
EPS = 1e-6               # studs: points this close are one point; a signed distance this small is on the plane
FAR = 1e5                # studs: half the side of the square a cut's face is clipped from (past any tower)
RIGHT = 1e-6             # a facet polygon is a rectangle when its sides' unit vectors are square within this


# ---------------------------------------------------------------------------------------------------- 3D polygons
def lerp3(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def dedupe(poly):
    out = []
    for p in poly:
        if len(out) == 0 or TR.length(TR.sub(p, out[-1])) > EPS:
            out.append(p)
    while len(out) > 1 and TR.length(TR.sub(out[0], out[-1])) <= EPS:
        out.pop()
    return out


def clip3(poly, n, d):
    """The part of a convex 3D polygon where n . p <= d (Sutherland-Hodgman, one half-space); [] when less than a
    triangle stays."""
    out = []
    m = len(poly)
    for i in range(m):
        a, b = poly[i], poly[(i + 1) % m]
        da, db = TR.dot(n, a) - d, TR.dot(n, b) - d
        if da <= EPS:
            out.append(a)
        if (da < -EPS and db > EPS) or (da > EPS and db < -EPS):
            out.append(lerp3(a, b, da / (da - db)))
    out = drop_collinear(dedupe(out))
    return out if len(out) >= 3 else []


def drop_collinear(poly):
    """The polygon without vertices on a straight line between their neighbours."""
    out = list(poly)
    changed = True
    while changed and len(out) >= 3:
        changed = False
        for i in range(len(out)):
            a, b, c = out[i - 1], out[i], out[(i + 1) % len(out)]
            if TR.length(TR.cross(TR.sub(b, a), TR.sub(c, b))) <= EPS * max(1.0, TR.length(TR.sub(c, a))):
                del out[i]
                changed = True
                break
    return out


def plane_basis(n):
    """Two unit vectors square to n and to each other."""
    seed = (1.0, 0.0, 0.0) if abs(n[0]) < 0.9 else (0.0, 1.0, 0.0)
    u = TR.unit(TR.cross(n, seed), "plane_basis")
    return u, TR.cross(n, u)


def centroid3(points):
    return tuple(sum(p[i] for p in points) / len(points) for i in range(3))


def fan(poly):
    """A convex polygon's triangles from its first vertex."""
    return [(poly[0], poly[i], poly[i + 1]) for i in range(1, len(poly) - 1)]


# ---------------------------------------------------------------------------------------------------- plan helpers
def scaled(poly, k, about):
    return [(about[0] + (p[0] - about[0]) * k, about[1] + (p[1] - about[1]) * k) for p in poly]


def chord_span(poly, origin, along, across, s):
    """(t_min, t_max): where the line origin + across s + along t crosses the convex polygon, or None."""
    p0 = (origin[0] + across[0] * s, origin[1] + across[1] * s)
    lo, hi = -math.inf, math.inf
    n = len(poly)
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        nrm = (b[1] - a[1], -(b[0] - a[0]))                 # outward on a CCW outline
        den = nrm[0] * along[0] + nrm[1] * along[1]
        num = nrm[0] * (a[0] - p0[0]) + nrm[1] * (a[1] - p0[1])
        if abs(den) < EPS:
            if num < 0:
                return None
            continue
        t = num / den
        if den > 0:
            hi = min(hi, t)
        else:
            lo = max(lo, t)
    return (lo, hi) if hi > lo else None


def outward(poly, k):
    """Facet k's outward plan unit normal (CCW outline)."""
    a, b = poly[k], poly[(k + 1) % len(poly)]
    t = LY.vunit(LY.vsub(b, a))
    return (t[1], -t[0])


# ---------------------------------------------------------------------------------------------------- the solid
class Solid:
    """A convex solid: a vertical prism of a convex CCW plan polygon from z0 to z1 less its cuts (module docstring)."""

    def __init__(self, poly, z0, z1, cuts=()):
        self.poly = LY.ccw([tuple(p) for p in poly])
        self.z0, self.z1 = z0, z1
        self.cuts = [(tuple(n), d, role) for n, d, role in cuts]

    def _clip(self, poly, skip=None):
        for i, (n, d, _) in enumerate(self.cuts):
            if i != skip and len(poly) > 0:
                poly = clip3(poly, n, d)
        return poly

    def facet(self, k):
        a, b = self.poly[k], self.poly[(k + 1) % len(self.poly)]
        quad = [(a[0], a[1], self.z0), (b[0], b[1], self.z0), (b[0], b[1], self.z1), (a[0], a[1], self.z1)]
        return self._clip(quad)

    def bounds(self):
        """The half-spaces of the prism itself: each facet's plane, the floor and the top."""
        out = []
        for k in range(len(self.poly)):
            nx, ny = outward(self.poly, k)
            out.append(((nx, ny, 0.0), nx * self.poly[k][0] + ny * self.poly[k][1]))
        return out + [((0.0, 0.0, -1.0), -self.z0), ((0.0, 0.0, 1.0), self.z1)]

    def cut_face(self, i):
        n, d, _ = self.cuts[i]
        mid = _mean2(self.poly)
        q = (mid[0], mid[1], (self.z0 + self.z1) / 2)
        p0 = TR.sub(q, TR.scale(n, TR.dot(n, q) - d))
        u, v = plane_basis(n)
        poly = [TR.add(p0, TR.add(TR.scale(u, su * FAR), TR.scale(v, sv * FAR)))
                for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for bn, bd in self.bounds():
            if len(poly) > 0:
                poly = clip3(poly, bn, bd)
        return self._clip(poly, skip=i)

    def top_face(self):
        return self._clip([(p[0], p[1], self.z1) for p in self.poly])

    def section(self, z):
        cut = self._clip([(p[0], p[1], z) for p in self.poly])
        return [(p[0], p[1]) for p in cut]

    def span(self, p):
        lo, hi = self.z0, self.z1
        for n, d, _ in self.cuts:
            rest = d - n[0] * p[0] - n[1] * p[1]
            if abs(n[2]) < EPS:
                if rest < -EPS:
                    return None
            elif n[2] > 0:
                hi = min(hi, rest / n[2])
            else:
                lo = max(lo, rest / n[2])
        return (lo, hi) if hi - lo > TR.MIN_LEG else None

    def glass_solid(self, top_role):
        cuts = []
        for n, d, role in self.cuts:
            shift = GLASS_IN if role == GLAZED else ROOF_T if role == ROOF else 0.0
            cuts.append((n, d - shift, role))
        z1 = self.z1 - ROOF_T if top_role == ROOF else self.z1
        return Solid(LY.inset(self.poly, GLASS_IN), self.z0, z1, cuts)

    def under_roofs(self, top_role):
        """The solid with every ROOF cut (and z1 when top_role is ROOF) ROOF_T down: what lies under the roofs."""
        cuts = [(n, d - ROOF_T if role == ROOF else d, role) for n, d, role in self.cuts]
        return Solid(self.poly, self.z0, self.z1 - ROOF_T if top_role == ROOF else self.z1, cuts)

    def centre(self):
        m = _mean2(self.poly)
        return (m[0], m[1], (self.z0 + self.z1) / 2)


def _mean2(poly):
    return (sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly))


# ---------------------------------------------------------------------------------------------------- writing
def _rectangle(poly):
    """(centre, along unit, up unit, width, height) when a 3D quad is a rectangle with vertical sides, else None."""
    if len(poly) != 4:
        return None
    sides = [TR.sub(poly[(i + 1) % 4], poly[i]) for i in range(4)]
    if any(TR.length(s) < TR.MIN_LEG for s in sides):
        return None
    units = [TR.unit(s, "rectangle") for s in sides]
    if any(abs(TR.dot(units[i], units[(i + 1) % 4])) > RIGHT for i in range(4)):
        return None
    vertical = [i for i in range(4) if abs(abs(units[i][2]) - 1) <= RIGHT]
    if len(vertical) != 2:
        return None
    h_side = (vertical[0] + 1) % 4
    return (centroid3(poly), units[h_side], (0.0, 0.0, 1.0), TR.length(sides[h_side]),
            TR.length(sides[vertical[0]]))


def glass_face(w, poly, inside, finish, component=C_GLASS):
    """A planar convex 3D polygon as glass GLASS_T thick on its inside: a box when it's an upright rectangle, else a
    fan of triangles. Returns the parts written."""
    rect = _rectangle(poly)
    if rect is not None:
        c, along, _, width, height = rect
        n = TR.unit(TR.cross(along, UP), "glass")
        if TR.dot(n, TR.sub(inside, c)) < 0:
            n = TR.scale(n, -1)
        mid = TR.add(c, TR.scale(n, GLASS_T / 2))
        model, meta = w.put(component, 1)
        w.rows.box(mid[0], mid[1], mid[2], width, GLASS_T, height, math.degrees(math.atan2(along[1], along[0])),
                   finish=finish, meta=meta, flags=STRUCT, model=model)
        return 1
    return slab(w, poly, GLASS_T, inside, component, finish)


def slab(w, face, t, inside, component, finish):
    count = 0
    for tri in fan(face):
        model, meta = w.put(component, 2)
        TR.triangle(w.rows, *tri, t, finish=finish, meta=meta, flags=STRUCT, model=model, inside=inside)
        count += 2
    return count


def plate(w, poly, z0, z1, component, finish, flags=STRUCT):
    model, meta = w.put(component, 3 * len(poly))
    return len(LY.plate(w.rows, LY.ccw(poly), z0, z1, finish=finish, meta=meta, flags=flags, model=model))


def vertical_member(w, p, span, size, out, component, finish=FIN_FIN):
    """A plumb member at plan p over span (z_lo, z_hi), size (w across, d deep), its depth along plan `out`."""
    model, meta = w.put(component, 1)
    TR.member(w.rows, (p[0], p[1], span[0]), (p[0], p[1], span[1]), size[0], size[1], finish=finish, meta=meta,
              flags=STRUCT, model=model, up=(out[0], out[1], 0.0))
    return 1


def slab_edge(w, a, b, nrm, z, extend=(0.0, 0.0), depth=SLAB_DEPTH):
    """The facade's slab edge along the outline segment a-b (outward normal nrm) at floor line z: SLAB_OUT past the
    outline, depth deep inward."""
    t = LY.vunit(LY.vsub(b, a))
    inset = SLAB_IN + (depth - SLAB_DEPTH) / 2
    p0 = (a[0] - t[0] * extend[0] - nrm[0] * inset, a[1] - t[1] * extend[0] - nrm[1] * inset, z)
    p1 = (b[0] + t[0] * extend[1] - nrm[0] * inset, b[1] + t[1] * extend[1] - nrm[1] * inset, z)
    model, meta = w.put(C_SLAB_EDGE, 1)
    TR.member(w.rows, p0, p1, depth, 2 * EDGE, finish=FIN_SLAB, meta=meta, flags=STRUCT, model=model, up=UP)
    return 1


def _corner_reach(poly, k):
    """How far past vertex k the outer line (SLAB_OUT out) runs along a facet: SLAB_OUT tan of half the corner's turn
    (the facade's slab edges span the outer line's chord, so neighbours meet at the outer corner)."""
    n0, n1 = outward(poly, k - 1), outward(poly, k)
    c = max(-1.0, min(1.0, n0[0] * n1[0] + n0[1] * n1[1]))
    return SLAB_OUT * math.sqrt(max(0.0, (1 - c) / (1 + c)))


def slab_ring(w, poly, z):
    poly = LY.ccw(poly)
    n = len(poly)
    count = 0
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        count += slab_edge(w, a, b, outward(poly, k), z, (_corner_reach(poly, k), _corner_reach(poly, (k + 1) % n)),
                           JOINT_DEPTH)
    return count


def floor_lines(z0, z1):
    j = math.ceil((z0 + EDGE - ST.LOBBY_TOP) / ST.FLOOR)
    out = []
    while ST.LOBBY_TOP + j * ST.FLOOR < z1 - EDGE:
        z = ST.LOBBY_TOP + j * ST.FLOOR
        if z - EDGE > z0 + EPS:
            out.append(z)
        j += 1
    return out


def _segment(solid, a, b, z):
    """(lo, hi): the part of the plan segment a-b at height z inside the solid's cuts, as distances from a, or None."""
    lo, hi = 0.0, LY.vlen(LY.vsub(b, a))
    tt = LY.vunit(LY.vsub(b, a))
    for n, d, _ in solid.cuts:
        f0 = n[0] * a[0] + n[1] * a[1] + n[2] * z - d          # n . p - d along the segment: f0 + f1 s
        f1 = n[0] * tt[0] + n[1] * tt[1]
        if abs(f1) < EPS:
            if f0 > EPS:
                return None
        elif f1 > 0:
            hi = min(hi, -f0 / f1)
        else:
            lo = max(lo, -f0 / f1)
    return (lo, hi) if hi - lo > TR.MIN_LEG else None


def _facet_floor(w, solid, k, z):
    """Facet k's slab edge at floor line z where the whole slab edge is inside the solid (clipped by its cuts)."""
    poly, n = solid.poly, len(solid.poly)
    a, b = poly[k], poly[(k + 1) % n]
    spans = [_segment(solid, a, b, zz) for zz in (z - EDGE, z + EDGE)]
    if spans[0] is None or spans[1] is None:
        return 0
    seg = (max(spans[0][0], spans[1][0]), min(spans[0][1], spans[1][1]))
    chord = LY.vlen(LY.vsub(b, a))
    if seg[1] - seg[0] <= TR.MIN_LEG:
        return 0
    tt = LY.vunit(LY.vsub(b, a))
    pa, pb = (a[0] + tt[0] * seg[0], a[1] + tt[1] * seg[0]), (a[0] + tt[0] * seg[1], a[1] + tt[1] * seg[1])
    ext = (_corner_reach(poly, k) if seg[0] <= EPS else 0.0,
           _corner_reach(poly, (k + 1) % n) if seg[1] >= chord - EPS else 0.0)
    return slab_edge(w, pa, pb, outward(poly, k), z, ext)


def band(w, solid, *, glass=FIN_GLASS, top=ROOF, lines=FLOOR_GRID, on_ring=False, cut_glass=None):
    """The solid dressed in the facade's look (module docstring). Returns the parts written."""
    g = solid.glass_solid(top)
    lift = EDGE if on_ring else 0.0
    inside = g.centre()
    count = 0
    for k in range(len(g.poly)):
        face = g.facet(k)
        if len(face) >= 3:
            count += glass_face(w, face, inside, glass)
    for i, (_, _, role) in enumerate(g.cuts):
        if role == GLAZED:
            face = g.cut_face(i)
            if len(face) >= 3:
                count += (glass_face(w, face, inside, glass) if cut_glass is None
                          else cut_glass(w, i, face, inside, glass))
    count += _members(w, solid, g, solid.z0 + lift)
    if lines == FLOOR_GRID:
        under = solid.under_roofs(top)
        for z in floor_lines(solid.z0, solid.z1):
            for k in range(len(solid.poly)):
                if _floor_inside(g, solid, k, z):
                    count += _facet_floor(w, under, k, z)
    count += _roofs(w, solid, top)
    return count


def _floor_inside(g, solid, k, z):
    """A slab edge at z on facet k needs glass behind it there: z + EDGE under the glass solid's top on the facet."""
    a, b = solid.poly[k], solid.poly[(k + 1) % len(solid.poly)]
    spans = [g.span(p) for p in (a, b, LY.vlerp(a, b, 0.5))]
    return any(s is not None and s[0] < z - EDGE and z + EDGE < s[1] for s in spans)


def _members(w, solid, g, z_from):
    """Facet edges on every vertex line and the facade's mullions on every facet, over the glass solid's span from
    z_from up."""
    count = 0
    poly = solid.poly
    n = len(poly)
    edges = LY.inset(poly, EDGE_IN)
    mull = LY.inset(poly, MULLION_IN)
    for k in range(n):
        out = LY.vunit(LY.vsub(poly[k], edges[k]))
        span = _from(g.span(edges[k]), z_from)
        if span is not None:
            count += vertical_member(w, edges[k], span, (FIN_W, FIN_D), out, C_EDGE)
        m = ST.mullions(LY.vlen(LY.vsub(poly[(k + 1) % n], poly[k])))
        for q in range(1, m + 1):
            p = LY.vlerp(mull[k], mull[(k + 1) % n], q / (m + 1))
            span = _from(g.span(p), z_from)
            if span is not None and g.span(LY.vlerp(g.poly[k], g.poly[(k + 1) % n], q / (m + 1))) is not None:
                count += vertical_member(w, p, span, (FIN2_W, FIN2_D), outward(poly, k), C_MULLION)
    return count


def _from(span, z_from):
    if span is None or span[1] - max(span[0], z_from) <= TR.MIN_LEG:
        return None
    return (max(span[0], z_from), span[1])


def _roofs(w, solid, top):
    count = 0
    if top == ROOF:
        outer = solid.section(solid.z1)
        if len(outer) >= 3:
            count += plate(w, LY.inset(LY.ccw(outer), -SLAB_OUT), solid.z1 - ROOF_T, solid.z1, C_ROOF, FIN_SLAB)
    wide = Solid(LY.inset(solid.poly, -SLAB_OUT), solid.z0, solid.z1, solid.cuts)
    for i, (_, _, role) in enumerate(solid.cuts):
        if role == ROOF:
            face = wide.cut_face(i)
            if len(face) >= 3:
                count += slab(w, face, ROOF_T, wide.centre(), C_ROOF, FIN_SLAB)
    return count
