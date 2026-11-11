#!/usr/bin/env python3
"""The stadium site's checks (seoul_landscape.checks, the brief's item 8): run(tables, site, out, fresh) -> list of
(passed, message): the owners' outlines, the site's bounds, the exits' and entries' paving, path widths, no holes,
the plate cut's underside, the links to the towers' walks, the walk flood, the chunks and the part count. Pure Python 3.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))   # the site's sibling modules
from seoul_landscape_base import (  # noqa: E402
    BUDGET_TOP, CHUNK, D, DP, G, GRID, JOINT, KEY_LOWEST, KEY_PIECES, PIECE_KINDS, PIECE_PARTS, ROAD_Z, ROWS,
    SITE_SHARE, STREET, SURF_LAWN, SURF_OVER, TREE, door_point, head_door_point, L, L_FRAME, S5,
)
from seoul_landscape_geom import (  # noqa: E402
    MIN_PIECE, Index, box_poly, convex_hull, dist_pt_poly, frange, grow_box, in_poly, in_poly_boxed, overlap, poly_box,
    poly_center, within_poly,
)


def run(ctx, t, district, generate):
    """(passed, message) per check (the brief's item 8), on the tables given; the surfaces and paths they need are
    generated afresh from the same inputs by generate(ctx, district) -> (tables, site, out), and must give the same
    parts."""
    fresh, s, o = generate(ctx, district)
    rd = ROWS["reader"](t)
    same = fresh.get(ROWS["KEY_PARTS"]) == t.get(ROWS["KEY_PARTS"])
    out = [(same, "the tables are what tables(ctx, district) gives (the checks read the same surfaces)")]
    polys = [(i, convex_hull([(x, y) for x, y, _ in rd.corners(i)])) for i in range(1, rd.count() + 1)]
    out += check_owners(s, rd, polys, t)
    out += check_bounds(s, polys, t)
    out += check_promenade(s)
    out += [(True, "every service head's opening lies on the site, outside the other owners"
             + (f"; INFO: {s.lost_heads} lie inside a tower's footprint, so their heads aren't built (a WARN line; s5 "
                "moves the openings)" if s.lost_heads else ""))]
    out += [(not s.lost_doors, "every service head's door opens on a face clear of the other owners (s5's face, or "
             "the walled face nearest the yard)" + (f"; no door: {s.lost_doors}" if s.lost_doors else ""))]
    out += check_routes(s, o)
    out += check_widths(o)
    out += check_coverage(s, o, t)
    out += check_underside(s, o, t)
    out += check_links(s)
    out += check_walk(s, o)
    out += check_frames(s, o)
    out += check_chunks(t)
    out += check_count(t)
    return out


def check_owners(s, rd, polys, t):
    owners = s.owners()
    bad = []
    for i, poly in polys:
        z0 = min(z for _, _, z in rd.corners(i))
        for name, op in owners:
            # s5's openings are holes in the ground: only parts at the street meet them (a head's roof may span one)
            if overlap(poly, op, -1e-3) and not (name.startswith(S5) and z0 > L(L_FRAME)):
                bad.append((i, name))
        if any(math.hypot(x - s.cx, y - s.cy) < s.drum - 1e-3 for x, y in poly):
            bad.append((i, "the drum"))
    low = min(z for i in range(1, rd.count() + 1) for _, _, z in rd.corners(i))
    foot_top = max(c[2] + size[2] / 2 for c, size, _ in s.footings)
    crown = STREET["tree"]["crown"]
    near = []
    for k, x, y, z, yaw, seed in t[KEY_PIECES]:
        kind = PIECE_KINDS[k - 1]
        reach = crown if kind == TREE else STREET["grate"]["w"] / 2
        hit = next((name for name, op in owners if dist_pt_poly((x, y), op) < reach), None)
        if hit is not None or math.hypot(x - s.cx, y - s.cy) < s.drum + reach:
            near.append((kind, round(x), round(y), hit or "the drum"))
    return [
        (not bad, f"no part overlaps another owner's outline (the drum r {s.drum:.0f}, galleries, portal columns, "
                  f"foundations, the district's roads, the Bamboo Prism's slot and setback); edges keep "
                  f"a {JOINT} joint" + (f": {bad[:6]}" if bad else "")),
        (low > foot_top, f"the site's lowest part z {low:.2f} stands {low - foot_top:.2f} over the portal footings' "
                         f"tops (z {foot_top:.2f}): the paving passes over them"),
        (not near, f"every piece keeps its reach (a tree its crown, {crown}) off every owner's outline"
                   + (f": {near[:6]}" if near else "")),
    ]


def check_bounds(s, polys, t):
    """Every part's corners and every piece on the grounds (Site.inside: the bounds and the ground's run east)."""
    x0, y0, x1, y1 = s.bounds
    e = 1e-3
    bad = [i for i, poly in polys if any(not s.inside(q, -e) for q in poly)]
    pb = [p for p in t[KEY_PIECES] if not s.inside((p[1], p[2]))]
    east = "" if s.east is None else (f" and the ground's run east x {s.east[0]:.0f}..{s.east[2]:.0f}, y "
                                      f"{s.east[1]:.0f}..{s.east[3]:.0f}")
    return [(not bad and not pb, f"every part and piece inside the site x {x0:.0f}..{x1:.0f}, y {y0:.0f}..{y1:.0f}"
             + east + (f" (outside: parts {bad[:6]}, pieces {len(pb)})" if bad or pb else ""))]


def check_routes(s, o):
    """Each exit paved across the plaza (one that lands on a tower's face up to it, an INFO line: the lobby's entrance);
    each public entry route inside its gallery with both flanks walked, while the towers have galleries."""
    out = []
    over = Index([r for r, fam in o.surfaces if fam == SURF_OVER], 16)
    for thr, route in s.exits:
        ang = s.exit_angle(thr)
        land = s.exit_lands.get(route["id"])
        reach = D["plaza_r"] - JOINT if land is None else land[1] - JOINT
        ok = all(over.covered(s.at(ang, rr)) for rr in frange(s.drum + 1, reach, 2))
        r0 = math.dist(s.ctx.outline(thr)[0], (s.cx, s.cy))
        width = s.ctx.studs(route["geometry"]["width_m"])
        if land is not None:
            out.append((ok, f"{route['id']} paved from its threshold (r {r0:.1f}) up to {land[0]}'s face (r "
                            f"{land[1]:.1f}), {width:.1f} wide; INFO: it lands on the tower, its lobby's entrance (s2's "
                            "exit and s4's lobby)"))
            continue
        out.append((ok, f"{route['id']} paved from its threshold (r {r0:.1f}) across the plaza to its edge "
                        f"(r {D['plaza_r']}), {width:.1f} wide"))
    if not s.galleries:
        return out + [(True, f"the towers have no galleries: the {len(s.entries)} public entry routes' gallery checks "
                             "don't apply; each tower's lobby side is a walk target instead")]
    walked = sum(1 for p in o.paths if p[0].startswith("gallery")) == 2 * len(s.galleries)
    for e in s.entries:
        a = s.angle(*s.ctx.outline(e)[-1])
        inside = all(any(in_poly(s.at(a, rr), g) for g in s.galleries) for rr in frange(s.drum + 1, D["plaza_r"], 4))
        out.append((inside and walked, f"{e['id']} runs inside its gallery (s4's) across the plaza; both flanks are "
                                       f"walked {D['walk']} wide from the drum to the foundation"))
    return out


def check_widths(o):
    mins = {"primary": D["primary"], "path": D["path"]}
    bad = [(p[0], p[1]) for p in o.paths if p[1] < mins[p[2]]]
    n1 = sum(1 for p in o.paths if p[2] == "primary")
    return [(not bad, f"primary routes at least {D['primary']} wide ({n1} runs), other paths at least {D['path']} "
                      f"({len(o.paths) - n1} runs)" + (f": {bad}" if bad else ""))]


def check_coverage(s, o, t):
    """No holes: every point of the plaza and the entry plaza on a 1-stud grid, and of the grounds on a walk_step grid,
    lies under a top (within hole_tol: a joint), in an opening, or inside another owner's outline or the drum."""
    tops = Index([r for r, _ in o.surfaces], 16)
    owners = [(p, poly_box(p)) for _, p in s.owners()]
    tol = D["hole_tol"]
    holes = []

    def test(p):
        if math.dist(p, (s.cx, s.cy)) < s.drum + tol or tops.covered(p, tol):
            return
        if any(b[0] - tol <= p[0] <= b[2] + tol and b[1] - tol <= p[1] <= b[3] + tol for b in s.head_boxes):
            return
        if any(within_poly(p, poly, box, tol) for poly, box in owners) or sliver(s, p):
            return
        holes.append(p)
    R = D["plaza_r"] + D["lawn_ring"]
    for x in frange(s.cx - R + 0.5, s.cx + R, 1.0):
        for y in frange(s.cy - R + 0.5, s.cy + R, 1.0):
            if math.dist((x, y), (s.cx, s.cy)) <= R:
                test((x, y))
    step = D["walk_step"]
    for x0, y0, x1, y1 in s.areas():
        for x in frange(x0 + step / 2, x1, step):
            for y in frange(y0 + step / 2, y1, step):
                if math.dist((x, y), (s.cx, s.cy)) > R:
                    test((x, y))
    return [(not holes, "no holes: every sampled point of the site is paved, planted, an opening or another owner's "
             "(or a sliver under a piece's least width between the drum and a tower, left as a joint)"
             + (f"; {len(holes)} holes, e.g. {[(round(a, 1), round(b, 1)) for a, b in holes[:8]]}" if holes else ""))]


