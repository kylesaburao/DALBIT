#!/usr/bin/env python3
"""Offline test of seoul_below_lifts (brief 42, s5's lifts): builds five lifts from synthetic records (the stage
lift with its deck head, the goods lift over three levels with two lobbies, one turned a quarter, and the three
service lifts, one facing plan -x) through the real RowWriter and seoul_below_kit, and checks:
- every finish a valid key (a Palette entry the basement may use, or a Context.Finish entry), every flag a known one;
- each landing has two LiftDoor leaves, locked and solid (seoul_below_locks.LOCKED, never decor), and one decor
  LiftSeam strip;
- the shaft's void clear of every solid part from the pit to the roof, and no two solid parts overlapping;
- every part inside its lift's envelope (the shaft, its landing apron and its lobbies), every model under the cap;
- a flush stop's architrave in its landing wall, no deeper than the door face; any other stop's FRAME_D proud of it;
- LiftFields against b3's LiftTowers rules (plan-x walls, a door narrower than its shaft, a deep enough shaft, doors
  under the cab's ceiling, a call panel clear of the door, unique labels and counters, the home a floor), its lobby
  paths naming the built models, its wall face where the leaves stand, and its Luau type (LIFT_FIELDS_TYPE) naming
  exactly the fields it writes;
- an enclosed top stop (a tower lobby's, whose interiors build above it): no landing model, no roof, the shaft's
  walls topping out at its floor, and its LiftFields floor's lobby the landing path it names (the interiors' model);
- bad records refused (a door off plan x, a lobby that keeps the shaft's side, an enclosed stop not at the top, an
  enclosed stop naming no landing path, a landing path on a stop that isn't enclosed);
and prints the parts (and lights) per lift and the LiftFields.
Run from the repo root: python3 studio/context/tests/seoul_below_lifts_test.py
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)
import seoul_below_kit as kit  # noqa: E402
import seoul_below_lifts as lifts  # noqa: E402
import seoul_towers_layout as TL  # noqa: E402 (M_LOBBY: a tower's lobby model)
import seoul_towers_lobby_design_plan as DP  # noqa: E402 (M_HEADS: the lobby's heads model)
from seoul_towers_values import TOWERS  # noqa: E402
from seoul_rows import FINISH_CONTEXT, FINISH_PALETTE, FINISH_TONE_SEP, FLAGS, KEY_ATTACHMENTS, KEY_LIGHTS  # noqa: E402
from seoul_rows import KEY_MODELS, KEY_PART_NAMES, RowWriter, corners, is_finish, reader  # noqa: E402
from seoul_below_locks import LOCKED  # noqa: E402

H = kit.house()
VAL = lifts.lift_values(H)
TOL = 1e-3          # why: the kit's overlap tolerance (rows round to 3 decimals in SeoulPlan)
MODEL_CAP = 1000    # why: the contract's "each at most about 1,000 parts" a model
TOWER_KEY = TOWERS[0][0]      # a tower's key (seoul_towers_values.TOWERS), the interiors' Lobby.Heads under it
TOWER_LOBBY, TOWER_HEADS = TL.M_LOBBY, DP.M_HEADS
TOP_EXTRA = 5.0     # why: a shaft top well over the car's roof, as s4's gallery ceiling is over the podium stop
with open(os.path.join(CONTEXT, "Context.luau"), encoding="utf-8") as _fh:
    CONTEXT_FINISHES = set(re.findall(r"^\t(\w+) = \{", _fh.read(), re.M))  # Context.Finish's entries


class Read:
    """The built rows read back only through seoul_rows.reader: part names, models and parents, attachments, the
    light count, and the reader's part, count and corners."""

    def __init__(self, w):
        self.rd = reader(w.tables())
        t = self.rd.decoded()
        self.names = {r[0]: r[1] for r in t[KEY_PART_NAMES]}
        self.models = {i: m[0] for i, m in enumerate(t[KEY_MODELS], 1)}
        self.parents = {i: m[1] for i, m in enumerate(t[KEY_MODELS], 1)}
        self.atts = [tuple(r) for r in t[KEY_ATTACHMENTS]]
        self.lights = len(t[KEY_LIGHTS])

    def part(self, i):
        return self.rd.part(i)

    def count(self):
        return self.rd.count()

    def decoded(self):
        return self.rd.decoded()


