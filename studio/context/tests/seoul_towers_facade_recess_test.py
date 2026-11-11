#!/usr/bin/env python3
"""The towers' facade recesses (studio/context/seoul_towers_facade_recess.py, answers 117, 118 and 137) on the plan
core's real ctx with every tower's design loft (as seoul_towers_loft_test switches it on) and s3's portal columns and
collecting beam as RIG below: NEEDLE's glass steps behind columns 001 and 002, SKY GATE's behind 003, 004 and beam 002,
GUST's not at all; the module's check passes (no fill part and no rule facet within CLEAR of the steel, no fill part
reaching the rule's facade on a facet no window holds) and the rows hold seoul_towers.check_rows; the windows
take the rule's parts the fill replaces; the Exposed marks pick the members when present; no envelopes, or the
archive lofts, give no recess and an unchanged Facade table (every section on NoRoof unless given a roof); a
column-holed lobby plate is held off every exposed member but a column (_guards_for); a clear band across a window is
kept by the fill as the rule keeps it. With a spring roof (SpringRoof: one spine spring on SKY GATE's beam 002, its shoe
reaching over the recess's head, its envelope rising SPINE_RISE over the spring's top as it leaves), beam 002's head
rises RECESS_ROOF_GAP over the spine's envelope (seat_soffit there) and the other members' stay, the window with it,
check_roof_head passes on that plan and fails on the plan without the band, and the section built with it passes the
module's checks and check_rows. Those loft cases need a design tower off the kit; while every design tower is a kit
tower (seoul_towers.is_kit, brief 60) they are skipped with a NOTE line, and the kit cases run: no kit tower has a
recess or window, the module's checks pass on the section, and a kit tower's one line (kit_case) fails on a part within
CLEAR of an exposed member and passes on one clear of it; with housings round beam 002's ends (housed_case) a row in
one passes, a face row within SET of its steel fails, one past SET passes, and any other row within CLEAR fails.
Run from the repo root:
    python3 studio/context/tests/seoul_towers_facade_recess_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import math
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_facade_recess as RC  # noqa: E402
import seoul_towers_facade_recess_checks as RCC  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_roof_seat as RS  # noqa: E402
from seoul_towers_layout import COLUMN_HOLED, ROLE  # noqa: E402
from seoul_towers_lobby_design_checks import COLUMN_ROLES  # noqa: E402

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
BEAM_002 = "rigging.portal_collecting_beam.002"
HOUSING_SIDE = 20.0            # housed_case: a made-up housing's side, round each of beam 002's ends
PROBE = 1.0                    # housed_case: a probe cube's side, as kit_case's
SPRING_ROLE = "spine"
SPRING_SECTION = (4.0, 16.0)   # (w, h): a spine as deep as b1's, so its shoe reaches over beam 002's recess head
SPINE_RUN = 4.0                # the stand-in spine envelope's length out from the spring
SPINE_RISE = 3.4               # and how far its top rises over the spring's as it eases onto the shell (as b1's)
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


class SpringRoof:
    """A stand-in roof: one spine spring on SKY GATE's beam 002 (answer 142: SHOE_DEPTH out from its face toward the
    root, at the beam's centre height), no roof edge."""

    def __init__(self, ctx, envs):
        self.face = RS.member_face(ctx, next(e for e in envs if e[RC.ENV_ID] == BEAM_002))
        self.z = next(e for e in envs if e[RC.ENV_ID] == BEAM_002)[RC.ENV_C][2]

    def roof_springs(self, ctx):
        a, b, n = self.face[RS.MF_A], self.face[RS.MF_B], self.face[RS.MF_OUT]
        p = ((a[0] + b[0]) / 2 + n[0] * RS.SHOE_DEPTH, (a[1] + b[1]) / 2 + n[1] * RS.SHOE_DEPTH, self.z)
        return [{RS.SP_TOWER: SKY_GATE, RS.SP_ROLE: SPRING_ROLE, RS.SP_POINT: p, RS.SP_DIR: n,
                 RS.SP_SECTION: SPRING_SECTION}]

    def roof_edge(self, ctx, key):
        return []

    def roof_envelopes(self, ctx):
        sp = self.roof_springs(ctx)[0]
        (px, py, pz), (dx, dy), (w, h) = sp[RS.SP_POINT], sp[RS.SP_DIR], sp[RS.SP_SECTION]
        return [{RS.ENV_ID: "stub.spine", RS.ENV_ROLE: SPRING_ROLE,
                 RS.ENV_C: (px + dx * SPINE_RUN / 2, py + dy * SPINE_RUN / 2, pz + SPINE_RISE / 2),
                 RS.ENV_S: (SPINE_RUN, w, h + SPINE_RISE), RS.ENV_YAW: math.degrees(math.atan2(dy, dx))}]


class NoRoof:
    """A roof with nothing at the towers: the recess's plans without a spring band, whatever seoul_roof holds."""

    def roof_springs(self, ctx):
        return []

    def roof_edge(self, ctx, key):
        return []

    def roof_envelopes(self, ctx):
        return []


