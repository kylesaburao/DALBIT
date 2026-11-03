#!/usr/bin/env python3
"""The stadium's site at street level (brief 42 answers 9, 12, 20, 21, 22 and 39 item 5): the ring plaza round the
drum, the entry plaza on the arrival axis, the twelve exits' paving, the ring of trees, lamps and benches, the planted
grounds out to the plate's edge with their paths, the loading yard and the two service entrance heads. A pure module
(no Roblox): s1's seoul_site.section calls tables() and checks() with the district-facing values.

API
    tables(ctx, district) -> dict     the Site's tables: the encoded part rows (docs/detail-notes/seoul/rows.md, written
                                      through ctx.rows()), plus Pieces, PieceKinds and Lowest
    checks(ctx, tables, district) -> list of (passed, message)   (seoul_landscape_checks)
    plate_openings(ctx, district) -> [{x0, y0, x1, y1, name}]    the stair openings into the ground in the service
                                      heads (the section protocol's plate_openings; s5 builds the stairs below)
    stand_in() -> dict                the stand-in district values (until the district side's real ones arrive)
    python3 studio/context/seoul_landscape.py    runs both on the stand-in and prints PASS/FAIL lines, the counts and
                                                 ALL PASS or FAILED (exit 1 on a FAIL)

district: the district-facing values, in plan studs
    boulevard_end_x   where Dalbit-daero's roadway and sidewalks end at the entry plaza
    boulevard         (y0, y1): the boulevard's outer sidewalk edges
    service_road      dict(legs=[(x, y), ...] its centre line, half=the roadway's half width, sidewalk=a walk's width)
    yard              (x0, y0, x1, y1): the loading yard
    plate_cuts        [(x0, y0, x1, y1), ...]: where the plate is cut: the site paves all of it outside the drum at
                      street level and carries its own underside there, never under the plate's underside
The site runs from the district's east edge (district_plan's g_district_bounds) to the plate's (that plus G.reach), and
from the service road's south leg's outer walk edge to its mirror about the axis.

Section keys of its own (all-number rows, as the encoding): Pieces {kind, x, y, z, yaw, seed}, kind an index into
PieceKinds (StreetKit's constructors: tree, grate, lamp, bench, bollard, bin, planter), z above the street, yaw the
facing (Kit.yaw's convention), seed a tree's draw.

Levels (DistrictPlan GROUND, read, never retyped): every paved top at z 0, as the district's sidewalks; tiles tile_t
thick on a joint-coloured bed down to road_z (the plate's top), the plaza's bed in four tops and bottoms a coplanar
step apart; the lawn's top tile_t + one step under the paving (no joint shows grass), its bottom at road_z. The lowest
part is about road_z - 3 steps, above the plate's underside (road_z - ground_t), where s5's roofs stop: inside the
plate's cut the site closes the street from below. Overlays (the foot course, collars, pads, the exits' bands, brass
lines, the inlay, the gallery walks, the borders) stand whole steps of Kit.Detail.COPLANAR_SET over z 0 (L()), so no
two tops share a plane where they meet; those are the only overlaps among my own parts. Edges against another owner's
outline (s2's drum r 250, s3's portal columns, s4's foundations and galleries, the district's roads, the Bamboo
Prism's slot and setback) keep a joint's gap, and an overlay (a border, collar or walk) covers each cut course's edge.
The modules: seoul_landscape (this: the plaza, exits, ring furniture, walks and paths, the yard and service heads, the
lawn and groves, the API), seoul_landscape_base (values, Site, Out, path and pad), seoul_landscape_entry (the entry
plaza, inlay and totem), seoul_landscape_geom (plan geometry), seoul_landscape_checks (the checks).
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))   # the site's sibling modules
from seoul_landscape_base import (  # noqa: E402
    BAND, BAND_EVERY, BENCH, BIN, BOLLARD, BRASS_W, D, DOOR_H, DOOR_SOUND, FACE_FRONT, FACE_LEFT, FLAG_D, FLAG_N,
    FLAG_S, F_BAND, F_BED, F_BRASS, F_BRONZE, F_DARK, F_GLASS, F_GLOW, F_INK, F_LAWN, F_MARK, F_SLAB, F_YARD,
    F_YARD_BED, GRATE, GRID, JOINT, KEY_KINDS, KEY_LOWEST, KEY_PIECES, L, LAMP, L_BAY, L_COLLAR, L_EXIT,
    L_EXIT_LINE, L_FOOT, L_MARK, L_THRESHOLD, L_THRESHOLD_LINE, L_WALK, MAX_PART, Out, PAVILION_LIGHT, PIECE_KINDS,
    ROAD_Z, ROWS, SET, SIGN_FONT, SP, STREET, SURF_LAWN, SURF_OVER, SURF_PAVE, Site, TREE, house_meta, pad, path,
    stand_in,
)
import seoul_landscape_checks  # noqa: E402
from seoul_landscape_entry import (  # noqa: E402
    entry,
)
from seoul_landscape_geom import (  # noqa: E402
    Index, band_xrange, box_poly, carve_all, ccw, clip_all, convex_hull, dist_pt_poly, edge_hit, frange, free_spans,
    grow_box, overlap, poly_center,
)


def ring_pieces(s, r0, r1, arc, gap, outer=False):
    """Chord boxes round the ring r0..r1, each at most `arc` long: (rect, angle, i). A joint lies on the arrival axis:
    the pattern mirrors about it. Sized to the inner chord less `gap` (none overlap), or with outer to the outer chord
    (neighbours overlap; an even count, so a caller alternating two tops by i closes the ring)."""
    n = max(4, math.ceil(2 * math.pi * r1 / arc))
    n += n % 2
    da = 2 * math.pi / n
    w = 2 * (r1 if outer else r0) * math.sin(da / 2) - (0 if outer else gap)
    out = []
    for i in range(n):
        ang = math.pi + (i + 0.5) * da
        x, y = s.at(ang, (r0 + r1) / 2)
        out.append(((x, y, (r1 - r0) / 2, w / 2, math.degrees(ang)), ang, i))
    return out


def ring_lines(s):
    """The ring's grid lines (radius, is_band) from the drum out: the 8 grid in from the kerb, every second a band."""
    out, rr, k = [], D["plaza_r"] - D["kerb"], 0
    while rr > s.drum:
        out.append((rr, k % BAND_EVERY == 0 and k > 0))
        rr -= GRID
        k += 1
    return sorted(out)


