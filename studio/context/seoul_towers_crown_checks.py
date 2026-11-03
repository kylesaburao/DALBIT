#!/usr/bin/env python3
"""The crowns' checks (brief 42, s4): seoul_towers_crown.checks(ctx, tables, towers) runs `checks` here, on the design
towers among `towers` and the section's tables (the encoded rows and the crown's own tables). Pure Python.

    checks(ctx, tables, towers) -> [(passed, message)]:
    - per tower: the loft ends at the crown's foot (its top within HEIGHT_TOL of crown_foot)
    - heights: NEEDLE's point's apex at the archive's top, at least MIN_POINT over its top tier, and the mast's lamp's
      top at NEEDLE_TOP; GUST's high roof's top at the archive's top; SKY GATE's beam at BEAM_M and its roof's top at
      TOP_M (all within HEIGHT_TOL)
    - every crown part's sides within [MIN_SIZE, MAX_SIZE]
    - the runs (the Crowns entries' run ids, in the section's shared ArchDomains and Show): each id one ArchDomains row
      well formed (the RoomTypes.ArchDomain fields, origin 0, direction 1, radius 1, topology ring or path, its group
      the tower) and of the house.<Key>.<role>.<nnn> form, unique, and one Show.Runs row whose model sits under its
      tower and holds exactly its strips, each Tower white, with ShowDomain its run and ShowSample 1..sampleCount once
      each (seoul_towers_lines' checks count them by role with its own, EXPECTED)
    - SKY GATE's pod: its corners inside the opening's deck, across it clear of the far face (at the pod's top and
      foot) and the post, its top under the soffit's ribs, and no crown part (the deck under it apart) inside its box
    - no crown part's face coplanar with, and overlapping, a face of the facade's top section (the rule's glass, facet
      edges, mullions and slab edges of every section reaching the foot's floor below, rebuilt as SeoulTowersFacade
      builds them)
    - every crown part in a crown chunk or run model under its tower's Persistent model, no model past CHUNK_CAP
    - no crown part takes a CityLights name (CITY features, panel or person)
    - INFO: parts and chunks per tower, and SKY GATE's core offset
"""
import math
import re
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_stadium_checks as SC  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_frame as FR  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

CR = runpy.run_path(str(HERE / "seoul_towers_crown.py"), run_name="notmain")
GATE = runpy.run_path(str(HERE / "seoul_towers_crown_gate.py"), run_name="notmain")

HEIGHT_TOL = 0.01        # studs: a height against its source (the tables keep 3 places)
BOX_TOL = 0.01           # studs: a part may touch the pod's box this deep (the deck under it)
FIELD_STR = ("id", "group", "topology")
INFO = "INFO "
COL = {c: i for i, c in enumerate(SR.FIELDS[SR.KEY_PARTS])}
MCOL = {c: i for i, c in enumerate(SR.FIELDS[SR.KEY_MODELS])}
RUN_ID_FORM = re.compile(r"^%s\.(\w+)\.(\w+)\.\d{%d}$" % (re.escape(TR.HOUSE_PREFIX), TR.HOUSE_DIGITS))


# ---------------------------------------------------------------------------------------------------- reading
class View:
    """The section's rows decoded, with each tower's crown parts by model."""

    def __init__(self, tables):
        dec = SR.reader(tables).decoded()
        self.parts = dec[SR.KEY_PARTS]
        self.models = dec[SR.KEY_MODELS]
        self.names = {r[0]: r[1] for r in dec.get(SR.KEY_PART_NAMES, [])}
        self.attrs = {}
        for part, name, value in dec.get(SR.KEY_PART_ATTRS, []):
            self.attrs.setdefault(part, {})[name] = value
        self.metas = dec[SR.KEY_META]

    def tower_model(self, key):
        for i, m in enumerate(self.models, start=1):
            if m[MCOL["name"]] == key and m[MCOL["parent"]] == 0:
                return i
        return 0

    def crown_models(self, key, run_models):
        tower = self.tower_model(key)
        chunk = re.compile(r"^%s%s\d+$" % (re.escape(key), re.escape(CR["CHUNK_MARK"])))
        return {i for i, m in enumerate(self.models, start=1)
                if m[MCOL["parent"]] == tower and (chunk.match(m[MCOL["name"]]) or i in run_models)}

    def parts_in(self, models):
        return [i for i, r in enumerate(self.parts, start=1) if r[COL["model"]] in models]

    def component(self, i):
        m = self.parts[i - 1][COL["meta"]]
        return self.metas[m - 1][2] if m > 0 else ""

    def zs(self, idx):
        zz = [c[2] for i in idx for c in SR.corners(self.parts[i - 1])]
        return (min(zz), max(zz)) if len(zz) > 0 else (math.nan, math.nan)