def room(name, cx, cy, yaw, w, d, z, h, omit, doors=()):
    return dict(name=name, kind="lobby", level="L1", cx=cx, cy=cy, yaw=yaw, w=w, d=d, z=z, h=h, omit=list(omit),
                doors=list(doors))


def stop(key, ko, en, label, z, lobby=None, head=False, flush=False):
    return dict(key=key, ko=ko, en=en, label=label, z=z, lobby=lobby, head=head, **{lifts.FLUSH: flush})


SHAFT = 14   # why: a synthetic shaft's outer size, room for a car, the leaves' parking and the plate beside the door
L1, L2, DECK = -20.0, -40.0, 8.3   # why: the contract's levels (ctx.z(-6), ctx.z(-12)) and a stage deck near 2.5 m


def records():
    half = SHAFT / 2
    gx, gy = 1900.0, -400.0
    goods_u = 16.0  # the goods shaft's size across its door face (shaft yaw 90: its d)
    return [
        dict(id="HeadLift", shaft=dict(cx=1700.0, cy=-200.0, yaw=0.0, w=SHAFT, d=SHAFT),
             car=dict(w=8, d=7, h=12), door_yaw=180.0,
             stops=[stop("PIT", "무대 아래", "STAGE PIT", "B1", L1),
                    stop("DECK", "무대", "STAGE", "S", DECK, head=True, flush=True)]),
        dict(id="GoodsLift", shaft=dict(cx=gx, cy=gy, yaw=90.0, w=16.0, d=goods_u),
             car=dict(w=10, d=10, h=12), door_yaw=0.0,
             stops=[
                 # turned a quarter: its v+ side faces the shaft, narrower than the shaft's face
                 stop("PLANT", "기계층", "PLANT", "B2", L2,
                      room("GoodsPlantLobby", gx + goods_u / 2 + 7.0, gy, 90.0, 10.0, 14.0, L2, 12.0, ["v+"])),
                 stop("DOCK", "하역장", "DOCK", "B1", L1,
                      room("GoodsDockLobby", gx + goods_u / 2 + 8.0, gy, 0.0, 16.0, 24.0, L1, 12.0, ["u-"],
                           [dict(side="u+", s=0.0, width=12.0, to="DockHall")])),
                 stop("PLAZA", "광장", "PLAZA", "L", 0.0),
             ]),
        dict(id="ServiceLiftA", shaft=dict(cx=1500.0, cy=-600.0, yaw=0.0, w=SHAFT, d=SHAFT),
             car=dict(w=8, d=8, h=11), door_yaw=0.0,
             stops=[stop("L1", "서비스층", "SERVICE", "B1", L1,
                         room("ServiceALobby", 1500.0 + half + 6.0, -600.0, 0.0, 12.0, 16.0, L1, 11.0, ["u-"])),
                    stop("PODIUM", "포디움", "PODIUM", "L", 0.0)]),
        dict(id="ServiceLiftB", shaft=dict(cx=1500.0, cy=200.0, yaw=0.0, w=SHAFT, d=SHAFT),
             car=dict(w=8, d=8, h=11), door_yaw=0.0,
             stops=[stop("L1", "서비스층", "SERVICE", "B1", L1), stop("PODIUM", "포디움", "PODIUM", "L", 0.0)]),
        dict(id="ServiceLiftC", shaft=dict(cx=2200.0, cy=-200.0, yaw=180.0, w=SHAFT, d=SHAFT),
             car=dict(w=8, d=8, h=11), door_yaw=180.0,
             stops=[stop("L1", "서비스층", "SERVICE", "B1", L1,
                         room("ServiceCLobby", 2200.0 - half - 6.0, -200.0, 180.0, 12.0, 16.0, L1, 11.0,
                              ["u-"])),
                    stop("PODIUM", "포디움", "PODIUM", "L", 0.0)]),
    ]


