"""Seoul 2100 (brief 42), s5's Below section: the layout's checks (seoul_below.py is the entry).

`layout_checks(ctx, T)` returns (passed, message) pairs over the Layout and the Below table T: clear heights, widths,
stairs, the ramp and the service road, the yard stair, space overlaps, the other sections' solids, the disc's slab, heads, doors, the
perimeter footing, the lifts, and the walk check (`walk(L, level)`: every arrival reaches every target on a level's
point grid, README section 4).
"""
import math
import re
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))   # the sibling seoul_below_* modules
from seoul_below_base import (  # noqa: E402
    AISLE, CHOICES, DOOR_H, ENTRANCE_COLUMN, FINISH_T, FLOOR_TOP, GRID, HEAD_MARGIN, HEADS_ERROR, LIFTS, LIFT_IDS,
    LIFT_VALUES, PARTS_RANGE, PRIMARY, RAMP_SLOPE, RAMP_W, ROAD_MEET_TOL, S1_ROUTE, SERVICE_SHAFT, SETBACK,
    SITE_HEAD_MARGIN, SLAB_T,
    STAIR_RISER, STAIR_T, STAIR_TREAD, TRUCK_CLEAR,
    add, angle_gap, box_poly, cpoly, dirv, grow, heading, inside_convex, project, rect_poly, rpoly, sat_depth,
)
from seoul_below_routes import (  # noqa: E402
    spiral_fails,
)
from seoul_below_layout import (  # noqa: E402
    Exporter, layout, spaces,
)
from seoul_below_yard import yard_checks  # noqa: E402

from seoul_below_clear import exit_bands, exit_gap, gap, inside, overlap, point_in  # noqa: E402

SAMPLE = 1.0           # why: a stud's grid finds any part of an element in a raft outside its slot
STREET_TOL = 0.01      # why: a street landing's floor and its surroundings' surface agree to a hundredth of a stud
HEAD_TOL = 1e-3        # why: my heads meet the tower interiors' rects to well under a joint (rows round to 3 places)

# ---------------------------------------------------------------------------------------------------- the walk check
def _raster(polys, x0, y0, nx, ny):
    """A boolean grid (rows y, columns x) of the points GRID apart from (x0, y0) inside any of the convex polygons."""
    m = np.zeros((ny, nx), dtype=bool)
    for poly in polys:
        xs, ys = [q[0] for q in poly], [q[1] for q in poly]
        i0, i1 = max(0, int((min(xs) - x0) / GRID) - 1), min(nx, int((max(xs) - x0) / GRID) + 2)
        j0, j1 = max(0, int((min(ys) - y0) / GRID) - 1), min(ny, int((max(ys) - y0) / GRID) + 2)
        if i0 >= i1 or j0 >= j1:
            continue
        gx = x0 + GRID * np.arange(i0, i1)[None, :]
        gy = y0 + GRID * np.arange(j0, j1)[:, None]
        inside = np.ones((j1 - j0, i1 - i0), dtype=bool)
        n = len(poly)
        area = sum(poly[k][0] * poly[(k + 1) % n][1] - poly[(k + 1) % n][0] * poly[k][1] for k in range(n))
        sgn = 1 if area > 0 else -1
        for k in range(n):
            a, b = poly[k], poly[(k + 1) % n]
            inside &= sgn * ((b[0] - a[0]) * (gy - a[1]) - (b[1] - a[1]) * (gx - a[0])) >= -1e-9
        m[j0:j1, i0:i1] |= inside
    return m


def _shift(m, dy, dx):
    out = np.zeros_like(m)
    ny, nx = m.shape
    out[max(0, dy):ny + min(0, dy), max(0, dx):nx + min(0, dx)] = m[max(0, -dy):ny - max(0, dy), max(0, -dx):nx - max(0, dx)]
    return out


def _dilate(blocked, r):
    """Points closer than r to a blocked point (a disc, built as row runs)."""
    R = int(math.ceil(r / GRID))
    rows = [blocked]
    for w in range(1, R + 1):
        rows.append(rows[-1] | _shift(blocked, 0, w) | _shift(blocked, 0, -w))
    out = np.zeros_like(blocked)
    for dy in range(-R, R + 1):
        w2 = (r / GRID) ** 2 - dy * dy
        if w2 <= 0:
            continue
        w = int(math.ceil(math.sqrt(w2)) - 1)
        out |= _shift(rows[min(w, R)], dy, 0)
    return out