# ---------------------------------------------------------------------------------------------------- the checks
def checks(ctx, tables, towers):
    design = [t for t in towers if CR["is_design"](t)]
    if len(design) == 0:
        return [(True, INFO + "seoul_towers_crown: no tower's loft is the design source; no crowns to check")]
    view = View(tables)
    run_models = {r[CR["RUN_MODEL_KEY"]] for r in crown_runs(tables)}
    out = []
    for t in design:
        idx = view.parts_in(view.crown_models(t["key"], run_models))
        foot = CR["crown_foot"](ctx, t)
        out.append((abs(t["top"] - foot) <= HEIGHT_TOL, "%s loft: top %.3f ends at the crown's foot %.3f"
                     % (t["key"], t["top"], foot)))
        out += heights(ctx, view, t, idx)
        out += sizes(view, t, idx)
        out += chunks(view, t, idx, run_models)
        out += reserved(view, t, idx)
        out += coplanar(view, t, idx, foot)
        if t["letter"] == CR["SKY_GATE"]:
            out += pod(ctx, view, t, idx)
    out += show_runs(tables, view, design)
    for c in tables.get(CR["CROWNS_KEY"], []):
        names = {f[CR["FIGURE_NAME"]] for f in c[CR["FIGURES_KEY"]]}
        core = ["coreOffset" + CR["FIGURE_JOIN"] + k for k in ("x", "y", "have", "need")]
        extra = (", core offset (%.1f, %.1f): the hall keeps %.1f of the %.1f lobby strip without it"
                 % tuple(CR["figure"](c, n) for n in core) if all(n in names for n in core) else "")
        out.append((True, INFO + "%s crown: %d parts in %d chunks, runs %s%s" % (c["key"], c["parts"], c["chunks"],
                                                                                 c["runs"], extra)))
    return out


def _of(view, idx, components):
    return [i for i in idx if view.component(i) in components]


def heights(ctx, view, t, idx):
    top = CR["archive_top"](ctx, t["key"])
    letter = t["letter"]
    if letter == CR["NEEDLE"]:
        apex = view.zs(_of(view, idx, (CR["C_POINT"],)))[1]
        lamp = view.zs(_of(view, idx, (CR["C_GLOW"],)))[1]
        mast = view.zs(_of(view, idx, (CR["C_MAST"], CR["C_GLOW"])))[1]
        point = apex - CR["needle_tiers"](ctx, t)[1][1]
        ok = (abs(apex - top) <= HEIGHT_TOL and abs(lamp - CR["NEEDLE_TOP"]) <= HEIGHT_TOL and mast <= lamp
              and point >= CR["MIN_POINT"])
        return [(ok, "%s heights: the point's apex %.3f (archive top %.3f), %.1f over the top tier (at least %.1f), the "
                 "mast lamp's top %.3f (NEEDLE_TOP %.1f)" % (t["key"], apex, top, point, CR["MIN_POINT"], lamp,
                                                            CR["NEEDLE_TOP"]))]
    roof = view.zs(_of(view, idx, ("crown_roof",)))[1]
    if letter == CR["GUST"]:
        return [(abs(roof - top) <= HEIGHT_TOL, "%s heights: the step's roof top %.3f (archive top %.3f)"
                 % (t["key"], roof, top))]
    beam = view.zs(_of(view, idx, (GATE["C_SOFFIT"],)))[1]
    want_beam, want_top = ctx.z(GATE["BEAM_M"]), ctx.z(GATE["TOP_M"])
    ok = abs(beam - want_beam) <= HEIGHT_TOL and abs(roof - want_top) <= HEIGHT_TOL
    return [(ok, "%s heights: the beam's underside %.3f (%.0f m: %.3f), the slanted roof's top %.3f (%.0f m: %.3f)"
             % (t["key"], beam, GATE["BEAM_M"], want_beam, roof, GATE["TOP_M"], want_top))]