FAILS = []


def expect(ok, what):
    if not ok:
        FAILS.append(what)


def frame_box(rec, g, row):
    """A part's box in its lift's frame (u, v, z) from its corners."""
    pts = [lifts._to_frame(rec["shaft"]["cx"], rec["shaft"]["cy"], rec["door_yaw"], p[0], p[1]) + (p[2],)
           for p in corners(row)]
    return [(min(p[k] for p in pts), max(p[k] for p in pts)) for k in range(3)]


def inside(box, lo_hi):
    return all(box[k][0] >= lo_hi[k][0] - TOL and box[k][1] <= lo_hi[k][1] + TOL for k in range(3))


def lift_models(w, lift_index):
    return {i for i, p in w.parents.items() if p == lift_index} | {lift_index}


def check_lift(w, rec, g, own):
    """The checks on one lift's parts (own: its Parts indices)."""
    U, V, T = g["U"], g["V"], g["T"]
    void = [(g["void"][0], g["void"][1]), (g["void"][2], g["void"][3]), (g["z_bot"], g["z_top"])]
    apron = max(VAL["FRAME_D"], H["SIGN_T"])  # the architrave and the plate stand on the landing face
    shaft_env = [(-U / 2, U / 2 + apron), (-V / 2, V / 2), (g["z_bot"] - T, g["z_top"] + T)]
    lobby_envs = []
    for b in g["bands"]:
        lob = b["stop"]["lobby"]
        if lob is not None:
            grow = T + H["CASING_D"]  # the outer wall and a door's casing on its outer face
            lobby_envs.append((lob, (lob["w"] / 2 + grow, lob["d"] / 2 + grow),
                               (lob["z"] - H["FINISH_T"] - H["SLAB_T"], lob["z"] + lob["h"] + H["FINISH_T"]
                                + H["SLAB_T"])))
    for i in own:
        row = w.part(i)
        box = frame_box(rec, g, row)
        if "d" not in row[12]:
            deep = all(min(box[k][1], void[k][1]) - max(box[k][0], void[k][0]) > TOL for k in range(3))
            expect(not deep, "%s: part %d (%s) stands in the shaft's void" % (rec["id"], i, w.names.get(i, row[0])))
        if inside(box, shaft_env):
            continue
        ok = False
        for lob, (ru, rv), (z0, z1) in lobby_envs:
            pts = [lifts._to_frame(lob["cx"], lob["cy"], lob["yaw"], p[0], p[1]) + (p[2],) for p in corners(row)]
            if all(abs(p[0]) <= ru + TOL and abs(p[1]) <= rv + TOL and z0 - TOL <= p[2] <= z1 + TOL for p in pts):
                ok = True
                break
        expect(ok, "%s: part %d (%s) outside its envelope" % (rec["id"], i, row[0]))