def ring_cut(s, rect, slab_grow):
    """A ring piece cut clear of the galleries (by half a walk: the walk covers it) and the entry band (the borders
    cover it), and carved round the columns (the collars cover it): a list of rects."""
    rect = clip_all(rect, s.galleries, D["walk"] / 2)
    rect = clip_all(rect, [s.entry_band], slab_grow)
    return [] if rect is None else carve_all([rect], s.columns, slab_grow)


def plaza(s, o):
    """The ring plaza: Stone slabs in polar courses on the 8 grid (a slab at most 8 of arc), a 1-stud Paving band at
    every second line, the dark-stone kerb at the edge, the joint bed, the foot course and the columns' collars."""
    meta = house_meta(o, "plaza_paving", "plaza")
    lines = ring_lines(s)
    radii = [s.drum + JOINT] + [rr for rr, _ in lines]
    widths = [0.0] + [BAND if b else JOINT for _, b in lines]
    tt = D["tile_t"]
    for k in range(len(radii) - 1):
        r0, r1 = radii[k] + widths[k] / 2, radii[k + 1] - widths[k + 1] / 2
        for piece, _, _ in ring_pieces(s, r0, r1, GRID, JOINT):
            for rect in ring_cut(s, piece, JOINT):
                o.box(rect, -tt, 0, F_SLAB, "PlazaSlabs", meta, surface=SURF_PAVE)
    for rr, is_band in lines:
        if is_band:
            for piece, _, _ in ring_pieces(s, rr - BAND / 2, rr + BAND / 2, D["band_arc"], JOINT):
                for rect in ring_cut(s, piece, JOINT):
                    o.box(rect, -tt, 0, F_BAND, "PlazaBands", meta, surface=SURF_PAVE)
    kmeta = house_meta(o, "plaza_kerb", "plaza")
    for piece, _, _ in ring_pieces(s, radii[-1] + JOINT / 2, D["plaza_r"], D["kerb_arc"], JOINT):
        for rect in ring_cut(s, piece, JOINT):
            o.box(rect, -tt, 0, F_DARK, "PlazaKerb", kmeta, surface=SURF_PAVE, base=True)
    plaza_bed(s, o)
    foot_course(s, o)
    collars(s, o)


def plaza_bed(s, o):
    """The joint bed under the ring: overlapping outer-chord pieces at four tops (ring and piece parity) under the
    slabs, so the joints read as the house's grout (Concrete) and no two bed tops share a plane."""
    meta = house_meta(o, "plaza_bed", "plaza")
    tt = D["tile_t"]
    r, k = s.drum + JOINT, 0
    while r < D["plaza_r"] - 1e-6:
        r1 = min(D["plaza_r"], r + D["bed_ring"])
        n = math.ceil(2 * math.pi * r1 / D["bed_arc"])
        sag = r1 * (1 / math.cos(math.pi / n) - 1)
        for rect, _, i in ring_pieces(s, r, min(D["plaza_r"], r1 + sag), D["bed_arc"], 0, outer=True):
            rect = clip_all(rect, s.galleries + [s.entry_band], JOINT)
            lv = ((k % 2) * 2 + i % 2) * SET   # tops and bottoms both stepped: no shared plane above or below
            for q in ([] if rect is None else carve_all([rect], s.columns, JOINT)):
                o.box(q, ROAD_Z - lv, -tt - lv, F_BED, "PlazaBed", meta, base=True)
        r, k = r1, k + 1


def foot_course(s, o):
    """The dark-stone foot course round the drum's foot (an overlay) and the brass line on its outer edge."""
    meta = house_meta(o, "drum_foot", "plaza")
    r0, r1 = s.drum + JOINT, s.drum + D["foot"]
    for rect, _, _ in ring_pieces(s, r0, r1, D["foot_arc"], JOINT):
        rect = clip_all(rect, s.galleries + s.columns, JOINT)
        if rect is not None:
            o.box(rect, -D["tile_t"], L(L_FOOT), F_DARK, "PlazaFoot", meta, surface=SURF_OVER, base=True)
    for rect, _, _ in ring_pieces(s, r1 - BRASS_W / 2, r1 + BRASS_W / 2, D["foot_arc"], 0):
        rect = clip_all(rect, s.galleries + s.columns, JOINT)
        if rect is not None:
            o.box(rect, 0, L(L_FOOT + 1), F_BRASS, "PlazaFoot", meta, flags=FLAG_S + FLAG_N)