def _label(m):
    """Connected components (8-neighbour) of a boolean grid by row runs and a union-find."""
    parent = []

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    lab = np.zeros(m.shape, dtype=np.int32)
    prev = []
    for j in range(m.shape[0]):
        row = m[j]
        d = np.diff(np.concatenate(([0], row.astype(np.int8), [0])))
        starts, ends = np.flatnonzero(d == 1), np.flatnonzero(d == -1)
        cur = []
        k = 0
        for a, b in zip(starts, ends):
            idx = len(parent)
            parent.append(idx)
            while k < len(prev) and prev[k][1] < a:
                k += 1
            q = k
            while q < len(prev) and prev[q][0] <= b:
                pa, pb = find(prev[q][2]), find(idx)
                if pa != pb:
                    parent[pb] = pa
                q += 1
            cur.append((a, b, idx))
            lab[j, a:b] = idx + 1
        prev = cur
    if not parent:
        return lab
    roots = np.array([find(i) for i in range(len(parent))], dtype=np.int32)
    flat = lab.ravel()
    nz = flat > 0
    flat[nz] = roots[flat[nz] - 1] + 1
    return lab


def walk(L, level):
    """Flood the level's floor on a GRID point grid: walkable at a class's width where every point is at least half
    that width from anything not floor (walls, earth, obstacles); arrivals reach every target at its class.
    Returns (results [(passed, message)], masks for the render)."""
    floors, cls = [], {}
    for r in L.rooms:
        if r["level"] == level and r["name"] not in L.walk_skip:
            floors.append(rpoly(r))
    for c in L.corridors:
        if c["level"] == level:
            floors.append(cpoly(c))
    for poly, lv, a, b, k in L.patches:
        if lv == level:
            floors.append(poly)
    for name, poly, lv, k in L.floors:
        if lv == level:
            floors.append(poly)
    obst = [poly for name, poly, lv in L.obstacles if lv == level]
    pts = [q for poly in floors for q in poly]
    x0, y0 = min(q[0] for q in pts) - 8, min(q[1] for q in pts) - 8
    nx = int((max(q[0] for q in pts) + 8 - x0) / GRID) + 1
    ny = int((max(q[1] for q in pts) + 8 - y0) / GRID) + 1
    free = _raster(floors, x0, y0, nx, ny) & ~_raster(obst, x0, y0, nx, ny)
    blocked = ~free
    out, masks = [], dict(origin=(x0, y0), free=free)
    for cname, width in (("aisle", AISLE), ("primary", PRIMARY)):
        ok = free & ~_dilate(blocked, width / 2)
        lab = _label(ok)
        masks[cname] = ok

        def cell(p):
            i, j = int(round((p[0] - x0) / GRID)), int(round((p[1] - y0) / GRID))
            best = 0
            for dj in (-1, 0, 1):
                for di in (-1, 0, 1):
                    if 0 <= j + dj < ny and 0 <= i + di < nx and lab[j + dj, i + di]:
                        best = lab[j + dj, i + di]
            return best

        arr = [a for a in L.arrivals if a[2] == level and (cname == "aisle" or a[3] == "primary")]
        seeds = {cell(a[1]) for a in arr} - {0}
        lost_arr = [a[0] for a in arr if cell(a[1]) == 0]
        tg = [t for t in L.targets if t[2] == level and (cname == "aisle" or t[3] == "primary")]
        if cname == "aisle":
            tg = [t for t in L.targets if t[2] == level]
        missed = [t[0] for t in tg if cell(t[1]) not in seeds]
        out.append((not missed and not lost_arr,
                    f"walk {level} at {width:g} ({cname}): {len(arr)} arrivals reach {len(tg) - len(missed)} of "
                    f"{len(tg)} targets" + (f"; unreached {missed[:6]}" if missed else "") +
                    (f"; arrivals off the walkable floor {lost_arr}" if lost_arr else "")))
    return out, masks