def section(ctx, envs, source=TL.DESIGN, roof=None, bands=None):
    """The towers on a fresh writer, the module's windows and the Facade table as seoul_towers builds it; bands
    {towerKey: [{z0, z1}]} the clear bands the modules before it gave."""
    rows = SR.RowWriter()
    towers = ST.tower_records(ctx, rows, sources={k: source for k in TL.SOURCE})
    got = RC.add(ctx, rows, towers, envs, NoRoof() if roof is None else roof, bands=bands)
    windows = got.get(RC.KEY_WINDOWS, {})
    tables = rows.tables()
    held = {} if bands is None else bands
    tables["Facade"] = dict(detail=ST.facade_detail(),
                            towers=[ST.facade_table(t, held.get(t["key"], []), windows.get(t["key"], []))
                                    for t in towers])
    return towers, windows, tables


def held_case(envs, report):
    """_guards_for: a column-holed lobby plate is held off every exposed member but a column (it stands round one in
    its COLUMN_GAP hole), any other part off every member."""
    rows = SR.RowWriter()
    model = rows.model("probe")
    holed, other = sorted(COLUMN_HOLED)[0], ROLE["glazing"]
    parts = {c: rows.box(0.0, 0.0, 0.0, 1.0, 1.0, 1.0, finish=ST.FIN_FIN, meta=rows.meta("probe", ST.GROUP, c, "probe"),
                         model=model) for c in (holed, other)}
    view = LY.View(rows.tables())
    comp = SR.FIELDS[SR.KEY_META].index("component")
    column = next(e for e in envs if e[RC.ENV_ROLE] in COLUMN_ROLES)
    beam = next(e for e in envs if e[RC.ENV_ROLE] not in COLUMN_ROLES)
    guards = [(e, None, RCC._guard(e)) for e in (column, beam)]
    got = {c: [e[RC.ENV_ID] for e, _ in RCC._guards_for(view, i, comp, guards, [])] for c, i in parts.items()}
    report(got == {holed: [beam[RC.ENV_ID]], other: [column[RC.ENV_ID], beam[RC.ENV_ID]]},
           f"held: a column-holed plate ({holed}) is held off every member but a column, any other part off every "
           f"member: {got}")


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


def kit_case(ctx, towers, report):
    """A kit tower's line (check_recess on SKY GATE's record, its members marked Exposed): a probe part inside beam
    002's guard fails it, one CLEAR and more off every member passes it."""
    t = next(x for x in towers if x["key"] == SKY_GATE)
    envs = envelopes({i: SKY_GATE for i in WANT[SKY_GATE]})
    beam = next(e for e in envs if e[RC.ENV_ID] == BEAM_002)
    c, s = beam[RC.ENV_C], beam[RC.ENV_S]
    probes = {"inside": (c[0], c[1], c[2] + s[2] / 2 + RC.CLEAR / 2), "clear": (c[0], c[1], c[2] + s[2] + RC.CLEAR)}
    got = {}
    for label, (x, y, z) in probes.items():
        rows = SR.RowWriter()
        model = rows.model("probe")
        rows.box(x, y, z, 1.0, 1.0, 1.0, finish=ST.FIN_FIN, meta=rows.meta("probe", ST.GROUP, ROLE["glazing"],
                                                                            "probe"), model=model)
        got[label] = RCC.check_recess([t], rows.tables(), envs)
    report(ST.is_kit(t) and len(got["inside"]) == 1 and not got["inside"][0][0] and len(got["clear"]) == 1
           and got["clear"][0][0], f"kit: a part within CLEAR of beam 002 fails SKY GATE's line, one clear passes it: "
                                   f"{[m for _, m in got['inside'] + got['clear']]}")


def housed_case(towers, report):
    """A kit tower's face and housings (check_recess with housings round beam 002's ends): a row whose centre stands in
    a housing passes inside the steel, a face row (FACE) within SET of the steel fails, a face row between SET and CLEAR
    off it passes, and any other row within CLEAR of it fails."""
    t = next(x for x in towers if x["key"] == SKY_GATE)
    envs = envelopes({i: SKY_GATE for i in WANT[SKY_GATE]})
    beam = next(e for e in envs if e[RC.ENV_ID] == BEAM_002)
    c, sz, yaw = beam[RC.ENV_C], beam[RC.ENV_S], math.radians(beam[RC.ENV_YAW])
    side = HOUSING_SIDE / 2
    homes = []
    for k in (-1, 1):
        x, y = c[0] + k * math.cos(yaw) * sz[0] / 2, c[1] + k * math.sin(yaw) * sz[0] / 2
        square = [(x - side, y - side), (x + side, y - side), (x + side, y + side), (x - side, y + side)]
        homes.append(RCC.Housing(square, 0.0, c[2] + sz[2]))
    top, gap = c[2] + sz[2] / 2, (RC.SET + RC.CLEAR) / 2   # the beam's top; a gap between SET and CLEAR
    end = (homes[1].poly[0][0] + side, homes[1].poly[0][1] + side)   # the beam's end, in its housing
    probes = {"housing": (RCC.FACE[0], (end[0], end[1], top), True),
              "face within SET": (RCC.FACE[0], (c[0], c[1], top + PROBE / 2), False),
              "face past SET": (RCC.FACE[0], (c[0], c[1], top + PROBE / 2 + gap), True),
              "other within CLEAR": ("probe", (c[0], c[1], top + PROBE / 2 + gap), False)}
    got = {}
    for label, (component, (x, y, z), want) in probes.items():
        rows = SR.RowWriter()
        model = rows.model("probe")
        rows.box(x, y, z, PROBE, PROBE, PROBE, finish=ST.FIN_FIN, meta=rows.meta("probe", ST.GROUP, component, "probe"),
                 model=model)
        lines = RCC.check_recess([t], rows.tables(), envs, housings={SKY_GATE: homes})
        got[label] = (len(lines) == 1 and lines[0][0] == want, lines[0][1] if lines else None)
    report(all(ok for ok, _ in got.values()),
           f"kit face and housings: a housing's row passes, a face row inside SET fails, a face row past SET passes, "
           f"another row within CLEAR fails: {got}")


