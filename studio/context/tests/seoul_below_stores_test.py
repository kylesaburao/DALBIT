#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_below_stores.py and seoul_below_dock.py (brief 42: the stores, the workshop,
the dock hall and the truck ramp) on synthetic records: a 40 x 30 equipment store, a turned cable store with a door on
a long wall, a spares cage and a deep store on L2, a 30 x 24 workshop, a dock hall about 70 x 60 with three bays and a
24-wide ramp falling 20 studs over 170. Builds them through the shared kit (seoul_below_kit.py) into the shared
RowWriter (seoul_rows.py) and checks: every finish a basement Palette or Context.Finish entry, every flag known, every
part with a Meta, no two solid parts overlapping (the kit's overlaps()), every fit-out part inside its record's
envelope, models under the part cap, the plans' aisles (12 main, 6 cross), the ramp's slope (the plan and the built
road) at most 1:8, a 12-clear walk from the ramp's head to the platform's steps and a 6-clear walk from a store's
doors into every rack aisle (grid flood fills round the solid parts a player meets), the truck all decor, the signs.
Prints PASS or FAIL per check, then the parts and lights per element, and exits nonzero on a failure. Run from the
repo root:
    python3 studio/context/tests/seoul_below_stores_test.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_below_dock as dk  # noqa: E402
import seoul_below_kit as kit  # noqa: E402
import seoul_below_stores as st  # noqa: E402
import seoul_rows as sr  # noqa: E402

H = kit.house()
TOL = 1e-6
GRID = 0.5          # why: the flood fills' cell, a quarter of the house's agent radius (district WALK_CLEAR 2)
WALK_WIDE = 12      # the brief's walk from the ramp head to the steps
WALK_AISLE = 6      # the brief's walk into every rack aisle
PART_CAP = 1000     # the contract's parts a model
CONTEXT_FINISHES = ("TaxiBody",)  # the Context.Finish entries this module may use (the district's car body)
RAMP_SURFACES = frozenset((dk.ROLES["road"], dk.ROLES["footpath"], dk.ROLES["drain"]))
results = []


def check(label, ok, detail=""):
    results.append(ok)
    print("%s %s%s" % ("PASS" if ok else "FAIL", label, "" if ok else ": " + str(detail)[:600]))


# --- synthetic records ----------------------------------------------------------------------------------------------
def room(name, kind, level, cx, cy, yaw, w, d, z, h, doors, omit=()):
    return dict(name=name, kind=kind, level=level, cx=cx, cy=cy, yaw=yaw, w=w, d=d, z=z, h=h, doors=doors,
                omit=list(omit))


L1, L2 = -20.0, -40.0
ROOMS = [
    room("Store A", "store_equipment", "L1", 300, 0, 0, 40, 30, L1, 14, [dict(side="u-", s=0, width=12, to="A")]),
    room("Store B", "store_cable", "L1", 400, 0, 90, 30, 40, L1, 14, [dict(side="u+", s=5, width=12, to="B")]),
    room("Spares", "spares_cage", "L2", 500, 0, 30, 40, 30, L2, 14, [dict(side="u-", s=0, width=12, to="C")]),
    room("Deep", "deep_storage", "L2", 600, 0, 0, 40, 30, L2, 14, [dict(side="v-", s=-8, width=12, to="D")]),
    room("Workshop", "workshop", "L1", 300, 100, 0, 30, 24, L1, 14, [dict(side="u+", s=0, width=8, to="E")]),
]
HALL = room("Dock", "dock", "L1", 0, 400, 0, 70, 60, L1, 16, [dict(side="u-", s=-12, width=12, to="gallery")],
            omit=["v-"])
DOCK = dict(
    hall=HALL,
    platform=dict(cx=0, cy=422, yaw=0, w=70, d=16, z0=L1, z1=L1 + 4),
    bays=[dict(cx=x, cy=414, yaw=-90, width=10) for x in (-16, 0, 16)],
    ramp=dict(a=[0, 195], b=[0, 368], width=24, z_top=0.0, z_bottom=L1, drain_w=3),
)
LAYOUT = {st.LAYOUT_ROOMS: ROOMS, dk.LAYOUT_DOCK: DOCK}


# --- reading the rows -----------------------------------------------------------------------------------------------
def meta_components(w):
    """Meta index -> component (the Meta table, read once)."""
    return {i + 1: m[2] for i, m in enumerate(w.decoded()[sr.KEY_META])}


def model_names(w):
    return {i + 1: m[0] for i, m in enumerate(w.decoded()[sr.KEY_MODELS])}


def local(f, p):
    """A plan point (x, y, z) in frame f's (u, v, z - f.z)."""
    dx, dy = p[0] - f.cx, p[1] - f.cy
    c, s = math.cos(math.radians(f.a)), math.sin(math.radians(f.a))
    return (dx * c + dy * s, -dx * s + dy * c, p[2] - f.z)


def element_of(w, model):
    """The element a model belongs to: its top model's name, the dock's platform, truck and ramp apart."""
    models = w.decoded()[sr.KEY_MODELS]
    while models[model - 1][1] != 0:
        model = models[model - 1][1]
    name = models[model - 1][0]
    for key in ("Ramp", "Truck", "Platform"):
        if name.startswith(HALL["name"] + " " + key):
            return HALL["name"] + " " + key
    for r in ROOMS + [HALL]:
        if name == r["name"] or name.startswith(r["name"] + " "):
            return r["name"]
    return name


# --- the flood fill ---------------------------------------------------------------------------------------------------
def hull_dist(pts, x, y):
    """Distance from (x, y) to the convex hull of 2-D points (0 inside)."""
    hull = convex_hull(pts)
    inside = True
    best = math.inf
    n = len(hull)
    for i in range(n):
        ax, ay = hull[i]
        bx, by = hull[(i + 1) % n]
        if (bx - ax) * (y - ay) - (by - ay) * (x - ax) < 0:
            inside = False
        dx, dy = bx - ax, by - ay
        L2 = dx * dx + dy * dy
        t = 0.0 if L2 == 0 else max(0.0, min(1.0, ((x - ax) * dx + (y - ay) * dy) / L2))
        best = min(best, math.hypot(x - ax - t * dx, y - ay - t * dy))
    return 0.0 if inside and n >= 3 else best


def convex_hull(pts):
    p = sorted(set((round(a, 6), round(b, 6)) for a, b in pts))
    if len(p) <= 2:
        return p

    def half(seq):
        out = []
        for q in seq:
            while len(out) >= 2 and ((out[-1][0] - out[-2][0]) * (q[1] - out[-2][1])
                                     - (out[-1][1] - out[-2][1]) * (q[0] - out[-2][0])) <= 0:
                out.pop()
            out.append(q)
        return out

    lower, upper = half(p), half(reversed(p))
    return lower[:-1] + upper[:-1]


class Flood:
    """A plan grid over cells where `ground(x, y)` gives a floor height (None outside the walkable region); a cell is
    free when no obstacle's footprint comes within r and the obstacle spans its floor's body band."""

    def __init__(self, x0, y0, x1, y1, ground, r):
        self.x0, self.y0 = x0, y0
        self.nx, self.ny = int((x1 - x0) / GRID) + 1, int((y1 - y0) / GRID) + 1
        self.ground, self.r = ground, r
        self.g = {}
        for i in range(self.nx):
            for j in range(self.ny):
                z = ground(*self.xy(i, j))
                if z is not None:
                    self.g[(i, j)] = z
        self.blocked = set()

    def xy(self, i, j):
        return (self.x0 + i * GRID, self.y0 + j * GRID)

    def obstacle(self, pts):
        xs, ys, zs = [p[0] for p in pts], [p[1] for p in pts], [p[2] for p in pts]
        lo, hi = min(zs), max(zs)
        flat = [(p[0], p[1]) for p in pts]
        i0 = max(0, int((min(xs) - self.r - self.x0) / GRID))
        i1 = min(self.nx - 1, int((max(xs) + self.r - self.x0) / GRID) + 1)
        j0 = max(0, int((min(ys) - self.r - self.y0) / GRID))
        j1 = min(self.ny - 1, int((max(ys) + self.r - self.y0) / GRID) + 1)
        for i in range(i0, i1 + 1):
            for j in range(j0, j1 + 1):
                z = self.g.get((i, j))
                if z is None or (i, j) in self.blocked:
                    continue
                if hi <= z + H["STAIR_RISER"] + TOL or lo >= z + H["AVATAR_H"]:
                    continue
                if hull_dist(flat, *self.xy(i, j)) < self.r - TOL:
                    self.blocked.add((i, j))

    def cell(self, x, y):
        return (int(round((x - self.x0) / GRID)), int(round((y - self.y0) / GRID)))

    def fill(self, starts):
        seen = set()
        stack = [c for c in (self.cell(*s) for s in starts) if c in self.g and c not in self.blocked]
        while stack:
            c = stack.pop()
            if c in seen:
                continue
            seen.add(c)
            for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                n = (c[0] + d[0], c[1] + d[1])
                if n in self.g and n not in self.blocked and n not in seen:
                    stack.append(n)
        return seen


def obstacles(w, comps, keep=lambda i, row, comp: True):
    """Corner sets of the parts a player meets: solid (not decor) parts, and the truck (decor, but parked)."""
    out = []
    for i in range(1, w.count() + 1):
        row = w.part(i)
        comp = comps.get(row[11])
        if sr.FLAG_DECOR in row[12] and comp != dk.ROLES["truck"]:
            continue
        if keep(i, row, comp):
            out.append(w.corners(i))
    return out


# --- the checks ---------------------------------------------------------------------------------------------------
def check_rows(w):
    bad_fin, bad_flag, no_meta = [], [], []
    for i in range(1, w.count() + 1):
        row = w.part(i)
        fin, flags = row[10].split(sr.FINISH_TONE_SEP)[0], row[12]  # a board course's tone suffix aside
        ok = sr.is_finish(row[10]) and ((fin.startswith(sr.FINISH_PALETTE) and fin[2:] in kit.PALETTE_OK) or
                                        (fin.startswith(sr.FINISH_CONTEXT) and fin[2:] in CONTEXT_FINISHES))
        if not ok:
            bad_fin.append((i, fin))
        if any(f not in sr.FLAGS for f in flags):
            bad_flag.append((i, flags))
        if row[11] == 0:
            no_meta.append(i)
    check("every finish a basement Palette or Context.Finish entry", not bad_fin, bad_fin[:5])
    check("every flag known", not bad_flag, bad_flag[:5])
    check("every part has a Meta", not no_meta, no_meta[:5])
    ov = kit.overlaps(w)
    check("no two solid parts overlap", not ov,
          [(a, w.part(a)[:4], b, w.part(b)[:4], round(d, 3)) for a, b, d in ov[:4]])


def check_models(w):
    names = model_names(w)
    counts = {}
    for i in range(1, w.count() + 1):
        m = w.part(i)[13]
        counts[m] = counts.get(m, 0) + 1
    big = [(names[m], n) for m, n in counts.items() if n > PART_CAP]
    check("every model at most %d parts" % PART_CAP, not big, big)


def check_envelopes(w, comps):
    """Each fit-out part (this module's roles) inside its element: a room's clear rect and height, the hall's walls and
    height, the ramp's run, width and guard."""
    mine = {}
    for i in range(1, w.count() + 1):
        row = w.part(i)
        comp = comps.get(row[11])
        if comp in st.ROLES_SET or comp in dk.ROLES_SET:
            mine.setdefault(element_of(w, row[13]), []).append((i, comp))
    out = H["WALL_T"] + H["CASING_D"] + H["SIGN_T"]  # a door's sign stands on the wall's outer face
    bad = []
    for r in ROOMS:
        f = kit.Frame.of(r)
        for i, comp in mine.get(r["name"], []):
            m = out if comp == st.ROLES["sign"] else 0.0
            box = (-r["w"] / 2 - m, -r["d"] / 2 - m, 0, r["w"] / 2 + m, r["d"] / 2 + m, r["h"])
            bad += outside(w, i, f, box, r["name"])
    t, below = H["WALL_T"] + H["RECESS"], H["FINISH_T"] + H["SLAB_T"]  # the omitted wall's bands stand proud
    hf = kit.Frame.of(HALL)
    hbox = (-HALL["w"] / 2 - t, -HALL["d"] / 2 - t, -below, HALL["w"] / 2 + t, HALL["d"] / 2 + t,
            HALL["h"] + H["FINISH_T"])  # walls run a finish past the lining, as the kit's
    for key in ("", " Platform", " Truck"):
        for i, comp in mine.get(HALL["name"] + key, []):
            bad += outside(w, i, hf, hbox, HALL["name"] + key)
    plan = dk.dock_layout(DOCK, H)
    rp = DOCK["ramp"]
    a, b = rp["a"], rp["b"]
    rf = kit.Frame(a[0], a[1], rp["z_top"], math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])))
    top = dk.TRUCK["h"] + dk.HEADROOM["clear"] + 4 * (H["SIGN_LINE"] * H["SIGN_LEADING"] + H["SIGN_MARGIN"])
    rbox = (0, -rp["width"] / 2, -plan["drop"] - below, plan["s_face"], rp["width"] / 2, top)
    for i, comp in mine.get(HALL["name"] + " Ramp", []):
        bad += outside(w, i, rf, rbox, "ramp")
    check("every fit-out part inside its element's envelope", not bad, bad[:5])


