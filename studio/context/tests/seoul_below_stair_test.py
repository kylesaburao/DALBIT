#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_below_stair.py and seoul_below_pit.py (brief 42, s5's stairs, the stage pit and
the hub) on synthetic records: a
square spiral round an 8.7 x 9 stud core from L1 (-20) to under the DJ deck (its well to the deck's underside,
7.33), 8 wide flights with corner landings, inside a 60-gon pit wall of r 26.7 with four gallery openings; a
20-riser switchback 12 wide (L2 to L1) round a one-stud eye; a straight 20-riser concourse stair 12 wide (L1 to the
concourse at 0). Built into the shared RowWriter (seoul_rows.py) through the kit (seoul_below_kit.py), it checks:
every finish a basement Palette entry and every flag known, every part with a Meta, no two solid parts overlapping
(kit.overlaps), each tread exactly a house riser above the last, DOOR_H clear over every tread and landing, every
open edge over a drop guarded, the sloped guards inside their plumb-ended bands, the pit wall between its two
inscribed 60-gons with its outer vertices on r + t/2, a threshold wedge at the opening onto a lower gallery, the
hub's roof, ceiling and sump cover, the hub roof's slab strips running the pit floor's way, no core block's face on
another part's plane, nothing but the top treads over a well's head, and part counts per model; it
prints the parts and lights per stair. A second build, a spiral with no well arriving through the deck (its head the
deck's underside, its last step a single riser of no run onto the deck top and a landing there, as
seoul_below_routes lays the stage spiral out), checks that no landing is built at the deck top, that nothing of it
stands over the deck top and that the flight guards and cap rails clipped at its head stay at or under it. A third,
a three-flight stair whose two lower flights stand either side of a spine (the well's `spine`, a lobby stair's),
checks the spine's wall rises from the well's floor to its z and that the flights' sides on it carry no guard, as
against the same stair without the spine. A fourth, a solid flight in front of a lift's door, checks that
seoul_below_fitchecks.exit_blockers finds the door blocked by it, clear without it, and finds a missing floor and a floor
at the stop's level. Exits nonzero on a failure. Run from the repo root:
    python3 studio/context/tests/seoul_below_stair_test.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_below_kit as kit  # noqa: E402
import seoul_below_pit as pit  # noqa: E402
import seoul_below_stair as stair  # noqa: E402
import seoul_rows as sr  # noqa: E402
import seoul_plan  # noqa: E402
import seoul_below_fitchecks as fc  # noqa: E402

TOL = 1e-3
MODEL_CAP = 1000  # the contract's "each at most about 1,000 parts"
results = []


def check(label, ok, detail=""):
    results.append(ok)
    print("%s %s%s" % ("PASS" if ok else "FAIL", label, "" if ok else ": " + str(detail)[:600]))


# ---------------------------------------------------------------- the kit (house() carries every stair value)

K = kit
H = K.house()
R, DOOR_H, SLAB = H["STAIR_RISER"], H["DOOR_H"], H["LANDING_SLAB"]

# ---------------------------------------------------------------- synthetic records

M = seoul_plan.M_PER_STUD  # metres a stud, for the archive's metre figures below
PIT_C = (100.0, 50.0)
CORE_W, CORE_D, FLIGHT_W = 8.7, 9.0, 8.0     # the core and 8-wide flights (answer 45 corrected)
CORE_YAW = 15.0                               # turned, so frames are exercised
Z_L1, Z_L2, DECK_UNDER, DECK_TOP = -20.0, -40.0, 2.2 / M, 2.5 / M


def spiral():
    """Seven flights of four risers round the core, corner landings, -20 to +7 (27 risers; the deck's top 8.33 isn't
    whole risers over L1), the well to the deck's underside."""
    hw, hd = CORE_W / 2, CORE_D / 2
    ow, od = hw + FLIGHT_W / 2, hd + FLIGHT_W / 2  # the flights' centre lines and the corner landings' centres
    f = kit.Frame(PIT_C[0], PIT_C[1], 0.0, CORE_YAW)
    corners = [(-ow, -od), (ow, -od), (ow, od), (-ow, od)]
    sides = [((-hw, -od), (hw, -od)), ((ow, -hd), (ow, hd)), ((hw, od), (-hw, od)), ((-ow, hd), (-ow, -hd))]
    flights, landings, z = [], [], Z_L1
    plan = [4, 4, 4, 4, 4, 4, 3]
    for i, n in enumerate(plan):
        c = corners[i % 4]
        landings.append(dict(cx=f.pt(*c)[0], cy=f.pt(*c)[1], yaw=CORE_YAW, w=FLIGHT_W, d=FLIGHT_W, z=z))
        a, b = sides[i % 4]
        if n < 4:  # a shorter last flight: n - 1 treads of the house's tread from a
            L = math.hypot(b[0] - a[0], b[1] - a[1])
            t = (n - 1) * H["STAIR_TREAD"] / L
            b = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
        flights.append(dict(a=list(f.pt(*a)), b=list(f.pt(*b)), width=FLIGHT_W, z0=z, z1=z + n * R, risers=n))
        z += n * R
    well = dict(cx=PIT_C[0], cy=PIT_C[1], yaw=CORE_YAW, w=CORE_W + 2 * FLIGHT_W, d=CORE_D + 2 * FLIGHT_W, z0=Z_L1,
                z1=DECK_UNDER)
    core = dict(cx=PIT_C[0], cy=PIT_C[1], yaw=CORE_YAW, w=CORE_W, d=CORE_D)
    return dict(name="StageSpiral", kind="spiral", flights=flights, landings=landings, well=well, core=core)


