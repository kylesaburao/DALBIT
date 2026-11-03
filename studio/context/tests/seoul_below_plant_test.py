#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_below_plant.py (brief 42 answer 43, the plant level's rooms): fits one
synthetic L2 room of each kind (30 x 24 to 60 x 40, doors on every side, turned frames) with the real kit
(seoul_below_kit.py) into the shared RowWriter (seoul_rows.py), and checks per room: every finish a basement Palette
entry, every flag known, every part with a Meta, no two solid parts overlapping (the kit's overlaps(), shell and fit
together), every fit part inside the room (the door plates on the walls' corridor faces), the overhead runs over door
height, every model at most about 1,000 parts, a plate pair over every door, and a 6-clear path from the main door to
every piece's service face (a grid flood fill over the solid fit parts a player meets). Then build() over a layout
(each kind on its level only, known kinds only). Prints PASS or FAIL per check and the shell parts, fit parts and lights per room and
in all, and exits nonzero on a failure. Run from the repo root:
    python3 studio/context/tests/seoul_below_plant_test.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_below_kit as kit  # noqa: E402
import seoul_below_plant as plant  # noqa: E402
import seoul_rows as sr  # noqa: E402

H = kit.house()
TOL = 1e-6
CELL = 0.1  # why: the flood fill's grid, studs
SHRINK = CELL + 0.01  # why: an obstacle's footprint shrinks a cell, so an aisle of exactly AISLE passes off the grid
REACH = plant.FACE_SET + 0.3  # why: a service face's clear block may start this far past it (doors and handles)
MODEL_MAX = 1000  # why: the contract's "each at most about 1,000 parts"
results = []

# One room of each kind: (kind, w, d, h, yaw, door side, door s). Sizes span the brief's 30 x 24 to 60 x 40.
ROOMS = (
    ("hv_switch", 50, 36, 16, 0, "u-", 0),
    ("transformer", 44, 30, 16, 30, "u-", 4),
    ("generator", 50, 36, 16, 90, "v-", -6),
    ("chiller", 50, 36, 16, -45, "v+", 0),
    ("pump", 50, 40, 14, 180, "v-", 8),
    ("water_tanks", 50, 36, 16, 15, "u-", 0),
    ("data", 60, 40, 16, 0, "v-", 0),
    ("substation", 36, 23, 13, 60, "v-", 0),
    ("comms", 24, 28, 13, 0, "v-", 0),
)
SPACING = 200  # why: synthetic rooms stand this far apart on the plan
ORIGIN = (1000, -300)  # why: the first synthetic room's centre, clear of everything else on the plan
L2_Z = -40  # why: the plant level's finished floor (contract: L2 at ctx.z(-12.0), 40 studs under the street)
SHOW = 6  # why: offending items a FAIL line lists
COL = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}  # a decoded Parts row's fields by name


def check(label, ok, detail=""):
    results.append(ok)
    print("%s %s%s" % ("PASS" if ok else "FAIL", label, "" if ok else ": " + str(detail)[:400]))


def record(i, kind, w, d, h, yaw, side, s):
    return {"name": "Plant%d%s" % (i, kind.title().replace("_", "")), "kind": kind, "level": plant.KIND_LEVEL[kind],
            "cx": ORIGIN[0] + i * SPACING, "cy": ORIGIN[1], "yaw": yaw, "w": w, "d": d, "z": L2_Z, "h": h,
            "doors": [{"side": side, "s": s, "width": H["DOOR_W_DOUBLE"], "to": "GalleryL2"}], "omit": []}


def to_door(frame, p):
    """A plan point (x, y, z) in the door frame (a, b, z above the floor)."""
    cx, cy, z, yaw = frame
    dx, dy = p[0] - cx, p[1] - cy
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    return (dx * c + dy * s, -dx * s + dy * c, p[2] - z)


def span(first_last):
    return range(first_last[0], first_last[1] + 1)


def outside(w, parts, frame, box):
    bad = []
    for i in parts:
        for p in w.corners(i):
            q = to_door(frame, p)
            if not all(box[k] - TOL <= q[k] <= box[k + len(q)] + TOL for k in range(len(q))):
                bad.append((i, w.part(i)[0], tuple(round(x, 2) for x in q)))
                break
    return bad