def sizes(view, t, idx):
    bad = [i for i in idx if any(not ST.MIN_SIZE <= view.parts[i - 1][COL[c]] <= ST.MAX_SIZE
                                 for c in ("sx", "sy", "sz"))]
    return [(len(bad) == 0 and len(idx) > 0, "%s crown: %d parts, sides within [%s, %s] (%d outside)"
             % (t["key"], len(idx), ST.MIN_SIZE, ST.MAX_SIZE, len(bad)))]


def chunks(view, t, idx, run_models):
    tower = view.tower_model(t["key"])
    per = {}
    for i in idx:
        per[view.parts[i - 1][COL["model"]]] = per.get(view.parts[i - 1][COL["model"]], 0) + 1
    stray = [m for m in per if view.models[m - 1][MCOL["parent"]] != tower
             or view.models[m - 1][MCOL["stream"]] != SR.STREAM_PERSISTENT]
    full = {view.models[m - 1][MCOL["name"]]: n for m, n in per.items() if n > ST.CHUNK_CAP}
    persistent = tower > 0 and view.models[tower - 1][MCOL["stream"]] == SR.STREAM_PERSISTENT
    return [(len(stray) == 0 and len(full) == 0 and persistent,
             "%s crown: every part in %d Persistent crown models under the tower's Persistent model, none past %d "
             "parts (%d stray, over: %s)" % (t["key"], len(per), ST.CHUNK_CAP, len(stray), full))]


def reserved(view, t, idx):
    names = set(ST.CITY["features"]) | {ST.CITY["panel"], ST.CITY["person"]}
    bad = sorted({view.names[i] for i in idx if view.names.get(i) in names})
    lamp = [i for i in idx if view.names.get(i) == CR["GLOW_NAME"]]
    ok = len(bad) == 0 and (t["letter"] != CR["NEEDLE"] or len(lamp) == 1)
    return [(ok, "%s crown: no part takes a CityLights name %s (%s); the mast lamp %s is not one" % (
        t["key"], sorted(names), bad, CR["GLOW_NAME"]))]


# ---------------------------------------------------------------------------------------------------- the runs
def crown_ids(tables):
    """The crowns' run ids, in the Crowns table's order."""
    return [rid for c in tables.get(CR["CROWNS_KEY"], []) for rid in c["runs"]]


def crown_runs(tables):
    """The section's Show.Runs rows of the crowns' runs."""
    ids = set(crown_ids(tables))
    return [r for r in tables.get(CR["SHOW_KEY"], {}).get(CR["SHOW_RUNS"], []) if r[CR["RUN_ID_KEY"]] in ids]


def _domain_ok(d, keys):
    m = RUN_ID_FORM.match(d["id"])
    return not (any(not isinstance(d.get(f), str) for f in FIELD_STR) or m is None or m.group(1) != d["group"]
                or d["group"] not in keys or d["topology"] not in (CR["TOPOLOGY_PATH"], CR["TOPOLOGY_RING"])
                or d.get("origin") != FR.DOMAIN_ORIGIN or d.get("direction") != FR.DOMAIN_DIRECTION
                or d.get("radius") != FR.DOMAIN_RADIUS or not isinstance(d.get("sampleCount"), int)
                or d["sampleCount"] < 1)


def show_runs(tables, view, design):
    ids = crown_ids(tables)
    keys = {t["key"] for t in design}
    rows = {}
    for d in tables.get(CR["DOMAINS_KEY"], []):
        rows.setdefault(d["id"], []).append(d)
    bad = [rid for rid in ids if len(rows.get(rid, [])) != 1 or not _domain_ok(rows[rid][0], keys)]
    out = [(len(bad) == 0 and len(set(ids)) == len(ids) and len(ids) > 0,
            "crown runs: %d ids, unique, each one well formed row in the section's ArchDomains (%s)" % (len(ids), bad))]
    runs = crown_runs(tables)
    by_run = {r[CR["RUN_ID_KEY"]]: r[CR["RUN_MODEL_KEY"]] for r in runs}
    strips = {}
    for i, a in view.attrs.items():
        if SR.ATTR_SHOW_DOMAIN in a and a[SR.ATTR_SHOW_DOMAIN] in by_run:
            strips.setdefault(a[SR.ATTR_SHOW_DOMAIN], []).append(i)
    wrong = []
    for rid in ids:
        d = rows.get(rid, [{}])[0]
        mine = strips.get(rid, [])
        samples = sorted(view.attrs[i].get(SR.ATTR_SHOW_SAMPLE) for i in mine)
        model = by_run.get(rid, 0)
        held = {i for i, r in enumerate(view.parts, start=1) if r[COL["model"]] == model}
        if (model == 0 or samples != list(range(1, d.get("sampleCount", 0) + 1)) or held != set(mine)
                or view.models[model - 1][MCOL["parent"]] != view.tower_model(d.get("group"))
                or any(view.parts[i - 1][COL["finish"]] != CR["WHITE"] for i in mine)):
            wrong.append(rid)
    out.append((len(wrong) == 0 and len(runs) == len(ids),
                "crown runs: each one section Show.Runs row whose model under its tower holds exactly its Tower white "
                "strips, samples 1..sampleCount once each (%s wrong)" % wrong))
    return out


