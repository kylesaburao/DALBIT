#!/usr/bin/env python3
"""The stadium's site at street level (brief 42 answers 9, 12, 20, 21, 22 and 39 item 5): the ring plaza round the
drum, the entry plaza on the arrival axis, the twelve exits' paving, the ring of trees, lamps and benches, the planted
grounds out to the plate's edge with their paths, the loading yard and the two service entrance heads. A pure module
(no Roblox): s1's seoul_site.section calls tables() and checks() with the district-facing values.

API
    tables(ctx, district) -> dict     the Site's tables: the encoded part rows (docs/detail-notes/seoul/rows.md, written
                                      through ctx.rows()), plus Pieces, PieceKinds and Lowest
    checks(ctx, tables, district) -> list of (passed, message)   (seoul_landscape_checks)
    stand_in(ctx) -> dict             the stand-in district values (until the district side's real ones arrive), the
                                      towers' footprints from ctx
    python3 studio/context/seoul_landscape.py    runs both on the stand-in and prints PASS/FAIL lines, the counts and
                                                 ALL PASS or FAILED (exit 1 on a FAIL)

district: the district-facing values, in plan studs
    boulevard_end_x   where Dalbit-daero's roadway and sidewalks end at the entry plaza
    boulevard         (y0, y1): the boulevard's outer sidewalk edges
    service_road      dict(legs=[(x, y), ...] its centre line, half=the roadway's half width, sidewalk=a walk's width)
    yard              (x0, y0, x1, y1): the loading yard
    plate_cuts        [(x0, y0, x1, y1), ...]: where the plate is cut: the site paves all of it outside the drum at
                      street level and carries its own underside there, never under the plate's underside
    footprints        ctx.footprints() (seoul_plan's protocol: {name, part, points}): the towers' PART_TOWER polygons
                      are the foundations the walks run round (cut where a gallery enters and where one meets the drum's
                      foot course, the plaza clear of them by a walk), their PART_GALLERY polygons the galleries walked
                      beside; SKY GATE's sets the north promenade's least y (Site.north_walk)
The site runs from the district's east edge (district_plan's g_district_bounds) to the plate's (that plus G.reach), and
from the service road's south leg's outer walk edge to its mirror about the axis (further north by as much as the
north promenade moves past its mirror).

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
    FACE_BACK, FACE_RIGHT, BAND, BAND_EVERY, BENCH, BIN, BOLLARD, BRASS_W, D, DOOR_H, DOOR_SOUND, FACE_FRONT, FACE_LEFT, FLAG_D, FLAG_N,
    FLAG_S, F_BAND, F_BED, F_BRASS, F_BRONZE, F_DARK, F_GLASS, F_GLOW, F_INK, F_LAWN, F_MARK, F_SLAB, F_YARD,
    F_YARD_BED, GRATE, GRID, JOINT, KEY_KINDS, KEY_LOWEST, KEY_PIECES, L, LAMP, L_BAY, L_COLLAR, L_EXIT, L_FRAME, L_PAD,
    S5, door_point, L_EXIT_LINE, L_FOOT, L_MARK, L_THRESHOLD, L_THRESHOLD_LINE, L_WALK, MAX_PART, Out,
    PAVILION_LIGHT, PIECE_KINDS,
    ROAD_Z, ROWS, SET, SIGN_FONT, SP, STREET, SURF_LAWN, SURF_OVER, SURF_PAVE, Site, TREE, house_meta, pad, path,
    stand_in,
)
import seoul_landscape_checks  # noqa: E402
from seoul_landscape_entry import (  # noqa: E402
    entry,
)
from seoul_landscape_geom import (  # noqa: E402
    Index, band_xrange, box_poly, carve_all, ccw, in_poly, clip_all, convex_hull, dist_pt_poly, edge_hit, frange, free_spans,
    cut_round, grow_box, overlap, poly_center, rect_pts,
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
    """A ring piece cut clear of the galleries (by half a walk: the walk covers it), the towers' footprints (by a walk
    and a joint: their walks cover it) and the entry band (the borders cover it), and carved round the columns (the
    collars cover it): a list of rects."""
    rect = clip_all(rect, s.galleries, D["walk"] / 2)
    rect = clip_all(rect, s.foundations, D["walk"] + JOINT)   # a tower's walk covers the plaza's edge against it
    rect = clip_all(rect, [s.entry_band] + s.long_blocks, slab_grow)
    return [] if rect is None else cut_round(carve_all([rect], s.columns, slab_grow), s.small_blocks, slab_grow)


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
            rect = clip_all(clip_all(rect, s.galleries + [s.entry_band] + s.long_blocks, JOINT), s.foundations,
                            D["walk"] + JOINT)
            lv = ((k % 2) * 2 + i % 2) * SET   # tops and bottoms both stepped: no shared plane above or below
            for q in ([] if rect is None else cut_round(carve_all([rect], s.columns, JOINT), s.small_blocks, JOINT)):
                o.box(q, ROAD_Z - lv, -tt - lv, F_BED, "PlazaBed", meta, base=True)
        r, k = r1, k + 1


def foot_course(s, o):
    """The dark-stone foot course round the drum's foot (an overlay) and the brass line on its outer edge."""
    meta = house_meta(o, "drum_foot", "plaza")
    r0, r1 = s.drum + JOINT, s.drum + D["foot"]
    for rect, _, _ in ring_pieces(s, r0, r1, D["foot_arc"], JOINT):
        rect = clip_all(rect, s.galleries + s.columns + s.foundations, JOINT)
        if rect is not None:
            o.box(rect, -D["tile_t"], L(L_FOOT), F_DARK, "PlazaFoot", meta, surface=SURF_OVER, base=True)
    for rect, _, _ in ring_pieces(s, r1 - BRASS_W / 2, r1 + BRASS_W / 2, D["foot_arc"], 0):
        rect = clip_all(rect, s.galleries + s.columns + s.foundations, JOINT)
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
            put(s, o, BOLLARD, bx + nx * bo, by + ny * bo, 0, yaw, 0, STREET["bollard"]["r"] + D["frame"])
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
            if put(s, o, TREE, x, y, 0, 0, seed, STREET["tree"]["crown"]):
                o.piece(GRATE, x, y, 0, 0)
            if j + 1 == n:
                continue
            mid = (ang + angs[j + 1]) / 2
            inward = math.degrees(mid) + 180
            if j % 2 == 0:
                put(s, o, LAMP, *s.at(mid, rad), 0, inward, 0, STREET["lamp"]["head_l"])
                continue
            step = (bench["l"] + JOINT * 10) / 2
            for sg in (-1, 1):
                put(s, o, BENCH, *s.at(mid + sg * step / rad, rad), 0, inward, 0, bench["l"] / 2 + D["frame"])
                put(s, o, BIN, *s.at(mid + sg * (2 * step + STREET["bin"]["r"]) / rad, rad), 0, 0, 0, D["frame"])