# ---------------------------------------------------------------------------------------------------- the flood fill
def blocked_grid(w, res, na, nb):
    """Cells a player can't stand in: the footprints of solid fit parts between a step and head height."""
    L, W, frame = res["L"], res["W"], res["frame"]
    grid = [bytearray(nb) for _ in range(na)]
    for i in span(res["fit_parts"]):
        row = w.part(i)
        if sr.FLAG_DECOR in row[COL["flags"]]:
            continue
        q = [to_door(frame, p) for p in w.corners(i)]
        if min(p[2] for p in q) >= H["AVATAR_H"] or max(p[2] for p in q) <= H["STAIR_RISER"]:
            continue
        a0, a1 = min(p[0] for p in q) + SHRINK, max(p[0] for p in q) - SHRINK
        b0, b1 = min(p[1] for p in q) + SHRINK, max(p[1] for p in q) - SHRINK
        if a1 <= a0 or b1 <= b0:
            continue
        i0, i1 = max(0, int(math.floor((a0 + L / 2) / CELL))), min(na, int(math.ceil((a1 + L / 2) / CELL)))
        j0, j1 = max(0, int(math.floor((b0 + W / 2) / CELL))), min(nb, int(math.ceil((b1 + W / 2) / CELL)))
        for ii in range(i0, i1):
            grid[ii][j0:j1] = b"\x01" * (j1 - j0)
    return grid


def clear_vertices(grid, na, nb, k):
    """Grid vertices (i, j) whose 2k x 2k block of cells is inside the room and free."""
    pre = [[0] * (nb + 1) for _ in range(na + 1)]
    for i in range(na):
        row, prev, cur = grid[i], pre[i], pre[i + 1]
        acc = 0
        for j in range(nb):
            acc += row[j]
            cur[j + 1] = prev[j + 1] + acc
    ok = set()
    for i in range(k, na - k + 1):
        for j in range(k, nb - k + 1):
            if pre[i + k][j + k] - pre[i - k][j + k] - pre[i + k][j - k] + pre[i - k][j - k] == 0:
                ok.add((i, j))
    return ok


def reachable(res, w):
    """The clear vertices reachable from the main door, and a function from (a, b) to the nearest vertex."""
    L, W = res["L"], res["W"]
    na, nb, k = int(round(L / CELL)), int(round(W / CELL)), int(round(plant.AISLE / 2 / CELL))
    ok = clear_vertices(blocked_grid(w, res, na, nb), na, nb, k)

    def vertex(a, b):
        return (int(round((a + L / 2) / CELL)), int(round((b + W / 2) / CELL)))

    start = vertex(-L / 2 + plant.AISLE / 2, res["door"][1])
    start = (start[0], min(max(start[1], k), nb - k))
    seen, todo = set(), [start] if start in ok else []
    seen.update(todo)
    while todo:
        i, j = todo.pop()
        for n in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
            if n in ok and n not in seen:
                seen.add(n)
                todo.append(n)
    return seen, vertex


def served(res, seen, vertex):
    """Pieces whose service face has no reachable clear block in front of it."""
    bad = []
    for pc in res["pieces"]:
        (a0, b0), (a1, b1) = pc["service"]
        na, nb = pc["normal"]
        am, bm = (a0 + a1) / 2, (b0 + b1) / 2
        steps = int(REACH / CELL) + 1
        hit = any(vertex(am + na * (plant.AISLE / 2 + t * CELL), bm + nb * (plant.AISLE / 2 + t * CELL)) in seen
                  for t in range(steps))
        if not hit:
            bad.append((pc["name"], round(am, 2), round(bm, 2)))
    return bad