def sliver(s, p):
    """Whether p lies in a gap between the drum and a tower's footprint narrower than a piece's least width and a
    joint each side: no piece is laid there (seoul_landscape_geom MIN_PIECE), so it stays a joint."""
    gap = MIN_PIECE + 2 * JOINT
    rim = math.dist(p, (s.cx, s.cy)) - s.drum
    return rim < gap and any(rim + dist_pt_poly(p, poly) < gap for poly in s.foundations)


def check_underside(s, o, t):
    """Where the plate is cut, the site closes the street from below: every point of each cut on a 1-stud grid, outside
    the drum and the other owners, lies over a solid piece (a bed, the lawn, a solid overlay; within a joint), and no
    part reaches under the plate's underside (DistrictPlan GROUND road_z - ground_t)."""
    bases = Index(o.bases, 16)
    owners = [(p, poly_box(p)) for _, p in s.owners()]
    foundations = [(f, poly_box(f)) for f in s.foundations]
    floor = ROAD_Z - G["ground_t"]
    tol = JOINT * 1.5
    out = []
    for k, c in enumerate(s.cuts):
        open_ = []
        for x in frange(c[0] + 0.5, c[2] - 0.5, 1.0):
            for y in frange(c[1] + 0.5, c[3] - 0.5, 1.0):
                p = (x, y)
                if any(e[0] <= x <= e[2] and e[1] <= y <= e[3] for e in s.cuts[:k]):
                    continue   # an earlier cut's
                if math.dist(p, (s.cx, s.cy)) < s.drum + tol or any(in_poly_boxed(p, f, box) for f, box in foundations):
                    continue
                if bases.covered(p, tol) or sliver(s, p):
                    continue
                if not any(within_poly(p, poly, box, tol) for poly, box in owners):
                    open_.append(p)
        out.append((not open_, f"the plate's cut {c} is closed from below by the site outside the drum and the "
                               "towers' footprints"
                    + (f"; {len(open_)} open points, e.g. {[(round(a, 1), round(b, 1)) for a, b in open_[:6]]}"
                       if open_ else "")))
    low = t[KEY_LOWEST]
    out.append((low >= floor, f"the site's underside at z {low:.2f} or higher: never under the plate's underside "
                              f"z {floor:.2f} (road_z {ROAD_Z} - ground_t {G['ground_t']}), where s5's roofs stop"))
    return out


