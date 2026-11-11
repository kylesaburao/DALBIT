#!/usr/bin/env python3
"""The stadium's site at street level (brief 42 answers 9, 12, 20, 21, 22 and 39 item 5): the ring plaza round the
drum, the entry plaza on the arrival axis, the twelve exits' paving, the ring of trees, lamps and benches, the planted
grounds out to the plate's edge with their paths, the loading yard and the two service entrance heads. A pure module
(no Roblox): s1's seoul_site.section calls generate() with the district-facing values, and seoul_site.checks runs
seoul_landscape_checks.run (reached through this module's namespace) on what it generated.

API
    generate(ctx, district) -> (tables, site, out)   the Site's tables (the encoded part rows,
                                      docs/detail-notes/seoul/rows.md, written through ctx.rows(), plus Pieces,
                                      PieceKinds and Lowest) and the site and writer its checks read
    seoul_landscape_checks.run(ctx, tables, district, generate) -> list of (passed, message)   the Site's checks
    python3 studio/context/seoul_landscape.py    runs the Site section (seoul_site.section, on the district values
                                                 seoul_site builds) and prints its checks (seoul_site.checks: the lines
                                                 seoul_plan.py --check prints under Site) as PASS/FAIL lines, then ALL
                                                 PASS or FAILED (exit 1 on a FAIL)

district: the district-facing values, in plan studs
    boulevard_end_x   where Dalbit-daero's roadway and sidewalks end at the entry plaza
    boulevard         (y0, y1): the boulevard's outer sidewalk edges
    boulevard_walk_ends (south, north): the x where the district's south walk (east of the T) and north walk end,
                      short of the paving's end where a tower's corner comes within the setback (district_plan's
                      bv_walk_ends); the site's forecourt paves each walk's strip on from there to the entry plaza
    service_road      dict(legs=[(x, y), ...] its centre line, half=the roadway's half width, sidewalk=a walk's width)
    yard              (x0, y0, x1, y1): the loading yard
    plate_cuts        [(x0, y0, x1, y1), ...]: where the plate is cut: the site paves all of it outside the drum at
                      street level and carries its own underside there, never under the plate's underside
    footprints        ctx.footprints() (seoul_plan's protocol: {name, part, points}, simple CCW polygons, convex or
                      not): the towers' PART_TOWER polygons are the foundations: over the plaza every course is cut
                      against them (their convex pieces, Site.solid_parts) by a joint and ends under a dark-stone kerb
                      along their faces (face_kerbs), cut clear of the drum where a tower meets it; off the plaza a walk
                      runs round their free faces (cut where a gallery enters); their PART_GALLERY polygons the
                      galleries walked beside. Each tower is found by its position, never its name (answer 109): the
                      north one sets the north promenade's least y (Site.north_walk). An exit whose route lands on a
                      tower's face is paved up to it (the lobby's entrance); the axis paths north and south step aside
                      of a tower in their way (axis_x)
The site runs from the district's east edge (district_plan's g_district_bounds) to the plate's (that plus G.reach), and
from the service road's south leg's outer walk edge to its mirror about the axis (further north by as much as the
north promenade moves past its mirror); where the ground runs on east of the plate's edge under the east tower
(district_plan's g_plate_east, Site.east), the lawn, the groves and the walk round the tower run on over it. The
boulevard's links run their link off its walks, nearer where a tower's footprint comes over a link's run, so its walk
fits between (link_line); where it doesn't fit and the forecourt paves that side's strip, the tower's link starts
from the forecourt instead.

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
A service head keeps off them too: the road's last leg's band beside the roadway ends short of a head it meets, the
roof overhangs only sides no owner stands in, and the door opens on s5's face where a door's width clears every owner,
else on the walled face nearest the yard (a WARN), its sign's plates and its path cut clear by a joint.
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
    FACE_BACK, FACE_RIGHT, FACE_SIDE, BAND, BAND_EVERY, BENCH, BIN, BOLLARD, BRASS_W, D, DOOR_H, DOOR_SOUND, FACE_FRONT, FACE_LEFT, FLAG_D, FLAG_N,
    FLAG_S, F_BAND, F_BED, F_BRASS, F_BRONZE, F_DARK, F_GLASS, F_GLOW, F_INK, F_LAWN, F_MARK, F_SLAB, F_YARD,
    F_YARD_BED, GRATE, GRID, JOINT, KEY_KINDS, KEY_LOWEST, KEY_PIECES, L, LAMP, L_BAY, L_COLLAR, L_EXIT, L_FRAME, L_PAD,
    S5, door_gap, door_point, head_door_point, L_EXIT_LINE, L_FACE, L_FOOT, L_MARK, L_THRESHOLD, L_THRESHOLD_LINE, L_WALK, MAX_PART, Out,
    PAVILION_LIGHT, PIECE_KINDS,
    ROAD_Z, ROWS, SET, SIGN_FONT, SP, STREET, SURF_LAWN, SURF_OVER, SURF_PAVE, Site, TREE, house_meta, kit_detail, pad,
    path,
)
import seoul_landscape_checks  # noqa: E402,F401  (seoul_site.checks reaches it through this namespace)
from seoul_landscape_entry import (  # noqa: E402
    entry,
)
from seoul_landscape_geom import (  # noqa: E402
    BAND_EPS, Index, band_overlap_xrange, band_yrange, box_poly, carve_all, ccw, in_poly, clip_all, clip_fit,
    convex_hull, disc_clear, disc_span, dist_pt_poly, edge_hit, fit_all, frange, free_spans, cut_round, grow_box,
    lower_spans, nearest_in, overlap, poly_center, rect_pts,
)

JOINT_TOL = kit_detail("JOINT_TOL")   # the joint gate's tolerance (Kit.Detail.JOINT_TOL)
YARD_LINK = "yard_needle"   # the path from the yard to the east tower's walk (yard_link)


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
    """A ring piece cut clear of the galleries (by half a walk: the walk covers it), the towers' footprints (by a
    joint, fitted so every cut lies under the kerb along the tower's face: tower_cut) and the entry band (the borders
    cover it), and carved round the columns (the collars cover it): a list of rects."""
    out = []
    for q in tower_cut(s, clip_all(rect, s.galleries, D["walk"] / 2)):
        q = clip_all(q, [s.entry_band] + s.long_blocks, slab_grow)
        if q is not None:
            out += cut_round(carve_all([q], s.columns, slab_grow), s.small_blocks, slab_grow)
    return out


def tower_cut(s, rect):
    """rect (or None) clear of the towers' footprints by a joint, in pieces whose cut ends lie within a kerb's width
    (D frame) of the footprint, so the kerb along its face (face_kerbs) or its walk covers every cut: a list."""
    return [] if rect is None else clip_fit(rect, s.solid_parts, JOINT, D["frame"])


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
    slabs, so the joints read as the house's grout (Concrete) and no two bed tops share a plane; cut round s5's
    openings and the heads with every cut end under the kerb round them (fit_all, D frame), so the cut stays closed
    from below at any angle between a bed piece and a block."""
    meta = house_meta(o, "plaza_bed", "plaza")
    tt = D["tile_t"]
    r, k = s.drum + JOINT, 0
    while r < D["plaza_r"] - 1e-6:
        r1 = min(D["plaza_r"], r + D["bed_ring"])
        n = math.ceil(2 * math.pi * r1 / D["bed_arc"])
        sag = r1 * (1 / math.cos(math.pi / n) - 1)
        for rect, _, i in ring_pieces(s, r, min(D["plaza_r"], r1 + sag), D["bed_arc"], 0, outer=True):
            lv = ((k % 2) * 2 + i % 2) * SET   # tops and bottoms both stepped: no shared plane above or below
            for piece in tower_cut(s, clip_all(rect, s.galleries + [s.entry_band] + s.long_blocks, JOINT)):
                for q in fit_all(carve_all([piece], s.columns, JOINT), s.small_blocks, JOINT, D["frame"]):
                    o.box(q, ROAD_Z - lv, -tt - lv, F_BED, "PlazaBed", meta, base=True)
        r, k = r1, k + 1


