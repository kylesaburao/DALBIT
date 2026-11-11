#!/usr/bin/env python3
"""Driver for studio/context/tests/seoul_towers_build.luau: SeoulTowers and SeoulTowersFacade (brief 42, s4) against
seoul_towers.py. It runs the Towers section on the plan core's real ctx (seoul_plan.py's archive and Ctx) and hands the
Luau test, as one data chunk: the whole section table (normalised as SeoulPlan writes it: its encoded rows, Facade,
ShowLines, ShowVenue and the rest), FacadeCount and the rule's count per family per tower; a small fixture tower with
a clear band and three windows (its Facade table, count, families and clear glass); each lit panel's and person's width, height and
bottom centre by seoul_towers' panel_span and person_slots (taken in the same run as the section, so the two agree);
reference rows of seoul_towers_rows.triangle and member; reference values of seoul_towers.mix; and the facade's
limits as the rule holds them (minLeg, unitEps, bayTie, before the export rounds them); and a design set: the tower
models and two show runs on the fixture tower drawn as a kit tower draws its show lines (seoul_towerkit_show.ShowRuns:
their rows, ArchDomains and Show), with the fixture tower as its Facade, so the test builds a set with Show.Runs. The data chunk
goes to a temporary file outside the repo (removed on exit), passed to the test through studio/gates/luau_bundle.py
after Kit, SeoulParts, SeoulRowsRead, SeoulRows, SeoulShow, SeoulTowersFacade and SeoulTowers. Prints the section's
own part count (the frame and the rest, counted apart from the facade) and the design set's, then the test's PASS and
FAIL lines. Run from the repo root:
    python3 studio/context/tests/seoul_towers_build.py
"""
import math
import os
import runpy
import sys
import tempfile
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
GATES = CONTEXT.parent / "gates"
sys.path.insert(0, str(CONTEXT))
sys.path.insert(0, str(GATES))
import luau_bundle  # noqa: E402
import seoul_rows as SR  # noqa: E402
import seoul_show_runs as SRUN  # noqa: E402
import seoul_towerkit_show as SH  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
TOWERS = runpy.run_path(str(CONTEXT / "seoul_towers.py"), run_name="notmain")

TEST = "studio/context/tests/seoul_towers_build.luau"
KIT_SOURCE = "kit"   # luau_bundle's token for Kit's source
MODULES = ("studio/context/SeoulParts.luau", "studio/context/SeoulRowsRead.luau", "studio/context/SeoulRows.luau",
           "studio/context/SeoulShow.luau", "studio/context/SeoulTowersFacade.luau", "studio/context/SeoulTowers.luau")
TEMP_PREFIX = "seoul_towers_build-"
TEMP_SUFFIX = ".luau"
FACADE_KEY = "Facade"   # the section's Facade table (SeoulTowers.Names.Facade)

# The fixture: an octagonal loft that narrows and turns as it rises, with a clear band that cuts a section and spans
# floor lines (its spandrels and lit floors suppressed), on the section's second model.
FIXTURE_KEY = "Fixture"
FIXTURE_SOURCE = "house.skyscrapers.fixture_mass.001"
FIXTURE_SIDES = 8
FIXTURE_RINGS = ((0, 60, 0), (120, 54, 4), (200, 50, 8))   # (z, radius, turn in degrees) per ring
FIXTURE_CENTRE = (1000.0, -300.0)
FIXTURE_SEED_OFFSET = 11   # lights floors 60 (across the first window) and 160
FIXTURE_MODEL = 2
FIXTURE_BANDS = ({"z0": 100.0, "z1": 130.0},)
# The rule's "Windows": across a floor line with an inside vertex (facets 1 and 2), across a floor line in the upper
# section (facet 5), and across the ring at 120 inside the clear band with the wrapping vertex 1 inside (facets 8 and 1).
FIXTURE_WINDOWS = ({"facets": [1, 2], "z0": 60.0, "z1": 75.0}, {"facets": [5], "z0": 135.0, "z1": 150.0},
                   {"facets": [8, 1], "z0": 115.0, "z1": 125.0})

# Reference geometry: triangles (a, b, c, inside) and members (p0, p1, w, d, up), plan studs.
THICK = 0.3
TRIANGLES = (
    ((0, 0, 0), (10, 0, 0), (2, 0, 7), (5, 3, 3)),
    ((5, 5, 40), (12, 9, 41), (6, 4, 60), (0, 0, 50)),
    ((-3, 8, 10), (4, -2, 12), (1, 1, 30), (0, 0, 20)),
    ((100, 0, 0), (100, 30, 0), (101, 15, 25), (80, 15, 10)),
)
MEMBERS = (
    ((0, 0, 0), (0, 0, 20), 1.0, 3.0, (1, 0, 0)),
    ((3, 4, 5), (9, -2, 30), 0.5, 1.5, (0.6, 0.8, 0)),
    ((10, 10, 0), (14, 13, 2), 2.0, 0.4, (0, 0, 1)),
)
LIMIT_KEYS = ("minLeg", "unitEps", "bayTie")   # Facade.detail's limits, which the test checks the export keeps
MIX_SAMPLES = ((20261029, 0), (20261030, 17), (20261031, 123456), (20261038, 999999))


