#!/usr/bin/env python3
"""The towers' rafts cut by Below's slots (studio/context/seoul_towers_raft.py, answer 100) and seoul_towers' wiring:
synthetic slots on a turned raft (a rect across it at full depth, a rect inside it over part of its depth, a slot
turned off the raft's axes and one within ALIGN_TOL, a slot that misses its raft in plan or in z, a slot naming a tower
that isn't one, a slot ending a sliver short of a face); load_slots with no seoul_below, one without raft_slots and one
with it; and on the plan core's real ctx, archive and design (each asked for by sources): the uncut raft is the
foundation box exactly (seoul_towers.foundation_box, which add_foundation reads: a kit tower's from its collar),
add_foundation writes the one row it always wrote under the archive's id with no slots and the cut pieces under
RAFT_PIECE house ids with one, check_rafts passes the whole rafts when seoul_below's slots aren't
available, and it passes the cut raft and fails a whole raft that a slot should open. Run from the repo root:
    python3 studio/context/tests/seoul_towers_raft_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import importlib.machinery
import math
import runpy
import sys
import types
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_raft as RF  # noqa: E402

TOWER = "GUST"                      # the synthetic slots' tower (any nameEn)
NAMES = [t[3] for t in ST.TOWERS]   # the towers' English names
RAFT = ((100.0, -50.0), (180.0, 120.0, 54.0), 30.0)   # a synthetic raft: centre, size, yaw (turned off the plan axes)
TOP = -2.0                          # its top
SLOT_W, SLOT_L = 12.0, 20.0         # a corridor-sized slot's width and length
TURN = 10.0                         # degrees: a slot laid off the raft's axes on purpose
SLIVER = RF.MIN_SIZE / 2            # a slot ending this short of a face
OUTSIDE = 500.0                     # studs: a slot's centre this far off clears any raft here
LOBBY_TOP = ST.LOBBY_TOP            # a slot's top: the lobby floor's
FIT = 1e-9                          # float rounding on numbers built two ways


def plan_rect(raft, uc, vc, du, dv, turn=0.0):
    """A CCW plan rect du by dv centred at (uc, vc) in the raft's frame, turned turn degrees off its axes."""
    (x, y), _, yaw = raft
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    tc, ts = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    out = []
    for a, b in ((-du / 2, -dv / 2), (du / 2, -dv / 2), (du / 2, dv / 2), (-du / 2, dv / 2)):
        u, v = uc + tc * a - ts * b, vc + ts * a + tc * b
        out.append((x + c * u - s * v, y + s * u + c * v))
    return out


def slot(poly, z0, z1, tower=TOWER):
    return {RF.SLOT_TOWER: tower, RF.SLOT_POLY: poly, RF.SLOT_Z0: z0, RF.SLOT_Z1: z1}


def raises(fn, *words):
    try:
        fn()
    except ValueError as e:
        return all(w in str(e) for w in words), str(e)
    return False, "no error"