def check_fields(w, fields, built_paths, leaf_rows):
    cfg = VAL
    for t in fields:
        d = t["doors"]
        expect(d["axis"] == "x" and d["inward"] in (1, -1), "%s: wall not across plan x" % t["id"])
        expect(d["door"] < d["size"] <= d["pitch"], "%s: door not narrower than its shaft" % t["id"])
        expect(d["depth"] > 2 * cfg["CAR_GAP"] + cfg["CAR_FRONT"] + cfg["CAR_WALL"], "%s: shaft too shallow" % t["id"])
        expect(d["height"] < d["carH"], "%s: doors reach the cab's ceiling" % t["id"])
        mid = d["a0"] + d["size"] / 2
        expect(abs(d["panel"] - mid) - (cfg["CALL_W"] / 2 + cfg["FRAME_W"]) > d["door"] / 2, "%s: panel on the door"
               % t["id"])
        labels = [f["label"] for f in t["floors"].values()]
        ns = [f["n"] for f in t["floors"].values()]
        expect(len(set(labels)) == len(labels) and len(set(ns)) == len(ns), "%s: labels or counters repeat" % t["id"])
        expect(t["home"] in t["floors"] and t["tickets"] is False, "%s: home or tickets" % t["id"])
        for key, f in t["floors"].items():
            expect(f["lobby"] in built_paths, "%s: floor %s's lobby %s isn't a built model" % (t["id"], key,
                                                                                               f["lobby"]))
        # the leaves stand on the wall's centre line, face - inward * wall / 2, about the door's middle
        x = d["face"] - d["inward"] * d["wall"] / 2
        for row in leaf_rows[t["id"]]:
            expect(abs(row[1] - x) < TOL and abs(row[2] - mid) < d["door"] / 2, "%s: a leaf off the wall's line"
                   % t["id"])


TYPE_FIELD = re.compile(r"([A-Za-z_][A-Za-z0-9_]*)\s*:")   # a field name in Luau type text


def check_type(fields):
    """LIFT_FIELDS_TYPE names every field lift_fields writes, at each depth, and no other."""
    written = set()
    for t in fields:
        written |= set(t) | set(t["cars"]) | set(t["doors"])
        for f in t["floors"].values():
            written |= set(f)
    typed = set(TYPE_FIELD.findall(lifts.LIFT_FIELDS_TYPE))
    expect(typed == written, "LIFT_FIELDS_TYPE's fields %s are not lift_fields' %s" % (sorted(typed), sorted(written)))


def refused(rec):
    try:
        lifts.check(rec, VAL)
    except ValueError:
        return True
    return False