def foot_course(s, o):
    """The dark-stone foot course round the drum's foot (an overlay) and the brass line on its outer edge, each ending
    under the kerb along a tower's face where a tower meets the drum."""
    meta = house_meta(o, "drum_foot", "plaza")
    r0, r1 = s.drum + JOINT, s.drum + D["foot"]
    for rect, _, _ in ring_pieces(s, r0, r1, D["foot_arc"], JOINT):
        for q in tower_cut(s, clip_all(rect, s.galleries + s.columns, JOINT)):
            o.box(q, -D["tile_t"], L(L_FOOT), F_DARK, "PlazaFoot", meta, surface=SURF_OVER, base=True)
    for rect, _, _ in ring_pieces(s, r1 - BRASS_W / 2, r1 + BRASS_W / 2, D["foot_arc"], 0):
        for q in tower_cut(s, clip_all(rect, s.galleries + s.columns, JOINT)):
            o.box(q, 0, L(L_FOOT + 1), F_BRASS, "PlazaFoot", meta, flags=FLAG_S + FLAG_N)


def collars(s, o):
    """A dark-stone collar round each portal column, square to it, over the cut courses (s3 builds the column), each
    strip cut clear of the towers' footprints."""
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
            for strip in ((c[0] + v[0] * sg * m, c[1] + v[1] * sg * m, h + w, w / 2, yaw),
                          (c[0] + u[0] * sg * m, c[1] + u[1] * sg * m, w / 2, h, yaw)):
                for q in tower_cut(s, strip):
                    o.box(q, -D["tile_t"], L(L_COLLAR), F_DARK, "PlazaFoot", meta, surface=SURF_OVER, base=True)


def exits(s, o):
    """Each exit: a stone threshold slab at the drum's face with a brass line, its route paved across the plaza to the
    edge in a dark-stone band (an overlay) with brass edges and a joint every 8, and two bollards outside the band by
    the plaza's edge. An exit whose route lands on a tower's face (Site.exit_lands: the lobby's entrance) is paved up
    to the face, every piece cut clear of the footprint under the kerb along it (tower_cut), and clear of the site's
    blocks (the ramp, s5's openings and the heads) under the kerb round them (fit_all, D frame)."""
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
            for q in fit_all(tower_cut(s, (x + nx * off, y + ny * off, (rb - ra) / 2, hw, yaw)), s.blocks, JOINT,
                             D["frame"]):
                o.box(q, z0, z1, finish, "Exits", meta, flags, surface, base=surface is not None)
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


def lose_link(s, name, why):
    """A link to a tower's walk that can't be placed: a WARN line, and s.lost_links, which fails the Site check."""
    print(f"WARN seoul_landscape: {name} isn't built: {why}")
    s.lost_links.append((name, why))