def check_synthetic(report):
    (_, _), (sx, sy, sz), _ = RAFT
    across = slot(plan_rect(RAFT, 10.0, 0.0, SLOT_W, sy + SLOT_L), TOP - sz - 1, LOBBY_TOP)
    got = RF.cut(RAFT, TOP, [across], warn=None)
    report(len(got) == 2 and all(RF.check(RAFT, TOP, [across], got, TOWER)[k][0] for k in range(3)),
           f"a slot across the raft at full depth leaves its two sides: {len(got)} pieces, the opening "
           f"{RF.opening(RAFT, TOP, across, None)}")
    z0 = TOP - sz / 2
    inner = slot(plan_rect(RAFT, -20.0, 15.0, SLOT_W, SLOT_L), z0, LOBBY_TOP)
    got = RF.cut(RAFT, TOP, [inner], warn=None)
    res = RF.check(RAFT, TOP, [inner], got, TOWER)
    under = got[0]
    report(len(got) == 5 and all(r[0] for r in res) and under[1] == (sx, sy, z0 - (TOP - sz))
           and abs(under[0][2] - (TOP - sz + z0) / 2) <= FIT,
           f"a slot inside the raft over its upper half: {len(got)} pieces, the first the slab under it "
           f"{under[1]}; {[r[1] for r in res[:3]]}")
    hole = RF.opening(RAFT, TOP, inner, None)
    report(hole[4] == z0 and hole[5] == TOP, f"the opening takes only the slot's z overlap with the raft: z "
                                             f"{hole[4]}..{hole[5]} (raft {TOP - sz}..{TOP}, slot {z0}..{LOBBY_TOP})")
    notes = []
    turned = slot(plan_rect(RAFT, 0.0, 0.0, SLOT_W, SLOT_L, TURN), z0, LOBBY_TOP)
    hole = RF.opening(RAFT, TOP, turned, notes.append)
    t = math.radians(TURN)
    bu = SLOT_W * math.cos(t) + SLOT_L * math.sin(t)
    bv = SLOT_W * math.sin(t) + SLOT_L * math.cos(t)
    report(len(notes) == 1 and TOWER in notes[0] and abs((hole[1] - hole[0]) - bu) <= FIT
           and abs((hole[3] - hole[2]) - bv) <= FIT, f"a slot turned {TURN} degrees is cut by its bounding box "
                                                    f"{hole[1] - hole[0]:.3f} by {hole[3] - hole[2]:.3f} with a NOTE "
                                                    f"{notes}")
    notes = []
    near = slot(plan_rect(RAFT, 0.0, 0.0, SLOT_W, SLOT_L, RF.ALIGN_TOL / 2), z0, LOBBY_TOP)
    RF.cut(RAFT, TOP, [near], warn=notes.append)
    report(not notes, f"a slot turned within ALIGN_TOL {RF.ALIGN_TOL} gives no NOTE {notes}")
    away = slot(plan_rect(RAFT, OUTSIDE, 0.0, SLOT_W, SLOT_L), z0, LOBBY_TOP)
    ok, msg = raises(lambda: RF.cut(RAFT, TOP, [away], warn=None), TOWER, "doesn't meet")
    report(ok, f"a slot off its raft in plan raises: {msg}")
    deep = slot(plan_rect(RAFT, 0.0, 0.0, SLOT_W, SLOT_L), TOP - sz - SLOT_L, TOP - sz)
    ok, msg = raises(lambda: RF.cut(RAFT, TOP, [deep], warn=None), TOWER, "doesn't meet")
    report(ok, f"a slot under its raft raises: {msg}")
    notes = []
    edge = sx / 2 - SLIVER - SLOT_W / 2
    sliver = slot(plan_rect(RAFT, edge, 0.0, SLOT_W, SLOT_L), z0, LOBBY_TOP)
    hole = RF.opening(RAFT, TOP, sliver, notes.append)
    got = RF.cut(RAFT, TOP, [sliver], warn=None)
    report(hole[1] == sx / 2 and len(notes) == 1 and all(min(b[1]) >= RF.MIN_SIZE for b in got),
           f"a slot {SLIVER} short of a face opens onto it ({hole[1]} = {sx / 2}) with a NOTE, no piece under "
           f"MIN_SIZE {RF.MIN_SIZE}")


def check_towers(report):
    ok, msg = raises(lambda: RF.by_tower([slot([], 0, 1, tower="NOT A TOWER")], NAMES), "NOT A TOWER")
    report(ok, f"a slot naming a tower that isn't one raises: {msg}")
    got = RF.by_tower([slot([], 0, 1)], NAMES)
    report(got[TOWER] and all(got[n] == [] for n in NAMES if n != TOWER),
           f"a tower with no slot gets none: {{{', '.join(f'{n}: {len(v)}' for n, v in got.items())}}}")
    report(RF.cut(RAFT, TOP, got[NAMES[0]]) == [((100.0, -50.0, TOP - RAFT[1][2] / 2), RAFT[1], RAFT[2])],
           "a raft with no slots is its own box")


def fake_below(fn=None):
    mod = types.ModuleType(RF.BELOW_MODULE)
    mod.__spec__ = importlib.machinery.ModuleSpec(RF.BELOW_MODULE, None)
    if fn is not None:
        setattr(mod, RF.BELOW_SLOTS, fn)
    sys.modules[RF.BELOW_MODULE] = mod


def check_load(ctx, report):
    had = sys.modules.pop(RF.BELOW_MODULE, None)
    try:
        notes = []
        got = RF.load_slots(ctx, notes.append)
        present = (CONTEXT / (RF.BELOW_MODULE + ".py")).exists()
        report(present or (got is None and len(notes) == 1), f"no {RF.BELOW_MODULE}: None and one NOTE {notes}")
        fake_below()
        notes = []
        got = RF.load_slots(ctx, notes.append)
        report(got is None and len(notes) == 1, f"{RF.BELOW_MODULE} without {RF.BELOW_SLOTS}: None and one NOTE")
        want = [slot([], 0, 1)]
        fake_below(lambda c: want if c is ctx else [])
        notes = []
        got = RF.load_slots(ctx, notes.append)
        report(got == want and not notes, f"{RF.BELOW_MODULE}.{RF.BELOW_SLOTS}(ctx) read with no NOTE: {got}")
    finally:
        sys.modules.pop(RF.BELOW_MODULE, None)
        if had is not None:
            sys.modules[RF.BELOW_MODULE] = had