def outside(w, i, f, box, where):
    for p in w.corners(i):
        q = local(f, p)
        if not (box[0] - TOL <= q[0] <= box[3] + TOL and box[1] - TOL <= q[1] <= box[4] + TOL
                and box[2] - TOL <= q[2] <= box[5] + TOL):
            return [(where, i, w.part(i)[0], tuple(round(x, 3) for x in q))]
    return []


def check_plans():
    bad = []
    for r in ROOMS:
        if r["kind"] not in st.STORE_KINDS:
            continue
        yaw_add = st.fit_frame(r)[0]
        hw, hd = (r["w"] / 2, r["d"] / 2) if yaw_add == 0 else (r["d"] / 2, r["w"] / 2)
        plan = st.store_layout((-hw, -hd, hw, hd), st.door_zones(r, yaw_add), H["FIT_OFF"])
        main = plan["main"]
        if main[3] - main[1] < st.AISLE["main"] - TOL:
            bad.append((r["name"], "main", main))
        for a in plan["aisles"]:
            if a[2] - a[0] < st.AISLE["cross"] - TOL:
                bad.append((r["name"], "aisle", a))
        for k in plan["racks"]:
            if k["side"] * min(abs(k["v0"]), abs(k["v1"])) < main[3] - TOL and \
                    not (k["v0"] >= main[3] - TOL or k["v1"] <= main[1] + TOL):
                bad.append((r["name"], "rack in the main aisle", k))
        if len(plan["racks"]) == 0 or len(plan["aisles"]) == 0:
            bad.append((r["name"], "no racks or aisles"))
    check("store plans: a 12 main aisle, cross aisles at least 6, racks clear of the main aisle", not bad, bad)
    plan = dk.dock_layout(DOCK, H)
    check("ramp slope at most 1:8 (plan: %.4f)" % plan["slope"], plan["slope"] <= dk.RAMP["slope_max"] + TOL)


