#!/usr/bin/env python3
"""The kit towers in the Towers section (studio/context/seoul_towers_kit.py and its readers in seoul_towers and
seoul_towers_joint), on the plan core's real ctx with a fixture tower module standing in for SKY GATE's (a gate-like
form: two stacked blocks, two legs side by side, a lintel; placed with seoul_towerkit_form.place_on_pad so its collar
meets the drum). Checks the envelope rings, the run table, the record, footprint, joint, raft and loft checks of the
kit tower, the other towers on their iteration 2 path, its empty facade view, the kit build on its own writer (the
fixture's parts under its tower model, its show runs those the run table expects, RUN_COUNTS held), and the
iteration 2 lines and crowns building nothing on it. Run from the repo root:
    python3 studio/context/tests/seoul_towers_kit_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import contextlib
import io
import math
import runpy
import sys
import types
from dataclasses import dataclass
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_rows as SR  # noqa: E402
import seoul_show_runs as SRUN  # noqa: E402
import seoul_stadium_dims as SDIM  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_joint as TJ  # noqa: E402
import seoul_towers_kit as KT  # noqa: E402
import seoul_towers_layout as TLY  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")

KEY = V.TOWER_SKYGATE
NAME = next(t[3] for t in ST.TOWERS if t[0] == KEY)
TOL = 1e-6                 # studs: geometry this close is the same point
RAY_TOL = 1e-6             # degrees: a point this close to a ray's bearing lies on it
# the fixture's gate (brief 60 item 8's numbers, as a fixture only)
BASE_W, BASE_D, BASE_TOP = 565.0, 395.0, 1000.0
SLAB_W, SLAB_D, SLAB_TOP = 540.0, 375.0, 1700.0
OPENING_W, LINTEL_FOOT, TOP = 325.0, 2560.0, 2667.0
CHAMFER = 0.15
FACING = 90.0              # chamfered's local +y (D) along the bearing: its turn is the bearing less a quarter turn
FIXTURE_PIECE = V.PIECE_CAP
FIXTURE_ROLE, FIXTURE_COMPONENT = "fixture_block", "fixture"
FIXTURE_RUNS = {V.SHOW_EAVE: 4, V.SHOW_CHAMFER: 0}   # one eave ring per band top

failures = []


def check(ok, msg):
    print(("PASS " if ok else "FAIL ") + msg)
    if not ok:
        failures.append(msg)


# ---------------------------------------------------------------------------------------------------- the fixture
def _blocks(centre, bearing):
    turn = bearing - FACING
    leg_w = (SLAB_W - OPENING_W) / 2
    along = (math.cos(math.radians(turn)), math.sin(math.radians(turn)))
    off = (OPENING_W + leg_w) / 2
    base = F.chamfered(centre, BASE_W, BASE_D, CHAMFER, turn)
    slab = F.chamfered(centre, SLAB_W, SLAB_D, CHAMFER, turn)
    legs = [F.chamfered((centre[0] + s * off * along[0], centre[1] + s * off * along[1]), leg_w, SLAB_D, 0.0, turn)
            for s in (-1, 1)]
    return (F.Block(base, base, 0.0, BASE_TOP), F.Block(slab, slab, BASE_TOP, SLAB_TOP),
            F.Block(legs[0], legs[0], SLAB_TOP, LINTEL_FOOT), F.Block(legs[1], legs[1], SLAB_TOP, LINTEL_FOOT),
            F.Block(slab, slab, LINTEL_FOOT, TOP))


def fixture_spec(ctx):
    centre, bearing = F.place_on_pad(ctx, KEY, lambda b: F.Form(_blocks((0.0, 0.0), b)), F.MEETS_COLLAR)
    form = F.Form(_blocks(centre, bearing))
    return SP.TowerSpec(KEY, form, (BASE_TOP, SLAB_TOP, LINTEL_FOOT, TOP), V.PATTERN_TTEULSAL,
                        (0.0, ctx.studs(SDIM.DRUM_TOP)), ())


@dataclass(frozen=True)
class AddOut:
    counts: dict
    eave_lines: list
    chamfer_lines: list


def fixture_add(ctx, rows, ids, parent_model, stream):
    ts = fixture_spec(ctx)
    sink = SK.Sink(rows, ids, parent_model, KEY, stream)
    for b in ts.form.blocks:
        pts = b.bottom.points
        xs, ys = [p[0] for p in pts], [p[1] for p in pts]
        sink.box(FIXTURE_PIECE, (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, (b.z0 + b.z1) / 2,
                 max(xs) - min(xs), max(ys) - min(ys), b.z1 - b.z0, finish=V.STONE,
                 meta=sink.meta(FIXTURE_ROLE, FIXTURE_COMPONENT))
    eaves = []
    ring = KT.grade_outline(ts)
    n = len(ring)
    normals = []
    for k in range(n):
        a, b = F.edge_normal(ring[k - 1], ring[k]), F.edge_normal(ring[k], ring[(k + 1) % n])
        m = math.hypot(a[0] + b[0], a[1] + b[1])
        normals.append(((a[0] + b[0]) / m, (a[1] + b[1]) / m, 0.0))
    for z in ts.bands:
        nodes = [((p[0], p[1], z), nm) for p, nm in zip(ring, normals)]
        eaves.append(nodes + nodes[:1])
    return AddOut(sink.counts(), eaves, [])


FIXTURE = types.ModuleType("seoul_tower_skygate_fixture")
FIXTURE.spec = fixture_spec
FIXTURE.add = fixture_add
FIXTURE.RUN_COUNTS = FIXTURE_RUNS


@contextlib.contextmanager
def kit_fixture():
    """SKY GATE's module replaced by FIXTURE, every other tower's module absent, while the block runs."""
    module, is_kit = KT.module, KT.is_kit
    KT.module = lambda key: FIXTURE if key == KEY else None
    KT.is_kit = lambda key: key == KEY
    try:
        yield
    finally:
        KT.module, KT.is_kit = module, is_kit


# ---------------------------------------------------------------------------------------------------- pure checks
def seg_dist(p, a, b):
    return TLY.seg_dist(p, a, b)


def on_outline(p, poly):
    return min(seg_dist(p, poly[k], poly[(k + 1) % len(poly)]) for k in range(len(poly))) <= TOL


def test_rings(ctx):
    ts = fixture_spec(ctx)
    rings = KT.rings(ts)
    sides = {len(pts) for _, pts in rings}
    zs = [z for z, _ in rings]
    check(len(sides) == 1, "rings: every ring the same points %s" % sorted(sides))
    check(all(b >= a for a, b in zip(zs, zs[1:])) and zs[0] == ts.form.bottom and zs[-1] == ts.form.top,
          "rings: heights rising from %r to %r (%d rings)" % (zs[0], zs[-1], len(zs)))
    record = dict(key=KEY, rings=rings)
    for z in (0.0, BASE_TOP / 2, (BASE_TOP + SLAB_TOP) / 2, (SLAB_TOP + LINTEL_FOOT) / 2, TOP):
        env = ST.envelope(record, z)
        area = TL.area(env)
        want = sum(TL.area(list(o)) for o in ts.form.outlines_at(z))
        hull = TL.area(TLY.hull([p for o in ts.form.outlines_at(z) for p in o]))
        check(area > 0 and (abs(area - want) <= TOL * area or abs(area - hull) <= TOL * area),
              "rings: envelope at z %.1f is the form's outline or its legs' hull (area %.1f; form %.1f, hull %.1f)"
              % (z, area, want, hull))


def test_runs():
    with kit_fixture():
        table = KT.tower_runs(SRUN.TOWER_RUNS)
    want = {role: spec for role, spec in ((V.SHOW_EAVE, (SRUN.TOPOLOGY_RING, FIXTURE_RUNS[V.SHOW_EAVE])),
                                          (V.SHOW_CHAMFER, (SRUN.TOPOLOGY_PATH, FIXTURE_RUNS[V.SHOW_CHAMFER])))
            if role in V.SHOW_ROLES_ON}
    check(table[KEY] == want, "runs: the kit tower's roles %r" % (table[KEY],))
    others = {k: v for k, v in table.items() if k != KEY}
    check(others == {k: dict(v) for k, v in SRUN.TOWER_RUNS.items() if k != KEY},
          "runs: the other towers keep their iteration 2 roles")
    bare = types.ModuleType("bare")
    module = KT.module
    KT.module = lambda key: bare
    try:
        KT.run_counts(KEY)
        check(False, "runs: a module without RUN_COUNTS raises")
    except ValueError:
        check(True, "runs: a module without RUN_COUNTS raises")
    finally:
        KT.module = module


def test_record(ctx):
    with kit_fixture():
        towers = {t["key"]: t for t in ST.tower_records(ctx)}
        ts = towers[KEY][ST.KIT]
        check(ST.is_kit(towers[KEY]) and towers[KEY]["source"] == TL.DESIGN,
              "record: %s is a kit tower with source design" % KEY)
        check(all(not ST.is_kit(t) for k, t in towers.items() if k != KEY), "record: the other towers off the kit")
        check(math.dist(towers[KEY]["centre"], KT.centre(ts)) <= TOL and towers[KEY]["top"] == TOP,
              "record: centre %r and top %r from the spec" % (towers[KEY]["centre"], towers[KEY]["top"]))
        check([t["key"] for t in ST.design_towers(list(towers.values()))] == [k for k in towers if k != KEY],
              "record: design_towers leaves the kit tower out")
        view = ST.facade_view(towers[KEY])
        check(ST.facade_sections(view) == [] and ST.floor_lines(view) == [] and ST.facade_count(view, [])[0] == 0,
              "record: the kit tower's facade view has no section, no floor line and counts 0")
        return towers, ts


def test_footprint(ctx, towers, ts):
    with kit_fixture():
        prints = {f["name"]: f["points"] for f in ST.footprints(ctx) if f["part"] == ST.FOOTPRINT_TOWER}
    fp = prints[NAME]
    collar = KT.collar_outline(ts)
    drum = DL.outer_line(ctx)
    check(ST.simple_ccw(fp), "footprint: %s simple and CCW (%d points)" % (NAME, len(fp)))
    check(all(DL.inside(fp, p) or on_outline(p, fp) for p in collar), "footprint: holds the collar's outline")
    check(not DL.entering_edges(fp, drum, ST.TOUCH_TOL), "footprint: clear of the drum's outer line")
    corners = ST.raft_corners(ctx, towers[KEY])
    check(all(DL.inside(fp, p) or on_outline(p, fp) for p in corners if not DL.inside(drum, p)),
          "footprint: holds the raft outside the drum")


def test_joint(ctx, ts):
    with kit_fixture():
        j = ST.joint(ctx, NAME)
    collar = KT.collar_outline(ts)
    shaft = ts.form.outlines_at(ts.collar[1])[0]
    root = (ctx.root.x, ctx.root.y)
    check(math.dist(j[TJ.J_CENTRE], KT.centre(ts)) <= TOL, "joint: centre the spec's %r" % (j[TJ.J_CENTRE],))
    check(j[TJ.J_RING][TJ.R_OUTLINE] == list(collar) and j[TJ.J_RING][TJ.R_TOP] == TJ.TERRACE_Z,
          "joint: ring the collar's outline, its top TERRACE_Z")
    check(j[TJ.J_TERRACE][TJ.T_Z] == ts.collar[1], "joint: terrace on the collar's top z %r" % j[TJ.J_TERRACE][TJ.T_Z])
    check(len(j[TJ.J_FACE]) >= 2 and all(on_outline(p, collar) for p in j[TJ.J_FACE]),
          "joint: face %d points on the collar's outline" % len(j[TJ.J_FACE]))
    half = j[TJ.J_OPENING][TJ.O_HALF]
    bearing = DL.angle_of(ctx, ((j[TJ.J_OPENING][TJ.O_EDGES][0][0] + j[TJ.J_OPENING][TJ.O_EDGES][1][0]) / 2,
                                (j[TJ.J_OPENING][TJ.O_EDGES][0][1] + j[TJ.J_OPENING][TJ.O_EDGES][1][1]) / 2))
    ends = j[TJ.J_TERRACE][TJ.T_ENDS]
    rays = [DL.wrap(bearing + s * half) for s in (-1, 1)]
    ok = len(ends) == 2
    for e in ends:   # where along the shaft they sit is joint.kit_ends' STUB, so only what holds either way
        inner, outer = e[TJ.E_INNER], e[TJ.E_OUTER]
        ok = ok and on_outline(inner, shaft) and on_outline(outer, collar)
        ok = ok and math.dist(outer, root) < math.dist(inner, root)
    check(ok, "joint: two terrace ends, inner on the shaft, outer on the collar nearer the drum")
    check(all(g >= ST.SET - ST.TOUCH_TOL for g in j[TJ.J_GAPS]), "joint: gaps %r at least SET" % (j[TJ.J_GAPS],))
    check(ST.simple_ccw(j[TJ.J_CRESCENT]), "joint: crescent simple and CCW")
    arch = j[TJ.J_ARCH]
    check(arch is None or (on_outline(arch, collar) and min(abs(DL.wrap(DL.angle_of(ctx, arch) - r)) for r in rays)
                           <= RAY_TOL), "joint: arch spring %r on the collar on an end ray" % (arch,))


def test_raft(ctx, towers, ts):
    record = towers[KEY]
    (x, y), (sx, _, _), yaw = ST.foundation_box(ctx, record)
    d = (math.cos(math.radians(yaw)), math.sin(math.radians(yaw)))
    origin = TL.vertex_mean(KT.grade_outline(ts))
    u1 = (x - origin[0]) * d[0] + (y - origin[1]) * d[1] + sx / 2
    collar_u = max((p[0] - origin[0]) * d[0] + (p[1] - origin[1]) * d[1] for p in KT.collar_outline(ts))
    drum_u = min((p[0] - origin[0]) * d[0] + (p[1] - origin[1]) * d[1] for p in DL.outer_line(ctx)) - ST.SET
    check(abs(u1 - min(collar_u, drum_u)) <= TOL, "raft: its drum side at %.3f, the collar's line %.3f or SET short of "
          "the drum %.3f, whichever is nearer" % (u1, collar_u, drum_u))


def test_checks(ctx, towers):
    with kit_fixture():
        lofts = ST.check_lofts(ctx, [towers[KEY]])
        clear = ST.check_drum_clear(ctx)
    check(all(ok for ok, _ in lofts) and any("kit form" in m for _, m in lofts),
          "checks: check_lofts gives the kit form's checks, all passing (%d lines)" % len(lofts))
    mine = [(ok, m) for ok, m in clear if NAME in m]
    check(len(mine) > 0 and all(ok for ok, _ in mine), "checks: check_drum_clear passes for %s (%d lines)"
          % (NAME, len(mine)))


def test_build(ctx, towers):
    """The kit build on its own writer (the full section waits on the lobby's refit to the collar: its design plan
    needs the iteration 2 base's terrace horseshoe to reach the drum's end line)."""
    rows = SR.RowWriter()
    record = dict(towers[KEY], model=rows.model(KEY, 0, SR.STREAM_PERSISTENT))
    out = io.StringIO()
    with kit_fixture(), contextlib.redirect_stdout(out):
        tables, counts = KT.build(ctx, rows, TR.HouseIds(), record, record[ST.KIT])
    runs = [r[SRUN.SHOW_RUN] for r in tables.get(SRUN.SHOW_KEY, {}).get(SRUN.SHOW_RUNS_KEY, [])]
    with kit_fixture():
        want = SRUN.tower_run_ids({KEY: KT.tower_runs({KEY: {}})[KEY]})
    domains = [d["id"] for d in tables.get(SRUN.DOMAINS_KEY, [])]
    check(sorted(runs) == sorted(want) and sorted(domains) == sorted(want),
          "build: the show runs and their domains are the run table's %r" % (want,))
    blocks = len(fixture_spec(ctx).form.blocks)
    dec = SR.reader(rows.tables()).decoded()
    name_col = SR.COLUMNS[SR.KEY_MODELS].index("name")
    parent_col = SR.COLUMNS[SR.KEY_MODELS].index("parent")
    chunks = [i + 1 for i, m in enumerate(dec[SR.KEY_MODELS])
              if m[name_col] == SK.CHUNK_NAME % (KEY, 1) and m[parent_col] == record["model"]]
    parts = sum(1 for r in dec[SR.KEY_PARTS] if r[ST.part_col("model")] in chunks)
    check(counts == {FIXTURE_PIECE: blocks} and len(chunks) == 1 and parts == blocks,
          "build: the fixture's %d parts in its chunk under the tower model (counts %r)" % (parts, counts))
    lying = types.ModuleType("lying")
    lying.spec, lying.add, lying.RUN_COUNTS = fixture_spec, fixture_add, {V.SHOW_EAVE: 1, V.SHOW_CHAMFER: 0}
    module = KT.module
    KT.module = lambda key: lying
    try:
        with contextlib.redirect_stdout(io.StringIO()):
            KT.build(ctx, SR.RowWriter(), TR.HouseIds(), dict(record, model=0), record[ST.KIT])
        check(False, "build: lines not matching RUN_COUNTS raise")
    except ValueError:
        check(True, "build: lines not matching RUN_COUNTS raise")
    finally:
        KT.module = module


def test_skips(ctx, towers):
    """The iteration 2 shell modules build nothing on a kit tower."""
    kit_only = [towers[KEY]]
    for stem in ("seoul_towers_lines", "seoul_towers_crown"):
        mod = runpy.run_path(str(CONTEXT / (stem + ".py")), run_name="notmain")
        with contextlib.redirect_stdout(io.StringIO()):
            got = mod["add"](ctx, SR.RowWriter(), kit_only)
        check(got == {}, "skips: %s builds nothing on a kit tower" % stem)


def main():
    ctx = PLAN["Ctx"](*PLAN["load_archive"]()[:2])
    test_rings(ctx)
    test_runs()
    towers, ts = test_record(ctx)
    test_footprint(ctx, towers, ts)
    test_joint(ctx, ts)
    test_raft(ctx, towers, ts)
    test_checks(ctx, towers)
    test_build(ctx, towers)
    test_skips(ctx, towers)
    print("ALL PASS" if not failures else "%d FAILED" % len(failures))
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