def joined_pairs(L):
    pairs = {frozenset((a, b)) for _, _, a, b, _ in L.patches}
    pairs |= {frozenset((r["name"], r["on"])) for r in L.rooms if "on" in r and "v-" in r["omit"]}
    by_prefix = {}
    for c in L.corridors:
        if c["kind"] in ("arc", "branch"):
            by_prefix.setdefault(c["name"].rsplit(" ", 2)[0], []).append(c["name"])
    for names in by_prefix.values():
        for a, b in zip(names, names[1:]):
            pairs.add(frozenset((a, b)))
    for lf in L.lifts:
        for key, z, lobby, head, staff in lf["stops"]:
            if lobby:
                pairs.add(frozenset((lf["id"], lobby)))
    if L.dock is not None:
        pairs.add(frozenset((LIFT_IDS["goods"], L.dock["hall"]["name"])))
    for st in L.stairs:
        for a in st.get("arc", [])[:1]:
            pairs.add(frozenset((st["name"], a)))
    return pairs


def check_overlaps(L):
    """No two of my spaces overlap, a space's clear never reaching into another's walls, unless they are joined."""
    sp = spaces(L)
    pairs = joined_pairs(L)
    bad = []
    for i, (na, pa, ta, za0, za1, la) in enumerate(sp):
        for nb, pb, tb, zb0, zb1, lb in sp[i + 1:]:
            if za1 <= zb0 + 1e-6 or zb1 <= za0 + 1e-6 or frozenset((na, nb)) in pairs:
                continue
            d = max(sat_depth(pa, grow(pb, tb - 1e-3)), sat_depth(grow(pa, ta - 1e-3), pb))
            if d > 1e-3:
                bad.append(f"{na} / {nb} ({d:.2f})")
    return (not bad, f"no overlaps among {len(sp)} spaces (clear against walls; {len(pairs)} declared joins)"
            + (f": {len(bad)} overlap, {bad[:8]}" if bad else ""))


def check_others(L):
    """My spaces and structure (with their walls and slabs) against every other section's solid: s3's pads (a riser
    well only in its own pad's notch) and rig footings, s4's tower rafts (each tower's footprint over the raft's
    depth; inside the tower's raft slot mine fill it); the perimeter footing's segments."""
    O = L.O
    sol = [(f"pad {p['id']}", box_poly(p), p["z0"], p["z1"]) for p in O["pads"]]
    sol += [(f"footing {p['id']}", box_poly(p), p["z0"], p["z1"]) for p in O["footings"]]
    sol += [(f"raft {key}", tw["poly"], *O["raft_z"]) for key, tw in O["towers"].items()]
    slots = {f"raft {key}": [grow(q, 1e-3) for q in sl["polys"]] for key, sl in getattr(L, "slots", {}).items()}
    mine = [(n, grow(pl, t), z0, z1) for n, pl, t, z0, z1, lv in spaces(L)]
    mine += [(n, pl, z0, z1) for n, pl, z0, z1, k in L.solids if k in ("ramp", "shaft", "stair", "spiral")]
    mine += [(c["name"], rect_poly(c["c"], 0, c["w"], c["w"]), c["z0"], c["z1"]) for c in L.columns]
    bad = []
    for n, pl, z0, z1 in mine:
        for m, q, w0, w1 in sol:
            if z1 <= w0 + 1e-6 or w1 <= z0 + 1e-6:
                continue
            if n.startswith("Riser well T0") and m.startswith("pad ") and \
                    L.risers[int(n[-1]) - 1]["pad"]["id"] == m[4:]:
                continue
            if m in slots and any(all(inside_convex(q, r) for q in pl) for r in slots[m]):
                continue
            if m.startswith("raft "):          # a footprint may be concave: the general test
                if overlap(pl, q) and _outside_slot(pl, q, slots.get(m)):
                    bad.append(f"{n} / {m}")
                continue
            d = sat_depth(pl, q)
            if d > 1e-3:
                bad.append(f"{n} / {m} ({d:.2f})")
    f = L.O["perim"]
    for sg in L.footing:
        for n, pl, z0, z1 in mine:
            if z1 > f["z0"] and z0 < f["z1"] and sat_depth(sg["poly"], pl) > 1e-3:
                bad.append(f"{n} / perimeter footing at {sg['a0']:.1f} deg")
    return (not bad, f"{len(mine)} of my elements clear of {len(sol)} other sections' solids and the perimeter "
            f"footing's {len(L.footing)} segments" + (f": {len(bad)} hit, {bad[:8]}" if bad else ""))