def main():
    writer = RowWriter()
    layout = {lifts.LAYOUT_KEY: records()}
    lifts.build(None, layout, writer, kit)
    w = Read(writer)  # every row read back through the reader, never tables() cells
    fields = lifts.lift_fields(layout, kit)
    # finishes and flags
    for i in range(1, w.count() + 1):
        row = w.part(i)
        fin = row[10].split(FINISH_TONE_SEP)[0]  # a board course's tone suffix aside
        ok = is_finish(row[10]) and ((fin.startswith(FINISH_PALETTE) and fin[len(FINISH_PALETTE):] in kit.PALETTE_OK)
                                 or (fin.startswith(FINISH_CONTEXT) and fin[len(FINISH_CONTEXT):] in CONTEXT_FINISHES))
        expect(ok, "part %d: finish %r" % (i, fin))
        expect(all(c in FLAGS for c in row[12]), "part %d: flags %r" % (i, row[12]))
    # models: paths and part counts
    path_of = {}
    for i, name in w.models.items():
        chain, p = [name], w.parents[i]
        while p != 0:
            chain.insert(0, w.models[p])
            p = w.parents[p]
        path_of[i] = ".".join([lifts.NAMES["root"], lifts.NAMES["below"]] + chain)
    per_model = {}
    for i in range(1, w.count() + 1):
        per_model.setdefault(w.part(i)[13], []).append(i)
    for m, parts in per_model.items():
        expect(len(parts) <= MODEL_CAP, "model %s: %d parts" % (w.models.get(m), len(parts)))
    # per lift
    leaf_rows = {}
    for rec in layout[lifts.LAYOUT_KEY]:
        g = lifts.check(rec, VAL)
        lift_index = next(i for i, n in w.models.items() if n == rec["id"] and w.parents[i] == 0)
        models = lift_models(w, lift_index)
        own = [i for m in models for i in per_model.get(m, [])]
        check_lift(w, rec, g, own)
        leaf_rows[rec["id"]] = []
        for b in g["bands"]:
            m = next(i for i in models if w.models[i] == lifts._landing_name(rec, b["stop"]))
            parts = per_model.get(m, [])
            leaves = [i for i in parts if w.names.get(i) == lifts.NAMES["door"]]
            seams = [i for i in parts if w.names.get(i) == lifts.NAMES["seam"]]
            expect(len(leaves) == 2 and len(seams) == 1, "%s %s: %d leaves, %d seams" % (rec["id"], b["stop"]["key"],
                                                                                       len(leaves), len(seams)))
            expect(all(w.part(i)[12] == LOCKED for i in leaves),
                   "%s %s: a leaf isn't locked and solid" % (rec["id"], b["stop"]["key"]))
            expect(all("d" in w.part(i)[12] for i in seams), "%s %s: a seam isn't decor" % (rec["id"],
                                                                                          b["stop"]["key"]))
            leaf_rows[rec["id"]] += [w.part(i) for i in leaves]
            # the architrave (the decor parts in the leaves' finish): in the wall on a flush stop, else FRAME_D proud
            frame = [frame_box(rec, g, w.part(i))[0][1] for i in parts
                     if w.part(i)[10] == lifts.LEAF_FINISH and "d" in w.part(i)[12]]
            reach = g["U"] / 2 + (0.0 if b["flush"] else VAL["FRAME_D"])
            expect(len(frame) > 0 and all(abs(u - reach) < TOL for u in frame), "%s %s: the architrave reaches %s, not "
                   "%s" % (rec["id"], b["stop"]["key"], sorted(set(round(u, 3) for u in frame)), round(reach, 3)))
            spots = {a[1] for a in w.atts if w.part(a[0])[13] == m}
            expect(spots == {lifts.NAMES["call_spot"], lifts.NAMES["display_spot"]}, "%s %s: spots %s" % (
                rec["id"], b["stop"]["key"], spots))
        print("%-13s %4d parts in %d models (%s)" % (rec["id"], len(own), len(models), ", ".join(
            "%s %d" % (w.models[m], len(per_model.get(m, []))) for m in sorted(models) if m != lift_index)))
    for i, j, d in kit.overlaps(w):
        FAILS.append("solid parts %d (%s) and %d (%s) overlap by %.3f" % (i, w.part(i)[0], j, w.part(j)[0], d))
    check_fields(w, fields, set(path_of.values()), leaf_rows)
    check_type(fields)
    # b3: the group is its own field; floor keys are <id>_<one-word key>; a floor's z is its stop's finished floor
    stop_z = {lifts._landing_name(rec, st): st["z"] for rec in layout[lifts.LAYOUT_KEY] for st in rec["stops"]}
    for t in fields:
        expect(t["group"] == lifts.GROUP == "Below", "%s: group %r" % (t["id"], t["group"]))
        for key, f in t["floors"].items():
            head, sep, word = key.partition(lifts.SEP)
            expect(head == t["id"] and sep == lifts.SEP and lifts.KEY_WORD.fullmatch(word) is not None,
                   "%s: floor key %r isn't <id>_<one word>" % (t["id"], key))
            expect(abs(f["z"] - stop_z[key]) < TOL, "%s: floor %s's z %s isn't its stop's" % (t["id"], key, f["z"]))
    bad = records()[4]
    bad["stops"][0]["key"] = "L1_EAST"
    expect(refused(bad), "a two-word stop key was built")
    # answer 61: a teleport on the stage pit, dock and plant stops only
    for t in fields:
        for key, f in t["floors"].items():
            want = key.split(lifts.SEP, 1)[1] in lifts.TELEPORT_KEYS
            expect(("teleport" in f) == want, "%s: floor %s %s a teleport" % (t["id"], key, "lacks" if want else "has"))
    tele = sum(1 for t in fields for f in t["floors"].values() if "teleport" in f)
    expect(tele == len(lifts.TELEPORT_KEYS), "%d teleports, not one per TELEPORT_KEYS stop" % tele)
    # a landing wall facing a lobby is board-formed (toned courses)
    toned = [i for i in range(1, w.count() + 1) if FINISH_TONE_SEP in w.part(i)[10]]
    expect(len(toned) > 0, "no landing wall facing a lobby is board-formed")
    # an optional shaft top (s4's podium galleries): the head rises to top_z, the void and the stops unchanged
    tall = records()[3]
    g0 = lifts.check(tall, VAL)
    tall["top_z"] = g0["z_top"] + g0["T"] + TOP_EXTRA
    g1 = lifts.check(tall, VAL)
    tw = RowWriter()
    lifts.build(None, {lifts.LAYOUT_KEY: [tall]}, tw, kit)
    tr = Read(tw)
    top = max(p[2] for i in range(1, tr.count() + 1) for p in corners(tr.part(i)))
    expect(abs(top - tall["top_z"]) < TOL and g1["void"] == g0["void"] and g1["bands"] == g0["bands"],
           "top_z %s: the shaft tops out at %s" % (tall["top_z"], top))
    tall["top_z"] = g0["z_top"]
    expect(refused(tall), "a top_z under the car's roof was built")
    # an enclosed top stop: nothing of the module at it, the shaft's walls stop at its floor
    enc = records()[3]
    enc["stops"][-1][lifts.ENCLOSED] = True
    path = lifts.PATH_SEP.join((lifts.NAMES["root"], lifts.NAMES["towers"], TOWER_KEY, TOWER_LOBBY, TOWER_HEADS))
    enc["stops"][-1][lifts.LANDING] = path
    ge = lifts.check(enc, VAL)
    ew = RowWriter()
    lifts.build(None, {lifts.LAYOUT_KEY: [enc]}, ew, kit)
    er = Read(ew)
    top = max(p[2] for i in range(1, er.count() + 1) for p in corners(er.part(i)))
    names = set(er.models.values())
    expect(abs(top - enc["stops"][-1]["z"]) < TOL and ge["top"] == enc["stops"][-1]["z"],
           "an enclosed stop: the shaft tops out at %s, not its floor %s" % (top, enc["stops"][-1]["z"]))
    expect(lifts._landing_name(enc, enc["stops"][-1]) not in names, "an enclosed stop got a landing model")
    floor = lifts.lift_fields({lifts.LAYOUT_KEY: [enc]}, kit)[0]["floors"][lifts._landing_name(enc, enc["stops"][-1])]
    expect(floor["lobby"] == path, "an enclosed stop's floor lobby is %r, not its landing %r" % (floor["lobby"], path))
    bad = records()[3]
    bad["stops"][0][lifts.ENCLOSED] = True
    bad["stops"][0][lifts.LANDING] = path
    expect(refused(bad), "an enclosed stop under the top was built")
    bad = records()[3]
    bad["stops"][-1][lifts.ENCLOSED] = True
    expect(refused(bad), "an enclosed stop naming no landing path was built")
    bad = records()[3]
    bad["stops"][-1][lifts.LANDING] = path
    expect(refused(bad), "a landing path on a stop that isn't enclosed was built")
    # bad records
    bad = records()[3]
    bad["door_yaw"], bad["shaft"]["yaw"] = 90.0, 90.0
    expect(refused(bad), "a door off plan x was built")
    bad = records()[2]
    bad["stops"][0]["lobby"]["omit"] = []
    expect(refused(bad), "a lobby keeping the shaft's side was built")
    print("total %d parts, %d lights" % (w.count(), w.lights))
    print("LiftFields:")
    for t in fields:
        print(json.dumps(t, ensure_ascii=False, sort_keys=True))
    for f in FAILS:
        print("FAIL", f)
    print("%s seoul_below_lifts (%d failures)" % ("PASS" if len(FAILS) == 0 else "FAIL", len(FAILS)))
    return 0 if len(FAILS) == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
