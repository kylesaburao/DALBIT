#!/usr/bin/env python3
"""The towers' section (studio/context/seoul_towers.py) on the plan core's real ctx (seoul_plan.py's archive and Ctx):
every section check passes, the facade count recounted from the exported Facade table alone (as SeoulTowers.luau
reads it, its windows included) matches FacadeCount, positive for a tower off the kit and 0 for a kit tower (its
facade the kit's, seoul_towers.facade_view), a clear band across a loft's ring changes the rule's count and the
recount follows it, the counts are the same on a second run, the
section's rounding and chunk cap are the core's, and a design tower (iteration 2) gets no gallery, frame, Lobby Lifts row or lobby opening
from the towers' modules (seoul_towers.archive_towers), and a sky floor and SkyFloor Lifts row only where the sky module
builds its kind (seoul_towers_sky.sky_towers), and every row the section writes is locked (seoul_towers_locks:
everything in DalbitSeoul is, lights and planting included; catches a writer whose parts reach the rows without
FLAG_STRUCTURAL, which would let Studio's hover select all of DalbitSeoul). Run from the repo root:
    python3 studio/context/tests/seoul_towers_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import math
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
TOWERS = runpy.run_path(str(CONTEXT / "seoul_towers.py"), run_name="notmain")
FRAME_KEY = runpy.run_path(str(CONTEXT / "seoul_towers_frame.py"), run_name="notmain")["FRAME_KEY"]
LOBBY = runpy.run_path(str(CONTEXT / "seoul_towers_lobby.py"), run_name="notmain")
LIFTS_KEY, OPENINGS_KEY = LOBBY["KEY_LIFTS"], LOBBY["KEY_OPENINGS"]
SKY = runpy.run_path(str(CONTEXT / "seoul_towers_sky.py"), run_name="notmain")
SKY_KEY = SKY["KEY_FLOORS"]


def make_ctx():
    objects, constants, _ = PLAN["load_archive"]()
    return PLAN["Ctx"](objects, constants)


def mix(d, seed, n):
    x = (seed + n * d["hashStride"]) % d["hashMod"]
    x = (x * d["hashMul"]) % d["hashMod"]
    return (x * d["hashMul"]) % d["hashMod"]


def lerp_ring(f, z):
    rings = f["rings"]
    for a, b in zip(rings, rings[1:]):
        if a["z"] <= z <= b["z"]:
            t = (z - a["z"]) / (b["z"] - a["z"])
            return [p + (q - p) * t for p, q in zip(a["v"], b["v"])]
    raise ValueError(z)


def spans_less(za, zb, windows, min_leg):
    """za..zb less every window's z0..z1: the spans at least min_leg tall (the rule's Windows)."""
    spans = [(za, zb)]
    for w in windows:
        spans = [piece for lo, hi in spans for piece in ((lo, min(hi, w["z0"])), (max(lo, w["z1"]), hi))]
    return [(lo, hi) for lo, hi in spans if hi - lo >= min_leg]


def recount(d, f):
    """The facade rule's count from one Facade.towers entry and Facade.detail only (the module's docstring), its
    windows included."""
    n, bands, top, step, lobby = f["sides"], f["clearBands"], f["top"], f["floorStep"], f["lobbyTop"]
    windows = f.get(TOWERS["ROW_WINDOWS"], [])
    held = [[w for w in windows if k + 1 in w["facets"]] for k in range(n)]
    inner = [[w for w in held[k] if w in held[k - 1]] for k in range(n)]   # the windows vertex k is inside
    count = 0
    for a, b in zip(f["rings"], f["rings"][1:]):
        if b["z"] <= lobby:
            continue
        z0, zh = max(a["z"], lobby), b["z"]
        v = lerp_ring(f, z0)
        for k in range(n):
            edges = {e for band in bands + held[k] for e in (band["z0"], band["z1"])}
            zs = [z0] + sorted(e for e in edges if z0 < e < zh) + [zh]
            count += 4 * sum(1 for za, zb in zip(zs, zs[1:])
                             if not any(w["z0"] <= za and zb <= w["z1"] for w in held[k]))
            count += len(spans_less(z0, zh, inner[k], d["minLeg"]))
            k1 = (k + 1) % n
            dx, dy = v[2 * k1] - v[2 * k], v[2 * k1 + 1] - v[2 * k + 1]
            m = max(0, math.floor(math.sqrt(dx * dx + dy * dy) / d["mullionPitch"] + 0.5) - 1)
            count += m * len(spans_less(z0, zh, held[k], d["minLeg"]))
    j, z = 0, lobby
    while z < top:
        lo, hi = z - d["edge"] - d["spandrel"] + d["set"], z + d["edge"]
        if not any(band["z0"] < z < band["z1"] for band in bands):
            count += 2 * sum(1 for k in range(n) if not any(lo < w["z1"] and hi > w["z0"] for w in held[k]))
        touches = any(z < band["z1"] and z + step > band["z0"] for band in bands)
        if mix(d, f["seed"], j) < d["lit"] * d["hashMod"] and z + step < top and not touches:
            zb, zt = z + d["edge"], z + step - d["edge"] - d["spandrel"]
            kept = sum(1 for k in range(n) if not any(zb < w["z1"] and zt > w["z0"] for w in held[k]))
            count += kept * (1 + d["people"])
        j += 1
        z = lobby + j * step
    return count


def skipped_case(ctx, tables):
    """The galleries and frames hold the archive towers alone (a design tower is iteration 2's, archive_towers); the
    lobby's Lifts rows and openings hold every tower (the lobby builds archive and design towers alike); the sky floors
    and their Lifts rows hold the towers the sky module builds (sky_towers)."""
    records = TOWERS["tower_records"](ctx)
    built = sorted(t["key"] for t in TOWERS["archive_towers"](records))
    every = sorted(t["key"] for t in records)
    sky = sorted(t["key"] for t in SKY["sky_towers"](records))
    lifts = tables.get(LIFTS_KEY, {})
    held = dict(galleries=sorted(g["tower"] for g in tables["Galleries"]),
                frames=sorted(f["key"] for f in tables.get(FRAME_KEY, [])))
    held_lobby = dict(lobby=sorted(k for k, v in lifts.items() if LOBBY["FLOOR_LOBBY"] in v),
                      openings=sorted(tables.get(OPENINGS_KEY, {})))
    held_sky = dict(sky=sorted(f["key"] for f in tables.get(SKY_KEY, [])),
                    skyLifts=sorted(k for k, v in lifts.items() if LOBBY["FLOOR_SKY"] in v))
    return (all(v == built for v in held.values()) and all(v == every for v in held_lobby.values())
            and all(v == sky for v in held_sky.values()),
            f"the modules build the archive towers {built}, the lobbies {every} and the sky floors {sky}: "
            f"{held} {held_lobby} {held_sky}")


def locked_case(tables):
    """Every Parts row of the section's tables carries FLAG_STRUCTURAL (the module docstring), with the rows, locked
    and unlocked counted and the unlocked ones by finish."""
    rows = PLAN["ROWS"]
    flags = rows["FIELDS"][rows["KEY_PARTS"]].index("flags")
    finish = rows["FIELDS"][rows["KEY_PARTS"]].index("finish")
    parts = rows["RowReader"](tables).decoded()[rows["KEY_PARTS"]]
    loose = [p[finish] for p in parts if rows["FLAG_STRUCTURAL"] not in p[flags]]
    by = {f: loose.count(f) for f in sorted(set(loose))}
    return (len(parts) > 0 and len(loose) == 0,
            f"every row locked: {len(parts)} rows, {len(parts) - len(loose)} locked, {len(loose)} unlocked {by}")


def main():
    results = []
    ctx = make_ctx()
    tables = TOWERS["section"](ctx)
    for passed, msg in TOWERS["checks"](ctx, tables):
        results.append((passed, "check: " + msg))
    detail = tables["Facade"]["detail"]
    records = TOWERS["tower_records"](ctx)
    kit = {t["key"]: TOWERS["is_kit"](t) for t in records}
    for f in tables["Facade"]["towers"]:
        got, want = recount(detail, f), tables["FacadeCount"][f["key"]]
        results.append((got == want and (got == 0 if kit[f["key"]] else got > 0),
                        f"{f['key']}: recount from the Facade table {got} ({len(f[TOWERS['ROW_WINDOWS']])} windows), "
                        f"FacadeCount {want} ({'a kit tower: none' if kit[f['key']] else 'above 0'})"))
    # a clear band (a sky floor's, as seoul_towers_sky returns them) across a ring of the first tower's own loft, its
    # Facade row and count both from that record (facade_table and facade_count, the rule's two sides)
    record = records[0]
    ring_z = record["rings"][-2][0]
    band = [dict(z0=ring_z - TOWERS["FLOOR"], z1=ring_z + TOWERS["FLOOR"] / 2)]
    got = recount(detail, TOWERS["facade_table"](record, band, []))
    want, plain = TOWERS["facade_count"](record, band, [])[0], TOWERS["facade_count"](record, [], [])[0]
    results.append((got == want and want != plain,
                    f"{record['key']} with a clear band {band}: recount {got}, facade_count {want} (unbanded {plain})"))
    results.append(skipped_case(ctx, tables))
    results.append(locked_case(tables))
    again = TOWERS["section"](make_ctx())
    parts = len(tables.get("Parts", []))
    results.append((parts > 0 and again["FacadeCount"] == tables["FacadeCount"] and len(again["Parts"]) == parts,
                    f"stable: {parts} rows and FacadeCount {tables['FacadeCount']} on both runs"))
    results.append((TOWERS["FACADE_DIGITS"] == PLAN["DIGITS"] and TOWERS["CHUNK_CAP"] == PLAN["CHUNK"],
                    f"the core's digits {PLAN['DIGITS']} and chunk {PLAN['CHUNK']} are the section's"))
    lit = sum(1 for j in range(1000) if TOWERS["mix"](detail["hashMod"] // 7, j) < detail["lit"] * detail["hashMod"])
    results.append((200 <= lit <= 300, f"mix lights {lit} of 1000 floors at lit {detail['lit']}"))
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