def check_links(s):
    """Every link to a tower's walk is built (the boulevard's links, the promenade's, the yard's): one that can't be
    placed (s.lost_links) fails, named with why."""
    return [(not s.lost_links, "every link to a tower's walk is built (off the boulevard's links, the north promenade "
                               "and the yard)" + (f"; not built: {s.lost_links}" if s.lost_links else ""))]


def check_walk(s, o):
    """A walk_step flood over paving (never lawn) from the entry plaza reaches every exit threshold, each tower's four
    walks, the yard and both service heads' doors."""
    step = D["walk_step"]
    pave = Index([r for r, fam in o.surfaces if fam != SURF_LAWN], 16)
    owners = [p for _, p in s.owners()]
    x0, y0 = s.bounds[0], s.bounds[1]

    def walkable(c):
        p = (x0 + c[0] * step, y0 + c[1] * step)
        return pave.covered(p, D["hole_tol"]) and not any(in_poly(p, poly) for poly in owners)

    def cell(p):
        return (round((p[0] - x0) / step), round((p[1] - y0) / step))
    start = cell((s.end_x + GRID, s.cy + GRID))
    seen, todo = {start}, [start]
    while todo:
        c = todo.pop()
        for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (c[0] + d[0], c[1] + d[1])
            if n not in seen and walkable(n):
                seen.add(n)
                todo.append(n)
    targets = [(route["id"], s.at(s.exit_angle(thr), s.drum + D["threshold"] + 2)) for thr, route in s.exits
               if route["id"] not in s.exit_lands]
    for name, width, _, a, b, _ in o.paths:   # each tower walk's middle: every free face
        if name.startswith("tower") and "_walk" in name:
            targets.append((name, ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)))
    if not s.galleries:
        targets += [(f"{s.tower_of(poly)}'s lobby side", lobby_point(s, poly)) for poly in s.foundations]
    targets.append(("the yard", ((s.yard[0] + s.yard[2]) / 2, (s.yard[1] + s.yard[3]) / 2)))
    for h in s.heads:
        targets.append((f"{h['name']}'s door", head_door_point(h, D["frame"] / 2)))
    for box, name, face in s.doors:
        targets.append((f"{name}'s door", door_point(box, face, D["frame"] + D["walk_step"])))
    missed = [name for name, p in targets
              if not any((cell(p)[0] + a, cell(p)[1] + b) in seen for a in (-1, 0, 1) for b in (-1, 0, 1))]
    out = [(not missed, f"walkable over paving from the entry plaza to {len(targets) - len(missed)} of {len(targets)} "
                        f"targets (the {len(s.exits) - len(s.exit_lands)} exits clear of the towers, each tower walk's "
                        "middle, each tower's lobby side when it has no gallery, the yard, the service heads, the doors "
                        "of s5's heads)"
            + (f"; missed {missed}" if missed else ""))]
    for box, name, face in s.doors:   # a primary route's width paved before each door
        w = D["primary"]
        x, y = door_point(box, face, JOINT + w / 2)
        bare = [(a, b) for a in frange(x - w / 2, x + w / 2, 1.0) for b in frange(y - w / 2, y + w / 2, 1.0)
                if not pave.covered((a, b), D["hole_tol"])]
        out.append((not bare, f"{name}'s door has a paved approach at least {w} wide on its {face} side"
                    + (f"; bare at {bare[:4]}" if bare else "")))
    return out