def tower_link(s, o, name, x, y_from, found, upper):
    """A path north or south along x from y_from to the middle of the tower's walk on that side, under a pad turned to
    the walk (as long as the crossing, across the walk only, so it stays off the foundation)."""
    hit = edge_hit(found, x, upper)
    if hit is None:
        lose_link(s, name, f"its line x {x:.1f} misses its foundation")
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


def tower_edges(poly):
    """Each edge of a CCW footprint, convex or not: (index, start point, unit direction, outward normal, length, the
    turn in radians at its end vertex onto the next edge: positive to the left at a convex corner, negative at a
    reflex one)."""
    out = []
    n = len(poly)
    for i in range(n):
        p, q, r = poly[i], poly[(i + 1) % n], poly[(i + 2) % n]
        ln = math.hypot(q[0] - p[0], q[1] - p[1])
        u = ((q[0] - p[0]) / ln, (q[1] - p[1]) / ln)
        w = (r[0] - q[0], r[1] - q[1])
        out.append((i, p, u, (u[1], -u[0]), ln, math.atan2(u[0] * w[1] - u[1] * w[0], u[0] * w[0] + u[1] * w[1])))
    return out


def corner_reach(width, turn):
    """How a strip `width` out from a joint off an edge meets the next edge's strip at the edge's end vertex: (run,
    lap, over). At a convex corner it runs `run` past the vertex to cover the corner's wedge up to the next strip (all
    of it at a right angle or sharper), over the next strip (a layer up) unless that run stays off it (a right angle or
    sharper); lap 0. At a reflex corner the two strips cross: it runs no further, and its last `lap` (to the corners'
    bisector at its outer edge) lies over the next strip, a layer up."""
    if turn <= 0:
        return 0.0, (JOINT + width) * math.tan(-turn / 2), True
    run = (JOINT + width) * math.sin(min(turn, math.pi / 2))
    return run, 0.0, (JOINT + width) * math.cos(turn) > JOINT


def local_rect(p, u, t0, t1, d0, d1):
    """The rect along an edge from p (direction u, outward n = (u.y, -u.x)) over t0..t1 and d0..d1 out from it."""
    n = (u[1], -u[0])
    tm, dm = (t0 + t1) / 2, (d0 + d1) / 2
    return (p[0] + u[0] * tm + n[0] * dm, p[1] + u[1] * tm + n[1] * dm, (t1 - t0) / 2, (d1 - d0) / 2,
            math.degrees(math.atan2(u[1], u[0])))


def plaza_span(s, p, u, d0, d1):
    """The (t0, t1) where a strip along an edge, d0..d1 out from it, lies over the plaza (its edge and a joint), or
    None: a tower's walk runs only outside it, the kerb along the face inside it."""
    return disc_span((s.cx, s.cy), D["plaza_r"] + JOINT, p, u, d0, d1)


def walk_prefix(fi):
    """The name every path of foundation fi's walk (its faces' walks and corners) starts with."""
    return f"tower{fi + 1}_"


def walks(s, o):
    """The walk round each tower's foundation on its free faces (outside the plaza: over the plaza the kerb along its
    face takes its place), cut where its gallery enters, each running on past its end vertex to cover a convex corner
    (over the next face's walk, a layer up, where the corner is blunter than a right angle) and lying over the next
    face's walk at a reflex corner (corner_reach), with a junction pad where it
    meets the plaza's edge; and the walks along each gallery's flanks from the drum to the foundation (overlays over
    the plaza, the kerb and the foundation's walk)."""
    W, g = D["walk"], JOINT
    for fi, poly in enumerate(s.foundations):
        for i, p, u, n, ln, turn in tower_edges(poly):
            run, lap, over = corner_reach(W, turn)
            full = [(p[0] + u[0] * t + n[0] * dd, p[1] + u[1] * t + n[1] * dd) for t in (0, ln + run) for dd in (g, g + W)]
            spans = [(0.0, ln + run)]
            for gal in s.galleries:
                if overlap(convex_hull(full), gal, 0):
                    proj = [(x - p[0]) * u[0] + (y - p[1]) * u[1] for x, y in gal]
                    spans = [q for a, b in spans for q in free_spans(a, b, [(min(proj) - g, max(proj) + g)])]
            plaza = plaza_span(s, p, u, g, g + W)
            if plaza is not None:
                spans = [q for a, b in spans for q in free_spans(a, b, [plaza])]
            for k, (a, b) in enumerate(spans):
                off = g + W / 2

                def at(t, off=off, p=p, u=u, n=n):
                    return p[0] + u[0] * t + n[0] * off, p[1] + u[1] * t + n[1] * off
                end = max(a, min(b, ln - lap) if over else b)   # flush to here, then over the next face's walk
                if end > a:
                    path(o, f"{walk_prefix(fi)}walk{i + 1}{k + 1}", at(a), at(end), W, "primary",
                         bed_lip=(-n[0], -n[1]))   # the bed runs on under the joint to the face
                if end < b:
                    path(o, f"{walk_prefix(fi)}corner{i + 1}{k + 1}", at(end), at(b), W, "primary", top=L(L_WALK),
                         family="Walks")
                if plaza is not None:
                    walk_pad(s, o, s.foundation_parts[fi], p, u, (a, b), plaza, f"{walk_prefix(fi)}walk{i + 1}{k + 1}")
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