def _outside_slot(pl, raft, slot):
    """Whether any of convex pl's area inside the raft's footprint lies outside the raft's slot (its rects; None: no
    slot), by a SAMPLE grid over pl shrunk by a hair (the slot's edge and the footprint's may meet pl's walls
    exactly)."""
    if slot is None:
        return True
    inner = grow(pl, -SAMPLE / 2)
    xs, ys = [q[0] for q in inner], [q[1] for q in inner]
    for i in range(int((max(xs) - min(xs)) / SAMPLE) + 1):
        for j in range(int((max(ys) - min(ys)) / SAMPLE) + 1):
            p = (min(xs) + i * SAMPLE, min(ys) + j * SAMPLE)
            if inside_convex(p, inner) and point_in(raft, p) and not any(inside_convex(p, r) for r in slot):
                return True
    return False


def check_rising(L):
    """Inside the stadium disc nothing of mine rises past s2's slab underside except inside a head s2 cuts."""
    O = L.O
    heads = [grow(h["poly"], L.RWT + 1e-3) for h in L.heads if h["owner"] == "s2"]
    pit = grow(L.pit["outer"], 1e-3)
    bad = []
    for n, pl, z0, z1, k in L.solids:
        if z1 <= O["slab_under"] + 1e-6 or max(math.hypot(*q) for q in pl) > O["disc_r"]:
            continue
        if not (all(inside_convex(q, pit) for q in pl) or any(all(inside_convex(q, h) for q in pl) for h in heads)):
            bad.append(n)
    return (not bad, "inside the disc only the pit and s2's heads rise past its slab underside "
            f"(z {O['slab_under']:.2f})" + (f": {bad}" if bad else ""))


def check_stairs(L):
    out = []
    H = L.H
    for st in L.stairs:
        why = []
        for f in st["flights"]:
            r = (f["z1"] - f["z0"]) / f["risers"]
            run = math.dist(f["a"], f["b"])
            if r > STAIR_RISER + 1e-6:
                why.append(f"riser {r:.3f}")
            if abs(run - (f["risers"] - 1) * STAIR_TREAD) > 1e-6:
                why.append(f"run {run:.2f} for {f['risers']} risers")
        heads = [h["poly"] for h in L.heads if h["name"].startswith(st["name"]) or h["name"] == st["name"]]
        ceiling = H["RoofUnder"] if st["level"] != "L2-L1" else H["L1Ceiling"] + FINISH_T
        if st["kind"] == "switchback":
            for f in st["flights"]:
                d = dirv(heading(f["a"], f["b"]))
                for k in range(f["risers"]):
                    q = add(f["a"], d, k * STAIR_TREAD)
                    z = f["z0"] + (k + 1) * (f["z1"] - f["z0"]) / f["risers"]
                    if not any(inside_convex(q, h) for h in heads) and ceiling - z < DOOR_H - 1e-6:
                        why.append(f"headroom {ceiling - z:.2f} at riser {k + 1} outside the head")
        if st["kind"] == "spiral":
            why += spiral_fails(L, L.spiral["pieces"], L.spiral["riser"])
            turn = sum(f["risers"] for f in st["flights"][:4]) * L.spiral["riser"]
            if turn < DOOR_H + STAIR_T:
                why.append(f"a turn rises {turn:.2f}")
        cls = PRIMARY if st["cls"] == "primary" else AISLE
        if st["width"] < cls - 1e-6:
            why.append(f"width {st['width']:.2f} under {cls:g}")
        n = sum(f["risers"] for f in st["flights"])
        out.append((not why, f"stair {st['name']} ({st['kind']}, {st['cls']}): {n} risers of "
                    f"{(st['flights'][-1]['z1'] - st['flights'][0]['z0']) / n:.3f}, treads {STAIR_TREAD:g}, clear "
                    f"{st['width']:.2f}" + (f": {why[:4]}" if why else "")))
    return out