def collars(s, o):
    """A dark-stone collar round each portal column, square to it, over the cut courses (s3 builds the column)."""
    meta = house_meta(o, "column_collar", "plaza")
    w = D["collar"]
    for poly in s.columns:
        c = poly_center(poly)
        e = poly[1][0] - poly[0][0], poly[1][1] - poly[0][1]
        h = math.hypot(*e) / 2 + JOINT
        yaw = math.degrees(math.atan2(e[1], e[0]))
        a = math.radians(yaw)
        u, v = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
        m = h + w / 2
        for sg in (-1, 1):   # two strips the full width (past the corners), two between them
            o.box((c[0] + v[0] * sg * m, c[1] + v[1] * sg * m, h + w, w / 2, yaw), -D["tile_t"], L(L_COLLAR), F_DARK,
                  "PlazaFoot", meta, surface=SURF_OVER, base=True)
            o.box((c[0] + u[0] * sg * m, c[1] + u[1] * sg * m, w / 2, h, yaw), -D["tile_t"], L(L_COLLAR), F_DARK,
                  "PlazaFoot", meta, surface=SURF_OVER, base=True)


def exits(s, o):
    """Each exit: a stone threshold slab at the drum's face with a brass line, its route paved across the plaza to the
    edge in a dark-stone band (an overlay) with brass edges and a joint every 8, and two bollards outside the band by
    the plaza's edge."""
    r0, r1 = s.drum + JOINT, D["plaza_r"]
    th, gw = D["threshold"], D["exit_band_out"]
    for thr, route in s.exits:
        meta = o.w.meta(route["id"], route["parent_group"], "exit_paving", "plaza")
        ang = s.exit_angle(thr)
        half = s.ctx.studs(route["geometry"]["width_m"]) / 2
        yaw = math.degrees(ang)
        nx, ny = -math.sin(ang), math.cos(ang)

        def along(ra, rb, off, hw, z0, z1, finish, flags=FLAG_S, surface=None):
            x, y = s.at(ang, (ra + rb) / 2)
            return o.box((x + nx * off, y + ny * off, (rb - ra) / 2, hw, yaw), z0, z1, finish, "Exits", meta, flags,
                         surface, base=surface is not None)
        along(r0, r1, 0, half, -D["tile_t"], L(L_EXIT), F_DARK, surface=SURF_OVER)
        for sg in (-1, 1):
            along(r0 + th, r1, sg * (half - BRASS_W / 2), BRASS_W / 2, L(L_EXIT), L(L_EXIT_LINE), F_BRASS,
                  FLAG_S + FLAG_N)
            bx, by = s.at(ang, r1 - GRID / 2)
            bo = sg * (half + D["bollard_off"])
            o.piece(BOLLARD, bx + nx * bo, by + ny * bo, 0, yaw)
        for rr in frange(r0 + th + GRID, r1 - GRID / 2, GRID):
            along(rr - JOINT, rr + JOINT, 0, half - BRASS_W, L(L_EXIT), L(L_EXIT_LINE), F_BAND, FLAG_S + FLAG_N)
        along(r0, r0 + th, 0, half + gw, L(L_EXIT), L(L_THRESHOLD), F_SLAB, surface=SURF_OVER)
        along(r0 + th - BRASS_W, r0 + th, 0, half + gw, L(L_THRESHOLD), L(L_THRESHOLD_LINE), F_BRASS, FLAG_S + FLAG_N)


def blocked(s, rad):
    """(angle, half angle) radians round radius rad that the ring's trees keep off: the exits and their bollards, the
    galleries and their walks, the columns (a crown's reach), the entry band."""
    crown, gw = STREET["tree"]["crown"], STREET["grate"]["w"]
    out = []
    for thr, route in s.exits:
        half = s.ctx.studs(route["geometry"]["width_m"]) / 2 + D["bollard_off"] + gw
        out.append((s.exit_angle(thr), math.asin(min(1.0, half / rad))))
    for gal in s.galleries:
        c = poly_center(gal)
        side = min(math.hypot(gal[i][0] - gal[i - 1][0], gal[i][1] - gal[i - 1][1]) for i in range(len(gal)))
        out.append((s.angle(*c), math.asin(min(1.0, (side / 2 + D["walk"] + gw) / rad))))
    for poly in s.columns:
        c = poly_center(poly)
        reach = max(math.hypot(p[0] - c[0], p[1] - c[1]) for p in poly) + crown + D["collar"]
        out.append((s.angle(*c), math.asin(min(1.0, reach / rad))))
    y0, y1 = s.d["boulevard"]
    out.append((math.pi, math.asin(min(1.0, (max(s.cy - y0, y1 - s.cy) + crown) / rad))))
    return out


def free_arcs(blocks):
    """The free (start, length) arcs (radians) between angular blocks."""
    turn = 2 * math.pi
    ivs = sorted(((a - h) % turn, 2 * h) for a, h in blocks)
    merged = []
    for a, ln in ivs:
        if merged and a <= merged[-1][0] + merged[-1][1]:
            merged[-1] = (merged[-1][0], max(merged[-1][1], a + ln - merged[-1][0]))
        else:
            merged.append((a, ln))
    out = []
    for i, (a, ln) in enumerate(merged):
        nxt = merged[(i + 1) % len(merged)][0] + (turn if i + 1 == len(merged) else 0)
        if nxt > a + ln:
            out.append((a + ln, nxt - a - ln))
    return out


