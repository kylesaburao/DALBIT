#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_production_compounds.py on one hand-written mock compound (the contract's
Compounds shapes, docs/detail-notes/seoul/production.md, turned by MOCK_YAW): one member part per archive member with
its id, every part inside its compound's model and every model within the chunk limit, the gate row, rung pitch,
structural flags on structure only, finishes from the Finish table only, the riser well and the ladder's opening left
open, and ladder_rows on its own. Parts are read through RowWriter.part and corners, the Meta, Models and Gates rows as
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
LADDER_V = -5.1               # the ladder's line, on the pylon's -v face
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
    corners = [(-5, -5), (5, -5), (5, 5), (-5, 5)]
    cols = [beam("pylon_column", i + 1, (u, v, -1.7), (u, v, 83.3), 1.7) for i, (u, v) in enumerate(corners)]
    hor, dia = [], []
    for level in range(11):
        z = level * 25 / 3
        for k in range(4):
            a, b = corners[k], corners[(k + 1) % 4]
            hor.append(beam("pylon_horizontal", len(hor) + 1, (a[0], a[1], z), (b[0], b[1], z), 0.73))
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
    riser = box("service_riser", 1, (9.1, 5, -20), (6.33, 5.67, 40), prefix="house.production")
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
    known = set(ids) | {spc.HATCH_ID % c["Index"]}
    stray = {meta_of(t, r)[ME["sourceId"]] for r in parts} - known
    check("every part carries a member's id", len(stray) == 0, repr(sorted(stray)))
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
    check("one part per rung", len(rungs) == RUNGS, "%d" % len(rungs))
    steps = [b[P["cz"]] - a[P["cz"]] for a, b in zip(rungs, rungs[1:])]
    check("compound rung pitch is the archive's", all(math.isclose(s, RUNG_PITCH, abs_tol=TOL) for s in steps))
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
    check("the riser hatch stands propped open beside the well",
          len(hatch) > 0 and not any(overlaps(local_aabb(r, c["Plinth"]), hole) for r in hatch))
    plate = [r for r in hatch if meta_of(t, r)[ME["component"]] == "riser_hatch"]
    check("the hatch plate stands up", len(plate) == 1 and plate[0][P["sz"]] > plate[0][P["sy"]])
    lip = [r for r in hatch if meta_of(t, r)[ME["component"]] == "riser_hatch.kick"]
    check("a kick-plate lip on each side of the opening", len(lip) == 4
          and all(sr.FLAG_DECOR not in r[P["flags"]] for r in lip))
    for deck in c["Pylon"]["Platforms"]:
        pieces = [r for r in parts if meta_of(t, r)[ME["sourceId"]] == deck["Id"]
                  and meta_of(t, r)[ME["component"]] in ("service_platform", "service_platform.piece")]
        f = (deck["C"][0], deck["C"][1], deck["Yaw"])
        stile_v = [spc._to_local(f, s["A"])[1] for s in c["Pylon"]["Ladder"]["Stiles"]]
        stile_u = [spc._to_local(f, s["A"])[0] for s in c["Pylon"]["Ladder"]["Stiles"]]
        climb = (min(stile_u), max(stile_u), min(stile_v) - spc.LADDER_HOLE[2], max(stile_v))
        check("landing %s keeps the ladder's opening" % deck["Id"],
              len(pieces) > 1 and not any(overlaps(local_aabb(r, deck), climb) for r in pieces))
        check("landing %s pieces collide" % deck["Id"], all(sr.FLAG_DECOR not in r[P["flags"]] for r in pieces))
        posts = [r for r in parts if meta_of(t, r)[ME["component"]] == "safety_guard.post"
                 and r[P["cz"]] > deck["C"][2] and r[P["cz"]] - deck["C"][2] < spc.GUARD_POST[1]]
        front = (climb[0], climb[1], -math.inf, climb[3])
        check("landing %s's guard posts stand clear of the climb" % deck["Id"],
              len(posts) > 0 and not any(overlaps(local_aabb(r, deck), front) for r in posts))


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


def main():
    prod, rs, models, t = build()
    test_members(prod, t)
    test_models(rs, models, t)
    test_gate(prod, t)
    test_ladder(prod, t)
    test_structural(t)
    test_finishes(t)
    test_openings(prod, t)
    test_real_data()
    wrapped = sr.Rows()
    spc.rows(wrapped, dict(Production=dict(Compounds=[mock_compound()], Finish=FINISH,
                                           Detail=dict(GateClearance=CLEARANCE))))
    check("rows reads a table wrapped as Production", wrapped.count() == rs.count())
    print("DONE seoul_production_compounds %d checks, %d failed (%d parts)" % (count[0], len(failures), rs.count()))
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