def check_heads(L):
    """Each head inside its owner's limit: the stage's within s2's radius, a tower lobby's (s4's) inside its tower's
    footprint and its raft slot, a plaza's (s1's) on the plaza and the SETBACK off every tower's footprint, a
    concourse stair's inside the band's outer face (its inner face's dip reported)."""
    O = L.O
    out = []
    for h in L.heads:
        lim = h.get("limit", "")
        rs = [math.hypot(*q) for q in h["poly"]]
        if lim == "stage":
            ok = max(math.dist(L.pit["c"], q) for q in h["poly"]) <= O["head_r"] + 1e-6
            msg = f"r to {max(math.dist(L.pit['c'], q) for q in h['poly']):.2f} (limit {O['head_r']:.2f})"
        elif lim.startswith("lobby"):
            key = lim[-1]
            tw, slot = O["towers"][key], getattr(L, "slots", {}).get(key)
            ok = slot is not None and inside(h["poly"], tw["poly"]) and _in_slot(h["poly"], slot)
            msg = f"inside {tw['name']}'s footprint and its raft slot"
        elif lim == "plaza":
            gaps = [gap(h["poly"], tw["poly"]) for tw in O["towers"].values()]
            ok = all(math.hypot(*q) >= O["plaza_r"] - 1e-6 for q in h["poly"]) and min(gaps) >= SETBACK - 1e-6
            msg = f"on the plaza (r {min(rs):.1f} from {O['plaza_r']:.1f}), {min(gaps):.1f} off the towers' " \
                  f"footprints (SETBACK {SETBACK:g})"
        elif lim == "band":
            ok = max(rs) <= O["band"][1] + 1e-6
            arc = abs(angle_gap(heading((0, 0), h["poly"][0]), heading((0, 0), h["poly"][1])))
            ok = ok and arc <= O["arc_max"] + 1e-6
            msg = f"r {min(rs):.2f}..{max(rs):.2f} (band {O['band'][0]:.2f}..{O['band'][1]:.2f}; the inner face's " \
                  f"middle dips to the chord), {arc:.1f} deg of arc"
        else:
            ok, msg = True, f"r {min(rs):.1f}..{max(rs):.1f}"
        out.append((ok, f"head {h['name']} ({h['owner']}): {msg}"))
    return out


def check_heads_off_exits(L):
    """Every head of mine in the district's plate (s1's) with my walls round it, and s1's pavilion round that
    (SITE_HEAD_MARGIN), clear of every public exit's paved band (the route's width and s1's brass edges, out to s1's
    plaza edge)."""
    bands = exit_bands(L)
    out = []
    for h in L.heads:
        if h["owner"] != "s1":
            continue
        walled = h["poly"] if h.get("walls_in") else grow(h["poly"], L.RWT)   # plate_openings' rect: my walls in
        g, rid = exit_gap(bands, walled)
        out.append((g >= SITE_HEAD_MARGIN - 1e-6, f"head {h['name']} {g:.1f} off the nearest exit band ({rid}; s1's "
                    f"pavilion margin {SITE_HEAD_MARGIN:g}, {len(bands)} exits)"))
    return out


def check_pit_stop(L):
    """The pit's staff teleport on the open floor: inside the wall and an aisle clear of the spiral (its core inside)."""
    p, s = L.pit_stop, L.spiral
    gap = math.hypot(max(abs(p[0] - s["sc"][0]) - s["H"], 0.0), max(abs(p[1] - s["sc"][1]) - s["H"], 0.0))
    wall = min(math.dist(L.pit["c"], q) for q in L.pit["inner"]) - math.dist(L.pit["c"], p)
    return (gap >= AISLE and wall >= AISLE - 1e-6, f"the pit's staff teleport {gap:.2f} from the spiral's square and "
            f"{wall:.2f} from the wall (at least {AISLE:g})")


def check_doors(L):
    """Every door or opening joins two spaces of the network (no door into the earth)."""
    names = {n for n, *_ in spaces(L)} | set(LIFT_IDS.values())
    polys = {n: pl for n, pl, *_ in spaces(L)}
    bad = []
    for poly, lv, a, b, k in L.patches:
        for n in (a, b):
            if n not in names:
                bad.append(f"{a}/{b}: {n} is no space")
            elif sat_depth(poly, polys[n]) <= 0:
                bad.append(f"{a}/{b}: its floor doesn't reach {n}")
    for c in L.corridors:
        for o in c["openings"]:
            if o["to"] not in names:
                bad.append(f"{c['name']} opening to {o['to']}")
    for r in L.rooms:
        if not r["doors"]:
            bad.append(f"{r['name']} has no door")
    return (not bad, f"{len(L.patches)} doors and openings each join two spaces" + (f": {bad[:6]}" if bad else ""))