def switchback():
    """L2 to L1: two flights of ten 12 wide round a one-stud eye, a mid landing and the top landing over the foot."""
    c, yaw, W, eye, T = (300.0, 0.0), 90.0, 12.0, 1.0, H["STAIR_TREAD"]
    run = 9 * T
    deep = W  # why: landings a flight's width deep, as the house's turn
    f = kit.Frame(c[0], c[1], 0.0, yaw)
    vc = W / 2 + eye / 2
    fl = [dict(a=list(f.pt(-run / 2, -vc)), b=list(f.pt(run / 2, -vc)), width=W, z0=Z_L2, z1=Z_L2 + 10, risers=10),
          dict(a=list(f.pt(run / 2, vc)), b=list(f.pt(-run / 2, vc)), width=W, z0=Z_L2 + 10, z1=Z_L1, risers=10)]
    wd = 2 * W + eye
    ld = [dict(cx=f.pt(run / 2 + deep / 2, 0)[0], cy=f.pt(run / 2 + deep / 2, 0)[1], yaw=yaw, w=deep, d=wd, z=-30.0),
          dict(cx=f.pt(-run / 2 - deep / 2, 0)[0], cy=f.pt(-run / 2 - deep / 2, 0)[1], yaw=yaw, w=deep, d=wd, z=Z_L1)]
    well = dict(cx=c[0], cy=c[1], yaw=yaw, w=run + 2 * deep, d=wd, z0=Z_L2, z1=Z_L1 + DOOR_H + 2)
    return dict(name="StairL2East", kind="switchback", flights=fl, landings=ld, well=well, core=None)


def straight():
    """L1 to the concourse (0): one flight of twenty 12 wide, a flight-wide foot, arriving through the slab."""
    c, yaw, W, T = (500.0, -100.0), 180.0, 12.0, H["STAIR_TREAD"]
    run, foot = 19 * T, W
    f = kit.Frame(c[0], c[1], 0.0, yaw)
    u0 = -(run + foot) / 2 + foot
    fl = [dict(a=list(f.pt(u0, 0)), b=list(f.pt(u0 + run, 0)), width=W, z0=Z_L1, z1=0.0, risers=20)]
    well = dict(cx=c[0], cy=c[1], yaw=yaw, w=run + foot, d=W, z0=Z_L1, z1=-0.5 / M)
    return dict(name="StairArrival", kind="straight", flights=fl, landings=[], well=well, core=None)


PIT = dict(cx=PIT_C[0], cy=PIT_C[1], r=8.0 / M, t=0.5 / M, z0=Z_L1, z1=-0.5 / M, sides=60, vertex_yaw=0.0,
           openings=[dict(yaw=0.0, width=12.0, height=12.0, to="GalleryEast"), dict(yaw=90.0, width=8.0, height=DOOR_H),
                     dict(yaw=200.0, width=8.0, height=DOOR_H), dict(yaw=287.0, width=12.0, height=12.0)])
LIFT_FAR = dict(shaft=dict(cx=-1000.0, cy=-1000.0, yaw=0.0, w=13.0, d=13.0), door_yaw=0.0)  # no stair near its door
LIFTS = [dict(LIFT_FAR, id="Stage", stops=[dict(key="L1", ko="지하 1층", en="LEVEL B1", z=Z_L1),
                                 dict(key="Deck", ko="무대", en="STAGE", z=2.5 / M)]),
         dict(LIFT_FAR, id="Goods", stops=[dict(key="L2", ko="지하 2층", en="LEVEL B2", z=Z_L2),
                                 dict(key="L1", ko="지하 1층", en="LEVEL B1", z=Z_L1),
                                 dict(key="Street", ko="광장", en="PLAZA", z=0.0)])]
STAIRS = [spiral(), switchback(), straight()]
# the gallery east of the pit, its floor a third of a riser under the pit's (as the real pit over L1)
STEP = H["STAIR_RISER"] / 3
CORRIDORS = [dict(name="GalleryEast", z=Z_L1 - STEP), dict(name="HubEast", z=Z_L2)]
# the hub: Pit-shaped at L2 far from the rest, its roof's top under L1, one opening level with its corridor (no
# threshold), a sump at its middle
HUB_C = (100.0, 400.0)
HUB_TOP = Z_L1 - 1.7  # why: the real hub's roof top, L1's lowest slab underside
HUB = dict(PIT, cx=HUB_C[0], cy=HUB_C[1], z0=Z_L2, z1=HUB_TOP,
           openings=[dict(yaw=0.0, width=12.0, height=DOOR_H, to="HubEast")])
SUMP = dict(name="HubSump", cx=HUB_C[0], cy=HUB_C[1], yaw=0.0, w=6.0, d=6.0, z0=Z_L2 - 5.7, z1=Z_L2)
LAYOUT = dict(Stairs=STAIRS, Pit=PIT, Hub=HUB, Lifts=LIFTS, Corridors=CORRIDORS, Drainage=dict(Sumps=[SUMP]))

# ---------------------------------------------------------------- build

w = sr.RowWriter()
stair.build(None, LAYOUT, w, K)
pit.build(None, LAYOUT, w, K)
N = w.count()
RD = sr.reader(w.tables())  # every row read back through the reader, never tables() cells
tabs = RD.decoded()
rows = tabs[sr.KEY_PARTS]
P = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}
models = tabs[sr.KEY_MODELS]
lights = tabs[sr.KEY_LIGHTS]
check("one model a stair, the pit and the hub", len(models) == len(STAIRS) + 2, len(models))

# ---------------------------------------------------------------- column geometry (independent of the module)


def axes(row):
    """A part's centre, unit axes (X, Y vertical-local, Z) and half sizes, from the writer's corners()."""
    pts = sr.corners(row)
    if row[0] == "wedge":  # (x-,y-,z+),(x-,y+,z+),(x+,y-,z+),(x+,y+,z+),(x-,y-,z-),(x+,y-,z-)
        ex, ey, ez = sub(pts[2], pts[0]), sub(pts[1], pts[0]), sub(pts[0], pts[4])
        origin = pts[4]
    else:
        ex, ey, ez = sub(pts[4], pts[0]), sub(pts[2], pts[0]), sub(pts[1], pts[0])
        origin = pts[0]
    hx, hy, hz = norm(ex) / 2, norm(ey) / 2, norm(ez) / 2
    centre = tuple(origin[k] + ex[k] / 2 + ey[k] / 2 + ez[k] / 2 for k in range(3))
    return centre, (unit(ex), unit(ey), unit(ez)), (hx, hy, hz)


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def norm(a):
    return math.sqrt(a[0] ** 2 + a[1] ** 2 + a[2] ** 2)