def walk_pad(s, o, parts, p, u, span, plaza, name):
    """A junction pad over where a tower's walk (span along the edge from p) meets the plaza's edge (plaza, its
    plaza_span): from the walk's end back over the wedge of lawn between it and the plaza's curve, cut clear of the
    footprint."""
    W, g, pd = D["walk"], JOINT, D["pad"]
    R = D["plaza_r"] + JOINT
    centre = (s.cx, s.cy)
    for end, inward in ((span[1], -1), (span[0], 1)):
        if abs(end - (plaza[0] if inward < 0 else plaza[1])) > 1e-6:
            continue
        reach = [disc_span(centre, R, p, u, d, d) for d in (g, g + W)]
        ts = [q[0] if inward < 0 else q[1] for q in reach if q is not None]
        far = max(ts) if inward < 0 else min(ts)
        a, b = sorted((end, far))
        rect = clip_all(local_rect(p, u, a - pd, b + pd, g - pd, g + W + pd), parts + s.columns, JOINT)
        if rect is not None:
            o.box(rect, -D["tile_t"], L(L_PAD), F_DARK, "Paths", house_meta(o, "path_pad", name), surface=SURF_OVER)


def face_kerbs(s, o):
    """The dark-stone kerb (an overlay, frame wide) along each tower's faces over the plaza, from where its walk stops
    to the drum, every course cut against the tower ending under it (tower_cut); each face's kerb runs on past its end
    vertex over the corner (a layer over the next face's where the corner is blunter than a right angle). Near the drum
    it runs in short lengths, each cut back clear of the drum; each piece cut clear of the other owners. Under the
    joint between the kerb and the face lies a bed (face_beds)."""
    meta = house_meta(o, "tower_kerb", "plaza")
    K, g, W = D["frame"], JOINT, D["walk"]
    centre, drum = (s.cx, s.cy), s.drum + JOINT
    for fi, poly in enumerate(s.foundations):
        others = [q for k, parts in enumerate(s.foundation_parts) if k != fi for q in parts]
        others += s.columns + s.galleries + s.blocks
        for _, p, u, _, ln, turn in tower_edges(poly):
            plaza = plaza_span(s, p, u, g, g + W)
            if plaza is None:
                continue
            run, lap, over = corner_reach(K, turn)
            near = disc_span(centre, drum, p, u, g, K)
            split = ln - lap if over else ln + run   # its own layer to here, then over the next face's kerb
            for a, b, level in ((max(plaza[0], 0.0), min(plaza[1], split), L_FACE),
                                (max(plaza[0], split), min(plaza[1], ln + run), L_FACE + 1)):
                for t0, t1, d0, d1 in kerb_pieces(centre, drum, p, u, (a, b), (g, K), near):
                    r = clip_all(local_rect(p, u, t0, t1, d0, d1), others, JOINT)
                    if r is not None:
                        o.box(r, -D["tile_t"], L(level), F_DARK, "Kerbs", meta, surface=SURF_OVER, base=True)
        face_beds(s, o, poly, (centre, drum), others, meta)


def face_beds(s, o, poly, drum, others, meta):
    """The bed under the joint between each face's kerb and the face over the plaza (bed_runs), clear of the drum
    (centre, radius), in equal lengths of at most MAX_PART that meet end to end; a short face's deeper bed and a
    run-on block past a convex corner (bed_runs) each a COPLANAR_SET inside the beds' top and bottom; each piece cut
    clear of the other owners."""
    z0, z1 = ROAD_Z, -D["tile_t"]
    for p, u, a, b, run, depth in bed_runs(s, poly):
        inset = SET if depth > JOINT else 0.0
        near = disc_span(drum[0], drum[1], p, u, 0.0, depth)
        clear = near is None or near[1] <= a or near[0] >= b   # a face clear of the drum keeps its bed however short
        for x, y in ([(a, b)] if clear and b > a else free_spans(a, b, [near] if near is not None else [])):
            k = max(1, math.ceil((y - x) / MAX_PART))
            for j in range(k):
                bed = clip_all(local_rect(p, u, x + (y - x) * j / k, x + (y - x) * (j + 1) / k, 0.0, depth), others,
                               JOINT)
                if bed is not None:
                    o.box(bed, z0 + inset, z1 - inset, F_BED, "Kerbs", meta, base=True)
        if run > 0:
            block = clip_all(local_rect(p, u, b, b + run, 0.0, JOINT), others, JOINT)
            if block is not None:
                o.box(block, z0 + SET, z1 - SET, F_BED, "Kerbs", meta, base=True)


def bed_runs(s, poly):
    """Each face's bed (face_beds) as (p, u, a, b, run, depth): over t a..b along the face from p (direction u), its
    span over the plaza from vertex to vertex, out `depth` from the face, for each face over the plaza. Consecutive beds
    share the vertex between them. A face shorter than min_piece between two bedded faces has a deeper bed, out to
    where the neighbouring beds' centre lines pass over its middle and a JOINT_TOL more (the joint gate probes the
    middle of the opening between those beds), else depth is a JOINT. At a convex corner past the joint gate's
    straight-on reading (half a JOINT times tan(turn / 2) over JOINT_TOL) the first face's bed runs on `run` past it
    in a block, to where the two beds' outer edges meet; else run is 0."""
    edges = tower_edges(poly)
    n = len(edges)
    over = [plaza_span(s, p, u, JOINT, JOINT + D["walk"]) for _, p, u, _, _, _ in edges]
    out = []
    for i, (_, p, u, _, ln, turn) in enumerate(edges):
        if over[i] is None:
            continue
        prev, nxt = (i - 1) % n, (i + 1) % n
        run, depth = 0.0, JOINT
        if over[i][1] >= ln and over[nxt] is not None and over[nxt][0] <= 0 and turn > 0 \
                and JOINT / 2 * math.tan(turn / 2) > JOINT_TOL:
            run = JOINT * math.tan(turn / 2)
        if ln < D["min_piece"] and over[prev] is not None and over[nxt] is not None:
            back = edges[prev][5]   # the turn onto this face from the previous one
            depth = max(JOINT, JOINT / 2 * math.cos(back) - ln / 2 * math.sin(back),
                        JOINT / 2 * math.cos(turn) + ln / 2 * math.sin(turn)) + JOINT_TOL
        out.append((p, u, max(over[i][0], 0.0), min(over[i][1], ln), run, depth))
    return out