def put(s, o, kind, x, y, z, yaw, seed, reach):
    """A piece unless it would stand within reach of another owner's outline or one of the site's blocks (the ramp,
    s5's openings, the heads): whether it was put."""
    if any(dist_pt_poly((x, y), poly) < reach for poly in s.blocks + [p for _, p in s.owners()]):
        return False
    o.piece(kind, x, y, z, yaw, seed)
    return True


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


def drum_span(s, start, u, half):
    """The (t0, t1) along the line start + u t (u a unit vector) where a walk `half` wide along it would meet the drum's
    foot course (a tower meeting the drum: its walk stops there), or None."""
    reach = s.drum + D["foot"] + JOINT + half
    fx, fy = start[0] - s.cx, start[1] - s.cy
    b = fx * u[0] + fy * u[1]
    disc = b * b - (fx * fx + fy * fy - reach * reach)
    if disc <= 0:
        return None
    return -b - math.sqrt(disc), -b + math.sqrt(disc)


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
            off = g + W / 2
            drum = drum_span(s, (p[0] + nx * off, p[1] + ny * off), (ux, uy), W / 2)
            if drum is not None:
                spans = [q for a, b in spans for q in free_spans(a, b, [drum])]
            for k, (a, b) in enumerate(spans):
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
    SKY GATE's walks; the yard to NEEDLE's walk. Junctions under dark-stone pads."""
    R = D["plaza_r"] + JOINT
    P1, P2, pd = D["primary"], D["path"], D["pad"]
    south_walk = min(y for _, y in s.legs) + s.reach
    path(o, "south", (s.cx, s.cy - R), (s.cx, south_walk + JOINT), P1, "primary")
    north(s, o, s.north_walk)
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
    needle = max(s.foundations, key=lambda f: poly_center(f)[0])
    fx0 = min(p[0] for p in needle)
    tx = min(max((yx0 + yx1) / 2, fx0 + P2 / 2), yx1 - P2 / 2)   # on the yard's edge, in line with NEEDLE's face
    s.yard_link_x = tx
    tower_link(s, o, "yard_needle", tx, yy1 + JOINT, needle, upper=False)


def north(s, o, yn):
    """The grounds north of the axis, as the south's: a primary path north from the plaza to a promenade at yn (the
    service road's walk mirrored about the axis, or further north to keep the setback off SKY GATE: Site.north_walk),
    running from over SKY GATE's north-east side to over NEEDLE, with a path down to each tower's walk on that side.
    Junctions under dark-stone pads."""
    R = D["plaza_r"] + JOINT
    P1, P2, pd = D["primary"], D["path"], D["pad"]
    north_side = [f for f in s.foundations if poly_center(f)[1] > s.cy]
    sky = min(north_side, key=lambda f: poly_center(f)[0])
    needle = max(s.foundations, key=lambda f: poly_center(f)[0])
    top = max(sky, key=lambda p: p[1])
    xw = top[0] + D["link"] / 4                       # over SKY GATE's north-east face, clear of its top corner
    xe = poly_center(needle)[0]
    path(o, "north", (s.cx, s.cy + R), (s.cx, yn - P1 / 2), P1, "primary")
    path(o, "promenade", (xw - P2 / 2 - pd, yn), (xe + P2 / 2 + pd, yn), P1, "primary")
    for x in (xw, s.cx, xe):
        pad(o, x, yn, P1 + 2 * pd, P1 + 2 * pd, 0, "promenade")
    tower_link(s, o, "promenade_skygate", xw, yn, sky, upper=True)
    tower_link(s, o, "promenade_needle", xe, yn, needle, upper=True)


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
            put(s, o, BOLLARD, x, y1 - k / 2, 0, 0, 0, STREET["bollard"]["r"] + D["frame"])
    for x, y in ((x0 + k, y0 + k), (x1 - k, y0 + k), (x0 + k, y1 - k), (x1 - k, y1 - k)):
        put(s, o, LAMP, x, y, 0, math.degrees(math.atan2((y0 + y1) / 2 - y, xm - x)), 0, D["frame"])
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
    """The service entrance heads, each a pavilion over one of s5's stairs (district heads). A head off the plaza gets
    a path from its door, past its kerb, east or west to the yard's path to NEEDLE (s.yard_link_x), under a pad there;
    the north-east one opens onto the plaza."""
    for head in s.heads:
        face, edge, g0, g1 = pavilion_over(s, o, head)
        if face not in ("N", "S") or math.dist(door_point(head["box"], face, 0), (s.cx, s.cy)) < D["plaza_r"]:
            continue
        out = 1 if face == "N" else -1
        y = edge + out * (D["frame"] + D["path"] / 2)
        xd = (g0 + g1) / 2
        x = s.yard_link_x
        path(o, f"{head['name']} path", (xd - D["door"] / 2, y), (x, y), D["path"], "path")
        pad(o, x, y, D["path"] + 2 * D["pad"], D["path"] + 2 * D["pad"], 0, "head")


FACE_SIDE = {"W": 0, "S": 1, "E": 2, "N": 3}   # a door's face to its wall side (Site.closed's numbering)
FACE_NORMAL = {"W": FACE_LEFT, "S": FACE_BACK, "E": FACE_RIGHT, "N": FACE_FRONT}   # a yaw-0 plate's face toward it


def walls_round(o, box, opening, sides, h, face, owners, meta):
    """The walls of a head between box (their outline) and opening, on sides (0 west, 1 south, 2 east, 3 north; west
    and east run the full depth, south and north between them), the one on `face` round a door centred on the
    opening, with its header and a threshold; each piece cut clear of the other owners (a corner may meet a road):
    returns the door (face, its wall's outer coordinate, the gap's ends)."""
    x0, y0, x1, y1 = box
    ox0, oy0, ox1, oy1 = opening
    door = D["door"]
    if FACE_SIDE[face] not in sides:
        raise ValueError(f"seoul_landscape: a head over {opening} has no {face} wall for its door")
    # each wall: (side, its rect across (a0, a1) and along (b0, b1) the wall, along x or not)
    spans = {0: (x0, ox0, y0, y1, False), 2: (ox1, x1, y0, y1, False), 1: (y0, oy0, ox0, ox1, True),
             3: (oy1, y1, ox0, ox1, True)}
    out = None
    for side in sides:
        a0, a1, b0, b1, along_x = spans[side]

        def put(c0, c1, z0, z1, finish=F_DARK, surface=None, base=False):
            r = ((c0 + c1) / 2, (a0 + a1) / 2, (c1 - c0) / 2, (a1 - a0) / 2, 0) if along_x else \
                ((a0 + a1) / 2, (c0 + c1) / 2, (a1 - a0) / 2, (c1 - c0) / 2, 0)
            r = clip_all(r, owners, JOINT)
            if r is not None:
                o.box(r, z0, z1, finish, "Service", meta, surface=surface, base=base)
        if side != FACE_SIDE[face]:
            put(b0, b1, ROAD_Z, h)
            continue
        mid = ((ox0 + ox1) if along_x else (oy0 + oy1)) / 2
        g0, g1 = mid - door / 2, mid + door / 2
        put(b0, g0, ROAD_Z, h)
        put(g1, b1, ROAD_Z, h)
        put(g0, g1, DOOR_H, h)
        put(g0, g1, ROAD_Z, 0, F_SLAB, SURF_PAVE, True)
        out = (face, a0 if face in ("W", "S") else a1, g0, g1)
    return out


def head_top(o, name, box, opening, door, h, sides, owners, meta):
    """A head's roof with brass lines along its south and north edges, its door (one bronze leaf hinged at the gap's
    low end, swinging out; any player opens it), the lit sign over the door (서비스 출입구 over SERVICE ENTRANCE: dark
    letters on glowing plates) and a glowing ceiling panel with its light over the opening. The roof overhangs the
    sides (0 west, 1 south, 2 east, 3 north) in `sides` by a wall's thickness and stops at the others."""
    x0, y0, x1, y1 = box
    roof, t = D["roof"], D["wall"]
    over = [t if k in sides else 0.0 for k in range(4)]
    rx0, ry0, rx1, ry1 = x0 - over[0], y0 - over[1], x1 + over[2], y1 + over[3]
    ox0, oy0, ox1, oy1 = max(opening[0], x0), max(opening[1], y0), min(opening[2], x1), min(opening[3], y1)
    top = clip_all(((rx0 + rx1) / 2, (ry0 + ry1) / 2, (rx1 - rx0) / 2, (ry1 - ry0) / 2, 0), owners, JOINT)
    o.box(top, h, h + roof, F_DARK, "Service", meta)
    for side, y, planned in ((1, top[1] - top[3] - BRASS_W / 2, ry0), (3, top[1] + top[3] + BRASS_W / 2, ry1)):
        if side in sides and abs(abs(y - planned) - BRASS_W / 2) < JOINT:   # not where the roof was cut short
            o.box((top[0], y, top[2], BRASS_W / 2, 0), h + (roof - BRASS_W) / 2,
                  h + (roof + BRASS_W) / 2, F_BRASS, "Service", meta, flags=FLAG_S + FLAG_N)
    face, edge, g0, g1 = door
    width, mid = g1 - g0, (g0 + g1) / 2
    along_x = face in ("S", "N")
    out = 1 if face in ("E", "N") else -1               # the door's outward direction along its wall's normal
    inner = edge - out * t / 2                          # the leaf in the wall's middle
    gm = o.w.model(f"{name}Door")
    lt = 2 * D["sign_t"]
    if along_x:
        leaf = o.w.box(mid, inner, DOOR_H / 2, width - JOINT, lt, DOOR_H - JOINT, 0, finish=F_BRONZE, meta=meta,
                       flags="", model=gm)
        o.w.gate(gm, g0, inner, 0, width, mid, inner, 90 * out, leaf, DOOR_SOUND)
    else:
        leaf = o.w.box(inner, mid, DOOR_H / 2, lt, width - JOINT, DOOR_H - JOINT, 0, finish=F_BRONZE, meta=meta,
                       flags="", model=gm)
        o.w.gate(gm, inner, g0, 0, width, inner, mid, -90 * out, leaf, DOOR_SOUND)
    sh, gap, st = D["sign_h"], D["sign_gap"], D["sign_t"]
    z = h - gap
    for text in ("서비스 출입구", "SERVICE ENTRANCE"):
        if along_x:
            r = ((x0 + x1) / 2, edge + out * st / 2, (x1 - x0) / 2 - t, st / 2, 0)
        else:
            r = (edge + out * st / 2, (y0 + y1) / 2, st / 2, (y1 - y0) / 2 - t, 0)
        plate = o.box(r, z - sh, z, F_GLOW, "Service", meta, flags=FLAG_S + FLAG_N)
        o.w.sign(plate, FACE_NORMAL[face], text, SIGN_FONT, F_INK)
        z -= sh + gap
    light = o.box(((ox0 + ox1) / 2, (oy0 + oy1) / 2, (ox1 - ox0) / 2, (oy1 - oy0) / 2, 0), h - st, h, F_GLOW,
                  "Service", meta, flags=FLAG_D + FLAG_N)
    o.w.light(light, PAVILION_LIGHT, "", 0, 0, 0, "")