def unit(a):
    n = norm(a)
    return (a[0] / n, a[1] / n, a[2] / n)


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


SOLIDS = []
for i, row in enumerate(rows):
    if "d" not in row[P["flags"]]:
        pts = sr.corners(row)
        SOLIDS.append((i + 1, row, axes(row), (min(p[0] for p in pts), max(p[0] for p in pts),
                                               min(p[1] for p in pts), max(p[1] for p in pts),
                                               min(p[2] for p in pts), max(p[2] for p in pts))))


def column(x, y):
    """The z intervals of solid parts along the vertical line at (x, y)."""
    out = []
    for idx, row, (c, ax, hs), bb in SOLIDS:
        if not (bb[0] - TOL <= x <= bb[1] + TOL and bb[2] - TOL <= y <= bb[3] + TOL):
            continue
        lo, hi = -math.inf, math.inf
        p0 = (x - c[0], y - c[1], -c[2])  # the line's point at z 0, from the centre; direction (0, 0, 1)
        cons = []  # a . p(z) <= b, p(z) = p0 + z e_z, in local coords
        for k in range(3):
            a0, a1 = dot(p0, ax[k]), ax[k][2]
            cons.append((a0, a1, hs[k]))
            cons.append((-a0, -a1, hs[k]))
        if row[0] == "wedge":  # the hypotenuse: (Y + hy) / 2hy <= (Z + hz) / 2hz
            hy, hz = hs[1], hs[2]
            ya0, ya1 = dot(p0, ax[1]), ax[1][2]
            za0, za1 = dot(p0, ax[2]), ax[2][2]
            cons.append(((ya0 / (2 * hy) - za0 / (2 * hz)), (ya1 / (2 * hy) - za1 / (2 * hz)), 0.0))
        ok = True
        for a0, a1, b in cons:  # a0 + a1 z <= b
            if abs(a1) < 1e-12:
                if a0 > b + 1e-9:
                    ok = False
                    break
                continue
            zb = (b - a0) / a1
            lo, hi = (lo, min(hi, zb)) if a1 > 0 else (max(lo, zb), hi)
        if ok and hi - lo > 1e-6:
            out.append((lo, hi, idx))
    return out


# ---------------------------------------------------------------- checks


def fin(r):
    """A part's finish without its tone suffix (the kit's board-formed courses are toned, seoul_rows' "@<step>")."""
    return r[P["finish"]].split(sr.FINISH_TONE_SEP)[0]



palette = {"P:" + e for e in kit.PALETTE_OK}
bad_fin = [i + 1 for i, r in enumerate(rows) if fin(r) not in palette or not sr.is_finish(r[P["finish"]])]
check("every finish a basement Palette entry", not bad_fin, bad_fin[:10])
bad_flag = [i + 1 for i, r in enumerate(rows) if set(r[P["flags"]]) - set(sr.FLAGS)]
check("every flag known", not bad_flag, bad_flag[:10])
no_meta = [i + 1 for i, r in enumerate(rows) if r[P["meta"]] == 0]
check("every part has a Meta", not no_meta, no_meta[:10])
ov = kit.overlaps(w)
check("no overlapping solid parts", not ov, [(a, b, round(d, 3), rows[a - 1][:4], rows[b - 1][:4]) for a, b, d in ov[:5]])

Hs = stair._house(K)
surfs_of = {}
for st in STAIRS:
    ss = stair.surfaces(st, Hs, kit.Frame)
    floor_z = st["well"]["z0"]
    for s in ss:
        s.floor_z = floor_z
    stair.settle(ss, floor_z, Hs)
    surfs_of[st["name"]] = ss

# risers: the solid top under each tread's middle on the walking line is the tread
bad = []
for st in STAIRS:
    for s in surfs_of[st["name"]]:
        if s.kind != stair.SURF_FLIGHT:
            continue
        g = s.fl
        for k in range(1, g["n"]):
            x, y = s.f.pt((k - 0.5) * g["T"], 0.0)
            tops = [hi for lo, hi, _ in column(x, y) if hi <= g["z1"] + TOL]
            want = g["z0"] + k * R
            if not tops or abs(max(tops) - want) > TOL:
                bad.append((st["name"], s.name, k, max(tops) if tops else None, want))
check("every tread exactly a house riser over the last (STAIR_RISER %s)" % R, not bad, bad[:6])