class Capture:
    """A stand-in row writer: keeps each box and wedge's centre, size and angles."""

    def __init__(self):
        self.rows = []

    def _part(self, cx, cy, cz, sx, sy, sz, yaw=0, pitch=0, roll=0, **_):
        self.rows.append(dict(cx=cx, cy=cy, cz=cz, sx=sx, sy=sy, sz=sz, yaw=yaw, pitch=pitch, roll=roll))
        return len(self.rows)

    box = _part
    wedge = _part


def fixture_record():
    rings = []
    for z, r, turn in FIXTURE_RINGS:
        pts = []
        for k in range(FIXTURE_SIDES):
            a = math.radians(turn + 360 * k / FIXTURE_SIDES)
            pts.append((round(FIXTURE_CENTRE[0] + r * math.cos(a), TOWERS["FACADE_DIGITS"]),
                        round(FIXTURE_CENTRE[1] + r * math.sin(a), TOWERS["FACADE_DIGITS"])))
        rings.append((z, pts))
    return dict(key=FIXTURE_KEY, letter=FIXTURE_KEY, nameKo=FIXTURE_KEY, nameEn=FIXTURE_KEY, sourceId=FIXTURE_SOURCE,
                centre=FIXTURE_CENTRE, sides=FIXTURE_SIDES, rings=rings, top=rings[-1][0],
                seed=TOWERS["FACADE_SEED"] + FIXTURE_SEED_OFFSET, model=FIXTURE_MODEL)


def clear_glass(record, bands, windows):
    """The rule's glass parts in clear bands (4 a piece per facet, none in a window holding the facet)."""
    n = 0
    for z0, z_hi, _ in TOWERS["facade_sections"](record):
        for k in range(record["sides"]):
            held = TOWERS["window_holds"](windows, k)
            edges = {e for w in held for e in (w["z0"], w["z1"]) if z0 < e < z_hi}
            zs = [z0] + sorted(set(TOWERS["glass_cuts"](z0, z_hi, bands)) | edges) + [z_hi]
            for za, zb in zip(zs, zs[1:]):
                if (any(b["z0"] <= za and zb <= b["z1"] for b in bands)
                        and not any(w["z0"] <= za and zb <= w["z1"] for w in held)):
                    n += 4
    return n


def geometry():
    tris = []
    for a, b, c, inside in TRIANGLES:
        rows = Capture()
        TR.triangle(rows, a, b, c, THICK, finish=None, model=1, inside=inside)
        tris.append(dict(a=list(a), b=list(b), c=list(c), inside=list(inside), t=THICK, rows=rows.rows))
    members = []
    for p0, p1, w, d, up in MEMBERS:
        rows = Capture()
        TR.member(rows, p0, p1, w, d, finish=None, model=1, up=up)
        members.append(dict(p0=list(p0), p1=list(p1), w=w, d=d, up=list(up), row=rows.rows[0]))
    return dict(triangles=tris, members=members)


def _at(line, k, frac):
    a, b = line[k], line[(k + 1) % len(line)]
    return a[0] + (b[0] - a[0]) * frac, a[1] + (b[1] - a[1]) * frac


def lit_expect(record, bands, windows=()):
    """Per lit floor and facet, in build order: the panel (width, bottom centre x, y) and each person (width, height,
    bottom centre x, y), by seoul_towers' panel_span and person_slots on the lines at zb; flat, LIT_PANEL then
    LIT_PERSON numbers per part. A facet a window holds over the floor's band has none (the rule's "Windows")."""
    depth = TOWERS["depths"]()
    out = []
    for j, z in TOWERS["floor_lines"](record):
        if not TOWERS["is_lit"](record, j, z, bands):
            continue
        zb, zt = TOWERS["lit_band"](z)
        lo = TOWERS["inset"](TOWERS["envelope"](record, zb), depth["panel"])
        hi = TOWERS["inset"](TOWERS["envelope"](record, zt), depth["panel"])
        people = TOWERS["inset"](TOWERS["envelope"](record, zb), depth["person"])
        for k in range(record["sides"]):
            if any(w["z0"] < zt and w["z1"] > zb for w in TOWERS["window_holds"](windows, k)):
                continue
            frac, width = TOWERS["panel_span"](lo, hi, k)
            out += [width, *_at(lo, k, frac)]
            for f, w, h in TOWERS["person_slots"](record, j, z, k):
                out += [w, h, *_at(people, k, f)]
    return out