# ---------------------------------------------------------------------------------------------------- per room
def room_checks(w, room, res, lights_by_part):
    name = room["name"]
    parts = list(span(res["shell_parts"])) + list(span(res["fit_parts"]))
    rows = [w.part(i) for i in parts]
    fins = [r[COL["finish"]] for r in rows]
    pre = sr.FINISH_PALETTE
    bad_fin = [f for f in fins if not (sr.is_finish(f) and f.startswith(pre)
                                       and f.split(sr.FINISH_TONE_SEP)[0][len(pre):] in kit.PALETTE_OK)]
    check("%s: every finish a basement Palette entry" % name, not bad_fin, bad_fin[:SHOW])
    check("%s: every part has a Meta and known flags" % name,
          all(r[COL["meta"]] > 0 and set(r[COL["flags"]]) <= set(sr.FLAGS) for r in rows))
    ov = kit.overlaps(rows)
    check("%s: no solid parts overlap (shell and fit)" % name, not ov,
          [(parts[i - 1], parts[j - 1], round(d, 3)) for i, j, d in ov[:SHOW]])
    L, W, h = res["L"], res["W"], room["h"]
    signs = set(res["signs"])
    inner = [i for i in span(res["fit_parts"]) if i not in signs]
    bad = outside(w, inner, res["frame"], (-L / 2, -W / 2, -H["FINISH_T"], L / 2, W / 2, h))
    check("%s: every fit part inside the room" % name, not bad, bad[:SHOW])
    reach = H["WALL_T"] + H["FIT_OFF"] + H["SIGN_T"]
    bad = outside(w, sorted(signs), res["frame"], (-L / 2 - reach, -W / 2 - reach, 0, L / 2 + reach, W / 2 + reach, h))
    check("%s: a plate pair over each door, on its wall's face" % name,
          not bad and len(signs) == 2 * len(room["doors"]), (len(signs), bad[:SHOW]))
    low = [i for rng in res["runs"] for i in span(rng) if min(to_door(res["frame"], p)[2] for p in w.corners(i))
           < H["DOOR_H"]]
    check("%s: overhead runs clear door height" % name, not low, low[:SHOW])
    counts = {}
    for i in span(res["fit_parts"]):
        m = w.part(i)[COL["model"]]
        counts[m] = counts.get(m, 0) + 1
    check("%s: fit models at most about %d parts" % (name, MODEL_MAX), max(counts.values()) <= MODEL_MAX, counts)
    seen, vertex = reachable(res, w)
    bad = served(res, seen, vertex)
    check("%s: a 6-clear path from the door to all %d service faces" % (name, len(res["pieces"])),
          len(res["pieces"]) > 0 and not bad, bad[:SHOW])
    shell_n = len(span(res["shell_parts"]))
    fit_n = len(span(res["fit_parts"]))
    lit = sum(lights_by_part.get(i, 0) for i in parts)
    return shell_n, fit_n, lit


def lights_index(w):
    out = {}
    for row in w.decoded()[sr.KEY_LIGHTS]:
        out[row[0]] = out.get(row[0], 0) + 1
    return out


def main():
    w = sr.RowWriter()
    ids = {}
    made = []
    for i, spec in enumerate(ROOMS):
        room = record(i, *spec)
        made.append((room, plant.fit_room(w, room, kit, ids)))
    w = sr.reader(w.tables())  # every row read back through the reader, never tables() cells
    lights = lights_index(w)
    totals = [0, 0, 0]
    print("%-14s %8s %8s %8s %8s %7s" % ("kind", "room", "shell", "fit", "parts", "lights"))
    lines = []
    for room, res in made:
        s, f, n = room_checks(w, room, res, lights)
        totals = [totals[0] + s, totals[1] + f, totals[2] + n]
        lines.append("%-14s %3dx%-4d %8d %8d %8d %7d" % (room["kind"], room["w"], room["d"], s, f, s + f, n))
    print("\n".join(lines))
    print("%-14s %8s %8d %8d %8d %7d" % ("all", "", totals[0], totals[1], totals[0] + totals[1], totals[2]))
    mine = [m[0] for m in w.decoded()[sr.KEY_META] if m[0].startswith(kit.hid(plant.ROLE_PREFIX.rstrip("."), 0)[:-3])]
    check("the plant's house ids unique, one a piece", len(mine) == len(set(mine)) and len(mine) > 0, len(mine))

    layout = {plant.LAYOUT_ROOMS: [record(0, "chiller", 50, 36, 16, 0, "v+", 0),
                                   dict(record(1, "pump", 50, 40, 16, 0, "u-", 0), level="L1"),
                                   dict(record(2, "generator", 44, 30, 16, 0, "u-", 0), kind="green_room")]}
    wb = sr.RowWriter()
    plant.build(None, layout, wb, kit)
    rb = sr.reader(wb.tables())
    parent = sr.FIELDS[sr.KEY_MODELS].index("parent")
    tops = [m for m in rb.decoded()[sr.KEY_MODELS] if m[parent] == 0]
    check("build fits rooms of its kinds on their levels only (one of three records)", len(tops) == 1 and rb.count() > 0,
          len(tops))
    failed = results.count(False)
    print("%s: %d checks, %d failed" % ("FAIL" if failed else "PASS", len(results), failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