def pavilion_over(s, o, head):
    """A service head: a dark-stone pavilion over s5's stair (s5 builds the stair in its opening), walls on the sides
    no other owner closes, its door on the face s5 gives (west when none)."""
    meta = house_meta(o, "service_head", head["name"])
    h = D["pavilion_h"]
    owners = [p for _, p in s.owners() if not in_poly(poly_center(p), box_poly(head["opening"]))]
    door = walls_round(o, head["box"], head["opening"], head["walls"], h, head["door"], owners, meta)
    head_top(o, head["name"], head["box"], head["opening"], door, h, head["eaves"], owners, meta)
    return door


def frames(s, o):
    """A dark-stone kerb (an overlay, frame wide) round the ramp's trench (both long sides and its north end, a guard
    rail along them), round each opening s5 builds a head on, and round both service heads; each kerb strip cut clear
    of the other owners."""
    owners = [p for _, p in s.owners()]
    meta = house_meta(o, "kerb", "site")
    f = D["frame"]
    jobs = [(S5 + "ramp", s.ramp, (0, 2, 3), True)]
    jobs += [(S5 + n, b, (0, 1, 2, 3), False) for b, n in s.shafts if n not in s.d["heads"]]
    jobs += [(h["name"], h["box"], tuple(h["walls"]), False) for h in s.heads]
    ramp_kerb = [box_poly(grow_box(s.ramp, f))]    # a head beside the ramp leaves that side to the ramp's kerb
    for name, (x0, y0, x1, y1), sides, railed in jobs:
        g = JOINT
        strips = {0: (x0 - f, y0 - f, x0 - g, y1 + f), 2: (x1 + g, y0 - f, x1 + f, y1 + f),
                  1: (x0 - g, y0 - f, x1 + g, y0 - g), 3: (x0 - g, y1 + g, x1 + g, y1 + f)}
        for side in sides:
            a, b, c, d = strips[side]
            whole = ((a + c) / 2, (b + d) / 2, (c - a) / 2, (d - b) / 2, 0)
            keep_off = owners + (ramp_kerb if not name.startswith(S5) else [])
            if not any(overlap(rect_pts(whole), p, JOINT) for p in keep_off):
                pieces = [whole]
            else:   # an owner crosses it: in short lengths, each cut clear, so the kerb follows the owner's edge
                pieces = [clip_all(q, keep_off, JOINT) for q in kerb_lengths((a, b, c, d), D["kerb_step"])]
            for r in pieces:
                if r is None or math.dist(r[:2], (s.cx, s.cy)) < s.drum + max(r[2], r[3]):
                    continue
                o.box(r, -D["tile_t"], L(L_FRAME), F_DARK, "Kerbs", meta, surface=SURF_OVER, base=True)
                o.frames.append((name, side, r))
            if railed:
                for r in pieces:
                    if r is not None:
                        rail(o, r, side, meta)