def main():
    results = []

    def report(ok, msg):
        results.append((ok, msg))

    objects, constants, _ = PLAN["load_archive"]()
    ctx = PLAN["Ctx"](objects, constants)
    envs = envelopes()
    towers, windows, tables = section(ctx, envs)
    if not ST.design_towers(towers):
        kits = [t["key"] for t in towers if ST.is_kit(t)]
        report(len(kits) > 0 and windows == {}, f"kit towers {kits}: no recess, no window ({windows})")
        for passed, msg in RCC.check_recess(towers, tables, envs) + RCC.check_fills(towers, tables):
            report(passed, "check: " + msg)
        kit_case(ctx, towers, report)
        housed_case(towers, report)
        print("NOTE no design tower off the kit: the loft recess cases are skipped")
        return finish(results)
    by_key = {t["key"]: t for t in towers}
    for key, want in WANT.items():
        got = sorted(e[RC.ENV_ID] for e, _ in RC.exposed(by_key[key], envs))
        report(got == sorted(want), f"{key}: the glass steps behind {got}")
        report((key in windows) == bool(want), f"{key}: windows {windows.get(key)}")
    for passed, msg in RCC.check_recess(towers, tables, envs) + RCC.check_fills(towers, tables):
        report(passed, "check: " + msg)
    for passed, msg in ST.check_rows(tables):
        report(passed, "rows: " + msg)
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
    held_case(envs, report)
    check_spring_band(ctx, envs, report)
    return finish(results)


def finish(results):
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


def check_spring_band(ctx, envs, report):
    """The recess's head over the roof's spring band (SpringRoof's shoe on beam 002)."""
    roof = SpringRoof(ctx, envs)
    band = RS.roof_bands(ctx, roof)[SKY_GATE]
    top = max(e[2] for e in band)
    towers, windows, tables = section(ctx, envs, roof=roof)
    t = next(x for x in towers if x["key"] == SKY_GATE)
    raised, plain = RC.plan(t, envs, band), RC.plan(t, envs)
    head = top + RC.RECESS_ROOF_GAP
    heads = {m["env"][RC.ENV_ID]: round(m["z1"], 3) for m in raised["members"]}
    before = {m["env"][RC.ENV_ID]: m for m in plain["members"]}
    met = sorted(i for i, m in before.items() if any(RC.band_meets(m["near"], m["z0"], m["z1"], e) for e in band))
    moved = all(abs(m["z1"] - (head if i in met else before[i]["z1"])) < RC.SAT_EPS
                for i, m in ((m["env"][RC.ENV_ID], m) for m in raised["members"]))
    shoe_top = RS.box_z(RS.shoes(ctx, roof)[0])[1]
    spine_top = RS.box_z(roof.roof_envelopes(ctx)[0])[1]
    soffit = RS.seat_soffit(ctx, t, envs, roof)
    report(top > plain["window"][RC.W_Z1] and met == [BEAM_002] and moved and top == spine_top > shoe_top
           and raised["window"][RC.W_Z1] >= head and windows[SKY_GATE] == [raised["window"]]
           and soffit is not None and abs(soffit - head) < RC.SAT_EPS,
           f"spring band: the spine envelope's top {spine_top:.3f} (over its shoe's {shoe_top:.3f}) over the recess "
           f"head {plain['window'][RC.W_Z1]} raises the head of the member it meets ({met}) to {head:.3f}, the "
           f"others' stay ({heads}); the window {raised['window']}; seat_soffit {soffit}")
    got, bare = RCC.check_roof_head(t, raised, band), RCC.check_roof_head(t, plain, band)
    report(all(ok for ok, _ in got) and not all(ok for ok, _ in bare),
           f"spring band: check_roof_head passes on the raised plan ({got[0][1]}) and fails without the band "
           f"({bare[0][1]})")
    bands = {SKY_GATE: band}
    for passed, msg in RCC.check_recess(towers, tables, envs, springs=bands) + RCC.check_fills(towers, tables):
        report(passed, "spring band check: " + msg)
    for passed, msg in ST.check_rows(tables):
        report(passed, "spring band rows: " + msg)


if __name__ == "__main__":
    sys.exit(main())