def check_road(w, comps):
    """The built road: its wedge's top runs from the head's height to the apron's, at most 1:8."""
    roads = [i for i in range(1, w.count() + 1)
             if comps.get(w.part(i)[11]) == dk.ROLES["road"] and w.part(i)[0] == sr.SHAPE_WEDGE]
    ok, detail = len(roads) == 1, roads
    if ok:
        pts = w.corners(roads[0])
        zs = sorted(set(round(p[2], 6) for p in pts))
        top = max(pts, key=lambda p: p[2])
        low = [p for p in pts if abs(p[2] - zs[0]) < 1e-6]
        run = max(math.hypot(p[0] - top[0], p[1] - top[1]) for p in low)
        slope = (zs[-1] - zs[0]) / run
        ok = slope <= dk.RAMP["slope_max"] + TOL and abs(zs[-1] - DOCK["ramp"]["z_top"]) < 1e-6 and \
            abs(zs[0] - DOCK["ramp"]["z_bottom"]) < 1e-6
        detail = (zs[0], zs[-1], round(run, 3), round(slope, 4))
    check("the built road falls z_top to z_bottom at most 1:8 %s" % (detail,), ok, detail)


def check_dock_walk(w, comps):
    """A disc 12 across from the ramp's head (on the road) down the ramp and over the apron to the steps' foot."""
    plan = dk.dock_layout(DOCK, H)
    rp, hall, pl = DOCK["ramp"], HALL, DOCK["platform"]
    a, b = rp["a"], rp["b"]
    rf = kit.Frame(a[0], a[1], rp["z_top"], math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])))
    hf, pf = kit.Frame.of(hall), kit.Frame.of(dict(pl, z=pl["z0"]))
    cr = dk.ramp_cross(rp["width"])
    t = H["WALL_T"]

    def ground(x, y):
        u, v, _ = local(hf, (x, y, 0))
        if abs(u) <= hall["w"] / 2 and abs(v) <= hall["d"] / 2:
            return hall["z"]
        u, v, _ = local(rf, (x, y, 0))
        if 0 <= u <= plan["s_face"] + t and cr["clear"][0] <= v <= cr["clear"][1]:
            z = rp["z_top"] - plan["drop"] * min(u, plan["s_slope"]) / plan["s_slope"]
            return z + (dk.KERB_H if v >= cr["foot"][0] and u <= plan["s_face"] else 0.0)
        return None

    xs = [hall["cx"] - hall["w"] / 2 - t, hall["cx"] + hall["w"] / 2 + t, a[0] - rp["width"], a[0] + rp["width"]]
    ys = [hall["cy"] - hall["d"] / 2 - t, hall["cy"] + hall["d"] / 2 + t, a[1], b[1]]
    fl = Flood(min(xs), min(ys), max(xs), max(ys), ground, WALK_WIDE / 2)
    for pts in obstacles(w, comps, lambda i, row, comp: comp not in RAMP_SURFACES):
        fl.obstacle(pts)
    start = rf.pt(WALK_WIDE / 2 + dk.RAMP["bar_set"] + dk.RAMP["bar_t"], sum(cr["road"]) / 2)
    seen = fl.fill([start])
    su, n, run = plan["steps"]
    s, e = plan["side"], plan["edge"]
    foot = [pf.pt(su + k * dk.STEPS["w"] / 2, e + s * run) for k in (-1, 1)]
    reach = WALK_WIDE / 2 + GRID * 1.5
    hit = any(seg_dist(fl.xy(*c), foot[0], foot[1]) <= reach for c in seen)
    check("a 12-clear walk from the ramp's head to the platform's steps (%d cells reached)" % len(seen), hit,
          (start, foot))