def ring_furniture(s, o):
    """Trees in grates round r tree_r, evenly in each free arc about every tree_arc; between two a lamp, then a pair
    of benches facing the stadium with a bin either side, in turn. Lamps reach in over the plaza."""
    rad = D["tree_r"]
    bench = STREET["bench"]
    seed = D["seed"]
    for a0, arc in free_arcs(blocked(s, rad)):
        n = int(arc * rad // D["tree_arc"])
        angs = [a0 + arc * (j + 0.5) / n for j in range(n)]
        for j, ang in enumerate(angs):
            x, y = s.at(ang, rad)
            seed += 1
            o.piece(GRATE, x, y, 0, 0)
            o.piece(TREE, x, y, 0, 0, seed)
            if j + 1 == n:
                continue
            mid = (ang + angs[j + 1]) / 2
            inward = math.degrees(mid) + 180
            if j % 2 == 0:
                o.piece(LAMP, *s.at(mid, rad), 0, inward)
                continue
            step = (bench["l"] + JOINT * 10) / 2
            for sg in (-1, 1):
                o.piece(BENCH, *s.at(mid + sg * step / rad, rad), 0, inward)
                o.piece(BIN, *s.at(mid + sg * (2 * step + STREET["bin"]["r"]) / rad, rad), 0, 0)


def tower_link(s, o, name, x, y_from, found, upper):
    """A path north or south along x from y_from to the middle of the tower's walk on that side, under a pad turned to
    the walk (as long as the crossing, across the walk only, so it stays off the foundation)."""
    hit = edge_hit(found, x, upper)
    if hit is None:
        print(f"WARN seoul_landscape: {name}'s line x {x:.1f} misses its foundation, so the link isn't built")
        return
    ye, (ex, ey) = hit
    nrm = (ey, -ex) if (ey > 0) != upper else (-ey, ex)   # the walk's outward normal (away from the foundation)
    if (nrm[1] > 0) != upper:
        nrm = (-nrm[0], -nrm[1])
    W = D["walk"]
    cosphi = abs(nrm[1])
    ty = ye + (W / 2 + JOINT) / cosphi * (1 if upper else -1)
    w = D["path"]
    path(o, name, (x, y_from), (x, ty), w, "path")
    along = w / cosphi + W * math.sqrt(max(0.0, 1 - cosphi * cosphi)) / cosphi + 2 * D["pad"]
    pad(o, x, ty, along, W, math.degrees(math.atan2(ey, ex)), name)


def walks(s, o):
    """The walk round each tower's foundation, cut where its gallery enters, and the walks along each gallery's flanks
    from the drum to the foundation (overlays over the plaza, the kerb and the foundation's walk)."""
    W, g = D["walk"], JOINT
    for fi, poly in enumerate(s.foundations):
        for i in range(len(poly)):
            p, q = poly[i], poly[(i + 1) % len(poly)]
            ln = math.hypot(q[0] - p[0], q[1] - p[1])
            ux, uy = (q[0] - p[0]) / ln, (q[1] - p[1]) / ln
            nx, ny = uy, -ux                   # outward, the polygon being CCW
            ext = W + g if i % 2 == 0 else 0.0
            full = [(p[0] + ux * t + nx * dd, p[1] + uy * t + ny * dd) for t in (-ext, ln + ext) for dd in (g, g + W)]
            spans = [(-ext, ln + ext)]
            for gal in s.galleries:
                if overlap(convex_hull(full), gal, 0):
                    proj = [(x - p[0]) * ux + (y - p[1]) * uy for x, y in gal]
                    spans = free_spans(spans[0][0], spans[0][1], [(min(proj) - g, max(proj) + g)])
            for k, (a, b) in enumerate(spans):
                off = g + W / 2
                pa = (p[0] + ux * a + nx * off, p[1] + uy * a + ny * off)
                pb = (p[0] + ux * b + nx * off, p[1] + uy * b + ny * off)
                path(o, f"tower{fi + 1}_walk{i + 1}{k + 1}", pa, pb, W, "primary")
    for gi, gal in enumerate(s.galleries):
        c = poly_center(gal)
        ang = s.angle(*c)
        ux, uy = math.cos(ang), math.sin(ang)
        half = max(abs((x - c[0]) * -uy + (y - c[1]) * ux) for x, y in gal)
        found = min(s.foundations, key=lambda f: math.dist(poly_center(f), c))
        a1 = min((x - s.cx) * ux + (y - s.cy) * uy for x, y in found) - g
        near = half + g
        a0 = math.sqrt((s.drum + g) ** 2 - near * near)
        for k, sg in enumerate((-1, 1)):
            off = sg * (near + W / 2)
            pa = (s.cx + ux * a0 - uy * off, s.cy + uy * a0 + ux * off)
            pb = (s.cx + ux * a1 - uy * off, s.cy + uy * a1 + ux * off)
            path(o, f"gallery{gi + 1}_walk{k + 1}", pa, pb, W, "primary", top=L(L_WALK), family="Walks")


def footpaths(s, o):
    """The paths: the plaza south to the service road's walk; the boulevard's walks to the plaza west of the stadium (a
    leg off each walk, then a primary link to the plaza, the south one from the service road's walk), on to GUST's and
    SKY GATE's walks; the yard to the plaza and on to NEEDLE's walk. Junctions under dark-stone pads."""
    R = D["plaza_r"] + JOINT
    P1, P2, pd = D["primary"], D["path"], D["pad"]
    south_walk = min(y for _, y in s.legs) + s.reach
    path(o, "south", (s.cx, s.cy - R), (s.cx, south_walk + JOINT), P1, "primary")
    west = [a[0] for a, b in zip(s.legs, s.legs[1:]) if a[0] == b[0] and a[0] < s.cx - R]
    xw = (max(west) + s.reach + JOINT) if west else s.bounds[0] + JOINT
    xl = xw + D["link_in"]
    for k, (sg, edge_y) in enumerate(((-1, s.d["boulevard"][0]), (1, s.d["boulevard"][1]))):
        yl = edge_y + sg * D["link"]
        x_start = xw if sg < 0 else xl - P1 / 2
        x_end = s.circle_x(yl, R)
        path(o, f"link{k + 1}", (x_start, yl), (x_end, yl), P1, "primary")
        path(o, f"link_leg{k + 1}", (xl, edge_y + sg * JOINT), (xl, yl), P2, "path")
        pad(o, xl, yl, P1 + 2 * pd, P1 + 2 * pd, 0, "link")
        side = [f for f in s.foundations if (poly_center(f)[1] - s.cy) * sg > 0]
        if not side:
            continue
        found = min(side, key=lambda f: poly_center(f)[0])
        tx = x_end - P1
        pad(o, tx, yl, P1 + 2 * pd, P1 + 2 * pd, 0, "link")
        tower_link(s, o, f"tower_link{k + 1}", tx, yl, found, upper=sg < 0)
    yx0, yy0, yx1, yy1 = s.yard
    ym = (yy0 + yy1) / 2
    xc = s.circle_x(ym, R, west=False)
    if xc < yx0 - D["min_piece"]:
        path(o, "yard", (xc, ym), (yx0 - JOINT, ym), P1, "primary")
    needle = max(s.foundations, key=lambda f: poly_center(f)[0])
    fx0 = min(p[0] for p in needle)
    tx = min(max((yx0 + yx1) / 2, fx0 + P2 / 2), yx1 - P2 / 2)   # on the yard's edge, in line with NEEDLE's face
    tower_link(s, o, "yard_needle", tx, yy1 + JOINT, needle, upper=False)


def yard(s, o):
    """The loading yard: Concrete pour panels on a Charcoal bed (dark joints), white (Ceramic) lines round its edge
    and three truck bays along its north edge, bollards along that edge either side of the bays, lamps at its corners
    and the guard booth in its south-west corner by the service road."""
    meta = house_meta(o, "yard", "yard")
    x0, y0, x1, y1 = s.yard
    tt = D["tile_t"]
    o.box(((x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2, (y1 - y0) / 2, 0), ROAD_Z, -tt, F_YARD_BED, "Yard", meta,
          base=True)
    nx, ny = math.ceil((x1 - x0) / D["yard_panel"]), math.ceil((y1 - y0) / D["yard_panel"])
    pw, ph = (x1 - x0) / nx, (y1 - y0) / ny
    for i in range(nx):
        for j in range(ny):
            o.box((x0 + (i + 0.5) * pw, y0 + (j + 0.5) * ph, (pw - JOINT) / 2, (ph - JOINT) / 2, 0), -tt, 0, F_YARD,
                  "Yard", meta, surface=SURF_PAVE)
    m, k = D["mark"], D["mark_in"]
    xa, ya, xb, yb = x0 + k, y0 + k, x1 - k, y1 - k
    xm, ym, hx, hy = (xa + xb) / 2, (ya + yb) / 2, (xb - xa) / 2, (yb - ya) / 2
    for r in ((xm, ya, hx + m / 2, m / 2, 0), (xm, yb, hx + m / 2, m / 2, 0), (xa, ym, m / 2, hy - m / 2, 0),
              (xb, ym, m / 2, hy - m / 2, 0)):
        o.box(r, 0, L(L_MARK), F_MARK, "Yard", meta, flags=FLAG_S + FLAG_N)
    bays, xm = D["bays"], (x0 + x1) / 2
    for i in range(bays + 1):
        o.box((xm + (i - bays / 2) * D["bay"], yb - m / 2 - D["bay_d"] / 2, m / 2, D["bay_d"] / 2, 0), 0, L(L_BAY),
              F_MARK, "Yard", meta, flags=FLAG_S + FLAG_N)
    clear = D["bay"] * bays / 2 + GRID
    for x in frange(x0 + GRID, x1 - GRID, GRID):
        if abs(x - xm) > clear:
            o.piece(BOLLARD, x, y1 - k / 2, 0, 0)
    for x, y in ((x0 + k, y0 + k), (x1 - k, y0 + k), (x0 + k, y1 - k), (x1 - k, y1 - k)):
        o.piece(LAMP, x, y, 0, math.degrees(math.atan2((y0 + y1) / 2 - y, xm - x)))
    bw, bd, _, _ = D["booth"]
    booth(o, x0 + k + m + bw / 2, y0 + k + m + bd / 2)


def booth(o, cx, cy):
    """The guard booth: a dark-stone base, bronze corner posts, glass on three sides (open to the north), a bronze
    roof and two lettered plates over its open side, 경비실 over SECURITY."""
    meta = house_meta(o, "yard_booth", "yard")
    w, dpt, h, base = D["booth"]
    post, roof, t = 2 * D["post"], D["roof"], D["sign_t"]
    o.box((cx, cy, w / 2, dpt / 2, 0), 0, base, F_DARK, "Yard", meta, surface=SURF_PAVE)
    for sx in (-1, 1):
        for sy in (-1, 1):
            o.box((cx + sx * (w - post) / 2, cy + sy * (dpt - post) / 2, post / 2, post / 2, 0), base, h - roof,
                  F_BRONZE, "Yard", meta)
    o.box((cx, cy - dpt / 2 + post / 2, w / 2 - post, t / 2, 0), base, h - roof, F_GLASS, "Yard", meta)
    for sx in (-1, 1):
        o.box((cx + sx * (w / 2 - post / 2), cy, t / 2, dpt / 2 - post, 0), base, h - roof, F_GLASS, "Yard", meta)
    o.box((cx, cy, w / 2 + post, dpt / 2 + post, 0), h - roof, h, F_BRONZE, "Yard", meta)
    z = h - roof
    for text in ("경비실", "SECURITY"):
        plate = o.box((cx, cy + dpt / 2 + t / 2, w / 2 - post, t / 2, 0), z - D["sign_h"], z, F_DARK, "Yard", meta)
        o.w.sign(plate, FACE_FRONT, text, SIGN_FONT, F_BRASS)
        z -= D["sign_h"] + D["sign_gap"]


def service_heads(s, o):
    """The two service entrance heads, east of the yard and its mirror about the axis between NEEDLE and SKY GATE, each
    with a path from its door: the south one to the yard, the north one to the plaza and to NEEDLE's walk."""
    dpt = D["pavilion"][1]
    for k, (cx, cy) in enumerate(s.heads):
        pavilion(o, f"head{k + 1}", cx, cy)
        door_x = cx - dpt / 2
        if k == 0:
            path(o, "head_yard", (s.yard[2] + JOINT, cy), (door_x - JOINT, cy), D["path"], "path")
            continue
        R = D["plaza_r"] + JOINT
        path(o, "head_plaza", (s.circle_x(cy, R, west=False), cy), (door_x - JOINT, cy), D["path"], "path")
        needle = max(s.foundations, key=lambda f: poly_center(f)[0])
        px = max(door_x - D["path"], min(p[0] for p in needle) + D["path"] / 2)
        pad(o, px, cy, D["path"] + 2 * D["pad"], D["path"] + 2 * D["pad"], 0, "head")
        tower_link(s, o, "head_needle", px, cy, needle, upper=True)


def pavilion(o, name, cx, cy):
    """A service head: a dark-stone pavilion with a brass line round its roof, a working door on its west face (any
    player opens it), a lit sign over it (서비스 출입구 over SERVICE ENTRANCE: dark letters on glowing plates), and
    inside, the stair opening (a PlateOpening; s5 builds the stair) with a brass rail along its long sides, the floor
    round it and a ceiling light."""
    meta = house_meta(o, "service_head", name)
    w, dpt, h = D["pavilion"]
    t, roof, door = D["wall"], D["roof"], D["door"]
    ow, ol = D["opening"]
    x0, x1 = cx - dpt / 2, cx + dpt / 2
    ox1 = x1 - t - JOINT
    ox0 = ox1 - ol
    oy0, oy1 = cy - ow / 2, cy + ow / 2
    o.openings.append((ox0, oy0, ox1, oy1, name))
    for r in (((x0 + ox0) / 2, cy, (ox0 - x0) / 2, w / 2 - t, 0),
              ((ox0 + ox1) / 2, (cy - w / 2 + t + oy0) / 2, ol / 2, (oy0 - cy + w / 2 - t) / 2, 0),
              ((ox0 + ox1) / 2, (oy1 + cy + w / 2 - t) / 2, ol / 2, (cy + w / 2 - t - oy1) / 2, 0)):
        o.box(r, ROAD_Z, 0, F_SLAB, "Service", meta, surface=SURF_PAVE, base=True)
    o.box((x1 - t / 2, cy, t / 2, w / 2, 0), ROAD_Z, h, F_DARK, "Service", meta)
    jw = (w - door) / 2
    for sg in (-1, 1):
        o.box((cx, cy + sg * (w / 2 - t / 2), dpt / 2 - t, t / 2, 0), ROAD_Z, h, F_DARK, "Service", meta)
        o.box((x0 + t / 2, cy + sg * (door / 2 + jw / 2), t / 2, jw / 2, 0), ROAD_Z, h, F_DARK, "Service", meta)
    o.box((x0 + t / 2, cy, t / 2, door / 2, 0), DOOR_H, h, F_DARK, "Service", meta)
    o.box((cx, cy, dpt / 2 + t, w / 2 + t, 0), h, h + roof, F_DARK, "Service", meta)
    for sg in (-1, 1):
        o.box((cx, cy + sg * (w / 2 + t + BRASS_W / 2), dpt / 2 + t, BRASS_W / 2, 0), h + (roof - BRASS_W) / 2,
              h + (roof + BRASS_W) / 2, F_BRASS, "Service", meta, flags=FLAG_S + FLAG_N)
    # the door: one bronze leaf hinged at its south jamb, swinging out (west)
    gm = o.w.model(f"{name}Door")
    leaf = o.w.box(x0 + t / 2, cy, DOOR_H / 2, 2 * D["sign_t"], door - JOINT, DOOR_H - JOINT, 0, finish=F_BRONZE,
                   meta=meta, flags="", model=gm)
    o.w.gate(gm, x0 + t / 2, cy - door / 2, 0, door, x0 + t / 2, cy, 90, leaf, DOOR_SOUND)
    sh, gap = D["sign_h"], D["sign_gap"]
    z = h - gap
    for text in ("서비스 출입구", "SERVICE ENTRANCE"):
        plate = o.box((x0 - D["sign_t"] / 2, cy, D["sign_t"] / 2, door / 2 + jw / 2, 0), z - sh, z, F_GLOW, "Service",
                      meta, flags=FLAG_S + FLAG_N)
        o.w.sign(plate, FACE_LEFT, text, SIGN_FONT, F_INK)
        z -= sh + gap
    light = o.box(((ox0 + ox1) / 2, cy, ol / 2, ow / 2, 0), h - D["sign_t"], h, F_GLOW, "Service", meta,
                  flags=FLAG_D + FLAG_N)
    o.w.light(light, PAVILION_LIGHT, "", 0, 0, 0, "")
    rh, pr = D["rail_h"], D["post"]
    for y in (oy0 - pr, oy1 + pr):
        o.box(((ox0 + ox1) / 2, y, ol / 2, pr / 2, 0), rh - pr, rh, F_BRASS, "Service", meta)
        for x in (ox0, ox1):
            o.box((x, y, pr / 2, pr / 2, 0), 0, rh - pr, F_BRONZE, "Service", meta)


def lawn_keep_out(s):
    """What the lawn keeps off: the other owners' outlines and the service heads (their stair openings). It runs on
    under the yard, the paths and the walks, a step under their beds."""
    out = [box_poly(grow_box(b, JOINT)) for b in s.district_boxes + s.head_boxes]
    return out + [ccw(p) for p in s.foundations + s.galleries]


def lawn_rows(s):
    """The lawn strips' y breaks: the lawn_strip grid from the site's south edge, and every axis-aligned keep-out's y
    edges (so the strips meet them flush)."""
    y0, y1 = s.bounds[1], s.bounds[3]
    cuts = {y for b in s.district_boxes + s.head_boxes for y in (b[1] - JOINT, b[3] + JOINT) if y0 < y < y1}
    grid = [y for y in frange(y0, y1, D["lawn_strip"]) if all(abs(y - c) >= D["min_piece"] for c in cuts)]
    ys = sorted(set(grid) | cuts | {y0, y1})
    return list(zip(ys, ys[1:]))


def lawn(s, o):
    """The grounds' lawn: east-west strips lawn_strip deep across the site, broken by the plaza, the yard, the service
    heads and every other owner's outline; and a polar ring of lawn past the plaza's edge under the strips' stepped
    ends. Tops lawn_drop under the paving (the paths and walks lie over it)."""
    meta = house_meta(o, "lawn", "grounds")
    x0, x1 = s.bounds[0], s.bounds[2]
    z = -D["lawn_drop"]
    R = D["plaza_r"] + JOINT
    keep = lawn_keep_out(s)
    for ya, yb in lawn_rows(s):
        a_, b_ = ya, yb
        cuts = []
        for poly in keep:
            r = band_xrange(poly, a_, b_)
            if r is not None:
                cuts.append((r[0] - JOINT, r[1] + JOINT))
        dy = 0.0 if a_ <= s.cy <= b_ else min(abs(a_ - s.cy), abs(b_ - s.cy))
        if dy < R:
            hw = math.sqrt(R * R - dy * dy)
            cuts.append((s.cx - hw, s.cx + hw))
        for a, b in free_spans(x0, x1, cuts):
            while b - a > 1e-6:
                e = min(b, a + MAX_PART)
                o.box(((a + e) / 2, (a_ + b_) / 2, (e - a) / 2, (b_ - a_) / 2, 0), ROAD_Z, z, F_LAWN, "Lawn", meta,
                      surface=SURF_LAWN, base=True)
                a = e
    r1 = R + D["lawn_ring"]
    n = math.ceil(2 * math.pi * r1 / (2 * GRID))
    sag = r1 * (1 / math.cos(math.pi / n) - 1)
    for rect, _, i in ring_pieces(s, R, r1 + sag, 2 * GRID, 0, outer=True):
        rect = clip_all(rect, keep, JOINT)
        if rect is not None:
            lv = SET * (1 + i % 2)
            o.box(rect, ROAD_Z - lv, z - lv, F_LAWN, "Lawn", meta, surface=SURF_LAWN, base=True)


def path_lamps(s, o):
    """Street lamps along the grounds' flush paths and walks, every lamp_step on the lawn just off one edge (the walks'
    outer edge), their heads reaching over the path; none on paving or near another owner."""
    paved = Index([r for r, fam in o.surfaces if fam != SURF_LAWN], 16)
    owners = [p for _, p in s.owners()] + [box_poly(b) for b in s.head_boxes]
    reach = STREET["lamp"]["foot_r"]
    for name, width, _, a, b, top in o.paths:
        ln = math.dist(a, b)
        if top != 0 or ln < D["lamp_step"]:
            continue
        ux, uy = (b[0] - a[0]) / ln, (b[1] - a[1]) / ln
        side = 1
        if name.startswith("tower") and "walk" in name:   # the walk's outer edge: away from its foundation
            found = min(s.foundations, key=lambda f: math.dist(poly_center(f), a))
            c = poly_center(found)
            side = 1 if (c[0] - a[0]) * -uy + (c[1] - a[1]) * ux < 0 else -1
        off = side * (width / 2 + D["lamp_off"])
        for d in frange(D["lamp_step"] / 2, ln - D["lamp_step"] / 2, D["lamp_step"]):
            p = (a[0] + ux * d - uy * off, a[1] + uy * d + ux * off)
            if paved.covered(p, reach + JOINT) or any(dist_pt_poly(p, q) < reach + 1 for q in owners):
                continue
            if math.dist(p, (s.cx, s.cy)) < D["plaza_r"] + reach:
                continue
            o.piece(LAMP, p[0], p[1], -D["lawn_drop"], math.degrees(math.atan2(-ux * side, uy * side)))


def groves(s, o):
    """Groves of street trees on the lawn: seeded grove centres, trees on a jittered grid within grove_r of one, each
    trunk tree_clear from every path, walk, plaza, yard, building and other owner's outline, tree_pitch apart."""
    rng = random.Random(D["seed"])
    x0, y0, x1, y1 = s.bounds
    clear, pitch = D["tree_clear"], D["tree_pitch"]
    hard = Index([r for r, fam in o.surfaces if fam != SURF_LAWN], 32)
    lawns = Index([r for r, fam in o.surfaces if fam == SURF_LAWN], 32)
    owners = [p for _, p in s.owners()] + [box_poly(b) for b in [s.yard] + s.head_boxes]

    def ok(p):
        if math.hypot(p[0] - s.cx, p[1] - s.cy) < D["plaza_r"] + clear:
            return False
        if not (x0 + clear <= p[0] <= x1 - clear and y0 + clear <= p[1] <= y1 - clear):
            return False
        if not lawns.covered(p) or hard.covered(p, clear):
            return False
        return all(dist_pt_poly(p, poly) >= clear for poly in owners)
    centres, tries = [], 0
    while len(centres) < D["groves"] and tries < 20000:
        tries += 1
        p = (rng.uniform(x0, x1), rng.uniform(y0, y1))
        if ok(p) and all(math.dist(p, c) > D["grove_r"] for c in centres):
            centres.append(p)
    trees = []
    for c in centres:
        for gx in frange(c[0] - D["grove_r"], c[0] + D["grove_r"], pitch):
            for gy in frange(c[1] - D["grove_r"], c[1] + D["grove_r"], pitch):
                p = (gx + rng.uniform(-pitch / 4, pitch / 4), gy + rng.uniform(-pitch / 4, pitch / 4))
                if math.dist(p, c) <= D["grove_r"] and ok(p) and all(math.dist(p, q) >= pitch for q in trees):
                    trees.append(p)
    for p in trees:
        o.piece(TREE, p[0], p[1], -D["lawn_drop"], 0, rng.randrange(1, 1 << 30))


def generate(ctx, district):
    """(tables, site, out): the Site's tables and what its checks read."""
    s = Site(ctx, district)
    o = Out(ctx)
    plaza(s, o)
    entry(s, o)
    exits(s, o)
    walks(s, o)
    footpaths(s, o)
    yard(s, o)
    service_heads(s, o)
    lawn(s, o)
    ring_furniture(s, o)
    path_lamps(s, o)
    groves(s, o)
    out = o.w.tables()
    out[KEY_PIECES] = [list(p) for p in o.pieces]
    out[KEY_KINDS] = list(PIECE_KINDS)
    out[KEY_LOWEST] = lowest(out)
    return out, s, o


def lowest(t):
    rd = ROWS["reader"](t)
    return min(z for i in range(1, rd.count() + 1) for _, _, z in rd.corners(i))


def tables(ctx, district):
    """The Site's tables (module docstring)."""
    return generate(ctx, district)[0]


def plate_openings(ctx, district):
    """The stair openings into the ground in the service heads: [{x0, y0, x1, y1, name}] (the section protocol's
    plate_openings; seoul_site's plate_openings(ctx) passes its district values)."""
    _, _, o = generate(ctx, district)
    return [dict(x0=a, y0=b, x1=c, y1=d, name=n) for a, b, c, d, n in o.openings]


def checks(ctx, t, district):
    """(passed, message) per check (seoul_landscape_checks.run)."""
    return seoul_landscape_checks.run(ctx, t, district, generate)


def main():
    objects, constants, _ = SP["load_archive"]()
    ctx = SP["Ctx"](objects, constants)
    district = stand_in()
    t = tables(ctx, district)
    ok = True
    for passed, msg in checks(ctx, t, district):
        ok &= bool(passed)
        print(f"{'PASS' if passed else 'FAIL'} {msg}")
    print("ALL PASS" if ok else "FAILED")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