def kerb_pieces(centre, radius, p, u, span, across, near):
    """A kerb's pieces (t0, t1, d0, d1) along an edge over span, across d0..d1: whole (at most MAX_PART long) clear of
    the disc (centre, radius), in kerb_step lengths each cut back clear of it where the disc comes near (near, the
    edge's disc_span)."""
    a, b = span
    if b - a < D["min_piece"]:
        return []
    d0, d1 = across
    runs = [(x, y, False) for x, y in free_spans(a, b, [near] if near is not None else [])]
    if near is not None and min(b, near[1]) - max(a, near[0]) > 0:
        runs.append((max(a, near[0]), min(b, near[1]), True))
    out = []
    for x, y, close in runs:
        step = D["kerb_step"] if close else MAX_PART
        k = max(1, math.ceil((y - x) / step))
        for j in range(k):
            t0, t1 = x + (y - x) * j / k, x + (y - x) * (j + 1) / k
            keep = disc_clear(centre, radius, p, u, t0, t1, d0, d1) if close else [(d0, d1)]
            out += [(t0, t1, e0, e1) for e0, e1 in keep]
    return out


def forecourt(s, o):
    """The forecourt: each boulevard walk's strip from where the district's walk ends short of a tower's corner
    (Site.forecourt) to the entry plaza, paved as a primary route at z 0 like the walk it carries on, a joint off the
    district's walk end and roadway and off the entry plaza."""
    for k, court in enumerate(s.forecourt):
        if court is None:
            continue
        x0, y0, x1, y1 = court
        ya, yb = (y0, y1 - JOINT / 2) if k == 0 else (y0 + JOINT / 2, y1)   # off the roadway between the strips
        path(o, f"forecourt{k + 1}", (x0 + JOINT / 2, (ya + yb) / 2), (x1 - JOINT / 2, (ya + yb) / 2), yb - ya,
             "primary")


def footpaths(s, o):
    """The paths: the plaza south to the service road's walk; the boulevard's walks to the plaza west of the stadium (a
    leg off each walk, then a primary link to the plaza, the south one from the service road's walk), on to the south
    and north towers' walks; the yard to the east tower's walk. Junctions under dark-stone pads."""
    R = D["plaza_r"] + JOINT
    P1, P2, pd = D["primary"], D["path"], D["pad"]
    south_walk = min(y for _, y in s.legs) + s.reach
    x = axis_x(s, south_walk, s.cy)
    path(o, "south", (x, s.cy - plaza_reach(s, x)), (x, south_walk + JOINT), P1, "primary")
    north(s, o, s.north_walk)
    west = [a[0] for a, b in zip(s.legs, s.legs[1:]) if a[0] == b[0] and a[0] < s.cx - R]
    xw = (max(west) + s.reach + JOINT) if west else s.bounds[0] + JOINT
    xl = xw + D["link_in"]
    for k, (sg, edge_y) in enumerate(((-1, s.d["boulevard"][0]), (1, s.d["boulevard"][1]))):
        x_start = xw if sg < 0 else xl - P1 / 2
        yl = link_line(s, sg, edge_y, x_start)
        side = [f for f in s.foundations if (poly_center(f)[1] - s.cy) * sg > 0]
        found = min(side, key=lambda f: poly_center(f)[0]) if side else None
        if (yl - edge_y) * sg < P1 / 2 + JOINT:
            court = s.forecourt[0 if sg < 0 else 1]
            if court is not None and found is not None:   # the forecourt is the link: the tower's link starts on it
                tower_link(s, o, f"tower_link{k + 1}", court[0] + JOINT / 2 + P2 / 2, edge_y + sg * JOINT, found,
                           upper=sg < 0)
                continue
            lose_link(s, f"link{k + 1}", f"a tower's footprint leaves no room for it between the boulevard's walk "
                                         f"(y {edge_y:.1f}) and the tower's walk (its line y {yl:.1f})")
            continue
        x_end = s.circle_x(yl, R)
        path(o, f"link{k + 1}", (x_start, yl), (x_end, yl), P1, "primary")
        path(o, f"link_leg{k + 1}", (xl, edge_y + sg * JOINT), (xl, yl), P2, "path")
        pad(o, xl, yl, P1 + 2 * pd, P1 + 2 * pd, 0, "link")
        if found is None:
            continue
        tx = x_end - P1
        pad(o, tx, yl, P1 + 2 * pd, P1 + 2 * pd, 0, "link")
        tower_link(s, o, f"tower_link{k + 1}", tx, yl, found, upper=sg < 0)
    yard_link(s, o, max(s.foundations, key=lambda f: poly_center(f)[0]))


LINK_STEPS = 16   # why: link_line's fixed-point passes at most (each pass shortens the run, so it settles in a few)