# ---------------------------------------------------------------------------------------------------- SKY GATE's pod
def pod(ctx, view, t, idx):
    g = GATE["geometry"](ctx, t)
    p = GATE["pod"](ctx, t)
    deck = p["opening"]
    inside = all(LY.inside(deck, c) for c in p["corners"])
    ss = [GATE["s_of"](g, c) for c in p["corners"]]
    far = max(GATE["far_s"](g, z) for z in (p["z0"], p["z1"]))
    ribs = view.zs(_of(view, idx, (GATE["C_RIB"],)))[0]
    clear = min(ss) - far >= GATE["CLEAR_AISLE"] - HEIGHT_TOL and g["s_post"] - max(ss) >= GATE["CLEAR_AISLE"] - \
        HEIGHT_TOL and p["z1"] < ribs
    hits = []
    for i in idx:
        cs = SR.corners(view.parts[i - 1])
        lo = [min(c[j] for c in cs) for j in range(3)]
        hi = [max(c[j] for c in cs) for j in range(3)]
        box = ((p["x0"], p["x1"]), (p["y0"], p["y1"]), (p["z0"], p["z1"]))
        if all(lo[j] < box[j][1] - BOX_TOL and hi[j] > box[j][0] + BOX_TOL for j in range(3)):
            hits.append(i)
    return [(inside and clear and len(hits) == 0,
             "%s pod: x %.1f to %.1f, y %.1f to %.1f, z %.1f to %.1f inside the opening's deck (%s), across %.1f clear "
             "of the far face and %.1f of the post, its top %.1f under the ribs (%.1f); crown parts in its box: %d"
             % (t["key"], p["x0"], p["x1"], p["y0"], p["y1"], p["z0"], p["z1"], inside, min(ss) - far,
                g["s_post"] - max(ss), p["z1"], ribs, len(hits)))]


# ---------------------------------------------------------------------------------------------------- coplanar
def _env(t, z):
    rings = t["rings"]
    return ST.envelope(t, min(max(z, rings[0][0]), rings[-1][0]))


def facade_top(t, foot):
    """The facade's parts of every section reaching the floor below the foot, as SeoulTowersFacade builds them:
    decoded Parts rows of a scratch writer."""
    rows = SR.RowWriter()
    m = rows.model(t["key"])
    d = ST.facade_detail()
    for z0, z_hi, _ in ST.facade_sections(t):
        if z_hi < foot - ST.FLOOR or z0 >= foot:
            continue
        lo, hi = ST.inset(_env(t, z0), d["glassIn"]), ST.inset(_env(t, z_hi), d["glassIn"])
        inside = (sum(p[0] for p in lo) / len(lo), sum(p[1] for p in lo) / len(lo), z0)
        n = t["sides"]
        for k in range(n):
            a, b = (*lo[k], z0), (*lo[(k + 1) % n], z0)
            c, e = (*hi[(k + 1) % n], z_hi), (*hi[k], z_hi)
            for tri in ((a, b, c), (a, c, e)):
                TR.triangle(rows, *tri, d["glassT"], finish=ST.FIN_GLASS, model=m, inside=inside)
        _facade_members(rows, m, t, d, z0, z_hi)
    for _, z in ST.floor_lines(t):
        if foot - ST.FLOOR <= z < foot:
            _facade_floor(rows, m, t, d, z)
    return rows.decoded()[SR.KEY_PARTS]


