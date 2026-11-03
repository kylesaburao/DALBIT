#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_below_crew.py (brief 42, s5's crew rooms): builds a synthetic room of every
kind at the plan's sizes (each its own writer, doors on the corridor side and elsewhere, turned frames) through the
real kit (seoul_below_kit.py) and RowWriter (seoul_rows.py), and checks: every finish a basement Palette entry, every
flag known, every part with a Meta, no two solid parts overlapping (kit.overlaps), every crew piece inside its room
(the door plates on the corridor face, outside it), each model at most about 1,000 parts, seats where each kind sits
people, a bilingual plate per door (Korean over English, no middle dot), the lights each kind owes (HwaDown over
seats, Cove in HWA's coves, Panel on screens), and a grid flood fill: from every door a CLEAR_AISLE-wide path reaches
within an avatar's last steps of every seat. Prints PASS or FAIL per check and each room's parts and lights; exits
nonzero on a failure. Run from the repo root:
    python3 studio/context/tests/seoul_below_crew_test.py
"""
import math
import os
import sys
from collections import Counter, deque

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_below_crew as crew  # noqa: E402
import seoul_below_kit as kit  # noqa: E402
import seoul_rows as sr  # noqa: E402

H = crew._house(kit)
TOL = 1e-6
GRID = 0.5            # why: the flood fill's cell, the house's walk-check grid (README section 4)
AVATAR_HALF = 1.0     # why: half an R15's shoulders, the last steps' clearance into a seat
REACH = AVATAR_HALF + H["BACK_T"] + GRID  # why: an avatar steps over a seat's back or arm into it, a cell's rounding
STEP_MAX = H["STAIR_RISER"] + TOL  # why: a part no taller than one riser is a step, not an obstacle
MODEL_MAX = 1000      # rows.md: a model is a chunk of at most about 1,000 parts
results = []


def check(label, ok, detail=""):
    results.append(ok)
    print("%s %s%s" % ("PASS" if ok else "FAIL", label, "" if ok else ": " + str(detail)[:400]))


class Read:
    """The built rows read back only through seoul_rows.reader: each Meta's id, each model's name and parent, each
    light's class, each sign's text, and the reader's part, count and corners."""

    def __init__(self, writer):
        self.rd = sr.reader(writer.tables())
        t = self.rd.decoded()
        self.meta_ids = {i: m[0] for i, m in enumerate(t[sr.KEY_META], 1)}
        self.model_rows = {i: (m[0], m[1]) for i, m in enumerate(t[sr.KEY_MODELS], 1)}
        self.light_rows = [(lt[0], lt[1]) for lt in t[sr.KEY_LIGHTS]]
        self.sign_rows = [(sg[0], sg[2], sg[5]) for sg in t[sr.KEY_SIGNS]]

    def part(self, i):
        return self.rd.part(i)

    def count(self):
        return self.rd.count()

    def corners(self, i):
        return self.rd.corners(i)

    def decoded(self):
        return self.rd.decoded()


def built(rooms):
    """The crew rooms built into a fresh writer, read back."""
    writer = sr.RowWriter()
    crew.build(None, {crew.LAYOUT_ROOMS: rooms}, writer, kit)
    return Read(writer)


def door(side, s, width=None):
    return dict(side=side, s=s, width=H["DOOR_W_SINGLE"] if width is None else width, to="Corridor")


def room(name, kind, w, d, doors, yaw=0.0, cx=500.0, cy=-300.0, omit=("v-",)):
    return dict(name=name, kind=kind, level="L1", cx=cx, cy=cy, yaw=yaw, w=w, d=d, z=-20.0, h=12.0,
                doors=doors, omit=list(omit))


WIDE = H["DOOR_W_DOUBLE"]
ROOMS = [
    room("Show control", crew.KIND_SHOW, 40, 30, [door("v-", -14), door("u+", -9)], yaw=30.0, omit=()),
    room("Headliner suite", crew.KIND_HEADLINER, 30, 24, [door("v-", 0)]),
    room("Headliner suite turned", crew.KIND_HEADLINER, 30, 24, [door("u-", 4)], yaw=90.0, omit=("u-",)),
    room("DJ green room", crew.KIND_GREEN, 28, 24, [door("v-", 4)], yaw=-45.0),
    room("Green room small", crew.KIND_GREEN, 24, 20, [door("v-", -6)]),
    room("Wardrobe and makeup", crew.KIND_WARDROBE, 26, 22, [door("v-", 0)], yaw=180.0),
    room("Artist lounge", crew.KIND_ARTIST, 36, 26, [door("v-", -8)]),
    room("Staff lounge", crew.KIND_STAFF_LOUNGE, 40, 28, [door("v-", 0, WIDE)]),
    room("Canteen", crew.KIND_CANTEEN, 36, 24, [door("v-", -10), door("v+", 10)], yaw=60.0, omit=()),
    room("Changing room 1", crew.KIND_CHANGING, 24, 22, [door("v-", 0)]),
    room("Changing room 2", crew.KIND_CHANGING, 24, 22, [door("v-", 6)], yaw=270.0),
    room("First aid", crew.KIND_FIRST_AID, 22, 20, [door("v-", 0)]),
    room("Security office", crew.KIND_SECURITY, 24, 20, [door("v-", -4)]),
    room("Crew offices", crew.KIND_OFFICE, 34, 22, [door("v-", 6)]),
    room("First aid small", crew.KIND_FIRST_AID, 20, 16, [door("v-", 0)]),
    room("Security small", crew.KIND_SECURITY, 20, 16, [door("u+", 2)], yaw=15.0, omit=("u+",)),
]


def local(f, p):
    """A plan point (x, y, z) in frame f's (u, v, z - f.z)."""
    dx, dy = p[0] - f.cx, p[1] - f.cy
    c, s = math.cos(math.radians(f.a)), math.sin(math.radians(f.a))
    return (dx * c + dy * s, -dx * s + dy * c, p[2] - f.z)


def local_box(w, f, i):
    pts = [local(f, p) for p in w.corners(i)]
    return tuple(min(p[k] for p in pts) for k in range(3)) + tuple(max(p[k] for p in pts) for k in range(3))


def leaf_models(w):
    return {i for i, (name, _) in w.model_rows.items() if name == "Leaf"}


def flood(rm, w, f, seats):
    """From each door, a CLEAR_AISLE-wide walk (disc of radius A/2 on a GRID lattice) through the room, then an
    avatar's last steps (radius AVATAR_HALF) from anywhere that walk covers; each seat must lie within REACH of a
    last-steps cell. Returns {door index: [unreached seat parts]}."""
    hw, hd = rm["w"] / 2, rm["d"] / 2
    r = H["CLEAR_AISLE"] / 2
    pad = r + H["WALL_T"]
    nx, ny = int(round((2 * hw + 2 * pad) / GRID)), int(round((2 * hd + 2 * pad) / GRID))

    def centre(i, j):
        return (-hw - pad + (i + 0.5) * GRID, -hd - pad + (j + 0.5) * GRID)

    opening = []
    for d in rm["doors"]:
        clear = d["width"] - 2 * H["CASING_W"]
        side, s = d["side"], d["s"]
        if side[0] == "u":
            x = -hw if side == "u-" else hw
            opening.append((min(x, x + (pad if side == "u+" else -pad)), s - clear / 2,
                            max(x, x + (pad if side == "u+" else -pad)), s + clear / 2))
        else:
            y = -hd if side == "v-" else hd
            opening.append((s - clear / 2, min(y, y + (pad if side == "v+" else -pad)), s + clear / 2,
                            max(y, y + (pad if side == "v+" else -pad))))
    blocked = [[False] * ny for _ in range(nx)]
    for i in range(nx):
        for j in range(ny):
            x, y = centre(i, j)
            inside = -hw < x < hw and -hd < y < hd
            blocked[i][j] = not inside and not any(o[0] < x < o[2] and o[1] < y < o[3] for o in opening)
    leaves = leaf_models(w)
    for i in range(1, w.count() + 1):
        row = w.part(i)
        if sr.FLAG_DECOR in row[12] or row[13] in leaves:
            continue
        b = local_box(w, f, i)
        if b[2] >= H["AVATAR_H"] or b[5] <= STEP_MAX:
            continue
        for gi in range(max(0, int((b[0] + hw + pad) / GRID)), min(nx, int((b[3] + hw + pad) / GRID) + 1)):
            for gj in range(max(0, int((b[1] + hd + pad) / GRID)), min(ny, int((b[4] + hd + pad) / GRID) + 1)):
                x, y = centre(gi, gj)
                if b[0] < x < b[3] and b[1] < y < b[4]:
                    blocked[gi][gj] = True

    def clear_of(rad):
        k = int(math.ceil(rad / GRID))
        offs = [(a, c) for a in range(-k, k + 1) for c in range(-k, k + 1) if math.hypot(a, c) * GRID < rad]
        ok = [[False] * ny for _ in range(nx)]
        for i in range(nx):
            for j in range(ny):
                ok[i][j] = all(0 <= i + a < nx and 0 <= j + c < ny and not blocked[i + a][j + c] for a, c in offs)
        return ok, offs

    wide, wide_offs = clear_of(r)
    narrow, _ = clear_of(AVATAR_HALF)

    def bfs(ok, starts):
        seen = set(s for s in starts if ok[s[0]][s[1]])
        q = deque(seen)
        while q:
            i, j = q.popleft()
            for a, c in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                n = (i + a, j + c)
                if 0 <= n[0] < nx and 0 <= n[1] < ny and n not in seen and ok[n[0]][n[1]]:
                    seen.add(n)
                    q.append(n)
        return seen

    out = {}
    for k, o in enumerate(opening):
        starts = [(i, j) for i in range(nx) for j in range(ny) if o[0] < centre(i, j)[0] < o[2]
                  and o[1] < centre(i, j)[1] < o[3]]
        walk = bfs(wide, starts)
        swept = {(i + a, j + c) for i, j in walk for a, c in wide_offs if 0 <= i + a < nx and 0 <= j + c < ny}
        last = bfs(narrow, list(swept))
        pts = [centre(i, j) for i, j in last]
        miss = []
        for p in seats:
            b = local_box(w, f, p)
            if not any(math.hypot(max(b[0] - x, 0, x - b[3]), max(b[1] - y, 0, y - b[4])) <= REACH for x, y in pts):
                miss.append(p)
        out[k] = miss
    return out


def base(finish):
    """A finish without its tone suffix (the kit's board-formed courses are toned, seoul_rows' "@<step>")."""
    return finish.split(sr.FINISH_TONE_SEP)[0]


def glow_lines(w, f, rows):
    """The shell's glow strips as room-local centre lines (u0, v0, u1, v1) along each strip's long side."""
    out = []
    for i, r in enumerate(rows, 1):
        if r[10] != kit.FIN["glow"] or not w.meta_ids[r[11]].startswith(kit.hid("glowline", 0)[:-3]):
            continue
        b = local_box(w, f, i)
        if b[3] - b[0] >= b[4] - b[1]:
            out.append((b[0], (b[1] + b[4]) / 2, b[3], (b[1] + b[4]) / 2))
        else:
            out.append(((b[0] + b[3]) / 2, b[1], (b[0] + b[3]) / 2, b[4]))
    return out


def under(w, model, root):
    while model != 0:
        if model == root:
            return True
        model = w.model_rows[model][1]
    return False


totals = Counter()
for rm in ROOMS:
    w = built([rm])
    tag = "%s (%s)" % (rm["name"], rm["kind"])
    n = w.count()
    rows = [w.part(i) for i in range(1, n + 1)]
    f = kit.Frame.of(rm)
    bad_fin = sorted({r[10] for r in rows if not (sr.is_finish(r[10]) and r[10].startswith(sr.FINISH_PALETTE)
                                                 and base(r[10])[len(sr.FINISH_PALETTE):] in kit.PALETTE_OK)})
    check(tag + ": every finish a basement Palette entry", not bad_fin, bad_fin)
    check(tag + ": every flag known", all(set(r[12]) <= set(sr.FLAGS) for r in rows))
    check(tag + ": every part has a Meta", all(r[11] > 0 for r in rows))
    ov = kit.overlaps(w)
    check(tag + ": no two solid parts overlap", not ov,
          [(a, w.meta_ids.get(w.part(a)[11]), b, w.meta_ids.get(w.part(b)[11]), round(d, 3)) for a, b, d in ov[:6]])
    mine = [i for i in range(1, n + 1) if ".crew_" in w.meta_ids.get(rows[i - 1][11], "")]
    plates = {p for p, _, _ in w.sign_rows}
    hw, hd = rm["w"] / 2, rm["d"] / 2
    out = []
    for i in mine:
        if i in plates:
            continue
        b = local_box(w, f, i)
        if not (-hw - TOL <= b[0] and b[3] <= hw + TOL and -hd - TOL <= b[1] and b[4] <= hd + TOL
                and -H["FINISH_T"] - TOL <= b[2] and b[5] <= rm["h"] + TOL):
            out.append((i, w.meta_ids[rows[i - 1][11]], tuple(round(x, 2) for x in b)))
    check(tag + ": every crew piece inside the room (floor to ceiling)", not out, out[:4])
    reach = H["WALL_T"] + H["RECESS"] + 2 * H["SIGN_T"]
    bad_plates = []
    for p in plates:
        b = local_box(w, f, p)
        inside_rect = -hw < b[3] and b[0] < hw and -hd < b[4] and b[1] < hd
        if inside_rect or b[0] < -hw - reach - TOL or b[3] > hw + reach + TOL or b[1] < -hd - reach - TOL \
                or b[4] > hd + reach + TOL:
            bad_plates.append((p, tuple(round(x, 2) for x in b)))
    check(tag + ": door plates on the corridor face, outside the room", not bad_plates, bad_plates)
    texts = [t for _, t, _ in w.sign_rows]
    want = list(crew.SIGNS[rm["kind"]]) * len(rm["doors"])
    check(tag + ": a bilingual plate per door, Korean over English, no middle dot",
          texts == want and all(sr.MIDDLE_DOT not in t for t in texts)
          and all(w.part(a)[3] > w.part(b)[3] for (a, _, _), (b, _, _) in zip(w.sign_rows[::2], w.sign_rows[1::2])),
          texts)
    per_model = Counter(r[13] for r in rows)
    check(tag + ": every model at most about 1,000 parts", max(per_model.values()) <= MODEL_MAX, per_model)
    seats = [i for i in range(1, n + 1) if sr.FLAG_SEAT in rows[i - 1][12]]
    check(tag + ": seats (S) where people sit", len(seats) > 0, len(seats))
    lights = Counter(cls[len(sr.LIGHT_KIT):] for _, cls in w.light_rows)
    want_l = {crew.LIGHT_DOWN}
    if rm["kind"] in crew.HWA_KINDS:
        want_l.add(crew.LIGHT_COVE)
    if rm["kind"] in (crew.KIND_SHOW, crew.KIND_SECURITY):
        want_l.add(crew.LIGHT_PANEL)
    check(tag + ": its lights (%s)" % ", ".join(sorted(want_l)), all(lights[k] > 0 for k in want_l), lights)
    lines = glow_lines(w, f, rows)
    lenses = [i for i in mine
              if ".crew_downlight." in w.meta_ids[rows[i - 1][11]] and rows[i - 1][10] == kit.FIN["glow"]]
    near = []
    for i in lenses:
        b = local_box(w, f, i)
        if not kit.clear_of_lines(((b[0] + b[3]) / 2, (b[1] + b[4]) / 2), lines, H["DOWNLIGHT"] / 2 - TOL):
            near.append(i)
    check(tag + ": downlights clear of the shell's glow lines", len(lines) > 0 and not near, (len(lines), near[:4]))
    miss = flood(rm, w, f, seats)
    check(tag + ": a %g-clear path from every door to every seat" % H["CLEAR_AISLE"],
          all(not m for m in miss.values()),
          {k: [(p, w.meta_ids[w.part(p)[11]]) for p in m[:4]] for k, m in miss.items() if m})
    print("  %s: %d parts, %d seats, lights %s, models %d" % (tag, n, len(seats), dict(lights), len(w.model_rows)))
    totals["parts"] += n
    totals["lights"] += len(w.light_rows)

# the whole layout in one writer: every room, ids unique across them, other kinds skipped
other = room("Equipment store", "store", 26, 24, [door("v-", 0, WIDE)])
w = built(ROOMS + [other])
names = [name for name, parent in w.model_rows.values() if parent == 0]
check("layout: one model per crew room, other kinds skipped", names == [r["name"] for r in ROOMS], names)
ids = Counter(v for v in w.meta_ids.values() if ".crew_" in v)
check("layout: every crew Meta id unique across rooms", max(ids.values()) == 1,
      [k for k, v in ids.items() if v > 1][:4])
print("rooms %d, parts %d, lights %d" % (len(ROOMS), totals["parts"], totals["lights"]))
print("ALL PASS" if all(results) else "FAILED %d of %d" % (results.count(False), len(results)))
sys.exit(0 if all(results) else 1)
