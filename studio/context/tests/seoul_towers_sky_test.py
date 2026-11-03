#!/usr/bin/env python3
"""The towers' sky floors (studio/context/seoul_towers_sky.py and its checks, seoul_towers_sky_checks.py) on the plan
core's real ctx (seoul_plan.py's archive and Ctx), built after the frame and the lobbies as seoul_towers.section runs
them: every module check passes; each floor's level is the floor line nearest its answer's height, its clear band
(NEEDLE, GUST) or none (SKY GATE's pod); its Lifts row sits over the ground landing's; its BarAnchors hold the bar's
order point and stools and the lounge's seats; the plates name every tower in view; the checks catch a part outside
the glass, a part before the lift doors and a part in an aperture post; and the rows are the same on a second run.
Run from the repo root:
    python3 studio/context/tests/seoul_towers_sky_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402

# The module builds archive towers only (seoul_towers.archive_towers); the suite exercises that build on every
# tower, so it sets the loft's shared SOURCE to the archive's before any record is made.
TL.SOURCE.update(dict.fromkeys(TL.SOURCE, TL.ARCHIVE))

SKY = runpy.run_path(str(CONTEXT / "seoul_towers_sky.py"), run_name="notmain")
LOBBY = runpy.run_path(str(CONTEXT / "seoul_towers_lobby.py"), run_name="notmain")
FRAME = SKY["FRAME"]
PROBE = 1.0          # a probe part's side
OUT = 50.0           # a probe this far outside the floor's outline
results = []


def check(ok, what):
    results.append(bool(ok))
    print(("PASS " if ok else "FAIL ") + what)


def make_ctx():
    objects, constants, _ = PLAN["load_archive"]()
    return PLAN["Ctx"](objects, constants)


def merge(extra, got):
    """A module's tables into the section's (nested per-tower dicts, as Lifts, merge by tower)."""
    for key, value in got.items():
        if key in extra and isinstance(value, dict):
            for tkey, tval in value.items():
                extra[key].setdefault(tkey, {}).update(tval)
        else:
            extra[key] = value


def build(ctx, probe=None):
    """The frame, the lobbies and the sky floors on one writer; probe(rows, towers, sky) adds parts before the
    tables are read."""
    rows = ctx.rows()
    towers = ST.tower_records(ctx, rows)
    extra = {}
    for mod in (FRAME, LOBBY, SKY):
        merge(extra, mod["add"](ctx, rows, towers))
    if probe is not None:
        probe(rows, towers, extra)
    tables = rows.tables()
    tables.update(extra)
    return towers, tables


def sky_model(rows, key):
    """The SkyFloor model's Models index under the tower's model (the writer's decoded rows)."""
    models = rows.decoded()[SR.KEY_MODELS]
    col = {c: i for i, c in enumerate(SR.FIELDS[SR.KEY_MODELS])}
    tower = next(m for m, r in enumerate(models, 1) if r[col["name"]] == key and r[col["parent"]] == 0)
    return next(m for m, r in enumerate(models, 1) if r[col["name"]] == SKY["M_SKY"] and r[col["parent"]] == tower)


def fails(ctx, tables, words):
    return [m for ok, m in SKY["checks"](ctx, tables) if not ok and words in m]


def main():
    ctx = make_ctx()
    towers, tables = build(ctx)
    out = SKY["checks"](ctx, tables)
    bad = [m for ok, m in out if not ok]
    check(len(out) > 0 and not bad,
          "the sky floors' %d checks pass%s" % (len(out), "" if not bad else ": " + "; ".join(bad)))

    floors = {f["key"]: f for f in tables[SKY["KEY_FLOORS"]]}
    for t in towers:
        key = t["key"]
        z_m = ctx.z(SKY["LEVEL_M"][key])
        j = round((z_m - ST.LOBBY_TOP) / ST.FLOOR)
        z = ST.LOBBY_TOP + j * ST.FLOOR
        f = floors[key]
        check(f["z"] == z and f["top"] == z + SKY["STOREYS"] * ST.FLOOR,
              "%s: the floor at %g (the floor line nearest %.1f), the room to %g" % (key, f["z"], z_m, f["top"]))
        bands = tables[ST.CLEAR_BANDS][key]
        pod = z > t["top"]
        want = [] if pod else [dict(z0=z, z1=z + SKY["BAND_H"])]
        check(bands == want and f["kind"] == (SKY["KIND_POD"] if pod else SKY["KIND_ENVELOPE"]),
              "%s: %s, clear bands %s" % (key, f["kind"], bands))
        sky_row = tables[SKY["KEY_LIFTS"]][key][SKY["M_SKY"]]
        ground = tables[SKY["KEY_LIFTS"]][key][SKY["LY"].FLOOR_LOBBY]
        check(sky_row["z"] == z and sky_row["faceX"] == ground["faceX"] and sky_row["door1Y"] == ground["door1Y"],
              "%s: the sky landing at z %g over the ground's (faceX %.3f, door1Y %.3f)"
              % (key, z, sky_row["faceX"], sky_row["door1Y"]))
        a = tables[SKY["KEY_ANCHORS"]][key]
        check(a["key"] == SKY["BAR_KEY"] + key and len(a["seats"]) == f["stools"]
              and SKY["MIN_STOOLS"] <= f["stools"] <= SKY["BAR_STOOLS"] and len(a["lounge"]["seats"]) > 0
              and all(abs(s["z"] - (z + SKY["BAR_SEAT_Z"])) < SKY["TOL"] for s in a["seats"]),
              "%s: BarAnchors %s, %d stools at BAR_SEAT_Z, %s with %d seats"
              % (key, a["key"], len(a["seats"]), a["lounge"]["key"], len(a["lounge"]["seats"])))
        fl = SKY["Floor"](ctx, t)
        view = SKY["towers_in_view"](ctx, fl, towers)
        named = {n for row in f["names"] for text in row for n in text.split(SKY["NAME_JOIN"])}
        check({x[2] for x in view} <= named and len(view) == len(ST.CP["TOWERS"]) + len(towers),   # + Moonlight, - self
              "%s: %d towers in view, every one named on its %d plates" % (key, len(view), f["scopes"]))

    def outside(rows, towers_, extra):
        fl = SKY["Floor"](ctx, towers_[0])
        x = max(p[0] for p in fl.glass) + OUT
        rows.box(x, fl.centre[1], fl.z + PROBE, PROBE, PROBE, PROBE, finish=SKY["FIN_STONE"],
                 model=sky_model(rows, towers_[0]["key"]))

    _, t1 = build(ctx, outside)
    check(len(fails(ctx, t1, "outside the facade glass")) == 1, "a part outside NEEDLE's glass fails the fit check")

    def before_doors(rows, towers_, extra):
        fl = SKY["Floor"](ctx, towers_[1])
        lay = fl.lay
        p = fl.p(lay["uf"] + SKY["LF"].FRONT_CLEAR / 2, sum(lay["doors"][0]) / 2)
        rows.box(p[0], p[1], fl.z + PROBE, PROBE, PROBE, PROBE, finish=SKY["FIN_STONE"],
                 model=sky_model(rows, towers_[1]["key"]))

    _, t2 = build(ctx, before_doors)
    check(len(fails(ctx, t2, "clear in front of the doors")) == 1,
          "a part before GUST's sky doors fails the clear check")

    def in_post(rows, towers_, extra):
        fl = SKY["Floor"](ctx, towers_[2])
        sl = fl.pod["slot"]
        rows.box((sl["xPost0"] + sl["xPost1"]) / 2, sl["y1"] + PROBE, fl.z + PROBE, PROBE, 4 * PROBE, PROBE,
                 finish=SKY["FIN_STONE"], model=sky_model(rows, towers_[2]["key"]))

    _, t3 = build(ctx, in_post)
    check(len(fails(ctx, t3, "in a post")) == 1, "a pod part in an aperture post fails the pod check")

    _, again = build(ctx)
    check(again == tables, "the rows and tables are the same on a second run")

    failed = results.count(False)
    print("ALL PASS" if failed == 0 else "%d FAILED" % failed)
    return failed == 0


if __name__ == "__main__":
    sys.exit(0 if main() else 1)
