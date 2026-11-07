"""Seoul 2100 (brief 42), s5's Below section: the service layout steps, the whole layout and its plan records.

The goods lift's stops, level 2, the structure (perimeter footing, columns) and drainage; `layout(ctx)` runs every step
(these, seoul_below_routes', seoul_below_slots' raft slots and seoul_below_service's show control, north-east service
stair and dock) in order and caches the Layout on ctx for the section tables its inputs read; the Exporter and the
record functions turn the local frame into the plan records of the Below table (the contract's Room, Corridor, Stair,
Lift, Pit shapes); `spaces(L)` lists every space with its walls for the footing and the checks. seoul_below.py is the
entry.
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))   # the sibling seoul_below_* modules
import seoul_memo  # noqa: E402 (one build per process for a set of inputs: layout)
from seoul_below_base import (  # noqa: E402
    AISLE, BOH, CHOICES, CHORD_DEG, COL, DRAIN_FALL, DRAIN_W, ENCLOSED, EST, FINISH_T, FLUSH, GOODS_PLAZA, IMPLEMENTED,
    L12_STAIRS, LANDING, LIFT_DOOR, LOBBY, Layout, M_PER_STUD, OTHERS_TABLES, PIT_SIDES, PLANT_L2, PRIMARY, SLAB_SPAN,
    SLAB_T, STAIR_RISER, STAIR_TREAD, STOP_NAMES, TELEPORT_STOPS, WIDE, add, angle_gap, at, box_poly, corridor, cpoly, dirv, grow,
    heading, level_table, level_z, open_corridor, patch, project, rect_poly, ring_reach, room, room_on, rpoly, _others,
)
from seoul_below_yard import yard_stair  # noqa: E402
from seoul_below_routes import (  # noqa: E402
    add_lift, concourse_stairs, galleries, gallery_rooms, l12_stairs, moved_rooms, ring_opening, risers, stage,
)
from seoul_below_service import dock, ne_service, show_control  # noqa: E402
from seoul_below_slots import CROWN, tower_slots  # noqa: E402
from seoul_below_stair import KEY_HEAD  # noqa: E402


LAYOUT_MEMO = "below_layout"   # seoul_memo.process's name for _built's layouts


# ---- the goods lift's stops ---------------------------------------------------------------------------------------
def goods_lift(L):
    """The goods lift's stops: the plaza beside the dock hall at the street (a head for s1), the dock at L1, and L2 (a
    lobby off A's L2 corridor by a passage)."""
    H = L.H
    if L.goods is None:
        return              # the dock found no place (a note says so): no goods lift
    gl, g2 = L.goods, L.l2["A"]
    c, door_yaw, across, deep = gl["c"], gl["door_yaw"], gl["across"], gl["deep"]
    front = at(c, door_yaw, deep / 2 + L.RWT + LIFT_DOOR, 0)
    lobby_c = gl["lobby_c"]
    lob = room(L, "Goods lift lobby L2", "lobby", "L2", lobby_c, 0.0, across, LOBBY,
               omit=("v-" if door_yaw > 0 else "v+",))      # the shaft's landing wall is that side
    under_dock = L.dock["hall"]["floor"] - FINISH_T - SLAB_T     # the apron's slab underside over it
    lob["top"] = under_dock
    side = 1 if project(lobby_c, g2["a"], g2["yaw"])[1] > 0 else -1
    s_l = project(lobby_c, g2["a"], g2["yaw"])[0]
    a = at(g2["a"], g2["yaw"], s_l, side * (g2["width"] / 2 + L.WT))
    b = at(lobby_c, g2["yaw"] + 90 * side, -(across / 2 + L.RWT), 0)    # the lobby wall's outer face
    b = at(g2["a"], g2["yaw"], s_l, project(b, g2["a"], g2["yaw"])[1])
    pas = corridor(L, "Goods lift passage L2", a, b, BOH, "L2", "aisle")
    pas["top"] = under_dock
    open_corridor(g2, a, BOH, pas["name"])
    open_corridor(pas, a, BOH, g2["name"])
    patch(L, a, pas["yaw"], BOH, 2 * L.WT, "L2", g2["name"], pas["name"])
    lob["doors"].append(dict(side="u+" if project(a, lobby_c, 0)[0] > 0 else "u-", s=0.0, width=BOH, to=pas["name"]))
    open_corridor(pas, b, BOH, lob["name"])
    patch(L, b, pas["yaw"], BOH, 2 * L.WT, "L2", pas["name"], lob["name"])
    add_lift(L, "goods", c, across, deep, door_yaw, [
        ("PLANT", H["L2"], lob["name"], False, at(c, door_yaw, deep / 2 + L.RWT + LIFT_DOOR, 0)),
        ("DOCK", H["L1"], None, False, front), ("PLAZA", L.O["plaza_floor"], None, True, None)])
    L.arrivals.append(("goods lift L2", at(lobby_c, door_yaw, 0, 0), "L2", "aisle"))
    # one head over the shaft and its plaza landing in front of the door (s1's pavilion over them)
    reach = deep + L.RWT + LOBBY
    L.heads.append(dict(name=GOODS_PLAZA, owner="s1", poly=rect_poly(at(c, door_yaw, reach / 2 - deep / 2, 0),
                                                                      door_yaw, reach, across),
                        z=L.O["plaza_floor"], limit="plaza"))
    L.solids.append(("Goods lift lobby L2", grow(rect_poly(lobby_c, 0, across, LOBBY), L.RWT), H["L2Slab"],
                     H["L2RoofTop"], "room"))