def link_line(s, sg, edge_y, x_start):
    """The y a boulevard's link runs along on side sg (+1 north, -1 south) of the walk edge edge_y: link off it, or
    nearer where a tower's footprint on that side comes over the link's run (x_start to where the line meets the
    plaza's edge and a joint), so the link stands its half width, a walk and two joints off the footprint (the tower's
    walk between, each with a joint). The run's end moves with the line, so it is found to a fixed point."""
    R = D["plaza_r"] + JOINT
    gap = D["primary"] / 2 + D["walk"] + 2 * JOINT
    parts = [q for parts in s.foundation_parts for q in parts if (poly_center(q)[1] - s.cy) * sg > 0]
    far = edge_y + sg * D["link"]
    yl = far
    for _ in range(LINK_STEPS):
        run = (x_start, s.circle_x(yl, R))
        over = [b for b in (band_yrange(q, *run) for q in parts) if b is not None]
        near = far
        if over:
            near = min(far, min(b[0] for b in over) - gap) if sg > 0 else max(far, max(b[1] for b in over) + gap)
        if abs(near - yl) < BAND_EPS:
            return near
        yl = near
    print(f"WARN seoul_landscape: the boulevard's link on side {sg} didn't settle in {LINK_STEPS} passes (y {yl:.2f})")
    return yl


def yard_link(s, o, needle):
    """The path to the east tower's south walk at the x nearest the yard's middle where its pad lies on that walk
    (lower_spans): north from the yard's north edge where x lies along it, else (the walk east of it) east from its
    east edge along its north edge, then north, a pad at the corner; else a lost link (the road's last leg lies west).
    s.yard_link_x: where the service heads' paths meet it."""
    yx0, _, yx1, yy1 = s.yard
    P2, pd = D["path"], D["pad"]
    s.yard_link_x = (yx0 + yx1) / 2
    lane = [(a, b) for name, _, _, a, b, _ in o.paths if name.startswith(walk_prefix(s.foundations.index(needle)))]
    x = nearest_in(lower_spans(needle, lane, JOINT), s.yard_link_x, P2 / 2 + pd)
    if x is None or x < yx0 + P2 / 2:
        lose_link(s, YARD_LINK, f"no walk on the east tower's south side east of the yard's west edge x {yx0:.1f}")
        return
    s.yard_link_x = x
    if x <= yx1 - P2 / 2:
        tower_link(s, o, YARD_LINK, x, yy1 + JOINT, needle, upper=False)
        return
    yc = yy1 - P2 / 2
    path(o, YARD_LINK + "_east", (yx1 + JOINT, yc), (x + P2 / 2, yc), P2, "path")
    pad(o, x, yc, P2 + 2 * pd, P2 + 2 * pd, 0, YARD_LINK)
    tower_link(s, o, YARD_LINK, x, yc, needle, upper=False)


def axis_x(s, y0, y1):
    """Where a primary path north or south from the plaza between y0 and y1 runs: on the axis (the root's x), or, where
    a tower's footprint and its walk stand in the way, beside the walk with a joint, on the side away from the
    tower's centre."""
    half, clear = D["primary"] / 2, D["walk"] + 2 * JOINT
    x = s.cx
    for poly in s.foundations:
        span = band_overlap_xrange(poly, y0, y1)
        if span is None or not (span[0] - clear - half < x < span[1] + clear + half):
            continue
        x = span[1] + clear + half if poly_center(poly)[0] < s.cx else span[0] - clear - half
    return x


def plaza_reach(s, x):
    """How far north or south of the root a primary path along x starts: where both its edges are past the plaza's
    edge and a joint."""
    R = D["plaza_r"] + JOINT
    near = max(0.0, abs(x - s.cx) - D["primary"] / 2)
    return math.sqrt(max(0.0, R * R - near * near))


def north(s, o, yn):
    """The grounds north of the axis, as the south's: a primary path north from the plaza to a promenade at yn (the
    service road's walk mirrored about the axis, or further north to keep the setback off the north tower:
    Site.north_walk), running over Site.north_run from over the north tower's north side (Site.north_line) to over the
    east tower, with a path down to
    each tower's walk on that side. Junctions under dark-stone pads."""
    P1, pd = D["primary"], D["pad"]
    sky = s.foundations[s.tower_names.index(s.north_name)]
    needle = s.foundations[s.tower_names.index(s.east_name)]
    xw, xe = s.north_link_x, s.east_x
    xn = axis_x(s, s.cy, yn)
    path(o, "north", (xn, s.cy + plaza_reach(s, xn)), (xn, yn - P1 / 2), P1, "primary")
    path(o, "promenade", (s.north_run[0], yn), (s.north_run[1], yn), P1, "primary")
    for x in (xw, xn, xe):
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
    a path from its door, past its kerb: from a north or south door east or west to the yard's path to NEEDLE
    (s.yard_link_x), under a pad there; from an east or west door south or north along the kerb to the yard's edge,
    or to the ring plaza's edge where the plaza lies between (to_plaza). Each path is cut back clear of the other
    owners (clear_path). A head whose door is on the plaza opens onto it."""
    owners = [p for _, p in s.owners()]
    for head in s.heads:
        face, edge, g0, g1 = pavilion_over(s, o, head)
        if math.dist(head_door_point(head, 0), (s.cx, s.cy)) < D["plaza_r"]:
            continue
        name = f"{head['name']} path"
        out = 1 if face in ("N", "E") else -1
        off = edge + out * (D["frame"] + D["path"] / 2)
        if face in ("N", "S"):
            x = s.yard_link_x
            if clear_path(o, name, (g0, off), (x, off), owners) is not None:
                pad(o, x, off, D["path"] + 2 * D["pad"], D["path"] + 2 * D["pad"], 0, "head")
            continue
        _, yy0, _, yy1 = s.yard
        if g0 >= yy1:
            clear_path(o, name, (off, g1), to_plaza(s, (off, g1), (off, yy1 + JOINT)), owners)
        elif g1 <= yy0:
            clear_path(o, name, (off, g0), to_plaza(s, (off, g0), (off, yy0 - JOINT)), owners)
        else:
            print(f"WARN seoul_landscape: {name} isn't built: {head['name']}'s {face} door lies beside the yard "
                  f"(y {g0:.1f} to {g1:.1f}), not north or south of it")


def to_plaza(s, a, b):
    """b, or where a path D path wide from a toward b first meets the ring plaza (its edge and a joint): a head's path
    ends on the plaza's paving rather than crossing it and the drum."""
    ln = math.dist(a, b)
    u = ((b[0] - a[0]) / ln, (b[1] - a[1]) / ln)
    span = disc_span((s.cx, s.cy), D["plaza_r"] + JOINT, a, u, -D["path"] / 2, D["path"] / 2)
    if span is None or not 0.0 < span[0] < ln:
        return b
    return a[0] + u[0] * span[0], a[1] + u[1] * span[0]


