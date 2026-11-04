#!/usr/bin/env python3
"""The towers' facade recesses (studio/context/seoul_towers_facade_recess.py, answers 117, 118 and 137) on the plan
core's real ctx with every tower's design loft (as seoul_towers_loft_test switches it on) and s3's portal columns and
collecting beam as RIG below: NEEDLE's glass steps behind columns 001 and 002, SKY GATE's behind 003, 004 and beam 002,
GUST's not at all; the module's check passes (no fill part and no rule facet within CLEAR of the steel); the windows
take the rule's parts the fill replaces; the Exposed marks pick the members when present; no envelopes, or the
archive lofts, give no recess and an unchanged Facade table; the intended penetrations (_hosted) skip only a
column-holed lobby plate against a column and a raft against a footing or a column below the raft's top; a clear
band across a window is kept by the fill as the rule keeps it. Run from the repo root:
    python3 studio/context/tests/seoul_towers_facade_recess_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_production_rig as PR  # noqa: E402
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_facade_recess as RC  # noqa: E402
import seoul_towers_facade_recess_checks as RCC  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
from seoul_towers_layout import COLUMN_HOLED, ROLE  # noqa: E402

# s3's rig_envelopes at seoul-s3-main ead077e5 (seoul_production_rig.envelopes): the six portal columns and collecting
# beam 002 as (Id, Role, C, S, Yaw); beams 001 and 003 are dropped from the rig (answer 137)
RIG = (
    ("rigging.portal_column.001", RC.ROLE_COLUMN, (1972.034, -250.418, 58.733), (12.067, 12.067, 127.467), -10.5),
    ("rigging.portal_column.002", RC.ROLE_COLUMN, (1972.034, -149.582, 58.733), (12.067, 12.067, 127.467), 10.5),
    ("rigging.portal_column.003", RC.ROLE_COLUMN, (1520.319, -410.379, 58.733), (12.067, 12.067, 127.467), -130.5),
    ("rigging.portal_column.004", RC.ROLE_COLUMN, (1607.647, -460.797, 58.733), (12.067, 12.067, 127.467), -109.5),
    ("rigging.portal_column.005", RC.ROLE_COLUMN, (1607.647, 60.797, 58.733), (12.067, 12.067, 127.467), 109.5),
    ("rigging.portal_column.006", RC.ROLE_COLUMN, (1520.319, 10.379, 58.733), (12.067, 12.067, 127.467), 130.5),
    ("rigging.portal_collecting_beam.002", RC.ROLE_BEAM, (1563.983, -435.588, 120.833), (100.837, 9.533, 9.833),
     -29.999584536383594),
)
NEEDLE, GUST, SKY_GATE = "Needle", "Gust", "SkyGate"
WANT = {NEEDLE: ("rigging.portal_column.001", "rigging.portal_column.002"), GUST: (),
        SKY_GATE: ("rigging.portal_column.003", "rigging.portal_column.004", "rigging.portal_collecting_beam.002")}


def envelopes(marks=None):
    out = []
    for i, role, c, s, yaw in RIG:
        e = {RC.ENV_ID: i, RC.ENV_ROLE: role, RC.ENV_C: c, RC.ENV_S: s, RC.ENV_YAW: yaw}
        if marks is not None and i in marks:
            e[RC.ENV_EXPOSED] = marks[i]
        out.append(e)
    return out


def section(ctx, envs, source=TL.DESIGN, bands=None):
    """The towers on a fresh writer, the module's windows and the Facade table as seoul_towers builds it; bands
    {towerKey: [{z0, z1}]} the clear bands the modules before it gave."""
    rows = SR.RowWriter()
    towers = ST.tower_records(ctx, rows, sources={k: source for k in TL.SOURCE})
    got = RC.add(ctx, rows, towers, envs, bands)
    windows = got.get(RC.KEY_WINDOWS, {})
    tables = rows.tables()
    held = {} if bands is None else bands
    tables["Facade"] = dict(detail=ST.facade_detail(),
                            towers=[ST.facade_table(t, held.get(t["key"], []), windows.get(t["key"], []))
                                    for t in towers])
    return towers, windows, tables


def band_case(ctx, envs, windows, report):
    """A clear band across NEEDLE's window (a storey from its foot, as the terrace storey's): the fill keeps it as the
    rule (band_misses), with clear glass in it, and the check passes; the same fill read against a band it wasn't
    built for misses."""
    z0 = windows[NEEDLE][0][RC.W_Z0]
    band = {"z0": z0, "z1": z0 + ST.FLOOR + ST.FLOOR / 2}
    towers, _, tables = section(ctx, envs, bands={NEEDLE: [band]})
    needle = next(t for t in towers if t["key"] == NEEDLE)
    view = LY.View(tables)
    fill_parts = RCC._fill_parts(view, needle)
    clear = sum(1 for i, _ in fill_parts if view.col(i, "finish") == ST.FIN_CLEAR)
    kept = RCC.band_misses(view, needle, fill_parts, [band])
    lines = [m for ok, m in RCC.check_recess(towers, tables, envs) if not ok]
    _, _, plain = section(ctx, envs)
    view0 = LY.View(plain)
    missed = RCC.band_misses(view0, needle, RCC._fill_parts(view0, needle), [band])
    report(clear > 0 and kept == {} and lines == [] and missed != {},
           f"a clear band {band} across NEEDLE's window: {clear} clear glass parts, misses {kept}, failing check lines "
           f"{lines}; the plain fill against it misses {missed}")


def main():
    results = []

    def report(ok, msg):
        results.append((ok, msg))

    objects, constants, _ = PLAN["load_archive"]()
    ctx = PLAN["Ctx"](objects, constants)
    envs = envelopes()
    towers, windows, tables = section(ctx, envs)
    by_key = {t["key"]: t for t in towers}
    for key, want in WANT.items():
        got = sorted(e[RC.ENV_ID] for e, _ in RC.exposed(by_key[key], envs))
        report(got == sorted(want), f"{key}: the glass steps behind {got}")
        report((key in windows) == bool(want), f"{key}: windows {windows.get(key)}")
    for passed, msg in RCC.check_recess(towers, tables, envs):
        report(passed, "check: " + msg)
    for key in (NEEDLE, SKY_GATE):
        t, mine = by_key[key], windows[key]
        plain, _ = ST.facade_count(t, [])
        cut, _ = ST.facade_count(t, [], mine)
        p = RC.plan(t, envs)
        fill = RC.fill(SR.RowWriter(), dict(t, model=0), p)
        n_fill = fill.rows.count()
        steps = {m["env"][RC.ENV_ID]: len(m["hits"]) for m in p["members"]}
        report(cut < plain and n_fill > 0 and len(fill.models) >= 1,
               f"{key}: the rule leaves {plain - cut} parts to the fill's {n_fill} (net {n_fill - (plain - cut):+d}); "
               f"facets stepped per member {steps}; left out {fill.left}")
        for e, top in RC.exposed(t, envs):
            if e[RC.ENV_ROLE] == RC.ROLE_COLUMN and key == SKY_GATE:
                report(top == RC.zrange(envs[-1])[1], f"{key}: {e[RC.ENV_ID]} reaches beam 002's top {top}")
    marked = envelopes({"rigging.portal_column.001": NEEDLE})
    _, got, _ = section(ctx, marked)
    report(sorted(got) == [NEEDLE] and got[NEEDLE][0][RC.W_FACETS] == [1, 2],
           f"Exposed marks: only NEEDLE's column 001 steps the glass: {got}")
    cases = (("no envelopes", section(ctx, [])), ("archive lofts", section(ctx, envs, TL.ARCHIVE)))
    for label, (ts, got, tab) in cases:
        plain = [ST.facade_table(t, []) for t in ts]
        report(got == {} and tab["Facade"]["towers"] == plain, f"{label}: no recess, the Facade table unchanged")
    report(isinstance(RC.rig_envelopes(ctx), list), "rig_envelopes on this line reads s3's, or none with a NOTE")
    band_case(ctx, envs, windows, report)
    column, raft_top = envs[0], ST.FLOOR
    holed = sorted(COLUMN_HOLED)[0]
    cut = RCC._hosted(ST.FOUNDATION_COMPONENT, column, None, raft_top)
    footing = dict(column, **{RC.ENV_ROLE: PR.ENVELOPE_FOOTING})
    report(RCC._hosted(holed, column, None, raft_top) is None
           and RCC._hosted(ST.FOUNDATION_COMPONENT, footing, None, raft_top) is None
           and cut is not None and min(p[2] for p in cut[0]) == raft_top
           and RCC._hosted(ROLE["glazing"], column, None, raft_top) == RCC._guard(column)
           and RCC._hosted(holed, footing, None, raft_top) == RCC._guard(footing),
           f"hosted: a column-holed lobby plate ({holed}) skips a column, a raft skips a footing and meets a column "
           f"above raft_top only; any other part, or a plate against a footing, keeps the whole guard")
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