def seg_dist(p, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    L2 = dx * dx + dy * dy
    t = max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / L2))
    return math.hypot(p[0] - a[0] - t * dx, p[1] - a[1] - t * dy)


def check_store_walks(w, comps):
    """In every store, a disc 6 across from each door's mouth into every cross aisle along its length."""
    bad = []
    for r in ROOMS:
        if r["kind"] not in st.STORE_KINDS:
            continue
        yaw_add = st.fit_frame(r)[0]
        f = kit.Frame(r["cx"], r["cy"], r["z"], r["yaw"] + yaw_add)
        hw, hd = (r["w"] / 2, r["d"] / 2) if yaw_add == 0 else (r["d"] / 2, r["w"] / 2)
        plan = st.store_layout((-hw, -hd, hw, hd), st.door_zones(r, yaw_add), H["FIT_OFF"])
        if r["kind"] == st.SPARES_KIND:
            plan["aisles"] = [a for a in plan["aisles"] if a[1] < 0]

        def ground(x, y, f=f, hw=hw, hd=hd, z=r["z"]):
            u, v, _ = local(f, (x, y, 0))
            return z if abs(u) <= hw and abs(v) <= hd else None

        corners = [f.pt(su * hw, sv * hd) for su in (-1, 1) for sv in (-1, 1)]
        fl = Flood(min(p[0] for p in corners), min(p[1] for p in corners), max(p[0] for p in corners),
                   max(p[1] for p in corners), ground, WALK_AISLE / 2)
        for pts in obstacles(w, comps):
            fl.obstacle(pts)
        starts = []
        for d in st.door_points(r):
            c, n = st._turn(d["centre"], yaw_add), st._turn(d["normal"], yaw_add)
            inset = WALK_AISLE / 2 + GRID
            starts.append(f.pt(c[0] - n[0] * inset, c[1] - n[1] * inset))
        seen = fl.fill(starts)
        reached = {fl.cell(*f.pt(0, 0)) in seen}
        for a in plan["aisles"]:
            uc = (a[0] + a[2]) / 2
            # from the main aisle's edge to a disc's radius short of the wall
            end = WALK_AISLE / 2 + GRID  # a disc's radius and a cell's rounding
            v_lo, v_hi = a[1] + (end if a[1] < 0 else 0), a[3] - (end if a[3] > 0 else 0)
            v = v_lo
            while v <= v_hi + TOL:
                c = fl.cell(*f.pt(uc, v))
                if c not in seen:
                    bad.append((r["name"], "aisle", tuple(round(x, 1) for x in a), round(v, 1)))
                    break
                v += 1.0
        if not all(reached):
            bad.append((r["name"], "main aisle"))
    check("a 6-clear walk from every store's doors into every rack aisle", not bad, bad)