def check_footing(L):
    f = L.O["perim"]
    cols = [c for c in L.O["columns"] if c["id"] != ENTRANCE_COLUMN]
    off = []
    for c in cols:
        a = heading((0, 0), c["c"])
        on = any(angle_gap(a, sg["a0"]) >= -1e-6 and angle_gap(sg["a1"], a) >= -1e-6 for sg in L.footing)
        if not on:
            off.append(c["id"])
    names = sorted({b[2] for b in L.footing_breaks})
    return [(not off, f"perimeter footing r {f['r0']:.2f}..{f['r1']:.2f}: {len(L.footing)} segments, "
             f"{len(L.footing_breaks)} breaks ({names}), {len(L.lintels)} lintels and beams; every perimeter "
             f"column ({len(cols)}) stands on a segment" + (f"; off: {off}" if off else ""))]


def check_ramp(L):
    out = []
    if L.dock is None:
        return out
    rp = L.dock["ramp"]
    slope = (rp["z_top"] - rp["z_bottom"]) / math.dist(rp["a"], rp["b"])
    out.append((slope <= RAMP_SLOPE + 1e-9, f"ramp slope 1:{1 / slope:.2f} (at most 1:{1 / RAMP_SLOPE:g}), "
                f"{math.dist(rp['a'], rp['b']):.1f} long, {rp['width']:g} wide, z {rp['z_bottom']:.2f} to "
                f"{rp['z_top']:.2f}"))
    E = Exporter(L.ctx)
    head, foot = E.p(rp["a"]), E.p(rp["b"])
    a, b, width, src = service_road_leg(L.ctx, head)
    on_axis = abs(a[0] - head[0]) <= ROAD_MEET_TOL and abs(b[0] - head[0]) <= ROAD_MEET_TOL
    north = b[1] > a[1] and (foot[1] - head[1]) * (b[1] - a[1]) > 0
    meets = abs(b[1] - head[1]) <= ROAD_MEET_TOL
    out.append((on_axis and north and meets, f"the service road's last leg ({src}: x {a[0]:g}, y {a[1]:g} to {b[1]:g}) "
                f"runs on the ramp's axis (x {head[0]:.1f}) into its head (y {head[1]:.1f}), trucks driving straight "
                "down"))
    out.append((rp["width"] >= width - 1e-6, f"the ramp's width {rp['width']:g} (its retaining walls inside it) takes "
                f"the road's carriageway {width:g}"))
    hall = L.dock["hall"]
    clear = L.H["RoofTop"] - SLAB_T - FINISH_T - hall["floor"]
    out.append((clear >= TRUCK_CLEAR, f"dock hall clear {clear:.2f} over the apron (a truck {TRUCK_CLEAR:g})"))
    return out


def service_road_leg(ctx, head):
    """The service road's last leg (a, b, carriageway width, source): s1's Site table when it has run, else
    DistrictPlan's last Hanmadang-gil street, else s1's stated route (S1_ROUTE) with the ramp's x and head y."""
    road = ((ctx.tables.get("Site") or {}).get("District") or {}).get("ServiceRoad")
    if road:
        a, b = road["legs"][-2], road["legs"][-1]
        return (a["x"], a["y"]), (b["x"], b["y"]), 2 * road["half"], "Site"
    text = (HERE / "DistrictPlan.luau").read_text()
    blocks = re.findall(r'\{\s*id = "(\w+)",\s*name = "Hanmadang-gil",(.*?)\n\t\t\},', text, re.S)
    if blocks:
        body = blocks[-1][1]
        num = r"(-?[\d.]+)"
        c = float(re.search(r"c = " + num, body).group(1))
        span = [float(v) for v in re.search(r"span = \{ " + num + ", " + num, body).groups()]
        rect = [float(v) for v in re.search(r"rect = \{ " + ", ".join([num] * 4), body).groups()]
        return (c, span[0]), (c, span[1]), rect[2] - rect[0], "DistrictPlan"
    pts = [(head[0] if x is None else x, head[1] if y is None else y) for x, y in S1_ROUTE]
    return pts[-2], pts[-1], RAMP_W, "s1's stated route"