def kerb_lengths(box, step):
    """box (x0, y0, x1, y1) as rects at most step long along its long side."""
    x0, y0, x1, y1 = box
    along_x = x1 - x0 >= y1 - y0
    lo, hi = (x0, x1) if along_x else (y0, y1)
    n = max(1, math.ceil((hi - lo) / step))
    d = (hi - lo) / n
    out = []
    for i in range(n):
        a, b = lo + i * d, lo + (i + 1) * d
        out.append(((a + b) / 2, (y0 + y1) / 2, d / 2, (y1 - y0) / 2, 0) if along_x
                   else ((x0 + x1) / 2, (a + b) / 2, (x1 - x0) / 2, d / 2, 0))
    return out


def approaches(s, o):
    """A dark-stone landing (an overlay, approach square) before each door s5's heads open onto the site, from the
    door's face out, so the way to it is paved at least a primary route wide; cut clear of the other owners."""
    meta = house_meta(o, "approach", "site")
    a = D["approach"]
    for box, name, face in s.doors:
        x, y = door_point(box, face, JOINT + a / 2)
        r = clip_all((x, y, a / 2, a / 2, 0), [p for _, p in s.owners()] + s.long_blocks, JOINT)
        if r is None:
            raise ValueError(f"seoul_landscape: no room for a landing before {name}'s door")
        o.box(r, -D["tile_t"], L(L_PAD), F_DARK, "Kerbs", meta, surface=SURF_OVER, base=True)