def check_pieces(w, comps):
    count = {}
    truck_solid = 0
    for i in range(1, w.count() + 1):
        row = w.part(i)
        comp = comps.get(row[11])
        count[comp] = count.get(comp, 0) + 1
        if comp == dk.ROLES["truck"] and sr.FLAG_DECOR not in row[12]:
            truck_solid += 1
    check("the truck is all decor (%d parts)" % count.get(dk.ROLES["truck"], 0),
          truck_solid == 0 and count.get(dk.ROLES["truck"], 0) > 0)
    need = ("rack", "goods", "cage", "shelf", "bench", "pegboard", "vice", "drill", "weld", "cabinet", "platform",
            "leveller", "bumper", "bay_frame", "bollard", "guide", "wheel_stop", "jack", "roll_cage", "steps",
            "trolley_ramp", "road", "footpath", "ramp_wall", "coping", "guard", "marking", "drain", "wall_light",
            "height_bar", "head_wall", "hall_wall")
    roles = dict(st.ROLES, **dk.ROLES)
    missing = [k for k in need if count.get(roles[k], 0) == 0]
    check("every piece built", not missing, missing)
    texts = [s[2] for s in w.decoded()[sr.KEY_SIGNS]]
    want = [st.SIGNS["store"][1], st.SIGNS["workshop"][1], dk.SIGNS["dock"][1], dk.SIGNS["bay"][1] % 3]
    check("the signs: STORE, WORKSHOP, DOCK, BAY 3, the height limit",
          all(x in texts for x in want) and any(x.startswith("HEIGHT LIMIT") for x in texts),
          [x for x in want if x not in texts])
    lights = [l for l in w.decoded()[sr.KEY_LIGHTS] if l[1] == dk.KIT_LIGHT + dk.WALK_LIGHT]
    check("the hall and ramp lit HwaWalkDown (%d lights)" % len(lights), len(lights) > 0)