def check_lifts(L, table):
    out = []
    val = LIFT_VALUES
    for rec in table["Lifts"]:
        try:
            LIFTS["check"](rec, val)
            ok, why = True, ""
        except ValueError as e:
            ok, why = False, str(e)
        out.append((ok and rec["door_yaw"] in (0, 180, -180), f"lift {rec['id']}: door yaw {rec['door_yaw']:g}, "
                    f"stops {[(s['key'], round(s['z'], 2)) for s in rec['stops']]}" + (f": {why}" if why else "")))
    return out


def _in_slot(poly, slot):
    """Whether poly lies inside one of the slot's rects."""
    return any(all(inside_convex(q, grow(r, 1e-3)) for q in poly) for r in slot["polys"])


def check_slots(L):
    """Each tower's raft slot: present, clear of s3's megacolumn foot zones and rig footings and of s2's free
    perimeter columns, and holding its stair, lift, lobby and passage."""
    O = L.O
    out = []
    keep = [(n, p) for n, p in O["foot_zones"]] + [(f"footing {f['id']}", box_poly(f)) for f in O["footings"]]
    keep += [(c["id"], box_poly(c)) for c in O["free_columns"]]
    for key, tw in O["towers"].items():
        sl = getattr(L, "slots", {}).get(key)
        if sl is None:
            out.append((False, f"raft slot {key} ({tw['name']}): none"))
            continue
        hits = sorted({n for n, p in keep for r in sl["polys"] if sat_depth(r, p) > 1e-3})
        mine = [n for n, pl, *_ in spaces(L) if n.endswith(f" {key}") and
                (n.startswith(("Lobby stair", "Service lift")) or n == f"ServiceLift{key}")]
        out_of = [n for n, pl, *_ in spaces(L) if n in mine and not _in_slot(pl, sl)]
        ss = [project(q, L.gallery[key]["o"], L.gallery[key]["yaw"]) for r in sl["polys"] for q in r]
        out.append((not hits and not out_of and bool(mine), f"raft slot {key} ({tw['name']}): {len(sl['polys'])} "
                    f"rects, s {min(q[0] for q in ss):.1f}"
                    f"..{max(q[0] for q in ss):.1f} along its axis, t {min(q[1] for q in ss):.1f}.."
                    f"{max(q[1] for q in ss):.1f}, z {sl['z0']:.2f}..{sl['z1']:.2f}; holds {sorted(mine)}"
                    + (f"; meets {hits}" if hits else "") + (f"; outside it {out_of}" if out_of else "")
                    + ("" if O["foot_margin_found"] else "; NOTE s3's BASE_PLATE_MARGIN not found: foot zones are the "
                       "bare megacolumns")))
    return out


def check_lobby_heads(L):
    """Each tower's lobby stair and service lift under the tower interiors' heads: my stair's opening their cut's
    clear opening, my shaft and landing their shaft and landing, and its raft slot holding each of their three rects
    grown by my wall (RWT)."""
    out = []
    mine = {h["name"]: h["poly"] for h in L.heads if h["owner"] == "s4"}
    for key, tw in L.O["towers"].items():
        lobby = tw["lobby"]
        if HEADS_ERROR in lobby:
            out.append((False, f"lobby heads {key} ({tw['name']}): the interiors give none: {lobby[HEADS_ERROR]}"))
            continue
        sl = getattr(L, "slots", {}).get(key)
        why = []
        for name, theirs in ((f"Lobby stair {key}", lobby["stair"]["open"]),
                             (f"Service lift {key} landing", lobby["landing"]["poly"]),
                             (SERVICE_SHAFT % key, lobby["shaft"]["poly"])):
            poly = mine.get(name)
            if poly is None or any(min(math.dist(q, p) for p in theirs) > HEAD_TOL for q in poly):
                why.append(f"{name} isn't on theirs")
        for k in ("stair", "shaft", "landing"):
            if sl is None or not _in_slot(grow(lobby[k]["poly"], L.RWT), sl):
                why.append(f"the slot doesn't hold their {k} grown by {L.RWT:g}")
        out.append((not why, f"lobby heads {key} ({tw['name']}): my stair, landing and shaft on the interiors' cut, "
                    f"landing and shaft, the raft slot round them" + (f": {why}" if why else "")))
    return out