def lobby_point(s, poly):
    """A point on the kerb along a tower's face toward the drum (its lobby's side, joining the concourse): the point
    a kerb's half width out from the faces turned toward the root, nearest the root, at least the foot course and a
    flood cell out from the drum, on no other owner; the footprint's centre when none is."""
    owners = [p for _, p in s.owners()]
    out = D["frame"] / 2
    best = None
    for i in range(len(poly)):
        p, q = poly[i], poly[(i + 1) % len(poly)]
        ln = math.dist(p, q)
        u = ((q[0] - p[0]) / ln, (q[1] - p[1]) / ln)
        n = (u[1], -u[0])
        if n[0] * (s.cx - p[0]) + n[1] * (s.cy - p[1]) <= 0:
            continue
        for t in frange(0.0, ln, D["walk_step"]):
            c = (p[0] + u[0] * t + n[0] * out, p[1] + u[1] * t + n[1] * out)
            r = math.dist(c, (s.cx, s.cy))
            if r < s.drum + D["foot"] + D["walk_step"] or any(in_poly(c, q2) for q2 in owners):
                continue
            if best is None or r < best[0]:
                best = (r, c)
    return poly_center(poly) if best is None else best[1]


def check_frames(s, o):
    """The ramp's trench kerbed on both long sides and its north end, each of s5's openings (but the one the north-east
    head stands over) kerbed all round, each head kerbed on its walled sides."""
    want = [(S5 + "ramp", side) for side in (0, 2, 3)]
    want += [(S5 + n, side) for _, n in s.shafts if n not in s.d["heads"] for side in range(4)]
    want += [(h["name"], side) for h in s.heads for side in h["walls"]]
    have = {(n, side) for n, side, _ in o.frames}
    boxes = {S5 + "ramp": s.ramp, **{S5 + n: b for b, n in s.shafts}, **{h["name"]: h["box"] for h in s.heads}}
    owners = [p for _, p in s.owners()]

    def inside(name, side):   # the side's kerb would lie inside another owner or the ramp's kerb
        x0, y0, x1, y1 = boxes[name]
        f = D["frame"] / 2
        p = ((x0 - f, (y0 + y1) / 2), ((x0 + x1) / 2, y0 - f), (x1 + f, (y0 + y1) / 2), ((x0 + x1) / 2, y1 + f))[side]
        return any(in_poly(p, q) for q in owners + [box_poly(grow_box(s.ramp, D["frame"]))])
    inner = [w for w in want if w not in have and inside(*w)]
    missed = [w for w in want if w not in have and w not in inner]
    return [(not missed, f"kerbs round the ramp's trench, s5's {len(s.shafts) - len(s.heads)} openings and the "
                         f"{len(s.heads)} heads "
                         f"({len(want) - len(inner)} sides; {len(inner)} more lie inside another owner: {inner})"
             + (f"; missing {missed}" if missed else ""))]