def rail(o, r, side, meta):
    """A guard rail along a kerb strip's middle: bronze posts every rail_step and a brass top rail."""
    cx, cy, hu, hv, _ = r
    rh, pr = D["rail_h"], D["post"]
    along_x = side in (1, 3)
    half = hu if along_x else hv
    o.box((cx, cy, half if along_x else pr / 2, pr / 2 if along_x else half, 0), rh - pr, rh, F_BRASS, "Kerbs", meta)
    for d in frange(-half + pr, half - pr, D["rail_step"]):
        x, y = (cx + d, cy) if along_x else (cx, cy + d)
        o.box((x, y, pr / 2, pr / 2, 0), L(L_FRAME), rh - pr, F_BRONZE, "Kerbs", meta)


def lawn_keep_out(s):
    """What the lawn keeps off: the other owners' outlines, the ramp, s5's openings and the service heads. It runs on
    under the yard, the paths and the walks, a step under their beds."""
    out = [box_poly(grow_box(b, JOINT)) for b in s.district_boxes + s.block_boxes]
    return out + [ccw(p) for p in s.foundations + s.galleries]


def lawn_rows(s):
    """The lawn strips' y breaks: the lawn_strip grid from the site's south edge, and every axis-aligned keep-out's y
    edges (so the strips meet them flush)."""
    y0, y1 = s.bounds[1], s.bounds[3]
    cuts = {y for b in s.district_boxes + s.block_boxes for y in (b[1] - JOINT, b[3] + JOINT) if y0 < y < y1}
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
    n = math.ceil(2 * math.pi * r1 / GRID)
    sag = r1 * (1 / math.cos(math.pi / n) - 1)
    for rect, _, i in ring_pieces(s, R, r1 + sag, GRID, 0, outer=True):
        lv = SET * (1 + i % 2)
        for q in cut_round([rect], keep, JOINT):
            o.box(q, ROAD_Z - lv, z - lv, F_LAWN, "Lawn", meta, surface=SURF_LAWN, base=True)