# ---- level 2 --------------------------------------------------------------------------------------------------------
def level2(L):
    """The compact level 2: corridors under A, B and C from the hub to their plant rooms (A's on to the goods lift)."""
    H = L.H
    hub = L.hub
    n = math.ceil((H["L1"] - H["L2"]) / STAIR_RISER - 1e-9)
    l12_len = 2 * PRIMARY + (n - n // 2 - 1) * STAIR_TREAD
    for key in ("A", "B", "C"):
        g = L.gallery[key]
        s0 = ring_reach(hub, g["axis"], 0.0, L.GW / 2 + L.WT)    # on the hub wall's outer face
        reach = [s + ln for name, kind, k, side, s, ln, dp in PLANT_L2 if k == key]
        if key in L12_STAIRS:
            reach.append(L12_STAIRS[key][1] + l12_len)
        if key == "A" and L.goods is not None:
            reach.append(project(L.goods["lobby_c"], g["o"], g["yaw"])[0] + LOBBY / 2 + L.RWT)
        s1 = max(reach) + AISLE
        c2 = corridor(L, f"Level 2 {key}", at(hub["c"], g["axis"], s0, 0), at(hub["c"], g["axis"], s1, 0), L.GW, "L2",
                      "primary")
        c2["o"], c2["axis"] = hub["c"], g["axis"]
        if key == "A" and L.dock is not None:      # it runs under the dock hall's apron slab
            c2["top"] = L.dock["hall"]["floor"] - FINISH_T - SLAB_T
        L.l2[key] = c2
        ring_opening(L, hub, c2, "hub")
        L.targets.append((f"Level 2 {key} end", at(c2["b"], c2["yaw"], -AISLE, 0), "L2", "primary"))
    for name, kind, key, side, s0, length, depth in PLANT_L2:
        room_on(L, L.l2[key], side, s0, length, depth, name, kind, door_w=WIDE)


# ---- structure, drainage, zones -------------------------------------------------------------------------------------
def annulus_angles(poly, r0, r1):
    """The angles of a convex polygon's points inside the annulus r0..r1: its vertices there and its edges' crossings
    of both circles (exact)."""
    out = []
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        if r0 - 1e-6 <= math.hypot(*a) <= r1 + 1e-6:
            out.append(heading((0, 0), a))
        d = (b[0] - a[0], b[1] - a[1])
        A = d[0] ** 2 + d[1] ** 2
        B = 2 * (a[0] * d[0] + a[1] * d[1])
        for R in (r0, r1):
            C = a[0] ** 2 + a[1] ** 2 - R * R
            disc = B * B - 4 * A * C
            if disc < 0:
                continue
            for t in ((-B - math.sqrt(disc)) / (2 * A), (-B + math.sqrt(disc)) / (2 * A)):
                if 0 <= t <= 1:
                    out.append(heading((0, 0), add(a, d, t)))
    return out


def perimeter_footing(L):
    """site.perimeter_footing.001 (mine): ring segments (chords) breaking wherever one of my elements crosses its
    annulus; over each break a lintel from the element's top to the footing's top, under it a beam from the
    footing's bottom to the element's bottom, where there's room."""
    O = L.O
    f = O["perim"]
    breaks = []
    for name, poly, z0, z1, kind in L.solids + [(c["name"], grow(cpoly(c), L.WT), *level_z(L, c["level"])[:2], "c")
                                                for c in L.corridors] + [(n, grow(pl, t), z0, z1, "space") for
                                                                         n, pl, t, z0, z1, lv in spaces(L)]:
        if z1 <= f["z0"] or z0 >= f["z1"]:
            continue
        angs = annulus_angles(poly, f["r0"] * math.cos(math.radians(CHORD_DEG / 2)), f["r1"])
        if not angs:
            continue
        mid = angs[0]
        rel = [angle_gap(a, mid) for a in angs]
        breaks.append((mid + min(rel), mid + max(rel), name, z0, z1))
    breaks.sort()
    merged = []
    for b in breaks:
        if merged and angle_gap(b[0], merged[-1][1]) <= 0:
            m = merged[-1]
            merged[-1] = (m[0], max(m[1], b[1], key=lambda x: angle_gap(x, m[0])), m[2], min(m[3], b[3]),
                          max(m[4], b[4]))
        else:
            merged.append(b)
    breaks = merged
    for a0, a1, name, z0, z1 in breaks:
        r_mid = (f["r0"] + f["r1"]) / 2
        c = add((0, 0), dirv((a0 + a1) / 2), r_mid)
        span = 2 * math.radians((a1 - a0) / 2) * f["r1"]
        if z1 < f["z1"]:
            L.lintels.append(dict(name=f"Footing lintel over {name}", c=c, yaw=(a0 + a1) / 2 + 90, w=span,
                                  d=f["r1"] - f["r0"], z0=z1, z1=f["z1"]))
        if z0 > f["z0"]:
            L.lintels.append(dict(name=f"Footing beam under {name}", c=c, yaw=(a0 + a1) / 2 + 90, w=span,
                                  d=f["r1"] - f["r0"], z0=f["z0"], z1=z0))
    L.footing_breaks = breaks
    edges = [(b[1], b[0]) for b in breaks]          # (start of a solid run, end of it) round the ring
    runs = []
    for i, (start, _) in enumerate(edges):
        end = edges[(i + 1) % len(edges)][1] + (360 if i == len(edges) - 1 else 0)
        runs.append((start, end))
    for start, end in runs:
        n = max(1, math.ceil((end - start) / CHORD_DEG))
        for k in range(n):
            b0, b1 = start + (end - start) * k / n, start + (end - start) * (k + 1) / n
            p0, p1 = add((0, 0), dirv(b0), f["r0"]), add((0, 0), dirv(b1), f["r0"])
            q0, q1 = add((0, 0), dirv(b0), f["r1"]), add((0, 0), dirv(b1), f["r1"])
            L.footing.append(dict(a0=b0, a1=b1, poly=[p0, p1, q1, q0], z0=f["z0"], z1=f["z1"]))


def drainage(L):
    """A grated trench along each gallery's right wall falling to the pit (A, B, C, D), the pit's drain down to the
    hub sump, and each L2 corridor's trench falling to the hub; the dock's sump in the apron."""
    H = L.H
    for g in list(L.gallery.values()) + list(L.l2.values()):
        z = H["L1"] if g["level"] == "L1" else H["L2"]
        z_high = z - FINISH_T - DRAIN_W
        for c in g.get("chain", [])[::-1] + [g]:     # a chained gallery's trenches fall on, chord to chord
            a = at(c["b"], c["yaw"], 0, -(c["width"] / 2 - DRAIN_W / 2))
            b = at(c["a"], c["yaw"], 0, -(c["width"] / 2 - DRAIN_W / 2))
            length = math.dist(a, b)
            L.drains.append(dict(name=f"Drain {c['name']}", a=a, b=b, width=DRAIN_W, z_high=z_high,
                                 z_low=z_high - length * DRAIN_FALL, to="Hub sump"))
            z_high -= length * DRAIN_FALL


def columns(L):
    """A column grid in any room both of whose sides pass SLAB_SPAN (a room under it spans one way, wall to wall)."""
    for r in L.rooms:
        if min(r["w"], r["d"]) <= SLAB_SPAN:
            continue
        nu, nv = math.ceil(r["w"] / SLAB_SPAN), math.ceil(r["d"] / SLAB_SPAN)
        for i in range(1, nu):
            for j in range(1, nv):
                c = at(r["c"], r["yaw"], -r["w"] / 2 + r["w"] * i / nu, -r["d"] / 2 + r["d"] * j / nv)
                _, _, zf, h = level_z(L, r["level"])
                L.columns.append(dict(name=f"{r['name']} column {i}.{j}", c=c, w=COL, z0=r.get("floor", zf),
                                      z1=zf + h))
    for col in L.columns:
        L.obstacles.append((col["name"], rect_poly(col["c"], 0, col["w"], col["w"]), "L1"))


# ---- the layout ----------------------------------------------------------------------------------------------------
def layout(ctx):
    """The whole layout in the local frame, cached on ctx for the section tables its inputs read (OTHERS_TABLES, each
    the same object): plate_openings runs on the archive's shapes before the sections, stadium_heads through Stadium's
    and Production's sections, raft_slots in Towers' section without its own table, section() with all three. Each ctx
    holds its own copy of the build (_built)."""
    tables = tuple(ctx.tables.get(name) for name in OTHERS_TABLES)
    cache = getattr(ctx, "_below_layout", None)
    if cache is not None and all(held is now for held, now in zip(cache[0], tables)):
        return cache[1]
    for k, v in CHOICES.items():
        if v not in IMPLEMENTED[k]:
            raise ValueError(f"seoul_below: CHOICES[{k!r}] = {v!r} isn't built (built: {IMPLEMENTED[k]})")
    O = _others(ctx)
    H = level_table(ctx, O)
    # Exact: the steps read ctx only through objects, constants, root and its transforms of those, and every section's
    # table only through O, and repr tells apart every value in them (floats to the bit, 1 from 1.0, dict order), so
    # an equal key builds the same layout: the district's own ctx and the first section's, on one archive.
    built = seoul_memo.process(LAYOUT_MEMO, repr((ctx.objects, ctx.constants, ctx.root, O, H)),
                               lambda: _built(ctx, O, H))
    built.ctx = ctx
    ctx._below_layout = (tables, built)
    return built


def _built(ctx, O, H):
    """A Layout from every step, in order, holding no ctx (layout gives each copy its own; seoul_memo.process copies
    what it holds, and a ctx brings the archive and the sections' namespaces with it)."""
    L = Layout(ctx, O, H)
    stage(L)
    galleries(L)
    risers(L)
    concourse_stairs(L)
    tower_slots(L)
    show_control(L)
    gallery_rooms(L)
    ne_service(L)
    dock(L)
    yard_stair(L)
    moved_rooms(L)
    level2(L)
    l12_stairs(L)
    goods_lift(L)
    perimeter_footing(L)
    drainage(L)
    columns(L)
    L.ctx = None
    return L


# ---------------------------------------------------------------------------------------------------- export
class Exporter:
    """Local frame -> plan: points through ctx.xy, angles through ctx.yaw, sizes and heights unchanged."""

    def __init__(self, ctx):
        self.ctx = ctx

    def p(self, q):
        x, y = self.ctx.xy(q[0] * M_PER_STUD, q[1] * M_PER_STUD)
        return [x, y]

    def y(self, a):
        return self.ctx.yaw(a)

    def box(self, c, yaw, w, d, **extra):
        x, y = self.p(c)
        return dict(cx=x, cy=y, yaw=self.y(yaw), w=w, d=d, **extra)

    def poly(self, poly):
        return [self.p(q) for q in poly]

    def aabb(self, poly, name):
        pts = self.poly(poly)
        xs, ys = [q[0] for q in pts], [q[1] for q in pts]
        return dict(x0=min(xs), y0=min(ys), x1=max(xs), y1=max(ys), name=name)


def room_record(E, L, r):
    z = r.get("floor", level_z(L, r["level"])[2])
    top = r.get("top", L.H["RoofTop"] if r["level"] == "L1" else L.H["L2RoofTop"])
    return E.box(r["c"], r["yaw"], r["w"], r["d"], name=r["name"], kind=r["kind"], level=r["level"], z=z,
                 h=top - SLAB_T - FINISH_T - z, doors=[dict(d) for d in r["doors"]], omit=list(r["omit"]))


def corridor_record(E, L, c):
    z, h = level_z(L, c["level"])[2:]
    if "top" in c:
        h = c["top"] - L.H["CorridorSlab"] - FINISH_T - z
    return dict(name=c["name"], kind=c["kind"], level=c["level"], a=E.p(c["a"]), b=E.p(c["b"]),
                width=c["width"], z=z, h=h, openings=[dict(o) for o in c["openings"]], **{"class": c["cls"]})


def stair_record(E, st):
    rec = dict(name=st["name"], kind=st["kind"], level=st["level"], width=st["width"],
               flights=[dict(a=E.p(f["a"]), b=E.p(f["b"]), width=f["width"], z0=f["z0"], z1=f["z1"],
                             risers=f["risers"]) for f in st["flights"]],
               landings=[dict(E.box(ld["c"], ld["yaw"], ld["w"], ld["d"]), z=ld["z"]) for ld in st["landings"]],
               **{"class": st["cls"]})
    if st.get("well") is not None:
        w = st["well"]
        rec["well"] = E.box(w["c"], w["yaw"], w["w"], w["d"], z0=w["z0"], z1=w["z1"])
        for key in ("beside", "openings", CROWN):     # in the well's own frame: unchanged by the export's turn
            if w.get(key):
                rec["well"][key] = [dict(x) for x in w[key]]
    if st.get("core") is not None:
        c = st["core"]
        rec["core"] = E.box(c["c"], c["yaw"], c["w"], c["d"])
    if st.get(KEY_HEAD) is not None:
        rec[KEY_HEAD] = st[KEY_HEAD]
    if "arc" in st:
        rec["arc"] = list(st["arc"])
    return rec


def lift_record(E, L, lf, rooms):
    """A Lift record (the lifts module's): the shaft's outer envelope turned to its door, the car, the stops."""
    door = E.y(lf["door_yaw"])
    x, y = E.p(lf["c"])
    stops = []
    for key, z, lobby, head, staff in lf["stops"]:
        ko, en, label = STOP_NAMES[key]
        stop = dict(key=key, ko=ko, en=en, label=label, z=z, head=head, **{FLUSH: key in lf.get(FLUSH, ()),
                                                                            ENCLOSED: key in lf.get(ENCLOSED, ())})
        if key in lf.get(LANDING, {}):
            stop[LANDING] = lf[LANDING][key]
        if lobby:                      # SeoulPlan holds no None: an absent lobby (or well, core) is None
            stop["lobby"] = rooms[lobby]
        if key in TELEPORT_STOPS and staff is not None:
            stop["staff"] = E.p(staff) + [z]
        stops.append(stop)
    rec = dict(id=lf["id"], shaft=dict(cx=x, cy=y, yaw=door, w=lf["deep"], d=lf["face"]),
               car=dict(w=lf["car"][0], d=lf["car"][1], h=lf["car"][2]), door_yaw=door,
               players_only=lf["players_only"], stops=stops)
    if "top_z" in lf:
        rec["top_z"] = lf["top_z"]
    return rec


def ring_record(E, ring, sides=PIT_SIDES):
    x, y = E.p(ring["c"])
    return dict(cx=x, cy=y, r=ring["r"], t=ring["t"], z0=ring["z0"], z1=ring["z1"], sides=sides,
                vertex_yaw=E.y(0.0), openings=[dict(yaw=E.y(o["yaw"]), width=o["width"], height=o["height"],
                                                   to=o["to"], offset=o["offset"], portal=dict(o["portal"]))
                                              for o in ring["openings"]])


def part_estimate(L):
    """A rough part count per kind from each element's size (EST's densities)."""
    est = dict(rooms=0, corridors=0, stairs=0, lifts=0, structure=0, drainage=0, zones=0, ramp=0)
    for r in L.rooms:
        est["rooms"] += EST["room_base"] + EST["room_per100"] * r["w"] * r["d"] / 100
    for c in L.corridors:
        est["corridors"] += EST["corridor_base"] + EST["corridor_per8"] * math.dist(c["a"], c["b"]) / 8
    for st in L.stairs:
        est["stairs"] += EST["stair_base"] + sum(EST["riser"] * f["risers"] for f in st["flights"]) + \
            EST["landing"] * len(st["landings"])
    for lf in L.lifts:
        est["lifts"] += EST["lift_base"] + EST["lift_stop"] * len(lf["stops"])
    est["structure"] = EST["footing"] * (len(L.footing) + len(L.lintels)) + EST["column"] * len(L.columns) + \
        EST["sump"] * len(L.sumps)
    est["drainage"] = sum(EST["drain_per8"] * math.dist(d["a"], d["b"]) / 8 for d in L.drains)
    est["zones"] = EST["zone"] * (len(L.rooms) + len(L.corridors) + len(L.stairs) + 2)
    if L.dock is not None:
        rp = L.dock["ramp"]
        est["ramp"] = EST["ramp_per8"] * math.dist(rp["a"], rp["b"]) / 8
    est = {k: int(round(v)) for k, v in est.items()}
    est["total"] = sum(est.values())
    return est


def lowest(L):
    zs = [z0 for _, _, z0, _, _ in L.solids] + [s["z0"] for s in L.sumps] + [L.H["L2Slab"]]
    return min(zs)

def zones(E, L):
    """One interior zone a space (answer 48's LiftHall entry): a room's or corridor's clear box, a stair well's, the
    pit's and the hub's bounding squares."""
    out = []
    for r in L.rooms:
        zf = r.get("floor", level_z(L, r["level"])[2])
        out.append(dict(E.box(r["c"], r["yaw"], r["w"], r["d"]), name=r["name"], z0=zf,
                        z1=level_z(L, r["level"])[2] + level_z(L, r["level"])[3], entry=CHOICES["interiors"]))
    for c in L.corridors:
        z, h = level_z(L, c["level"])[2:]
        mid = ((c["a"][0] + c["b"][0]) / 2, (c["a"][1] + c["b"][1]) / 2)
        out.append(dict(E.box(mid, c["yaw"], math.dist(c["a"], c["b"]), c["width"]), name=c["name"], z0=z, z1=z + h,
                        entry=CHOICES["interiors"]))
    for st in L.stairs:
        if st.get("well") is not None:
            w = st["well"]
            out.append(dict(E.box(w["c"], w["yaw"], w["w"], w["d"]), name=st["name"], z0=w["z0"], z1=w["z1"],
                            entry=CHOICES["interiors"]))
    for ring, nm in ((L.pit, "Stage pit"), (L.hub, "Hub")):
        r_in = min(math.dist(ring["c"], q) for q in ring["inner"])
        out.append(dict(E.box(ring["c"], 0.0, 2 * r_in, 2 * r_in), name=nm, z0=ring["z0"], z1=ring["z1"],
                        entry=CHOICES["interiors"]))
    return out


def spaces(L):
    """Every space as (name, clear poly, its wall's thickness, z0 slab bottom, z1 roof top, level)."""
    H = L.H
    out = []
    for r in L.rooms:
        zb, zt = level_z(L, r["level"])[:2]
        zt = r.get("top", zt)
        if r.get("floor") is not None:
            zb = r["floor"] - FINISH_T - SLAB_T
        out.append((r["name"], rpoly(r), L.RWT, zb, zt, r["level"]))
    for c in L.corridors:
        zb, zt = level_z(L, c["level"])[:2]
        out.append((c["name"], cpoly(c), L.WT, zb, c.get("top", zt), c["level"]))
    for st in L.stairs:
        if st.get("well") is not None:
            w = st["well"]
            out.append((st["name"], box_poly(w), L.RWT, w["z0"] - FINISH_T - SLAB_T, w["z1"], st["level"]))
    for lf in L.lifts:
        zs = [s[1] for s in lf["stops"]]
        w, d = (lf["face"], lf["deep"]) if abs(lf["door_yaw"]) == 90 else (lf["deep"], lf["face"])
        out.append((lf["id"], rect_poly(lf["c"], 0, w - 2 * L.RWT, d - 2 * L.RWT), L.RWT, min(zs) - FINISH_T - SLAB_T,
                    max(zs) + lf["car"][2], "lift"))
    for rz in L.risers:
        w = rz["well"]
        out.append((f"Riser well T0{rz['compound']}", box_poly(w), L.WT, w["z0"] - FINISH_T - SLAB_T, w["z1"], "L1"))
    out.append(("pit", L.pit["inner"], L.pit["t"], H["L1Slab"], L.O["slab_under"], "L1"))
    out.append(("hub", L.hub["inner"], L.hub["t"], H["L2Slab"], H["L2RoofTop"], "L2"))
    return out