def clear_path(o, name, a, b, owners):
    """A path D path wide from a to b, cut back clear of the other owners by a joint (clip_all, as walls_round's
    pieces): its rect, with a WARN where it was cut back; None, with a WARN, where nothing a path wide is left."""
    w, ln = D["path"], math.dist(a, b)
    yaw = math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
    r = clip_all(((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, ln / 2, w / 2, yaw), owners, JOINT)
    if r is None or r[3] < w / 2 - JOINT / 2:
        print(f"WARN seoul_landscape: {name} isn't built: another owner's outline lies across it")
        return None
    if r[2] < ln / 2 - JOINT / 2:
        print(f"WARN seoul_landscape: {name} is cut back {ln - 2 * r[2]:.2f} clear of another owner's outline")
    ux, uy = (b[0] - a[0]) / ln, (b[1] - a[1]) / ln
    return path(o, name, (r[0] - ux * r[2], r[1] - uy * r[2]), (r[0] + ux * r[2], r[1] + uy * r[2]), w, "path")


FACE_NORMAL = {"W": FACE_LEFT, "S": FACE_BACK, "E": FACE_RIGHT, "N": FACE_FRONT}   # a yaw-0 plate's face toward it


def walls_round(o, box, opening, sides, h, face, owners, meta, span=None):
    """The walls of a head between box (their outline) and opening, on sides (0 west, 1 south, 2 east, 3 north; west
    and east run the full depth, south and north between them), the one on `face` round a door on span (from, to)
    along the face when given, else centred on the opening (door_gap), with its header and a threshold; each piece cut clear of the other owners (a corner may meet a road).
    The walls and the threshold stand on the plate's top and close the street from below under them (Out.bases):
    returns the door (face, its wall's outer coordinate, the gap's ends)."""
    x0, y0, x1, y1 = box
    ox0, oy0, ox1, oy1 = opening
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
            put(b0, b1, ROAD_Z, h, base=True)
            continue
        g0, g1 = door_gap(opening, face, span)
        put(b0, g0, ROAD_Z, h, base=True)
        put(g1, b1, ROAD_Z, h, base=True)
        put(g0, g1, DOOR_H, h)
        put(g0, g1, ROAD_Z, 0, F_SLAB, SURF_PAVE, True)
        out = (face, a0 if face in ("W", "S") else a1, g0, g1)
    return out


def head_top(o, name, box, opening, door, h, sides, owners, meta):
    """A head's roof with brass lines along its south and north edges, its door (one bronze leaf hinged at the gap's
    low end, swinging out; any player opens it), the lit sign over the door (서비스 출입구 over SERVICE ENTRANCE: dark
    letters on glowing plates) and a glowing ceiling panel with its light over the opening. The roof overhangs the
    sides (0 west, 1 south, 2 east, 3 north) in `sides` by a wall's thickness and stops at the others. The roof and
    the sign's plates are cut clear of the other owners (owners) by a joint."""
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
        r = clip_all(r, owners, JOINT)
        if r is None:
            print(f"WARN seoul_landscape: {name}'s {text} sign isn't built: another owner's outline lies across it")
        else:
            plate = o.box(r, z - sh, z, F_GLOW, "Service", meta, flags=FLAG_S + FLAG_N)
            o.w.sign(plate, FACE_NORMAL[face], text, SIGN_FONT, F_INK)
        z -= sh + gap
    light = o.box(((ox0 + ox1) / 2, (oy0 + oy1) / 2, (ox1 - ox0) / 2, (oy1 - oy0) / 2, 0), h - st, h, F_GLOW,
                  "Service", meta, flags=FLAG_D + FLAG_N)
    o.w.light(light, PAVILION_LIGHT, "", 0, 0, 0, "")


def pavilion_over(s, o, head):
    """A service head: a dark-stone pavilion over s5's stair (s5 builds the stair in its opening), walls on the sides
    no other owner closes, its door on the face s5 gives (west when none), on s5's span when it gives one."""
    meta = house_meta(o, "service_head", head["name"])
    h = D["pavilion_h"]
    owners = [p for _, p in s.owners() if not in_poly(poly_center(p), box_poly(head["opening"]))]
    door = walls_round(o, head["box"], head["opening"], head["walls"], h, head["door"], owners, meta, head["span"])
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
    door's face out, so the way to it is paved at least a primary route wide; cut clear of the other owners. An east or
    west door whose way out faces the yard's path to NEEDLE (s.yard_link_x) beside its run gets a path on from its
    landing to it, under a pad there, as a service head's north or south door does."""
    meta = house_meta(o, "approach", "site")
    a = D["approach"]
    owners = [p for _, p in s.owners()]
    for box, name, face in s.doors:
        x, y = door_point(box, face, JOINT + a / 2)
        r = clip_all((x, y, a / 2, a / 2, 0), owners + s.long_blocks, JOINT)
        if r is None:
            raise ValueError(f"seoul_landscape: no room for a landing before {name}'s door")
        o.box(r, -D["tile_t"], L(L_PAD), F_DARK, "Kerbs", meta, surface=SURF_OVER, base=True)
        run = [(min(pa[1], pb[1]), max(pa[1], pb[1])) for n, _, _, pa, pb, _ in o.paths if n == YARD_LINK]
        link_x = getattr(s, "yard_link_x", None)
        if face not in ("E", "W") or link_x is None or not any(y0 <= r[1] <= y1 for y0, y1 in run):
            continue
        out = 1 if face == "E" else -1
        edge = r[0] + out * (r[2] + JOINT)   # the landing's outer edge and a joint
        if (link_x - edge) * out > D["path"] / 2:
            if clear_path(o, f"{name} path", (edge, r[1]), (link_x, r[1]), owners) is not None:
                pad(o, link_x, r[1], D["path"] + 2 * D["pad"], D["path"] + 2 * D["pad"], 0, "approach")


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
    return out + [ccw(p) for p in s.solid_parts + s.galleries]


def lawn_rows(s):
    """The lawn strips' y breaks: the lawn_strip grid from the site's south edge, and every axis-aligned keep-out's y
    edges (so the strips meet them flush), edges within BAND_EPS of each other one break (two keep-outs meeting flush,
    as a road's band ending short of a service head, give the same line up to rounding)."""
    y0, y1 = s.bounds[1], s.bounds[3]
    cuts = set()
    edges = [y for b in s.district_boxes + s.block_boxes for y in (b[1] - JOINT, b[3] + JOINT)]
    edges += [] if s.east is None else [s.east[1], s.east[3]]   # the ground's run east: its rows end flush with it
    for y in sorted(y for y in edges if y0 < y < y1):
        if not cuts or y - max(cuts) > BAND_EPS:
            cuts.add(y)
    grid = [y for y in frange(y0, y1, D["lawn_strip"]) if all(abs(y - c) >= D["min_piece"] for c in cuts)]
    ys = sorted(set(grid) | cuts | {y0, y1})
    return list(zip(ys, ys[1:]))


def lawn(s, o):
    """The grounds' lawn: east-west strips lawn_strip deep across the site, broken by the plaza, the yard, the service
    heads and every other owner's outline; and a polar ring of lawn past the plaza's edge under the strips' stepped
    ends. Tops lawn_drop under the paving (the paths and walks lie over it)."""
    meta = house_meta(o, "lawn", "grounds")
    x0 = s.bounds[0]
    z = -D["lawn_drop"]
    R = D["plaza_r"] + JOINT
    keep = lawn_keep_out(s)
    for ya, yb in lawn_rows(s):
        a_, b_ = ya, yb
        cuts = []
        for poly in keep:
            r = band_overlap_xrange(poly, a_, b_)
            if r is not None:
                cuts.append((r[0] - JOINT, r[1] + JOINT))
        dy = 0.0 if a_ <= s.cy <= b_ else min(abs(a_ - s.cy), abs(b_ - s.cy))
        if dy < R:
            hw = math.sqrt(R * R - dy * dy)
            cuts.append((s.cx - hw, s.cx + hw))
        for a, b in free_spans(x0, s.east_x1(a_, b_), cuts):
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
    x0, y0, x1, y1 = s.bounds[0], s.bounds[1], max(r[2] for r in s.areas()), s.bounds[3]
    clear, pitch = D["tree_clear"], D["tree_pitch"]
    hard = Index([r for r, fam in o.surfaces if fam != SURF_LAWN], 32)
    lawns = Index([r for r, fam in o.surfaces if fam == SURF_LAWN], 32)
    owners = [p for _, p in s.owners()] + [box_poly(s.yard)] + s.blocks

    def ok(p):
        if math.hypot(p[0] - s.cx, p[1] - s.cy) < D["plaza_r"] + clear:
            return False
        if not s.inside(p, clear):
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
    forecourt(s, o)
    exits(s, o)
    walks(s, o)
    face_kerbs(s, o)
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


def main():
    """The Site section and its checks, as seoul_plan.py runs them (Site is first in its SECTIONS, so it reads no
    other section's tables)."""
    objects, constants, _ = SP["load_archive"]()
    ctx = SP["Ctx"](objects, constants)
    site = SP["load_section"](dict(SP["SECTIONS"])[SP["SITE_KEY"]], print)
    ok = True
    for passed, msg in site["checks"](ctx, site["section"](ctx)):
        ok &= bool(passed)
        print(f"{'PASS' if passed else 'FAIL'} {msg}")
    print("ALL PASS" if ok else "FAILED")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