def limits():
    """The facade's limits as the rule holds them (facade_detail, before the export's rounding)."""
    d = TOWERS["facade_detail"]()
    return {k: d[k] for k in LIMIT_KEYS}


def lua(v, ind=0):
    """A value as Luau: floats at full precision (repr), strings as SeoulPlan writes them."""
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, str):
        return PLAN["lua_string"](v)
    if isinstance(v, dict):
        return "{" + ", ".join(f"{PLAN['lua_key'](k)} = {lua(x, ind)}" for k, x in v.items()) + "}"
    return "{" + ", ".join(lua(x, ind) for x in v) + "}"


def fixture_nodes(record, ring):
    """Nodes (point, outward normal) on the fixture's rings: its vertex 0 bottom up as a path, or ring's vertices
    counter-clockwise as a ring."""
    def node(z, p):
        d = math.dist(p, record["centre"])
        return (p[0], p[1], z), ((p[0] - record["centre"][0]) / d, (p[1] - record["centre"][1]) / d, 0.0)
    if ring is None:
        return [node(z, pts[0]) for z, pts in record["rings"]]
    z, pts = record["rings"][ring]
    return [node(z, p) for p in pts]


def design_set(ctx, detail):
    """A show set as a kit tower writes one: the tower models and the fixture tower's two show runs through the kit's
    ShowRuns (seoul_towerkit_show; a chamfer path up its vertex 0, an eave ring round its middle ring), their
    ArchDomains and Show as seoul_towers_kit.build tables them, the fixture tower as its Facade (on the tower models'
    second)."""
    rows = ctx.rows()
    TOWERS["tower_records"](ctx, rows)
    record = fixture_record()
    runs = SH.ShowRuns(rows, TR.HouseIds(), record)
    runs.path(KV.SHOW_CHAMFER, fixture_nodes(record, None), KV.ACCENT_LINE_W)
    runs.ring(KV.SHOW_EAVE, fixture_nodes(record, 1), KV.ACCENT_LINE_W)
    out = {SRUN.DOMAINS_KEY: runs.domains,
           SRUN.SHOW_KEY: {SRUN.SHOW_VENUE: SR.VENUE_ID, SRUN.SHOW_RUNS_KEY: runs.show}}
    out.update(rows.tables())
    out[FACADE_KEY] = dict(
        detail=detail, towers=[TOWERS["facade_table"](fixture_record(), [dict(b) for b in FIXTURE_BANDS])])
    return PLAN["normalise"](out)


def data():
    objects, constants, _ = PLAN["load_archive"]()
    ctx = PLAN["Ctx"](objects, constants)
    section = TOWERS["section"](ctx)
    families, lit = {}, {}
    for tower, f in zip(TOWERS["tower_records"](ctx), section[FACADE_KEY]["towers"]):
        record = TOWERS["facade_view"](tower)   # what the section's facade reads (a kit tower's is empty)
        held = f[TOWERS["ROW_WINDOWS"]]
        families[record["key"]] = TOWERS["facade_count"](record, f["clearBands"], held)[1]
        lit[record["key"]] = lit_expect(record, f["clearBands"], held)
    print(f"NOTE the Towers section's own rows (foundations, galleries, frame and the rest, apart from the facade): "
          f"{len(section.get(SR.KEY_PARTS, []))} parts")
    record = fixture_record()
    bands = [dict(b) for b in FIXTURE_BANDS]
    windows = [dict(w) for w in FIXTURE_WINDOWS]
    count, fam = TOWERS["facade_count"](record, bands, windows)
    fixture = dict(tower=PLAN["normalise"](TOWERS["facade_table"](record, bands, windows)), count=count, families=fam,
                   clearGlass=clear_glass(record, bands, windows))
    mixes = [dict(seed=s, n=n, value=TOWERS["mix"](s, n)) for s, n in MIX_SAMPLES]
    design = design_set(ctx, section[FACADE_KEY]["detail"])
    print(f"NOTE the design set: {len(design[SRUN.SHOW_KEY][SRUN.SHOW_RUNS_KEY])} runs, "
          f"{len(design[SR.KEY_PARTS])} parts")
    return dict(section=PLAN["normalise"](section), counts=section["FacadeCount"], families=families, fixture=fixture,
                geometry=geometry(), mixes=mixes, lit=lit, limits=limits(), design=design)


def main():
    chunk = "return " + lua(data()) + "\n"
    fd, path = tempfile.mkstemp(prefix=TEMP_PREFIX, suffix=TEMP_SUFFIX)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(chunk)
        return luau_bundle.run(TEST, [KIT_SOURCE] + list(MODULES) + [path])
    finally:
        os.unlink(path)


if __name__ == "__main__":
    sys.exit(main())