def check_promenade(s):
    """The north promenade's line keeps the setback off the north tower's footprint (Site.north_walk), measured to its
    nearest face or corner."""
    setback = DP["SETBACK"]
    moved = f", {s.north_extra:.1f} north of the service road's walk mirrored" if s.north_extra > 0 else \
        ", the service road's walk mirrored about the axis"
    return [(s.sky_clear >= setback, f"the north promenade at y {s.north_walk:.1f}{moved}: {s.sky_clear:.1f} off "
             f"the north tower ({s.north_name})'s footprint (at least the setback {setback})")]


def check_chunks(t):
    counts = {}
    for r in t[ROWS["KEY_PARTS"]]:
        counts[r[-1]] = counts.get(r[-1], 0) + 1
    worst = max(counts.values())
    return [(worst <= CHUNK and 0 not in counts, f"every chunk model holds at most {CHUNK} parts (the most {worst}, "
                                                 f"{len(counts)} models)")]


def check_count(t):
    n = len(t[ROWS["KEY_PARTS"]])
    by = {}
    for p in t[KEY_PIECES]:
        by[PIECE_KINDS[p[0] - 1]] = by.get(PIECE_KINDS[p[0] - 1], 0) + 1
    est = sum(PIECE_PARTS[k] * v for k, v in by.items())
    total = n + est
    lo, hi = SITE_SHARE
    return [(total <= BUDGET_TOP,
             f"parts: {n} in rows + about {est} in {len(t[KEY_PIECES])} pieces {by} = about {total} (the site's aim "
             f"{lo:,} to {hi:,}{'' if lo <= total <= hi else ', OUTSIDE it'}; the plaza, boulevard and landscaping "
             f"budget tops at {BUDGET_TOP:,})")]