def check_tower_signs(L):
    """Each tower gallery's way to its service lift signs the tower whose footprint its axis meets (seoul_below_base's
    positional match), once s4's Towers table gives the tower's Korean name."""
    out = []
    for key, g in L.gallery.items():
        tw = L.O["towers"].get(key)
        if tw is None:
            continue
        signs = [o["sign"]["en"] for c in L.corridors for o in c["openings"]
                 if o["to"] == f"Service lift lobby {key}" or o["to"] == f"Service lift passage {key}"]
        named = [n for n in signs if n]
        if not tw.get("ko"):
            out.append((True, f"gallery {key} meets {tw['name']}: NOTE no Towers table in this run, its sign waits"))
            continue
        out.append((bool(named) and all(n == tw["name"] for n in named),
                    f"gallery {key} meets {tw['name']}; its service lift's way signs {sorted(set(named))}"))
    return out


def check_street_stops(L):
    """Every lift stop at the street flush with what it opens onto: a tower lobby's stop at its lobby floor's top
    (the tower interiors' design_plan floor_top), the goods lift's plaza stop at the district's walking level
    (district_plan's LEVELS street)."""
    O = L.O
    out = []
    floors = {LIFT_IDS[k]: (tw["name"], tw["lobby"]["z"][FLOOR_TOP]) for k, tw in O["towers"].items()
              if HEADS_ERROR not in tw["lobby"]}
    for lf in L.lifts:
        for key, z, lobby, head, staff in lf["stops"]:
            if key == "LOBBY":
                name, want = floors.get(lf["id"], ("its tower", O["lobby_floor"]))
                src = f"{name}'s lobby floor top (the interiors' floor_top)"
            elif key == "PLAZA":
                want, src = O["plaza_floor"], "the plaza (district_plan LEVELS street)"
            else:
                continue
            out.append((abs(z - want) <= STREET_TOL, f"lift {lf['id']} stop {key} at z {z:.3f}: flush with {src} "
                        f"z {want:.3f}"))
    return out


def layout_checks(ctx, T):
    """Every layout check as (passed, message), T the Below table."""
    L = layout(ctx)
    H = L.H
    out = [(True, f"choices {CHOICES}")]
    out.append((not [n for n in L.notes if "no layout passes" in n or "no place" in n],
                "layout notes: " + "; ".join(L.notes)))
    for lv, key, kind in (("L1", "H1", "corridor"), ("L1", "H1Room", "room"), ("L2", "H2", "corridor"),
                          ("L2", "H2Room", "room")):
        out.append((H[key] >= DOOR_H + HEAD_MARGIN, f"clear height {lv} {kind} {H[key]:.2f} (DOOR_H + margin "
                    f"{DOOR_H + HEAD_MARGIN:g})"))
    for c in L.corridors:
        need = PRIMARY if c["cls"] == "primary" else AISLE
        out.append((c["width"] >= need - 1e-6, f"width {c['name']} ({c['cls']}) {c['width']:.2f} (>= {need:g})"))
    out += check_stairs(L)
    out.append(check_pit_stop(L))
    out += check_ramp(L)
    out += yard_checks(L)
    out.append(check_overlaps(L))
    out.append(check_others(L))
    out.append(check_rising(L))
    out += check_heads(L)
    out += check_heads_off_exits(L)
    out.append(check_doors(L))
    out += check_footing(L)
    out += check_lifts(L, T)
    out += check_slots(L)
    out += check_lobby_heads(L)
    out += check_street_stops(L)
    out += check_tower_signs(L)
    for lv in ("L1", "L2"):
        res, masks = walk(L, lv)
        out += res
    out.append((True, f"Lowest z {T['Lowest']:.2f} (the fall limit is the core's: GATED there)"))
    est = T["PartEstimate"]
    lo, hi = PARTS_RANGE
    note = "" if lo <= est["total"] <= hi else f" WARN outside {lo}..{hi}"
    out.append((True, f"part estimate {est['total']}{note}: {dict((k, v) for k, v in est.items() if k != 'total')}"))
    for p in T["PlateOpenings"]:
        out.append((True, f"plate opening {p['name']}: x {p['x0']:.1f}..{p['x1']:.1f}, y {p['y0']:.1f}..{p['y1']:.1f}"))
    return out
