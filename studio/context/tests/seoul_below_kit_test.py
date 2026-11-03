#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_below_kit.py (brief 42, s5's below-street helpers): builds a sample room
shell (doors single and double, an omitted side, a drain in a floor cut), a banded wall with openings, a plain wall, a
free door, plate and exit signs and each run helper (glow line, ceiling services, cable tray, pipe run, drain, column,
interior zone) into the shared RowWriter (seoul_rows.py), each in a turned frame, and checks: the house constants
read, every finish a basement Palette entry, every flag known, every part with a Meta, no two solid parts overlapping
(the kit's overlaps()), every part inside its record's envelope, the room's gates and interior zone. Prints PASS or
FAIL per check, the part and light counts, and exits nonzero on a failure. Run from the repo root:
    python3 studio/context/tests/seoul_below_kit_test.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_below_kit as kit  # noqa: E402
import seoul_rows as sr  # noqa: E402

H = kit.house()
TOL = 1e-6
results = []


def check(label, ok, detail=""):
    results.append(ok)
    print("%s %s%s" % ("PASS" if ok else "FAIL", label, "" if ok else ": " + str(detail)[:400]))


def local(f, p):
    """A plan point (x, y, z) in frame f's (u, v, z - f.z)."""
    dx, dy = p[0] - f.cx, p[1] - f.cy
    c, s = math.cos(math.radians(f.a)), math.sin(math.radians(f.a))
    return (dx * c + dy * s, -dx * s + dy * c, p[2] - f.z)


def outside(w, parts, f, box):
    """Parts (indices) with a corner outside box (u0, v0, z0, u1, v1, z1) in frame f."""
    bad = []
    for i in parts:
        for p in w.corners(i):
            q = local(f, p)
            if not (box[0] - TOL <= q[0] <= box[3] + TOL and box[1] - TOL <= q[1] <= box[4] + TOL
                    and box[2] - TOL <= q[2] <= box[5] + TOL):
                bad.append((i, w.part(i)[0], tuple(round(x, 3) for x in q)))
                break
    return bad


def model_parts(w, model):
    t = w.tables()
    models = t["Models"]

    def under(m):
        while m != 0:
            if m == model:
                return True
            m = models[m - 1][1]
        return False

    return [i + 1 for i, row in enumerate(t["Parts"]) if under(row[13])]


# ---------------------------------------------------------------- house constants
need = ("DOOR_H", "DOOR_LEAF_T", "STAIR_RISER", "STAIR_TREAD", "LIFT_DOOR", "LIFT_DOOR_H", "FINISH_T", "AVATAR_H",
        "SKIRTING_H", "SKIRTING_D", "GLOW_W")
check("house() has the contract's constants, all positive", all(H.get(n, 0) > 0 for n in need),
      [n for n in need if H.get(n, 0) <= 0])
check("Kit.Detail derived values evaluate (SKIRTING_D = PANELLING_D + RECESS)",
      abs(H["SKIRTING_D"] - (0.1 + H["RECESS"])) < TOL and H["SERVICE_RIM"] == H["DOWNLIGHT_RING"], H["SKIRTING_D"])
try:
    kit.FIN["wall"] = "P:Gold"
    check("FIN is frozen", False)
except TypeError:
    check("FIN is frozen", True)

# ---------------------------------------------------------------- a room shell
w = sr.RowWriter()
room = dict(name="CrewRoom1", kind="crew", level="L1", cx=120.0, cy=-40.0, yaw=30.0, w=40.0, d=28.0, z=-20.0, h=14.0,
            doors=[dict(side="v-", s=-8.0, width=8.0, to="GalleryA"), dict(side="u+", s=2.0, width=12.0, to="Dock")],
            omit=["v+"])
rm = w.model(room["name"])
drain_cut = (-12.0, 4.0, 12.0, 5.0)  # room-local, along u
shell = kit.room_shell(w, room, model=rm, floor_cuts=[drain_cut])
f = shell["frame"]
kit.drain_channel(w, f, drain_cut[0], (drain_cut[1] + drain_cut[3]) / 2, drain_cut[2],
                  (drain_cut[1] + drain_cut[3]) / 2, 0, drain_cut[3] - drain_cut[1], model=rm)
t, ft, slab = H["WALL_T"], H["FINISH_T"], H["SLAB_T"]
reach = t + H["CASING_D"]
env = (-room["w"] / 2 - reach, -room["d"] / 2 - reach, -ft - slab, room["w"] / 2 + reach, room["d"] / 2 + reach,
       room["h"] + ft + slab)
room_parts = model_parts(w, rm)
check("room: every part inside the room's envelope", not outside(w, room_parts, f, env), outside(w, room_parts, f, env))
tabs = w.tables()
check("room: one gate per leaf (a single and a double door)", len(tabs.get("Gates", [])) == 3, tabs.get("Gates"))
check("room: its interior zone is registered LiftHall",
      tabs.get("Interiors", [])[:1] == [[shell["zone"], kit.INTERIOR_ENTRY]], tabs.get("Interiors"))
check("room: inside rect and faces returned", shell["inside"] == (-20.0, -14.0, 20.0, 14.0)
      and set(shell["faces"]) == set(kit.SIDES) and shell["faces"]["u+"]["doors"], shell["faces"])
lights_room = len(tabs.get("Lights", []))
check("room: glow lines carry HwaDown lights", lights_room > 0 and all(r[1] == "kit:HwaDown" for r in tabs["Lights"]))
skirting = [i for i in room_parts if w.part(i)[10] == kit.FIN["skirting"]]
check("room: skirting stands on the three built walls", len(skirting) >= 3, len(skirting))
print("room: %d parts, %d lights" % (len(room_parts), lights_room))

# ---------------------------------------------------------------- walls, a door, signs and the runs
g = kit.Frame(300.0, 50.0, -40.0, -60.0)
wm = w.model("Walls")
banded = kit.wall(w, g, 0, 0, 30, 0, 0, 12, 2, finish=kit.FIN["wall"], model=wm, bands=True,
                  openings=[(6, 4, 10.3), (20, 6, 4, 3)])
plain = kit.wall(w, g, 0, 10, 30, 10, 0, 12, 2, finish=kit.FIN["wall_dark"], model=wm, openings=[(15, 8, 10.3)])
check("wall: banded and plain walls built round their openings", len(banded) > len(plain) > 2, (len(banded), len(plain)))
wall_env = (-H["RECESS"], -1 - H["RECESS"], 0, 30 + H["RECESS"], 11 + H["RECESS"], 12)
check("wall: inside its envelope", not outside(w, banded + plain, g, wall_env), outside(w, banded + plain, g, wall_env))
dm = w.model("Door")
dparts = kit.door(w, g, 15, 10, 0, 8, 0, model=dm, wall_t=2)
door_env = (11 - H["CASING_W"], 10 - 1 - H["CASING_D"], -ft, 19 + H["CASING_W"], 11 + H["CASING_D"],
            H["DOOR_OPENING_H"] + H["CASING_W"])
check("door: inside its envelope (the wall's opening, the casings)", not outside(w, dparts, g, door_env),
      outside(w, dparts, g, door_env))
sm = w.model("Signs")
plate = kit.sign(w, g, 2, -1 - H["RECESS"], 8, -90, "직원 전용", "STAFF ONLY", model=sm, off=H["RECESS"])
exit_ = kit.sign(w, g, 28, -1 - H["RECESS"], 9, -90, "비상구", "EXIT", model=sm, style="exit", off=H["RECESS"])
signs = w.tables()["Signs"]
check("sign: two rows each, Korean over English, plate and exit styles",
      [s[2] for s in signs] == ["직원 전용", "STAFF ONLY", "비상구", "EXIT"]
      and [s[5] for s in signs] == ["plate", "plate", "exit", "exit"]
      and w.part(plate[0])[3] > w.part(plate[1])[3], signs)
check("sign: no middle dot", all(sr.MIDDLE_DOT not in s[2] for s in signs))
rmod = w.model("Runs")
rf = kit.Frame(-80.0, 200.0, -20.0, 115.0)
runs = {}
runs["glow"] = kit.glow_line(w, rf, 0, 0, 24, 0, 14, model=rmod, light_kind="Cove", every=8)
runs["services"] = kit.ceiling_services(w, rf, 0, 0, 48, 20, 14, model=rmod, spacing=H["LOWER_TILE"])
runs["tray"] = kit.cable_tray(w, rf, 0, 26, 30, 26, 12, model=rmod, ceiling=14)
runs["pipe"] = kit.pipe_run(w, rf, 0, 30, 30, 30, 11, 0.5, model=rmod, finish=kit.FIN["steel"], ceiling=14)
runs["drain"] = kit.drain_channel(w, rf, 0, 36, 20, 36, 0, 1.2, model=rmod)
runs["column"] = kit.column(w, rf, 60, 10, 0, 14, 3, model=rmod)
runs["zone"] = [kit.interior_zone(w, rf, 0, 0, 70, 40, 0, 14, model=rmod)]
check("runs: each helper built parts", all(len(v) > 0 for v in runs.values()), {k: len(v) for k, v in runs.items()})
kinds = {w.part(i)[10] for i in runs["services"]}
check("services: four kinds' finishes (brass, Hood, Grate)",
      kinds == {kit.FIN["trim"], kit.FIN["hood"], kit.FIN["grate"]}, kinds)
run_env = (-H["RECESS"], -H["RECESS"] - H["GLOW_W"], -ft, 70, 40, 14)
all_runs = [i for v in runs.values() for i in v]
check("runs: inside their envelope (under the ceiling at 14)", not outside(w, all_runs, rf, run_env),
      outside(w, all_runs, rf, run_env))

# ---------------------------------------------------------------- the whole writer
tabs = w.tables()
parts = tabs["Parts"]
bad_fin = sorted({r[10] for r in parts if not (r[10].startswith("P:") and r[10][2:] in kit.PALETTE_OK)})
check("every finish a basement Palette entry", not bad_fin, bad_fin)
bad_flags = [r for r in parts if any(c not in "dsnS" for c in r[12])]
check("every flag known", not bad_flags, bad_flags[:3])
check("every part has a Meta", all(r[11] > 0 for r in parts), [i + 1 for i, r in enumerate(parts) if r[11] == 0][:5])
ids = {m[0] for m in tabs["Meta"]}
check("every Meta id is house.basement.<role>.<nnn> in group basement",
      all(i.startswith("house.basement.") and len(i.rsplit(".", 1)[1]) == 3 for i in ids)
      and all(m[1] == kit.GROUP for m in tabs["Meta"]), sorted(ids)[:5])
ov = kit.overlaps(w)
check("no two solid parts overlap", not ov, ov[:5])
# the overlap check itself finds a real overlap and passes touching parts
tw = sr.RowWriter()
tm = tw.model("T")
tw.box(0, 0, 0, 2, 2, 2, finish="P:Concrete", model=tm)
tw.box(2, 0, 0, 2, 2, 2, finish="P:Concrete", model=tm)          # touching
tw.box(1.5, 1.5, 0, 2, 2, 2, 45, finish="P:Concrete", model=tm)  # crossing both, turned
tw.box(0, 0, 0.5, 1, 1, 1, finish="P:Concrete", flags="d", model=tm)  # decor, ignored
found = {(a, b) for a, b, _ in kit.overlaps(tw)}
check("overlaps(): finds turned crossings, passes touching faces and decor", found == {(1, 3), (2, 3)}, found)
models = tabs["Models"]
counts = {}
for r in parts:
    counts[r[13]] = counts.get(r[13], 0) + 1
check("every model at most about 1,000 parts", max(counts.values()) <= 1000, counts)
print("parts %d, lights %d, gates %d, signs %d, models %d" % (len(parts), len(tabs.get("Lights", [])),
                                                              len(tabs.get("Gates", [])), len(signs), len(models)))
print("ALL PASS" if all(results) else "FAILED %d of %d" % (results.count(False), len(results)))
sys.exit(0 if all(results) else 1)