def walking_points(s, inset):
    """(x, y, z) over a tread's or landing's walking area, inset from its sides."""
    pts = []
    if s.kind == stair.SURF_FLIGHT:
        us = [(k - 0.5) * s.fl["T"] for k in range(1, s.fl["n"])]
    else:
        m = max(2, int((s.u1 - s.u0) // 2))
        us = [s.u0 + inset + (s.u1 - s.u0 - 2 * inset) * i / (m - 1) for i in range(m)]
    m = max(2, int((s.v1 - s.v0) // 2))
    vs = [s.v0 + inset + (s.v1 - s.v0 - 2 * inset) * i / (m - 1) for i in range(m)]
    for u in us:
        for v in vs:
            x, y = s.f.pt(u, v)
            pts.append((x, y, s.z_at_u(u)))
    return pts


# headroom: nothing solid from just over the walking surface to DOOR_H over it (sides inset by the cap rail's reach)
bad = []
for st in STAIRS:
    for s in surfs_of[st["name"]]:
        if s.kind == stair.SURF_FLOOR:
            continue
        for x, y, z in walking_points(s, H["CAP_RAIL_W"]):
            hit = [(lo, hi, idx) for lo, hi, idx in column(x, y) if lo < z + DOOR_H - TOL and hi > z + TOL]
            if hit:
                bad.append((st["name"], s.name, round(x, 2), round(y, 2), z, hit[:2]))
check("DOOR_H %s clear over every tread and landing" % DOOR_H, not bad, bad[:4])

# open edges: just past each flight side and landing edge, at half a balustrade over the walking height, either a
# solid (wall, guard, rising flight) or the core, or ground within a riser below
g_t, cs, bal = H["GLASS_T"], H["COPLANAR_SET"], H["BALUSTRADE_H"]
bad, checked = [], 0
for st in STAIRS:
    core = st.get("core")
    cf = kit.Frame(core["cx"], core["cy"], 0, core["yaw"]) if core else None
    head = st["well"]["z1"]
    for s in surfs_of[st["name"]]:
        if s.kind == stair.SURF_FLOOR or (s.kind == stair.SURF_LANDING and abs(s.z0 - s.floor_z) < TOL):
            continue
        for name, a, b, o in stair.edges(s):
            L = math.hypot(b[0] - a[0], b[1] - a[1])
            n = int(L / 0.25)
            for i in range(1, n):
                t = i / n
                u, v = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                z = s.z_at_u(u)
                if z + bal > head:
                    continue  # over the well's head: the upper floor's opening
                off = cs + g_t / 2
                x, y = s.f.pt(u + o[0] * off, v + o[1] * off)
                checked += 1
                if cf is not None:
                    cu, cv = stair._local(cf, x, y)
                    if abs(cu) <= core["w"] / 2 and abs(cv) <= core["d"] / 2:
                        continue
                col = column(x, y)
                zm = z + bal / 2
                if any(lo <= zm <= hi for lo, hi, _ in col):
                    continue
                ground = max([hi for lo, hi, _ in col if hi <= z + R + TOL], default=-math.inf)
                if z - ground <= R + TOL:
                    continue
                bad.append((st["name"], s.name, name, round(u, 2), z, ground))
check("every open edge over a drop guarded (%d edge points)" % checked, not bad, bad[:6])

# sloped guards inside their plumb-ended bands (catches a wedge rolled the wrong way into the air)
bad = []
glass = [i for i, r in enumerate(rows) if fin(r) == kit.FIN["glass"] and "d" not in r[P["flags"]]]
for st in STAIRS:
    for s in surfs_of[st["name"]]:
        if s.kind != stair.SURF_FLIGHT:
            continue
        g = s.fl
        for i in glass:
            pts = sr.corners(rows[i])
            loc = [stair._local(s.f, p[0], p[1]) + (p[2],) for p in pts]
            if not all(-TOL <= q[0] <= g["L"] + TOL and g["W"] / 2 - TOL <= abs(q[1]) <= g["W"] / 2 + cs + g_t + TOL
                       for q in loc):
                continue
            for q in loc:
                zn = s.nose(q[0])
                if not (zn - R - SLAB - TOL <= q[2] <= zn + bal + TOL):
                    bad.append((st["name"], s.name, i + 1, tuple(round(c, 3) for c in q)))
                    break
check("sloped glass inside its plumb-ended band", not bad, bad[:4])

# nothing over a well's head but the top flight's treads and nosings
bad = []
model_of = {}
for k, st in enumerate(STAIRS):
    model_of[k + 1] = st
for i, r in enumerate(rows):
    st = model_of.get(r[P["model"]])
    if st is None:
        continue
    top = max(p[2] for p in sr.corners(r))
    if top <= st["well"]["z1"] + TOL:
        continue
    last = surfs_of[st["name"]][len(st["flights"]) - 1]
    cx, cy = r[P["cx"]], r[P["cy"]]
    u, v = stair._local(last.f, cx, cy)
    if not (-TOL - H["DIFFUSER_T"] <= u <= last.fl["L"] + TOL and abs(v) <= last.fl["W"] / 2 + TOL
            and fin(r) in (kit.FIN["wall"], kit.FIN["glow"])) and fin(r) != kit.FIN["ceiling"]:
        bad.append((st["name"], i + 1, r[0], fin(r), round(top, 2)))
check("nothing over a well's head but the top treads", not bad, bad[:5])

# every stair part inside its well's envelope: the clear rect grown by its wall, a fit-out stand-off and a plate (the
# foot's level plate stands on the outer face), from under its floor slab to over its ceiling (the top treads over a
# head are the check above's)
bad = []
grow = H["CORE_WALL"] + H["FIT_OFF"] + H["SIGN_T"] + TOL
for i, r in enumerate(rows):
    st = model_of.get(r[P["model"]])
    if st is None:
        continue
    wl = st["well"]
    wf = kit.Frame(wl["cx"], wl["cy"], 0.0, wl["yaw"])
    z_lo, z_hi = wl["z0"] - H["FINISH_T"] - SLAB - TOL, wl["z1"] + SLAB + TOL
    for p in sr.corners(r):
        u, v = stair._local(wf, p[0], p[1])
        if abs(u) > wl["w"] / 2 + grow or abs(v) > wl["d"] / 2 + grow or p[2] < z_lo or \
                (p[2] > z_hi and fin(r) not in (kit.FIN["wall"], kit.FIN["glow"])):
            bad.append((st["name"], i + 1, r[0], fin(r), tuple(round(c, 2) for c in (u, v, p[2]))))
            break
check("every stair part inside its well's envelope", not bad, bad[:5])

# the pit wall: between the inscribed 60-gons, its outer vertices on r + t/2
pit_model = len(STAIRS) + 1
rg = stair.ring(PIT)
ap_in = rg["ri"] * math.cos(rg["half"])
bad, on_vertex, core_blocks = [], set(), []
for i, r in enumerate(rows):
    if r[P["model"]] != pit_model or fin(r) != kit.FIN["wall"] or r[P["cz"]] < PIT["z0"]:
        continue  # the wall, not the slab under the floor
    if math.hypot(r[P["cx"]] - PIT_C[0], r[P["cy"]] - PIT_C[1]) <= TOL:
        core_blocks.append(r)  # the spiral's core, not the wall
        continue
    for p in sr.corners(r):
        d = math.hypot(p[0] - PIT["cx"], p[1] - PIT["cy"])
        if not (ap_in - TOL <= d <= rg["ro"] + TOL):
            bad.append((i + 1, r[0], round(d, 4)))
            break
        if abs(d - rg["ro"]) <= TOL:
            on_vertex.add((round(p[0], 2), round(p[1], 2)))
check("pit wall between its inscribed 60-gons", not bad, bad[:5])
core_zs = [q[2] for r in core_blocks for q in sr.corners(r)]
check("the spiral's core is one block from the floor's slab to the pit's top",
      len(core_blocks) == 1 and abs(min(core_zs) - (PIT["z0"] - H["FINISH_T"] - H["LANDING_SLAB"])) <= TOL
      and abs(max(core_zs) - PIT["z1"]) <= TOL, len(core_blocks))
check("pit wall's outer vertices on r + t/2 (%d of %d)" % (len(on_vertex), rg["n"]), len(on_vertex) == rg["n"],
      len(on_vertex))
inner_floor = [r for r in rows if r[P["model"]] == pit_model and fin(r) == kit.FIN["floor"]]
area = sum(r[P["sx"]] * r[P["sy"]] for r in inner_floor)
poly_area = 0.5 * rg["n"] * rg["ri"] ** 2 * math.sin(2 * rg["half"])
core_area = CORE_W * CORE_D
check("pit floor covers the inner 60-gon less the core", area >= poly_area - core_area - TOL,
      (round(area, 1), round(poly_area - core_area, 1)))

# models and counts
counts = {}
for r in rows:
    counts[r[P["model"]]] = counts.get(r[P["model"]], 0) + 1
lit = {}
for lt in lights:
    m = rows[lt[0] - 1][P["model"]]
    lit[m] = lit.get(m, 0) + 1
names = [st["name"] for st in STAIRS] + [pit.PIT_MODEL, pit.HUB_MODEL]
for k, nm in enumerate(names):
    print("  %-14s parts %5d  lights %3d" % (nm, counts.get(k + 1, 0), lit.get(k + 1, 0)))
print("  %-14s parts %5d  lights %3d" % ("total", N, len(lights)))
big = [(names[k - 1], c) for k, c in counts.items() if c > MODEL_CAP]
check("every model at most %d parts" % MODEL_CAP, not big, big)
signs = tabs[sr.KEY_SIGNS]
check("no middle dot in any sign", all(sr.MIDDLE_DOT not in s[2] for s in signs), "")
check("exit and level signs placed", len(signs) >= 2 * (len(STAIRS) + len(PIT["openings"])), len(signs))

# the thresholds: one wedge at the opening onto the lower gallery, from the wall's outer face, rising the step
pit_wedges = [r for r in rows if r[P["model"]] == pit_model and r[0] == "wedge" and fin(r) == kit.FIN["floor"]]
check("one threshold wedge, at the opening onto the lower gallery", len(pit_wedges) == 1, len(pit_wedges))
if len(pit_wedges) == 1:
    zs = [p[2] for p in sr.corners(pit_wedges[0])]
    near = min(p[0] - PIT["cx"] for p in sr.corners(pit_wedges[0]))  # along the opening's radial line (yaw 0)
    high = [p for p in sr.corners(pit_wedges[0]) if abs(p[2] - Z_L1) < TOL]
    check("the threshold's high edge is against the pit", all(abs(p[0] - PIT["cx"] - near) < TOL for p in high),
          [round(p[0] - PIT["cx"], 2) for p in high])
    check("the threshold rises from the gallery's floor to the pit's, from the outer face",
          abs(min(zs) - (Z_L1 - STEP)) < TOL and abs(max(zs) - Z_L1) < TOL
          and abs(near - pit.outer_reach(PIT, rg, 0.0)) < TOL,
          (round(min(zs), 3), round(max(zs), 3), round(near, 3)))
# the hub: its walls under its roof, the roof slab's top at z1, the sump's cover flush with the floor, no threshold
hub_model = len(STAIRS) + 2
hub_rows = [r for r in rows if r[P["model"]] == hub_model]
tops = [max(p[2] for p in sr.corners(r)) for r in hub_rows]
check("the hub's roof tops out at its z1", abs(max(tops) - HUB_TOP) < TOL, round(max(tops), 3))
covers = [r for r in hub_rows if fin(r) == kit.FIN["grate"]]
check("the hub's sump has a grate cover flush with the floor", len(covers) == 1 and
      abs(max(p[2] for p in sr.corners(covers[0])) - Z_L2) < TOL, len(covers))
check("the hub has a ceiling", any(fin(r) == kit.FIN["ceiling"] for r in hub_rows), "")
# the two slabs' strips run one way, so a pit strip's end never meets a hub strip crossing under it
pit_slab_yaws = {r[P["yaw"]] % 180.0 for r in rows if r[P["model"]] == pit_model and fin(r) == kit.FIN["slab"]
                 and r[P["cz"]] < PIT["z0"]}
hub_slab_yaws = {r[P["yaw"]] % 180.0 for r in hub_rows if fin(r) == kit.FIN["slab"]
                 and abs(max(p[2] for p in sr.corners(r)) - HUB_TOP) < TOL}
check("the hub roof's slab strips run the pit floor's way", pit_slab_yaws == hub_slab_yaws and len(hub_slab_yaws) == 1,
      (pit_slab_yaws, hub_slab_yaws))
check("no threshold at the hub's level opening", not any(r[0] == "wedge" and fin(r) == kit.FIN["floor"]
                                                         for r in hub_rows), "")

# ---------------------------------------------------------------- a spiral through the deck (no well, a head)


def deck_spiral():
    """The stage spiral as the layout records it: no well, its head the deck's underside; flights of four risers round
    the core from a whole number of risers under the deck top, the last arriving at a corner landing a riser under it,
    then a single riser of no run onto the deck top and a landing at the next corner on the deck top itself."""
    hw, hd = CORE_W / 2, CORE_D / 2
    ow, od = hw + FLIGHT_W / 2, hd + FLIGHT_W / 2
    f = kit.Frame(DECK_C[0], DECK_C[1], 0.0, CORE_YAW)
    corners = [(-ow, -od), (ow, -od), (ow, od), (-ow, od)]
    sides = [((-hw, -od), (hw, -od)), ((ow, -hd), (ow, hd)), ((hw, od), (-hw, od)), ((-ow, hd), (-ow, -hd))]
    plan = [4, 4, 4, 4, 4, 4, 3]
    z = DECK_TOP - (sum(plan) + 1) * R
    flights, landings = [], []
    for i, n in enumerate(plan):
        c = corners[i % 4]
        landings.append(dict(cx=f.pt(*c)[0], cy=f.pt(*c)[1], yaw=CORE_YAW, w=FLIGHT_W, d=FLIGHT_W, z=z))
        a, b = sides[i % 4]
        if n < 4:  # a shorter last flight: n - 1 treads of the house's tread from a
            L = math.hypot(b[0] - a[0], b[1] - a[1])
            t = (n - 1) * H["STAIR_TREAD"] / L
            b = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
        flights.append(dict(a=list(f.pt(*a)), b=list(f.pt(*b)), width=FLIGHT_W, z0=z, z1=z + n * R, risers=n))
        z += n * R
    k = len(plan)
    c = corners[k % 4]
    landings.append(dict(cx=f.pt(*c)[0], cy=f.pt(*c)[1], yaw=CORE_YAW, w=FLIGHT_W, d=FLIGHT_W, z=z))
    edge = list(f.pt(*sides[k % 4][0]))
    flights.append(dict(a=edge, b=list(edge), width=FLIGHT_W, z0=z, z1=z + R, risers=1))
    c = corners[(k + 1) % 4]
    landings.append(dict(cx=f.pt(*c)[0], cy=f.pt(*c)[1], yaw=CORE_YAW, w=FLIGHT_W, d=FLIGHT_W, z=z + R))
    core = dict(cx=DECK_C[0], cy=DECK_C[1], yaw=CORE_YAW, w=CORE_W, d=CORE_D)
    return {"name": "DeckSpiral", "kind": "spiral", "flights": flights, "landings": landings, "core": core,
            stair.KEY_HEAD: DECK_UNDER}


DECK_C = (100.0, -300.0)   # far from the first build's stairs: its own writer
DS = deck_spiral()
check("the deck spiral's last flight arrives a riser under the deck top, at its head",
      abs(DS["flights"][-2]["z1"] - DECK_UNDER) < TOL and abs(DS["flights"][-1]["z1"] - DECK_TOP) < TOL,
      (DS["flights"][-2]["z1"], DS["flights"][-1]["z1"]))
kept = stair._without_edge_steps(DS)
check("the edge step and the landing at its top (the deck itself) dropped, the top landing kept",
      len(kept["flights"]) == len(DS["flights"]) - 1 and len(kept["landings"]) == len(DS["landings"]) - 1
      and not any(abs(ld["z"] - DECK_TOP) < TOL for ld in kept["landings"])
      and any(abs(ld["z"] - DECK_UNDER) < TOL for ld in kept["landings"]),
      ([round(ld["z"], 3) for ld in kept["landings"]]))
w2 = sr.RowWriter()
stair.build(None, dict(Stairs=[DS], Lifts=LIFTS), w2, K)
rows2 = sr.reader(w2.tables()).decoded()[sr.KEY_PARTS]
check("the deck spiral builds", len(rows2) > 0, len(rows2))
ov2 = kit.overlaps(w2)
check("no overlapping solid parts in the deck spiral", not ov2, ov2[:5])
# A: no slab under the landing on the deck top (a landing slab's top at the deck top inside that landing's rect)
top_ld = DS["landings"][-1]
lf = kit.Frame(top_ld["cx"], top_ld["cy"], 0.0, top_ld["yaw"])
slabs = []
for i, r in enumerate(rows2):
    u, v = stair._local(lf, r[P["cx"]], r[P["cy"]])
    top = max(p[2] for p in sr.corners(r))
    if fin(r) == kit.FIN["wall"] and abs(top - DECK_TOP) < TOL and abs(u) < FLIGHT_W / 2 and abs(v) < FLIGHT_W / 2:
        slabs.append((i + 1, r[0], round(top, 3)))
check("no landing built on the deck top (the deck is the upper floor)", not slabs, slabs[:5])
# B: the head stands for a well's z1, so the upper floor's opening guards its own edges: nothing over the deck top
# (the top flight ends a riser under it, so not even a tread)
over = [(i + 1, r[0], fin(r), round(max(p[2] for p in sr.corners(r)), 2)) for i, r in enumerate(rows2)
        if max(p[2] for p in sr.corners(r)) > DECK_TOP + TOL]
check("nothing of the deck spiral over the deck top (guards, rails, plates)", not over, over[:6])
# the flight guards clipped at the head: the sloped cap rail's plumb end (CAP_RAIL_H tall) stays under it
RD2 = sr.reader(w2.tables())
clip = [(i + 1, r[0], round(max(p[2] for p in sr.corners(r)), 3)) for i, r in enumerate(rows2)
        if RD2.meta(r[P["meta"]])["component"] in fc.GUARD_COMPONENTS
        and max(p[2] for p in sr.corners(r)) > DECK_UNDER + TOL]
check("every clipped guard and cap rail at or under its head", not clip, clip[:6])

# ---------------------------------------------------------------- joints, heads and planes (seoul_below_fitchecks)

# every flight's head meets a landing but those arriving on an upper floor this build doesn't hold: the first
# build's spiral and straight stair arrive through their wells' heads (the deck, the concourse)
gaps = {(n, k, own) for n, k, _, own in fc.flight_head_gaps(STAIRS, rows, DOOR_H)}
want = {("StageSpiral", len(STAIRS[0]["flights"]), False), ("StairArrival", 1, False)}
check("every flight's head meets a landing (but the two arriving on upper floors not built here)", gaps == want,
      sorted(gaps))
# a hole at a head the stair owns is its own: the switchback without its top landing
bare = dict(STAIRS[1], landings=STAIRS[1]["landings"][:1])
w4 = sr.RowWriter()
stair.build(None, dict(LAYOUT, Stairs=[bare]), w4, K)
gaps4 = [(n, k, own) for n, k, _, own in fc.flight_head_gaps([bare], sr.reader(w4.tables()).decoded()[sr.KEY_PARTS],
                                                              DOOR_H)]
check("a switchback's missing top landing is its own hole", gaps4 == [("StairL2East", 2, True)], gaps4)


def component(r, rd=RD):
    return rd.meta(r[P["meta"]])["component"] if r[P["meta"]] > 0 else None


check("no coplanar overlapping guard or cap rail faces", not fc.coplanar_guards(rows, component),
      fc.coplanar_guards(rows, component)[:5])
check("no coplanar overlapping guard or cap rail faces in the deck spiral",
      not fc.coplanar_guards(rows2, lambda r: component(r, RD2)), fc.coplanar_guards(rows2, lambda r: component(r, RD2)))
# the check finds a sliver: two glass guards on one plane, overlapping
w3 = sr.RowWriter()
m3 = w3.model("Sliver")
for x in (0.0, 1.0):
    w3.box(x, 0.0, 2.0, 2.0, H["GLASS_T"], 4.0, finish=kit.FIN["glass"], model=m3,
           meta=w3.meta("sliver", "test", stair.COMP_GUARD, "Sliver"))
RD3 = sr.reader(w3.tables())
check("the coplanar check flags two overlapping guards on one plane",
      len(fc.coplanar_guards(RD3.decoded()[sr.KEY_PARTS], lambda r: component(r, RD3))) >= 1, "")

# a stair core's block: clear of the pit round it, and the check finds a part sharing one of its faces' planes
core_rows = [r for r in rows if component(r) == pit.COMP_CORE]
core_flush = fc.coplanar_core(core_rows, fc.without_interiors(RD, rows))
check("one core block, no face on another part's plane", len(core_rows) == 1 and not core_flush, core_flush[:5])
w5 = sr.RowWriter()
m5 = w5.model("Flush")
w5.box(0.0, 0.0, 2.0, 4.0, 4.0, 4.0, finish=kit.FIN["wall"], model=m5, meta=w5.meta("flush", "test", pit.COMP_CORE, "Flush"))
w5.box(2.5, 0.0, 2.0, 2.0, 4.0, 2.0, finish=kit.FIN["wall"], model=m5, meta=w5.meta("flush", "test", "wall", "Flush"))
w5.box(0.0, 0.0, 6.5, 4.0, 4.0, 1.0, finish=kit.FIN["wall"], model=m5, meta=w5.meta("flush", "test", "wall", "Flush"))
rows5 = sr.reader(w5.tables()).decoded()[sr.KEY_PARTS]
flush5 = fc.coplanar_core(rows5[:1], rows5)
check("the core check flags a part with a face on the block's plane, not one apart",
      {j for _, j, _ in flush5} == {2}, flush5)

# the switchback's eye: the mid landing's cap rail ramps from the arriving flight's cap rail to the leaving one's,
# each taken at the landing guard's plane (the plane COPLANAR_SET plus half the glass off the landing's edge)
sb = STAIRS[1]
z_mid, T_sb = sb["flights"][0]["z1"], H["STAIR_TREAD"]
plane = H["COPLANAR_SET"] + H["GLASS_T"] / 2
z_arr = z_mid + H["BALUSTRADE_H"] - plane * R / T_sb
z_dep = z_mid + R + H["BALUSTRADE_H"] + plane * R / T_sb
sb_model = 2
flight_roll = math.degrees(math.atan(R / T_sb))
ramp = [p[2] for r in rows if r[P["model"]] == sb_model and component(r) == stair.COMP_CAPRAIL
        and min(abs(abs(r[P["roll"]]) - a) for a in (0.0, flight_roll, 180.0 - flight_roll)) > 1.0
        for p in sr.corners(r)]   # the ramp's parts: neither level nor within a degree of the flights' slope
check("the eye's cap rail ramps from the arriving cap rail to the leaving one",
      bool(ramp) and abs(min(ramp) - z_arr) < 2 * TOL and abs(max(ramp) - (z_dep + H["CAP_RAIL_H"])) < 2 * TOL,
      (round(min(ramp), 3), round(max(ramp), 3), round(z_arr, 3), round(z_dep + H["CAP_RAIL_H"], 3)) if ramp else 0)
# a level plate under a low head: AVATAR_H up when there is room, under the wall rail below it, none at the head
pz = stair.plate_z
check("a level plate stands AVATAR_H over its landing under a high head", pz(0.0, 100.0, H) == H["AVATAR_H"],
      pz(0.0, 100.0, H))
low = pz(0.0, H["BALUSTRADE_H"] + 0.5, H)
check("under a low head the plate comes under the wall rail",
      low is not None and low + stair.plate_h(H) < H["BALUSTRADE_H"] - H["CAP_RAIL_H"], low)
check("a landing at the head has no plate (by rule)", pz(5.0, 5.0, H) is None, pz(5.0, 5.0, H))



def three_flight(spine):
    """L1 (-20) to 0: a top flight and a middle one of eight under the head, the lowest of four beyond the spine (the
    middle flight's other side), a mid landing at the drum end and the far landing across the well past the top
    flight's head line, every strip 8 wide, the spine and the eye CORE_WALL wide (seoul_below_slots.three_flight)."""
    W, t, T = 8.0, H["CORE_WALL"], H["STAIR_TREAD"]
    f = kit.Frame(900.0, 0.0, 0.0, 0.0)
    v_low, v_mid, v_top = W / 2, W + t + W / 2, 2 * W + 2 * t + W / 2      # the strips' centres from the inner wall
    d = 3 * W + 2 * t
    u_mid, u1 = W, W + 7 * T                     # the mid landing's edge, the top flight's head line
    length = u1 + W
    u_foot = u1 - 3 * T

    def p(u, v):
        return list(f.pt(u - length / 2, v - d / 2))
    fl = [dict(a=p(u_foot, v_low), b=p(u1, v_low), width=W, z0=Z_L1, z1=Z_L1 + 4, risers=4),
          dict(a=p(u1, v_mid), b=p(u_mid, v_mid), width=W, z0=Z_L1 + 4, z1=Z_L1 + 12, risers=8),
          dict(a=p(u_mid, v_top), b=p(u1, v_top), width=W, z0=Z_L1 + 12, z1=0.0, risers=8)]

    def landing(u0, ua, v0, va, z):
        c = p((u0 + ua) / 2, (v0 + va) / 2)
        return dict(cx=c[0], cy=c[1], yaw=0.0, w=ua - u0, d=va - v0, z=z)
    ld = [landing(0.0, u_mid, W + t, d, Z_L1 + 12), landing(u1, length, 0.0, d, Z_L1 + 4),
          landing(u_foot - W, u_foot, 0.0, W, Z_L1)]
    well = dict(cx=f.pt(0, 0)[0], cy=f.pt(0, 0)[1], yaw=0.0, w=length, d=d, z0=Z_L1, z1=-1.5)
    if spine:
        well[stair.SPINE] = [{stair.SP_V: W + t / 2 - d / 2, stair.SP_S0: -length / 2, stair.SP_S1: u1 - length / 2,
                              stair.SP_Z: 0.0}]
    return dict(name="StairThree", kind="switchback", flights=fl, landings=ld, well=well, core=None), f, (W, t, d)


def guards_and_spine(spine):
    st, f, (W, t, d) = three_flight(spine)
    w4 = sr.RowWriter()
    stair.build(None, dict(Stairs=[st], Lifts=LIFTS), w4, K)
    rd = sr.reader(w4.tables())
    rows4 = rd.decoded()[sr.KEY_PARTS]
    guards = sum(1 for r in rows4 if component(r, rd) == stair.COMP_GUARD)
    v_sp = W + t / 2 - d / 2
    wall = [r for r in rows4 if abs(r[P["cy"]] - v_sp) < TOL]    # the frame is unturned at y 0: plan y is its v
    top = max((q[2] for r in wall for q in sr.corners(r)), default=None)
    return guards, top, kit.overlaps(w4)


g_no, _, _ = guards_and_spine(False)
g_sp, top_sp, ov4 = guards_and_spine(True)
check("a spine's wall rises from the well's floor to its z", top_sp is not None and abs(top_sp) < TOL, top_sp)
check("the flights' sides on a spine carry no guard (fewer guards than without it)", g_sp < g_no, (g_sp, g_no))
check("no two solid parts of the three-flight stair overlap", not ov4, ov4[:3])

# ---- a lift's exit behind a flight (the fourth build)
EXIT_FLOOR = 0.0
EXIT_W = 7.0          # the flight's width
EXIT_RISERS = 4
EXIT_REACH = H["STAIR_TREAD"] * (EXIT_RISERS - 1)
EXIT_SHAFT_W = 13.0   # along the door's direction: the door face stands half of it from the shaft's centre
EXIT_LANE_U = 2 * H["STAIR_TREAD"]    # the lane's middle along the flight: over its second and third treads


def exit_stair(z0):
    fl = dict(a=(0.0, 0.0), b=(0.0, -EXIT_REACH), width=EXIT_W, z0=z0, z1=z0 + EXIT_RISERS * H["STAIR_RISER"],
              risers=EXIT_RISERS)
    foot = dict(cx=40.0, cy=0.0, yaw=0.0, w=EXIT_W, d=EXIT_W, z=EXIT_FLOOR)   # the stair's floor, clear of the door
    return dict(name="ExitStair", kind="straight", flights=[fl], landings=[foot], core=None)


EXIT_LIFT = dict(id="ExitLift", shaft=dict(cx=EXIT_W / 2 + EXIT_SHAFT_W / 2, cy=-EXIT_LANE_U, yaw=180.0, w=EXIT_SHAFT_W,
                                           d=EXIT_SHAFT_W),
                 door_yaw=180.0, stops=[dict(key="PIT", ko="피트", en="PIT", z=EXIT_FLOOR)])
EXIT_Z0 = EXIT_FLOOR + H["DOOR_H"] + 2 * H["STAIR_RISER"] - H["STAIR_RISER"]   # the first tread's soffit lacks DOOR_H


def exit_rows(z0, lifts_table):
    wx = sr.RowWriter()
    stair.build(None, dict(Stairs=[exit_stair(z0)], Lifts=lifts_table), wx, K)
    return wx


rows_on = sr.reader(exit_rows(EXIT_Z0, [EXIT_LIFT]).tables()).decoded()[sr.KEY_PARTS]
stop = EXIT_LIFT["stops"][0]
blocked, _ = fc.exit_blockers(EXIT_LIFT, stop, fc._boxes(rows_on), H)
clear, floored = fc.exit_blockers(EXIT_LIFT, stop, [], H)
check("a solid flight in front of a lift's door blocks its exit", len(blocked) > 0, len(blocked))
check("with no parts its exit is clear to DOOR_H", not clear, clear)
check("no floor at the exit lane's middle is reported", not floored, floored)
floor_w = sr.RowWriter()
kit.Frame(EXIT_LIFT["shaft"]["cx"], EXIT_LIFT["shaft"]["cy"], 0.0, 0.0).box(
    floor_w, -EXIT_SHAFT_W, 0.0, EXIT_FLOOR - H["STAIR_RISER"], EXIT_SHAFT_W, EXIT_SHAFT_W, H["STAIR_RISER"],
    finish=kit.FIN["floor"], model=floor_w.model("ExitFloor"), flags=kit.FLAG_STRUCT,
    meta=kit.meta(floor_w, stair.ROLE_STAIR, 1, "floor", "ExitFloor"))
floor_rows = sr.reader(floor_w.tables()).decoded()[sr.KEY_PARTS]
_, on_floor = fc.exit_blockers(EXIT_LIFT, stop, fc._boxes(floor_rows), H)
check("a floor at the stop's level under the exit lane is found", on_floor, on_floor)

ok = all(results)
print("seoul_below_stair: %s (%d checks)" % ("PASS" if ok else "FAIL", len(results)))
sys.exit(0 if ok else 1)