def _facade_members(rows, m, t, d, z0, z_hi):
    raw_lo, raw_hi = _env(t, z0), _env(t, z_hi)
    edge_in = d["set"] + d["finD"] / 2
    lo, hi = ST.inset(raw_lo, edge_in), ST.inset(raw_hi, edge_in)
    n = t["sides"]
    for k in range(n):
        hint = (raw_lo[k][0] - lo[k][0], raw_lo[k][1] - lo[k][1], 0.0)
        TR.member(rows, (*lo[k], z0), (*hi[k], z_hi), d["finW"], d["finD"], finish=ST.FIN_FIN, model=m, up=hint)
    mull_in = d["glassIn"] + d["set"] - d["fin2D"] / 2
    mlo, mhi = ST.inset(raw_lo, mull_in), ST.inset(raw_hi, mull_in)
    ns = _normals(raw_lo)
    for k in range(n):
        k1 = (k + 1) % n
        w = math.hypot(raw_lo[k1][0] - raw_lo[k][0], raw_lo[k1][1] - raw_lo[k][1])
        cnt = ST.mullions(w)
        for q in range(1, cnt + 1):
            f = q / (cnt + 1)
            p0 = (mlo[k][0] + (mlo[k1][0] - mlo[k][0]) * f, mlo[k][1] + (mlo[k1][1] - mlo[k][1]) * f, z0)
            p1 = (mhi[k][0] + (mhi[k1][0] - mhi[k][0]) * f, mhi[k][1] + (mhi[k1][1] - mhi[k][1]) * f, z_hi)
            TR.member(rows, p0, p1, d["fin2W"], d["fin2D"], finish=ST.FIN_FIN, model=m, up=(*ns[k], 0.0))


def _normals(poly):
    """Each facet's outward unit normal (SeoulTowersFacade's normals)."""
    n = len(poly)
    sgn = 1 if LY.area(poly) >= 0 else -1
    out = []
    for k in range(n):
        dx, dy = poly[(k + 1) % n][0] - poly[k][0], poly[(k + 1) % n][1] - poly[k][1]
        ln = math.hypot(dx, dy)
        out.append((sgn * dy / ln, -sgn * dx / ln))
    return out


def _facade_floor(rows, m, t, d, z):
    slab_in = (d["glassIn"] + d["set"] - d["slabOut"]) / 2
    depth = d["glassIn"] + d["set"] + d["slabOut"]
    lo, hi = ST.inset(_env(t, z - d["edge"]), slab_in), ST.inset(_env(t, z + d["edge"]), slab_in)
    outer = ST.inset(_env(t, z), -d["slabOut"])
    n = t["sides"]
    for k in range(n):
        k1 = (k + 1) % n
        b = ((lo[k][0] + lo[k1][0]) / 2, (lo[k][1] + lo[k1][1]) / 2, z - d["edge"])
        top = ((hi[k][0] + hi[k1][0]) / 2, (hi[k][1] + hi[k1][1]) / 2, z + d["edge"])
        x_axis = (lo[k1][0] - lo[k][0], lo[k1][1] - lo[k][1], 0.0)
        yaw, pitch, roll = TR.angles(x_axis, TR.sub(top, b))
        y = TR.axes(yaw, pitch, roll)[1]
        h = (z + d["edge"] - b[2]) / y[2]
        c = TR.add(b, TR.scale(y, h / 2))
        width = math.hypot(outer[k1][0] - outer[k][0], outer[k1][1] - outer[k][1])
        rows.box(c[0], c[1], c[2], width, depth, h, yaw, pitch, roll, finish=ST.FIN_SLAB, model=m)


def coplanar(view, t, idx, foot):
    facade = facade_top(t, foot)
    low = [i for i in idx if view.zs([i])[0] <= foot + ST.FLOOR]
    mine = [view.parts[i - 1] for i in low]
    found = SC.coplanar(facade + mine, SR.corners)["offenders"]
    n = len(facade)
    mixed = [(i, j, a) for i, j, a in found if (i <= n) != (j <= n)]
    return [(len(mixed) == 0, "%s crown: no face coplanar with the facade's top (%d facade parts rebuilt, %d crown "
                              "parts within a floor of the foot; %d pairs overlap: %s)"
             % (t["key"], n, len(low), len(mixed), mixed[:3]))]