def counts(w):
    parts, lights = {}, {}
    model_of = {}
    for i in range(1, w.count() + 1):
        e = element_of(w, w.part(i)[13])
        model_of[i] = e
        parts[e] = parts.get(e, 0) + 1
    for l in w.decoded()[sr.KEY_LIGHTS]:
        e = model_of[l[0]]
        lights[e] = lights.get(e, 0) + 1
    for e in sorted(parts):
        print("COUNT %-16s %5d parts %4d lights" % (e, parts[e], lights.get(e, 0)))
    print("COUNT %-16s %5d parts %4d lights" % ("total", sum(parts.values()), sum(lights.values())))


def main():
    writer = sr.RowWriter()
    st.build(None, LAYOUT, writer, kit)
    dk.build(None, LAYOUT, writer, kit)
    w = sr.reader(writer.tables())  # every row read back through the reader, never tables() cells
    comps = meta_components(w)
    check_rows(w)
    check_models(w)
    check_envelopes(w, comps)
    check_plans()
    check_road(w, comps)
    check_dock_walk(w, comps)
    check_store_walks(w, comps)
    check_pieces(w, comps)
    counts(w)
    failed = results.count(False)
    print("%s %d checks, %d failed" % ("PASS" if failed == 0 else "FAIL", len(results), failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