def with_below(call, fn=None):
    """call() with a stand-in seoul_below whose raft_slots is fn (none with fn None), the real module put back after."""
    had = sys.modules.pop(RF.BELOW_MODULE, None)
    try:
        fake_below(fn)
        return call()
    finally:
        sys.modules.pop(RF.BELOW_MODULE, None)
        if had is not None:
            sys.modules[RF.BELOW_MODULE] = had


def design_slots(ctx, towers):
    """A corridor-sized slot at the middle of each design raft, from its upper half up to the lobby's top."""
    out = []
    for t in towers:
        raft = ST.foundation_box(ctx, t)
        z0 = ST.foundation_top(ctx) - raft[1][2] / 2
        out.append(slot(plan_rect(raft, 0.0, 0.0, SLOT_W, SLOT_L), z0, LOBBY_TOP, tower=t["nameEn"]))
    return out


def check_real(ctx, report):
    top = ST.foundation_top(ctx)
    for label, sources in (("archive", TL.ARCHIVE), ("design", TL.DESIGN)):
        rows = SR.RowWriter()
        towers = ST.tower_records(ctx, rows, sources=dict.fromkeys(TL.SOURCE, sources))
        for t, row in zip(towers, ST.TOWERS):
            raft = ST.foundation_box(ctx, t)
            (x, y), (sx, sy, sz), yaw = raft
            report(RF.cut(raft, top, []) == [((x, y, top - sz / 2), (sx, sy, sz), yaw)],
                   f"{label} {t['key']}: the uncut raft is the foundation box exactly")
            old = SR.RowWriter()
            old_model = old.model(t["key"], 0, SR.STREAM_PERSISTENT)
            m = old.meta(row[5], ST.GROUP, ST.FOUNDATION_COMPONENT, t["key"])
            old.box(x, y, top - sz / 2, sx, sy, sz, yaw, finish=ST.FIN_CONCRETE, meta=m, flags=SR.FLAG_STRUCTURAL,
                    model=old_model)
            new = SR.RowWriter()
            rec = dict(t, model=new.model(t["key"], 0, SR.STREAM_PERSISTENT))
            first = ST.add_foundation(ctx, new, rec, row[5])
            report(first == 1 and new.decoded() == old.decoded(),
                   f"{label} {t['key']}: add_foundation with no slots writes the one raft row under {row[5]}")
            ST.add_foundation(ctx, rows, t, row[5])
        tables = rows.tables()
        res = with_below(lambda: ST.check_rafts(ctx, tables, towers))
        report(len(res) > 0 and all(r[0] for r in res), f"{label}: check_rafts passes the whole rafts with no slots")
    check_real_cut(ctx, report)


def check_real_cut(ctx, report):
    sources = {k: TL.DESIGN for k in TL.SOURCE}
    rows, ids = SR.RowWriter(), ST.TR.HouseIds()
    towers = ST.tower_records(ctx, rows, sources=sources)
    slots = design_slots(ctx, towers)
    grouped = RF.by_tower(slots, [t["nameEn"] for t in towers])
    for t, row in zip(towers, ST.TOWERS):
        before = rows.count()
        first = ST.add_foundation(ctx, rows, t, row[5], ids, grouped[t["nameEn"]])
        metas = [SR.reader(rows.tables()).meta(rows.part(i)[ST.part_col("meta")])["source_id"]
                 for i in range(before + 1, rows.count() + 1)]
        report(first == before + 1 and rows.count() - before == 5 and metas[0] == row[5]
               and all(ST.RAFT_PIECE in s for s in metas[1:]),
               f"design {t['key']}: a slot cuts the raft into {rows.count() - before} pieces, the first under "
               f"{metas[0]}, the rest {metas[1:]}")
    whole = SR.RowWriter()
    whole_towers = ST.tower_records(ctx, whole, sources=sources)
    for t, row in zip(whole_towers, ST.TOWERS):
        ST.add_foundation(ctx, whole, t, row[5])
    cut_res = with_below(lambda: ST.check_rafts(ctx, rows.tables(), towers), lambda c: slots)
    whole_res = with_below(lambda: ST.check_rafts(ctx, whole.tables(), whole_towers), lambda c: slots)
    report(all(r[0] for r in cut_res), f"design: check_rafts passes the cut rafts "
                                       f"{[r[1] for r in cut_res if r[1].startswith('INFO')]}")
    report(not all(r[0] for r in whole_res), f"design: check_rafts fails a whole raft its slot should open "
                                             f"{[r[1] for r in whole_res if not r[0]]}")


def main():
    fails = []

    def report(passed, msg):
        print(("PASS " if passed else "FAIL ") + msg)
        if not passed:
            fails.append(msg)

    ctx = PLAN["Ctx"](*PLAN["load_archive"]()[:2])
    check_synthetic(report)
    check_towers(report)
    check_load(ctx, report)
    check_real(ctx, report)
    print("ALL PASS" if not fails else f"{len(fails)} FAILED")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