def path_lamps(s, o):
    """Street lamps along the grounds' flush paths and walks, every lamp_step on the lawn just off one edge (the walks'
    outer edge), their heads reaching over the path; none on paving or near another owner."""
    paved = Index([r for r, fam in o.surfaces if fam != SURF_LAWN], 16)
    owners = [p for _, p in s.owners()] + s.blocks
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
    owners = [p for _, p in s.owners()] + [box_poly(s.yard)] + s.blocks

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
    o.blocks = s.blocks
    plaza(s, o)
    entry(s, o)
    exits(s, o)
    walks(s, o)
    footpaths(s, o)
    yard(s, o)
    service_heads(s, o)
    frames(s, o)
    approaches(s, o)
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


def checks(ctx, t, district):
    """(passed, message) per check (seoul_landscape_checks.run)."""
    return seoul_landscape_checks.run(ctx, t, district, generate)


def main():
    objects, constants, _ = SP["load_archive"]()
    ctx = SP["Ctx"](objects, constants)
    district = stand_in(ctx)
    t = tables(ctx, district)
    ok = True
    for passed, msg in checks(ctx, t, district):
        ok &= bool(passed)
        print(f"{'PASS' if passed else 'FAIL'} {msg}")
    print("ALL PASS" if ok else "FAILED")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
