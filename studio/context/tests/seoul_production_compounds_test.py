#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_production_compounds.py on one hand-written mock compound (the contract's
Compounds shapes, docs/detail-notes/seoul/production.md, turned by MOCK_YAW): one member part per archive member with
its id, every part inside its compound's model and every model within the chunk limit, the gate row, rung pitch,
structural flags on structure only, finishes from the Finish table only, the riser well left open, and ladder_rows on
its own. The climb, on the mock and on each real compound: the climbing line's box (the ladder's width by
CLIMB_ROOM inward from its inner face, from the plinth top to the cap's top) meets no collidable part but the ladder's
own, the rungs stand at the archive's pitch up to the cap's top, and the stiles stand LADDER_HANDHOLD above it. The
riser well (answers 108, 111): the access side (the riser box's -u wall) faces the pad's centre and stays clear,
every other side is closed (fence, plinth edge, the propped hatch, or a guard and the cabinets beside it), and the guard
stands the house guard height with nothing across below its top rail, clear of the fence, the gate, the cabinets and
the climbing line; no kick lip; every guard part's outer face on its run's plane at the guard's depth outside the edge,
its posts and bars covering each run with no gap; the hatch plate's bottom at the plinth top, nothing below it or
proud of its outer face; nothing but the propped hatch and the fence line's reach stands in the well's opening, up to a
standing avatar over the plinth. On each real compound: the open side's clear width is the well's, the hatch plate
stands on the +u side as long as it less HATCH_GAP each end, and each other side is closed by the guard's bars and the
cabinets from the hatch's outer face to the open side with no gap over the bar spacing. Parts are read through RowWriter.part and corners, the Meta, Models and Gates rows as
the writer was given them (tables()' encoding is the builder's). Prints each failure and one DONE line; exits nonzero
on a failure. Run from the repo root:
    python3 studio/context/tests/seoul_production_compounds_test.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_rows as sr  # noqa: E402
import seoul_production_compounds as spc  # noqa: E402

TOL = 1e-6
MOCK_YAW = 20.0               # the mock compound's plan yaw: nothing may assume axis-aligned compounds
MOCK_CENTRE = (300.0, -40.0)  # its plan centre
RUNG_PITCH = 4 / 3            # the mock ladder's rung pitch (studs)
RUNG_Z0 = 2.0                 # its first rung's height
RUNGS = 57
PLINTH_TOP = 0.8
FENCE = (12.5, 15.5, 8.0, 0.4)  # the fence rectangle's half sizes (u, v), its height and thickness
GAP = (-0.65, 4.65)           # the gate gap's u range on the -v side
CLEARANCE = 0.1
PYLON_HALF = 5.0              # the mock pylon's columns stand at (+-PYLON_HALF, +-PYLON_HALF)
HORIZONTAL_W = 0.73           # its horizontals' section
LADDER_V = -PYLON_HALF + HORIZONTAL_W / 2  # the ladder's line: on the inner face of the -v face's horizontals, as the
#                                           archive's ladders stand
RISER = ((0.0, 12.135), (6.33, 5.67))  # the mock riser well's centre (u, v) and its own size (x, y): turned a quarter
#                                       from the plinth so its +x points out of the +v face, against the +v fence's
#                                       inner face, as riser_boxes turns each riser to its route face's normal
ROUND_TOL = 2e-3              # two of the real table's thousandth roundings: its rung heights' scatter
HOUSE_ROLES = ("ladder_rung", "ladder_stile")  # the house parts the ladder's extension adds
QUARTER = 90.0                # degrees: a quarter turn
END_GAP = 1.0                 # the most a guarded well side may stay open at an end (where the guard stops short of the
#                               fence): half an R15's 2-stud width, too narrow to walk into the well
FINISH = dict(concrete=("Palette", "Concrete"), structural=("Palette", "Fin"), steel_light=("Palette", "Stainless"),
              fence=("Palette", "Grate"), technical=("Palette", "Hood"), bronze=("Palette", "Brass"))

failures = []
count = [0]


def check(label, ok, detail=""):
    count[0] += 1
    if not ok:
        failures.append(label)
        print("FAIL %s%s" % (label, ": " + detail if detail else ""))


def at(u, v, z=0.0):
    """A mock point from compound-local (u, v, z) to plan."""
    c, s = math.cos(math.radians(MOCK_YAW)), math.sin(math.radians(MOCK_YAW))
    return (MOCK_CENTRE[0] + u * c - v * s, MOCK_CENTRE[1] + u * s + v * c, z)


def beam(role, n, a, b, w, h=None):
    return dict(Id="production.%s.%03d" % (role, n), A=at(*a), B=at(*b), W=w, H=w if h is None else h)


def box(role, n, c, s, yaw_off=0.0, prefix="production"):
    return dict(Id="%s.%s.%03d" % (prefix, role, n), C=at(*c), S=s, Yaw=MOCK_YAW + yaw_off)


def mock_fences():
    hu, hv, height, t = FENCE
    z = PLINTH_TOP + height / 2
    ends = [((-hu, -hv), (GAP[0], -hv)), ((GAP[1], -hv), (hu, -hv)), ((hu, -hv), (hu, hv)), ((hu, hv), (-hu, hv)),
            ((-hu, hv), (-hu, -hv))]
    return [beam("fence_panel", i + 1, (a[0], a[1], z), (b[0], b[1], z), t, height) for i, (a, b) in enumerate(ends)]


def mock_frame():
    h = PYLON_HALF
    corners = [(-h, -h), (h, -h), (h, h), (-h, h)]
    cols = [beam("pylon_column", i + 1, (u, v, -1.7), (u, v, 83.3), 1.7) for i, (u, v) in enumerate(corners)]
    hor, dia = [], []
    for level in range(11):
        z = level * 25 / 3
        for k in range(4):
            a, b = corners[k], corners[(k + 1) % 4]
            hor.append(beam("pylon_horizontal", len(hor) + 1, (a[0], a[1], z), (b[0], b[1], z), HORIZONTAL_W))
            if level < 5:
                z1 = (2 * level + 1) * 25 / 3
                z0 = 2 * level * 25 / 3
                dia.append(beam("pylon_diagonal", len(dia) + 1, (a[0], a[1], z0), (b[0], b[1], z1), 0.43))
    return cols, hor, dia


def mock_pylon():
    cols, hor, dia = mock_frame()
    stiles = [beam("ladder_stile", i + 1, (u, LADDER_V, 1.6), (u, LADDER_V, 78.0), 0.33, 0.37)
              for i, u in enumerate((-2.25, 2.25))]
    rungs = [beam("ladder_rung", k + 1, (-2.25, LADDER_V, RUNG_Z0 + k * RUNG_PITCH),
                  (2.25, LADDER_V, RUNG_Z0 + k * RUNG_PITCH), 0.27) for k in range(RUNGS)]
    decks = [box("service_platform", i + 1, (0, -2.33, z), (7.5, 7.67, 0.5)) for i, z in enumerate((33.33, 65.0))]
    guards = [beam("safety_guard", i + 1, (-2.9, -6.0, z + 0.25 + 3.67), (2.9, -6.0, z + 0.25 + 3.67), 0.27)
              for i, z in enumerate((33.33, 65.0))]
    return dict(
        Columns=cols, Horizontals=hor, Diagonals=dia, Cap=box("pylon_cap", 1, (0, 0, 83.3), (24.3, 24.3, 1.83)),
        Ladder=dict(Stiles=stiles, Rungs=rungs), Platforms=decks, Guards=guards,
        Tray=box("vertical_cable_tray", 1, (-1, 5.5, 39), (0.6, 1.07, 76.7)),
        Array=dict(Hanger=beam("array_hanger", 1, (5.3, 0, 83.3), (10.6, 0, 77), 0.77),
                   Suspension=beam("array_suspension", 1, (10.6, 0, 77.3), (10.6, 0, 56.7), 0.43), Modules=[]))


def mock_compound():
    cabinets = []
    for i, (role, kind, u) in enumerate((("distribution_cabinet", "Distribution", -8), ("haze_cabinet", "Haze", -3.5),
                                         ("network_cabinet", "Network", 8))):
        b = box(role, 1, (u, -13, PLINTH_TOP + 3.5), (4.17, 2.67, 7.33))
        b["Kind"] = kind
        cabinets.append(b)
    hinge = at(GAP[0], -FENCE[1], PLINTH_TOP)
    riser = box("service_riser", 1, (RISER[0][0], RISER[0][1], -20), (RISER[1][0], RISER[1][1], 40),
                yaw_off=QUARTER, prefix="house.production")
    riser.update(Index=1, SourceObjectId="basement.production_shaft.001")
    return dict(
        Index=1, Id="production.compound_plinth.001", Centre=at(0, 0, 0.4), Yaw=MOCK_YAW, Azimuth=-4.0,
        Pad=box("independent_foundation", 1, (0, 0, -7.5), (31.7, 38.3, 15)),
        Plinth=box("compound_plinth", 1, (0, 0, PLINTH_TOP / 2), (26.7, 33.3, PLINTH_TOP)),
        Fences=mock_fences(),
        Gate=dict(Id="house.production.compound_gate.001", Hinge=hinge, Gap=GAP[1] - GAP[0],
                  Width=GAP[1] - GAP[0] - 2 * CLEARANCE, Height=FENCE[2], ClosedYaw=MOCK_YAW,
                  OpenYaw=MOCK_YAW - 90),
        Cabinets=cabinets, Riser=riser, Pylon=mock_pylon())


def member_ids(c):
    p = c["Pylon"]
    out = [c["Pad"]["Id"], c["Plinth"]["Id"], c["Gate"]["Id"], p["Cap"]["Id"], p["Tray"]["Id"],
           p["Array"]["Hanger"]["Id"], p["Array"]["Suspension"]["Id"]]
    for group in (c["Fences"], c["Cabinets"], p["Columns"], p["Horizontals"], p["Diagonals"], p["Ladder"]["Stiles"],
                  p["Ladder"]["Rungs"], p["Platforms"], p["Guards"]):
        out += [o["Id"] for o in group]
    return out


# ---- reading the rows back -----------------------------------------------------------------------------------------
P = {c: i for i, c in enumerate(sr.COLUMNS[sr.KEY_PARTS])}
M = {c: i for i, c in enumerate(sr.COLUMNS[sr.KEY_MODELS])}
ME = {c: i for i, c in enumerate(sr.COLUMNS[sr.KEY_META])}
G = {c: i for i, c in enumerate(sr.COLUMNS[sr.KEY_GATES])}


class Recorder(sr.RowWriter):
    """The writer, recording the Meta, Models and Gates rows it is given as written (tables()' encoding is the
    builder's, so the checks read parts through part(i) and these records)."""

    def __init__(self):
        super().__init__()
        self.metas, self.models, self.gates = {}, {}, []

    def meta(self, source_id, group, component, placement):
        index = super().meta(source_id, group, component, placement)
        self.metas[index] = [source_id, group, component, placement]
        return index

    def model(self, name, parent=0, stream=sr.STREAM_ATOMIC, attrs=None, tags=None, pivot_attr="", pivot=None):
        index = super().model(name, parent, stream, attrs, tags, pivot_attr, pivot)
        self.models[index] = [name, parent, stream, attrs, tags, pivot_attr, pivot]
        return index

    def gate(self, model, hx, hy, hz, width, cx, cy, open_yaw, carrier, sound):
        index = super().gate(model, hx, hy, hz, width, cx, cy, open_yaw, carrier, sound)
        self.gates.append([model, hx, hy, hz, width, cx, cy, open_yaw, carrier, sound])
        return index

    def view(self):
        """The rows as written, keyed as the schema: parts read through part(i)."""
        return {sr.KEY_PARTS: [self.part(i) for i in range(1, self.count() + 1)],
                sr.KEY_META: [self.metas[i] for i in range(1, len(self.metas) + 1)],
                sr.KEY_MODELS: [self.models[i] for i in range(1, len(self.models) + 1)],
                sr.KEY_GATES: list(self.gates)}


def build():
    prod = dict(Compounds=[mock_compound()], Finish=FINISH, Detail=dict(GateClearance=CLEARANCE))
    rs = Recorder()
    models = spc.rows(rs, prod)
    return prod, rs, models, rs.view()


def meta_of(t, row):
    return t[sr.KEY_META][row[P["meta"]] - 1]


def chain(t, model):
    out = []
    while model != 0:
        out.append(model)
        model = t[sr.KEY_MODELS][model - 1][M["parent"]]
    return out


def local_aabb(row, frame_box):
    f = (frame_box["C"][0], frame_box["C"][1], frame_box["Yaw"])
    pts = [spc._to_local(f, p) for p in sr.corners(row)]
    return min(p[0] for p in pts), max(p[0] for p in pts), min(p[1] for p in pts), max(p[1] for p in pts)


def overlaps(a, b):
    return a[0] < b[1] - TOL and b[0] < a[1] - TOL and a[2] < b[3] - TOL and b[2] < a[3] - TOL


# ---- checks --------------------------------------------------------------------------------------------------------
def test_members(prod, t):
    c = prod["Compounds"][0]
    ids = member_ids(c)
    parts = t[sr.KEY_PARTS]
    for mid in ids:
        role = spc._component(mid)[1]
        own = [r for r in parts if meta_of(t, r)[ME["sourceId"]] == mid and meta_of(t, r)[ME["component"]] == role]
        check("one member part for %s" % mid, len(own) == 1, "%d" % len(own))
    known = set(ids) | {spc.HATCH_ID % c["Index"], spc.WELL_GUARD_ID % c["Index"]}
    house = {meta_of(t, r)[ME["sourceId"]] for r in parts if meta_of(t, r)[ME["component"]] in HOUSE_ROLES
             and meta_of(t, r)[ME["sourceId"]].startswith(spc.HOUSE + spc.ID_SEP)}
    stray = {meta_of(t, r)[ME["sourceId"]] for r in parts} - known - house
    check("every part carries a member's id or a house id", len(stray) == 0, repr(sorted(stray)))
    for r in parts:
        sid, comp = meta_of(t, r)[ME["sourceId"]], meta_of(t, r)[ME["component"]]
        if sid in house:
            bits = sid.split(spc.ID_SEP)
            group = spc._component(c["Pylon"]["Ladder"]["Rungs"][0]["Id"])[0]
            ok = len(bits) == 4 and bits[1] == group and bits[2] == comp and bits[3].isdigit()
            check("house id %s in the house.<group>.<role>.<nnn> form with its parent's role" % sid, ok)
    check("every part has a Meta", all(r[P["meta"]] > 0 for r in parts))
    placements = {m[ME["placement"]] for m in t[sr.KEY_META]}
    check("one placement group", placements == {spc.PLACEMENT % c["Index"]}, repr(placements))


def test_models(rs, models, t):
    check("one compound model", len(models) == 1)
    top = models[0]
    check("the compound model is atomic", t[sr.KEY_MODELS][top - 1][M["stream"]] == sr.STREAM_ATOMIC)
    outside = [i + 1 for i, r in enumerate(t[sr.KEY_PARTS]) if top not in chain(t, r[P["model"]])]
    check("every part inside the compound model", len(outside) == 0, "%d outside" % len(outside))
    sizes = [rs.parts_in(m + 1) for m in range(len(t[sr.KEY_MODELS]))]
    check("every model within the chunk limit", max(sizes) <= spc.CHUNK_LIMIT, repr(sizes))


def test_gate(prod, t):
    c = prod["Compounds"][0]
    g = c["Gate"]
    rows = t.get(sr.KEY_GATES, [])
    check("one gate row", len(rows) == 1)
    if len(rows) != 1:
        return
    row = rows[0]
    leaf = row[G["model"]]
    check("gate leaf model's parent is the compound", t[sr.KEY_MODELS][leaf - 1][M["parent"]] == 1)
    check("gate hinge", all(math.isclose(row[G[k]], g["Hinge"][i], abs_tol=TOL)
                            for i, k in enumerate(("hx", "hy", "hz"))))
    check("gate width", math.isclose(row[G["width"]], g["Width"], abs_tol=TOL))
    ux, uy = math.cos(math.radians(g["ClosedYaw"])), math.sin(math.radians(g["ClosedYaw"]))
    mid = (g["Hinge"][0] + ux * (CLEARANCE + g["Width"] / 2), g["Hinge"][1] + uy * (CLEARANCE + g["Width"] / 2))
    check("gate centre is the closed leaf's middle", math.isclose(row[G["cx"]], mid[0], abs_tol=TOL)
          and math.isclose(row[G["cy"]], mid[1], abs_tol=TOL), repr((row[G["cx"]], row[G["cy"]], mid)))
    check("gate opens a quarter turn, relative", math.isclose(abs(row[G["openYaw"]]), 90, abs_tol=TOL),
          repr(row[G["openYaw"]]))
    a = math.radians(row[G["openYaw"]])
    dx, dy = mid[0] - g["Hinge"][0], mid[1] - g["Hinge"][1]
    swung = (g["Hinge"][0] + dx * math.cos(a) - dy * math.sin(a), g["Hinge"][1] + dx * math.sin(a) + dy * math.cos(a))
    centre = c["Centre"]
    check("gate swings outward", math.dist(swung, centre[:2]) > math.dist(mid, centre[:2]))
    carrier = t[sr.KEY_PARTS][row[G["carrier"]] - 1]
    check("gate carrier is in the leaf", carrier[P["model"]] == leaf)
    check("gate carrier is the gate's member part",
          meta_of(t, carrier)[ME["component"]] == spc._component(g["Id"])[1])
    check("gate sound", row[G["sound"]] == spc.GATE_SOUND)
    leaf_parts = [r for r in t[sr.KEY_PARTS] if r[P["model"]] == leaf]
    check("gate leaf parts closed at the closed yaw",
          all(math.isclose(r[P["yaw"]] % 360, g["ClosedYaw"] % 360, abs_tol=TOL) for r in leaf_parts
              if r[P["pitch"]] == 0))
    posts = [r for r in t[sr.KEY_PARTS] if meta_of(t, r)[ME["component"]] == "fence_panel.post"]
    hit = [r for r in leaf_parts for p in posts
           if overlaps(local_aabb(r, c["Plinth"]), local_aabb(p, c["Plinth"]))]
    check("gate leaf clear of the fence posts", len(hit) == 0, "%d overlaps" % len(hit))


def test_ladder(prod, t):
    rungs = sorted((r for r in t[sr.KEY_PARTS] if meta_of(t, r)[ME["component"]] == "ladder_rung"),
                   key=lambda r: r[P["cz"]])
    archive = [r for r in rungs if not meta_of(t, r)[ME["sourceId"]].startswith(spc.HOUSE + spc.ID_SEP)]
    check("one part per archive rung", len(archive) == RUNGS, "%d" % len(archive))
    steps = [b[P["cz"]] - a[P["cz"]] for a, b in zip(rungs, rungs[1:])]
    check("compound rung pitch is the archive's, house rungs too",
          all(math.isclose(s, RUNG_PITCH, abs_tol=TOL) for s in steps))
    check("rungs collide and are cylinders", all(sr.FLAG_DECOR not in r[P["flags"]] and r[P["shape"]] == sr.SHAPE_CYL
                                                  for r in rungs))
    rs = sr.Rows()
    m = rs.model("L")
    meta = rs.meta("house.below.riser_ladder.001", "below", "riser_ladder", "riser.01")
    pitch = 0.9
    rung_pts = [((0, 0, 1 + k * pitch), (2, 0, 1 + k * pitch)) for k in range(10)]
    out = spc.ladder_rows(rs, ((0, 0, 0), (0, 0, 12), 0.3, 0.3), ((2, 0, 0), (2, 0, 12), 0.3, 0.3), rung_pts,
                          finish=sr.FINISH_PALETTE + "Stainless", meta=meta, model=m)
    check("ladder_rows returns stiles then rungs", len(out) == 12 and rs.parts_in(m) == 12)
    zs = [rs.part(i)[P["cz"]] for i in out[2:]]
    check("ladder_rows rung pitch equals the input",
          all(math.isclose(b - a, pitch, abs_tol=TOL) for a, b in zip(zs, zs[1:])), repr(zs))
    ends = [sr._to_plan(rs.part(out[2]), (s * rs.part(out[2])[P["sx"]] / 2, 0, 0)) for s in (-1, 1)]
    check("ladder_rows rung spans the stiles", math.dist(ends[0], (0, 0, 1)) < TOL and math.dist(ends[1], (2, 0, 1))
          < TOL, repr(ends))
    check("ladder_rows stile is plumb", math.isclose(rs.part(out[0])[P["sz"]], 12, abs_tol=TOL))
    check("ladder_rows rejects a wrong meta count",
          raises(lambda: spc.ladder_rows(rs, ((0, 0, 0), (0, 0, 1), 1, 1), ((1, 0, 0), (1, 0, 1), 1, 1), [],
                                         finish=sr.FINISH_PALETTE + "Stainless", meta=[meta], model=m)))


def raises(fn):
    try:
        fn()
    except ValueError:
        return True
    return False


def test_structural(t):
    parts = t[sr.KEY_PARTS]
    wrong = [meta_of(t, r)[ME["component"]] for r in parts
             if (sr.FLAG_STRUCTURAL in r[P["flags"]]) != (meta_of(t, r)[ME["component"]] in spc.STRUCTURAL_COMPONENTS)]
    check("structural flag exactly on the structural components", len(wrong) == 0, repr(sorted(set(wrong))))
    check("no decor part is structural",
          all(not (sr.FLAG_DECOR in r[P["flags"]] and sr.FLAG_STRUCTURAL in r[P["flags"]]) for r in parts))
    leaf = t[sr.KEY_GATES][0][G["model"]]
    loose_roles = ("compound_gate", "riser_hatch", "distribution_cabinet", "haze_cabinet", "network_cabinet",
                   "vertical_cable_tray", "array_suspension")
    loose = [r for r in parts if r[P["model"]] == leaf or meta_of(t, r)[ME["component"]].split(".")[0] in loose_roles]
    check("gate, hatch, cabinets, tray and suspension stay unlocked",
          len(loose) > 0 and all(sr.FLAG_STRUCTURAL not in r[P["flags"]] for r in loose))
    frame = [r for r in parts if meta_of(t, r)[ME["component"]] in
             ("fence_panel.post", "pylon_column", "pylon_horizontal", "pylon_diagonal", "pylon_cap")]
    check("posts and the pylon frame are structural", all(sr.FLAG_STRUCTURAL in r[P["flags"]] for r in frame))


def test_finishes(t):
    allowed = {sr.FINISH_PALETTE + v[1] for v in FINISH.values()}
    used = {r[P["finish"]] for r in t[sr.KEY_PARTS]}
    check("every finish from the Finish table", used <= allowed, repr(sorted(used - allowed)))


def test_openings(prod, t):
    c = prod["Compounds"][0]
    parts = t[sr.KEY_PARTS]
    r = c["Riser"]
    riser_row = [sr.SHAPE_BOX, *r["C"], r["S"][0], r["S"][1], r["S"][2], r["Yaw"], 0, 0, "", 0, "", 0]
    for key in ("Pad", "Plinth"):
        hole = local_aabb(riser_row, c[key])
        own = [r for r in parts if meta_of(t, r)[ME["sourceId"]] == c[key]["Id"]
               and meta_of(t, r)[ME["component"]].split(".")[-1] in (spc._component(c[key]["Id"])[1], "piece")]
        check("%s split into pieces" % key, len(own) > 1, "%d" % len(own))
        check("%s leaves the riser well open" % key, not any(overlaps(local_aabb(r, c[key]), hole) for r in own))
    hatch = [r for r in parts if meta_of(t, r)[ME["sourceId"]] == spc.HATCH_ID % c["Index"]]
    hole = local_aabb(riser_row, c["Plinth"])
    plate = [r for r in hatch if meta_of(t, r)[ME["component"]] == "riser_hatch"]
    check("the hatch plate stands up", len(plate) == 1 and plate[0][P["sz"]] > plate[0][P["sy"]])
    _, hatch_side = access_hatch(c)
    # inside the opening, its back on the edge or, where the fence closes the side, on the posts' feet
    band = strip(hatch_side, -spc.HATCH_T - spc.FENCE_FOOT[0] - TOL)
    check("the hatch plate stands over its hatch side's edge", len(plate) == 1
          and all(b[0] >= band[0] - TOL and b[1] <= band[1] + TOL and b[2] >= band[2] - TOL and b[3] <= band[3] + TOL
                  for b in [local_aabb(plate[0], c["Plinth"])]))
    for deck in c["Pylon"]["Platforms"] + [c["Pylon"]["Cap"]]:
        role = spc._component(deck["Id"])[1]
        pieces = [r for r in parts if meta_of(t, r)[ME["sourceId"]] == deck["Id"]
                  and meta_of(t, r)[ME["component"]] in (role, role + spc.DETAIL_SEP + spc.D["piece"])]
        check("%s opens round the climbing line in pieces" % deck["Id"], len(pieces) > 1, "%d" % len(pieces))
        check("%s pieces collide" % deck["Id"], all(sr.FLAG_DECOR not in r[P["flags"]] for r in pieces))
    for deck in c["Pylon"]["Platforms"]:
        posts = [r for r in parts if meta_of(t, r)[ME["component"]] == "safety_guard.post"
                 and r[P["cz"]] > deck["C"][2] and r[P["cz"]] - deck["C"][2] < spc.GUARD_POST[1]]
        mids = [r for r in parts if meta_of(t, r)[ME["component"]] == "safety_guard.rail"
                and r[P["cz"]] > deck["C"][2] and r[P["cz"]] - deck["C"][2] < spc.GUARD_POST[1]]
        check("landing %s's guard keeps its posts and mid rails" % deck["Id"],
              len(posts) > 1 and len(mids) == len(posts) - 1, "%d posts, %d mid rails" % (len(posts), len(mids)))


# ---- the climb and the riser guard (the mock and each real compound) -----------------------------------------------
def _sub(a, b):
    return tuple(x - y for x, y in zip(a, b))


def _dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def _cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _axes(cs):
    """A box's three edge directions from its 8 corners (seoul_rows' order: x, then y, then z bits)."""
    return [_sub(cs[4], cs[0]), _sub(cs[2], cs[0]), _sub(cs[1], cs[0])]


def intersects(a, b):
    """Two oriented boxes (8 corners each) overlap by more than TOL (separating axes: both boxes' faces and the 9 edge
    crosses); touching is clear."""
    aa, bb = _axes(a), _axes(b)
    for ax in aa + bb + [_cross(x, y) for x in aa for y in bb]:
        n = math.sqrt(_dot(ax, ax))
        if n <= TOL:
            continue
        pa = [_dot(q, ax) / n for q in a]
        pb = [_dot(q, ax) / n for q in b]
        if max(pa) <= min(pb) + TOL or max(pb) <= min(pa) + TOL:
            return False
    return True


def climb_box(c):
    """The climbing line's 8 corners from the table's data alone: the ladder's width (each stile's outer face) by
    CLIMB_ROOM inward (toward the cap's centre) from its inner face, from the plinth top to the cap's top."""
    p = c["Pylon"]
    a, b = p["Ladder"]["Stiles"]
    rung = p["Ladder"]["Rungs"][0]
    wl = math.dist(a["A"][:2], b["A"][:2])
    across = ((b["A"][0] - a["A"][0]) / wl, (b["A"][1] - a["A"][1]) / wl)
    mid = ((a["A"][0] + b["A"][0]) / 2, (a["A"][1] + b["A"][1]) / 2)
    inward = (-across[1], across[0])
    if _dot(inward, _sub(p["Cap"]["C"][:2], mid)) < 0:
        inward = (-inward[0], -inward[1])
    half = wl / 2 + max(a["W"], b["W"]) / 2
    face = max(a["H"], b["H"], rung["W"]) / 2
    z0 = c["Plinth"]["C"][2] + c["Plinth"]["S"][2] / 2
    top = p["Cap"]["C"][2] + p["Cap"]["S"][2] / 2
    out = []
    for s in (-half, half):
        for n in (face, face + spc.CLIMB_ROOM):
            for z in (z0, top):
                out.append((mid[0] + across[0] * s + inward[0] * n, mid[1] + across[1] * s + inward[1] * n, z))
    return out


def own_parts(t, c):
    placement = spc.PLACEMENT % c["Index"]
    return [r for r in t[sr.KEY_PARTS] if meta_of(t, r)[ME["placement"]] == placement]


def test_climb(c, t, label):
    """The climbing line clear, the rungs at the archive's pitch to the cap's top, the stiles past it."""
    parts = own_parts(t, c)
    box = climb_box(c)
    ladder = ("ladder_stile", "ladder_rung")
    hits = sorted({meta_of(t, r)[ME["sourceId"]] + ":" + meta_of(t, r)[ME["component"]] for r in parts
                   if sr.FLAG_DECOR not in r[P["flags"]] and meta_of(t, r)[ME["component"]] not in ladder
                   and intersects(box, sr.corners(r))})
    check("%s: the climbing line meets no collidable part but the ladder" % label, len(hits) == 0, repr(hits[:6]))
    top = c["Pylon"]["Cap"]["C"][2] + c["Pylon"]["Cap"]["S"][2] / 2
    archive = sorted(r["A"][2] for r in c["Pylon"]["Ladder"]["Rungs"])
    pitch = (archive[-1] - archive[0]) / (len(archive) - 1)
    zs = sorted(r[P["cz"]] for r in parts if meta_of(t, r)[ME["component"]] == "ladder_rung")
    steps = [b - a for a, b in zip(zs, zs[1:])]
    check("%s: consecutive rungs at the archive's pitch %.4f" % (label, pitch),
          all(math.isclose(d, pitch, abs_tol=ROUND_TOL) for d in steps), "%.4f to %.4f" % (min(steps), max(steps)))
    check("%s: the top rung within a pitch under the cap's top" % (label,), zs[-1] <= top + TOL
          and top - zs[-1] < pitch, "%.3f under %.3f" % (zs[-1], top))
    stiles = [r for r in parts if meta_of(t, r)[ME["component"]] == "ladder_stile"]
    for s in c["Pylon"]["Ladder"]["Stiles"]:
        mine = sorted((min(q[2] for q in sr.corners(r)), max(q[2] for q in sr.corners(r))) for r in stiles
                      if math.dist((r[P["cx"]], r[P["cy"]]), s["A"][:2]) <= TOL)
        joined = all(b[0] <= a[1] + TOL for a, b in zip(mine, mine[1:]))
        reach = mine[-1][1] if mine else -math.inf
        check("%s: stile %s runs unbroken to LADDER_HANDHOLD over the cap's top" % (label, s["Id"]),
              joined and math.isclose(reach, top + spc.LADDER_HANDHOLD, abs_tol=TOL), "%.3f" % reach)


def well_sides(c):
    """The riser well's sides in the plinth's frame: (name, outward unit (du, dv), the edge's coordinate, span)."""
    r = c["Riser"]
    row = [sr.SHAPE_BOX, *r["C"], r["S"][0], r["S"][1], r["S"][2], r["Yaw"], 0, 0, "", 0, "", 0]
    u0, u1, v0, v1 = local_aabb(row, c["Plinth"])
    return [("v0", (0, -1), v0, (u0, u1)), ("v1", (0, 1), v1, (u0, u1)), ("u0", (-1, 0), u0, (v0, v1)),
            ("u1", (1, 0), u1, (v0, v1))]


def guard_room(c):
    """The strip outside a well side where its guard (or the fence) stands: the guard's depth, from the rail section
    the compounds module takes (the first landing guard's)."""
    return spc.well_guard_depth(c["Pylon"]["Guards"][0]["W"])


def strip(side, depth):
    """A side's strip outside the edge, depth deep, as a local (u0, u1, v0, v1) box."""
    _, (du, dv), at, (lo, hi) = side
    if du == 0:
        return (lo, hi) + tuple(sorted((at, at + dv * depth)))
    return tuple(sorted((at, at + du * depth))) + (lo, hi)


def access_hatch(c):
    """The well's access side and hatch side (well_sides' entries): the riser box's ACCESS_SIDE u wall and the one
    opposite, matched by their outward directions in the plinth's frame."""
    d = math.radians(c["Riser"]["Yaw"] - c["Plinth"]["Yaw"])
    plus = (math.cos(d), math.sin(d))  # the riser's own +u in the plinth's frame
    sides = well_sides(c)

    def facing(sign):
        return max(sides, key=lambda s: sign * (s[1][0] * plus[0] + s[1][1] * plus[1]))
    return facing(spc.ACCESS_SIDE), facing(-spc.ACCESS_SIDE)


def covered(spans, lo, hi):
    """Spans (a, b) cover [lo, hi] leaving no opening wider than END_GAP, at the ends or between them."""
    reach = lo
    for a, b in sorted(spans):
        if a > reach + END_GAP:
            return False
        reach = max(reach, b)
    return reach >= hi - END_GAP


CABINET_ROLES = ("distribution_cabinet", "network_cabinet", "haze_cabinet")


def test_well_guard(c, t, label):
    """Answer 108: the access side (the riser box's -u wall) faces the pad's centre and stays clear of hatch and guard
    over the well's width; every other side is closed, by the fence, the plinth's edge, the propped hatch (its side) or
    a guard with any cabinet beside it; the guard stands the house guard height with nothing across below its top rail,
    clear of the fence, the gate, the cabinets and the climbing line."""
    parts = own_parts(t, c)
    gid = spc.WELL_GUARD_ID % c["Index"]
    comp = lambda r: meta_of(t, r)[ME["component"]]  # noqa: E731
    pl = c["Plinth"]
    guard = [r for r in parts if meta_of(t, r)[ME["sourceId"]] == gid]
    rails = [r for r in guard if comp(r) == spc._component(gid)[1]]
    hatch = [r for r in parts if meta_of(t, r)[ME["sourceId"]] == spc.HATCH_ID % c["Index"]]
    plate = [r for r in hatch if comp(r) == "riser_hatch"]
    fence = [r for r in parts if comp(r).split(spc.DETAIL_SEP)[0] == "fence_panel"]
    cabinets = [r for r in parts if comp(r).split(spc.DETAIL_SEP)[0] in CABINET_ROLES]
    r = c["Riser"]
    minus_u = (-math.cos(math.radians(r["Yaw"])), -math.sin(math.radians(r["Yaw"])))
    toward = (pl["C"][0] - r["C"][0], pl["C"][1] - r["C"][1])
    check("%s: the riser's -u wall faces the pad's centre" % label,
          spc.ACCESS_SIDE == -1 and minus_u[0] * toward[0] + minus_u[1] * toward[1] > 0)
    access, hatch_side = access_hatch(c)
    room_d = guard_room(c)
    near = strip(access, 2 * room_d)
    hit = [comp(q) for q in guard + hatch if overlaps(local_aabb(q, pl), near)]
    check("%s: the access side (%s) clear of hatch and guard over the well's width" % (label, access[0]),
          len(hit) == 0, repr(sorted(set(hit))))
    hu, hv = pl["S"][0] / 2, pl["S"][1] / 2
    for side in well_sides(c):
        name, (du, dv), at, (lo, hi) = side
        if side == access:
            continue
        room = strip(side, room_d)
        if abs(abs(at) - (hv if du == 0 else hu)) <= TOL or any(overlaps(local_aabb(q, pl), room) for q in fence):
            continue  # at the plinth's edge or closed by the fence
        if side == hatch_side:
            spans = [local_aabb(q, pl) for q in plate if overlaps(local_aabb(q, pl), strip(side, -spc.HATCH_T))]
            what = "the hatch"
        else:
            spans = [b for b in (local_aabb(q, pl) for q in guard + cabinets) if overlaps(b, room)]
            what = "its guard and cabinets"
        spans = [(b[0], b[1]) if du == 0 else (b[2], b[3]) for b in spans]
        check("%s: the well's side %s closed by %s along its length" % (label, name, what),
              len(spans) > 0 and covered(spans, lo, hi), repr(sorted(spans)))
    leaf = [q for q in t[sr.KEY_PARTS] if meta_of(t, q)[ME["sourceId"]] == c["Gate"]["Id"]
            and meta_of(t, q)[ME["placement"]] == spc.PLACEMENT % c["Index"]]
    box = climb_box(c)
    hit = [comp(q) for q in guard if intersects(box, sr.corners(q))
           or any(intersects(sr.corners(q), sr.corners(o)) for o in fence + leaf + cabinets)]
    check("%s: the riser guard clear of the fence, the gate, the cabinets and the climbing line" % label,
          len(hit) == 0, repr(sorted(set(hit))))
    hit = [comp(q) for q in hatch if any(intersects(sr.corners(q), sr.corners(o)) for o in fence + leaf + cabinets)]
    check("%s: the hatch clear of the fence, the gate and the cabinets" % label, len(hit) == 0,
          repr(sorted(set(hit))))
    posts = [q for q in guard if comp(q) == "riser_guard.post"]
    check("%s: the riser guard's posts structural, its rails and bars not" % label,
          len(posts) > 0 and all(sr.FLAG_STRUCTURAL in q[P["flags"]] for q in posts)
          and all(sr.FLAG_STRUCTURAL not in q[P["flags"]] and sr.FLAG_DECOR not in q[P["flags"]]
                  for q in guard if q not in posts))
    ptop = pl["C"][2] + pl["S"][2] / 2
    house_h = spc.context_plan.P["BALUSTRADE_H"]
    tops = [max(q[2] for q in sr.corners(x)) for x in rails]
    check("%s: the riser guard's top rail at the house guard height %.2f" % (label, house_h),
          len(tops) > 0 and all(math.isclose(z - ptop, house_h, abs_tol=TOL) for z in tops))
    flat = [comp(q) for q in guard if q not in rails and max(q[P["sx"]], q[P["sy"]]) >= q[P["sz"]]]
    check("%s: nothing across the riser guard below its top rail (upright posts and bars only)" % label,
          len(flat) == 0, repr(sorted(set(flat))))
    test_no_lip(c, t, label, parts)
    test_guard_face(c, t, label, guard, rails)
    test_hatch_face(c, t, label, hatch, plate)


def test_no_lip(c, t, label, parts):
    """Answer 111: no kick lip round the well: no hatch or guard part is a kick plate, and no kick plate stands on the
    plinth's top."""
    pl = c["Plinth"]
    ptop = pl["C"][2] + pl["S"][2] / 2
    well = {spc.HATCH_ID % c["Index"], spc.WELL_GUARD_ID % c["Index"]}
    kick = spc.DETAIL_SEP + spc.D["kick"]
    lips = [meta_of(t, q)[ME["sourceId"]] for q in parts if meta_of(t, q)[ME["component"]].endswith(kick)
            and (meta_of(t, q)[ME["sourceId"]] in well or min(p[2] for p in sr.corners(q)) <= ptop + TOL)]
    check("%s: no kick lip round the riser well" % label, len(lips) == 0, repr(sorted(set(lips))))


def run_of(rail, pl, hole):
    """A riser guard rail's run in the plinth's frame: (along_u, sign, edge, (lo, hi)), sign its side's outward sign,
    edge the well's edge it guards and (lo, hi) the rail's span along it."""
    b = local_aabb(rail, pl)
    along_u = b[1] - b[0] > b[3] - b[2]
    mid = (b[2] + b[3]) / 2 if along_u else (b[0] + b[1]) / 2
    lo, hi = (hole[2], hole[3]) if along_u else (hole[0], hole[1])
    sign = 1 if mid > (lo + hi) / 2 else -1
    return along_u, sign, (hi if sign > 0 else lo), face(b, along_u, sign)[0]


def face(b, along_u, sign):
    """A local box's (span along a run, outer face across it) for a run along u (along_u) facing out by sign."""
    span, across = ((b[0], b[1]), (b[2], b[3])) if along_u else ((b[2], b[3]), (b[0], b[1]))
    return span, (across[1] if sign > 0 else across[0])


def test_guard_face(c, t, label, guard, rails):
    """Answer 111: on each run of the riser guard (a top rail and the posts and bars under it), every part's outer face
    lies on one plane, the guard's depth outside the well's edge, and the posts and bars cover the rail's length with no
    gap between them (touching bars leave a walking humanoid no gap to climb); every guard part is on a run."""
    pl, r = c["Plinth"], c["Riser"]
    hole = local_aabb([sr.SHAPE_BOX, *r["C"], r["S"][0], r["S"][1], r["S"][2], r["Yaw"], 0, 0, "", 0, "", 0], pl)
    depth = guard_room(c)
    seen = set()
    for rail in rails:
        along_u, sign, edge, (lo, hi) = run_of(rail, pl, hole)
        plane = edge + sign * depth
        members = []
        for k, q in enumerate(guard):
            span, outer = face(local_aabb(q, pl), along_u, sign)
            if lo - TOL <= (span[0] + span[1]) / 2 <= hi + TOL and abs(outer - plane) <= TOL:
                members.append((q, span))
                seen.add(k)
        check("%s: the riser guard's rail at %.3f..%.3f flush on its plane %.3f outside the well's edge"
              % (label, lo, hi, depth), abs(face(local_aabb(rail, pl), along_u, sign)[1] - plane) <= TOL)
        uprights = [span for q, span in members if q is not rail]
        check("%s: the riser guard's posts and bars cover its run at %.3f..%.3f with no gap" % (label, lo, hi),
              len(uprights) > 0 and tiles(uprights, lo, hi), repr(gaps(uprights, lo, hi)[:4]))
    stray = [meta_of(t, q)[ME["component"]] for k, q in enumerate(guard) if k not in seen]
    check("%s: every riser guard part's outer face on its run's plane" % label, len(rails) > 0 and len(stray) == 0,
          repr(sorted(set(stray))))


def gaps(spans, lo, hi):
    """The openings wider than TOL that spans (a, b) leave in [lo, hi]."""
    out, reach = [], lo
    for a, b in sorted(spans):
        if a > reach + TOL:
            out.append((reach, a))
        reach = max(reach, b)
    if reach < hi - TOL:
        out.append((reach, hi))
    return out


def tiles(spans, lo, hi):
    return len(gaps(spans, lo, hi)) == 0


def test_hatch_face(c, t, label, hatch, plate):
    """Answer 111: the hatch plate's bottom at the plinth top (no gap under it), no hatch part below it, and nothing
    proud of its outer face (its knuckles and handle on its well side)."""
    pl = c["Plinth"]
    ptop = pl["C"][2] + pl["S"][2] / 2
    _, (du, dv), _, _ = access_hatch(c)[1]

    def outward(q):
        return max(du * u + dv * v for u, v in (spc._to_local((pl["C"][0], pl["C"][1], pl["Yaw"]), p)
                                                for p in sr.corners(q)))
    bottom = min(p[2] for p in sr.corners(plate[0])) if len(plate) == 1 else math.inf
    check("%s: the hatch plate's bottom at the plinth top" % label, math.isclose(bottom, ptop, abs_tol=TOL),
          "%.4f vs %.4f" % (bottom, ptop))
    low = [meta_of(t, q)[ME["component"]] for q in hatch if min(p[2] for p in sr.corners(q)) < ptop - TOL]
    check("%s: nothing of the hatch below its plate's bottom" % label, len(low) == 0, repr(sorted(set(low))))
    face = outward(plate[0]) if len(plate) == 1 else -math.inf
    proud = [meta_of(t, q)[ME["component"]] for q in hatch if outward(q) > face + TOL]
    check("%s: nothing proud of the hatch's outer face" % label, len(proud) == 0, repr(sorted(set(proud))))


def across_of(b, side):
    """A local box's (span along a well side, span across it) for well_sides' side."""
    _, (du, _), _, _ = side
    return ((b[0], b[1]), (b[2], b[3])) if du == 0 else ((b[2], b[3]), (b[0], b[1]))


def test_well_closure(c, t, label):
    """Answers 108, 111 on a real compound: the well's open side is the riser box's -u wall (access_hatch), its clear
    width the well's own (no guard, hatch or cabinet in its strip); the hatch plate stands on the +u side (nearer its
    edge than the open side's), along it, as long as it less HATCH_GAP each end; each other side is closed by the
    guard's posts and bars and the cabinets standing on its edge, from the hatch plate's outer face to the open side's
    edge, with no opening wider than the bar spacing (TOUCHING_BAR_PITCH). Returns the riser guard's part count."""
    parts = own_parts(t, c)
    comp = lambda r: meta_of(t, r)[ME["component"]]  # noqa: E731
    pl = c["Plinth"]
    gid = spc.WELL_GUARD_ID % c["Index"]
    guard = [r for r in parts if meta_of(t, r)[ME["sourceId"]] == gid]
    uprights = [r for r in guard if comp(r) != spc._component(gid)[1]]  # posts and bars, not the top rail
    plate = [r for r in parts if meta_of(t, r)[ME["sourceId"]] == spc.HATCH_ID % c["Index"]
             and comp(r) == "riser_hatch"]
    cab_comps = set(CABINET_ROLES) | {role + spc.DETAIL_SEP + spc.D["base"] for role in CABINET_ROLES}
    cabinets = [r for r in parts if comp(r) in cab_comps]  # each body and its base, standing on the plinth
    access, hatch_side = access_hatch(c)
    room_d = guard_room(c)
    blockers = [b for b in (local_aabb(q, pl) for q in guard + plate + cabinets) if overlaps(b, strip(access, room_d))]
    lo, hi = access[3]
    open_w = max((b - a for a, b in gaps([across_of(x, access)[0] for x in blockers], lo, hi)), default=0.0)
    check("%s: the open side is the riser's -u wall (%s), clear over the well's width %.3f" % (label, access[0], hi - lo),
          math.isclose(open_w, hi - lo, abs_tol=TOL), "clear %.3f" % open_w)
    if len(plate) != 1:
        check("%s: one hatch plate" % label, False, "%d" % len(plate))
        return len(guard)
    _, (du, dv), h_at, (h_lo, h_hi) = hatch_side
    span, across = across_of(local_aabb(plate[0], pl), hatch_side)
    mid = (across[0] + across[1]) / 2
    check("%s: the hatch plate on the +u side (%s), along it, its length the side's less HATCH_GAP each end"
          % (label, hatch_side[0]),
          abs(mid - h_at) < abs(mid - access[2]) and math.isclose(span[0], h_lo + spc.HATCH_GAP, abs_tol=TOL)
          and math.isclose(span[1], h_hi - spc.HATCH_GAP, abs_tol=TOL),
          "plate %.3f..%.3f across %.3f..%.3f, side at %.3f along %.3f..%.3f" % (*span, *across, h_at, h_lo, h_hi))
    back = across[1] if du + dv > 0 else across[0]  # the plate's outer face
    for side in well_sides(c):
        if side in (access, hatch_side):
            continue
        room = strip(side, room_d)
        closers = [across_of(b, side)[0] for b in (local_aabb(q, pl) for q in uprights + cabinets)
                   if overlaps(b, room)]
        open_gaps = [(a, b) for a, b in gaps(closers, *sorted((back, access[2]))) if b - a > spc.TOUCHING_BAR_PITCH]
        check("%s: the well's side %s closed by the guard's bars and the cabinets from the hatch to the open side, "
              "no gap over %.2f" % (label, side[0], spc.TOUCHING_BAR_PITCH),
              len(closers) > 0 and len(open_gaps) == 0, repr([(round(a, 3), round(b, 3)) for a, b in open_gaps]))
    return len(guard)


WELL_OVER = ("riser_hatch", "riser_hatch.knuckle", "riser_hatch.handle")  # the propped hatch stands over the opening
FENCE_LINE = ("fence_panel", "compound_gate")  # the fence line and its gate's leaf: the well stands against (and, where
#                                                a column's base plate pushes it, just under) the line's thickness


def test_well_clear(c, t, label):
    """Nothing stands in the riser well's opening, from the riser's foot to a standing avatar over the plinth's top (in
    plan, within the table's rounding), but the propped hatch (it stands over the opening's edge) and the fence line
    with its gate (its posts' feet reach over the edge where the well stands against the line, and where a column's base
    plate pushes the well out, the line's thickness stands just over it): no pylon member at grade, base plate, cable
    tray, cabinet or its base, and no pad or plinth piece."""
    r, pl = c["Riser"], c["Plinth"]
    row = [sr.SHAPE_BOX, *r["C"], r["S"][0], r["S"][1], r["S"][2], r["Yaw"], 0, 0, "", 0, "", 0]
    hole = local_aabb(row, pl)
    z0, z1 = r["C"][2] - r["S"][2] / 2, pl["C"][2] + pl["S"][2] / 2 + spc.AVATAR_H
    hit = []
    for q in own_parts(t, c):
        comp = meta_of(t, q)[ME["component"]]
        if comp in WELL_OVER or comp.split(spc.DETAIL_SEP)[0] in FENCE_LINE:
            continue
        b = local_aabb(q, pl)
        zs = [p[2] for p in sr.corners(q)]
        inside = (b[0] < hole[1] - ROUND_TOL and hole[0] < b[1] - ROUND_TOL and b[2] < hole[3] - ROUND_TOL
                  and hole[2] < b[3] - ROUND_TOL)
        if inside and min(zs) < z1 - TOL and z0 < max(zs) - TOL:
            hit.append(meta_of(t, q)[ME["sourceId"]] + ":" + comp)
    check("%s: nothing stands in the riser well's opening but the hatch and the fence line's reach" % label,
          len(hit) == 0, repr(sorted(set(hit))[:6]))


def test_real_data():
    """The real Production table, once seoul_production.py is on the branch: every gate opens a quarter turn,
    outward, and every model stays within the chunk limit."""
    here = os.path.dirname(HERE)
    path = os.path.join(here, "seoul_production.py")
    if not os.path.exists(path):
        print("NOTE seoul_production.py isn't on this branch yet: the real-data checks run once it lands")
        return
    import runpy
    import seoul_plan
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    prod = runpy.run_path(path, run_name="notmain")["section"](ctx)
    rs = Recorder()
    spc.rows(rs, prod)
    gates = rs.gates
    check("real data: a gate per compound", len(gates) == len(prod["Compounds"]), "%d" % len(gates))
    check("real data: every gate opens a quarter turn",
          all(math.isclose(abs(g[G["openYaw"]]), 90, abs_tol=TOL) for g in gates),
          repr([g[G["openYaw"]] for g in gates]))
    for comp, g in zip(prod["Compounds"], gates):
        h, ang = (g[G["hx"]], g[G["hy"]]), math.radians(g[G["openYaw"]])
        dx, dy = g[G["cx"]] - h[0], g[G["cy"]] - h[1]
        swung = (h[0] + dx * math.cos(ang) - dy * math.sin(ang), h[1] + dx * math.sin(ang) + dy * math.cos(ang))
        check("real data: compound %d's gate swings outward" % comp["Index"],
              math.dist(swung, comp["Centre"][:2]) > math.dist((g[G["cx"]], g[G["cy"]]), comp["Centre"][:2]))
    sizes = [rs.parts_in(m) for m in rs.models]
    check("real data: every model within the chunk limit", max(sizes) <= spc.CHUNK_LIMIT, repr(max(sizes)))
    t = rs.view()
    guard_parts = []
    for comp in prod["Compounds"]:
        label = "real data: compound %d" % comp["Index"]
        test_climb(comp, t, label)
        test_well_guard(comp, t, label)
        test_well_clear(comp, t, label)
        guard_parts.append("%d:%d" % (comp["Index"], test_well_closure(comp, t, label)))
    print("NOTE real data: %d compound parts; riser guard parts by compound %s" % (rs.count(), " ".join(guard_parts)))


def main():
    prod, rs, models, t = build()
    test_members(prod, t)
    test_models(rs, models, t)
    test_gate(prod, t)
    test_ladder(prod, t)
    test_structural(t)
    test_finishes(t)
    test_openings(prod, t)
    test_climb(prod["Compounds"][0], t, "mock")
    test_well_guard(prod["Compounds"][0], t, "mock")
    test_well_clear(prod["Compounds"][0], t, "mock")
    test_real_data()
    wrapped = sr.Rows()
    spc.rows(wrapped, dict(Production=dict(Compounds=[mock_compound()], Finish=FINISH,
                                           Detail=dict(GateClearance=CLEARANCE))))
    check("rows reads a table wrapped as Production", wrapped.count() == rs.count())
    print("DONE seoul_production_compounds %d checks, %d failed (%d parts)" % (count[0], len(failures), rs.count()))
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
