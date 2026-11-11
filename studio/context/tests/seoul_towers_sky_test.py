#!/usr/bin/env python3
"""The towers' sky floors (studio/context/seoul_towers_sky.py and its checks, seoul_towers_sky_checks.py) on the plan
core's real ctx (seoul_plan.py's archive and Ctx), built after the frame and the lobbies as seoul_towers.section runs
them: every module check passes; each floor's level is the floor line nearest its answer's height, its clear band
(NEEDLE, GUST) or none (SKY GATE's pod); its Lifts row sits over the ground landing's; each floor is an empty shell
(brief 60's later answers: its SkyFloors row only its key, level, top and kind, no BarAnchors table, no Seat and no
furniture model); the checks catch a part outside the glass, a part before the lift doors and a part in an aperture
post; and the rows are the same on a second run.
Then on the design records (every tower switched to the design source, built with the crowns as the section runs
them), each floor of its kind (seoul_towers_sky_floor.kind): a kit tower's an envelope at its module's sky z with its
clear band (brief 60); off the kit, NEEDLE's in its crown's room, GUST's at the floor line nearest 850 m with its clear
band and SKY GATE's in the crown's pod at its level, its lobby in the crown's body; each floor's checks pass (a pod's:
the landing flush, the door's clear way and width, the walk through it); its SkyFloor Lifts row has answer 67's storey
and the lift wall lifts_row gives the ground landing (the Lobby row, computed: the design lobby isn't built here); a
Seat on the floor fails the empty shell's check, and where a tower's floor is a pod, a part in its door fails the
door's check (with no pod, a NOTE says so).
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
import seoul_towers_sky_floor as SF  # noqa: E402

# The suite exercises the archive build on every tower first, so it sets the loft's shared SOURCE to the archive's
# before any record is made; main() then sets it to the design's for the design floors.
TL.SOURCE.update(dict.fromkeys(TL.SOURCE, TL.ARCHIVE))

SKY = runpy.run_path(str(CONTEXT / "seoul_towers_sky.py"), run_name="notmain")
LOBBY = runpy.run_path(str(CONTEXT / "seoul_towers_lobby.py"), run_name="notmain")
CROWN = runpy.run_path(str(CONTEXT / "seoul_towers_crown.py"), run_name="notmain")
FRAME = SKY["FRAME"]
PROBE = 1.0          # a probe part's side
OUT = 50.0           # a probe this far outside the floor's outline
FLOOR_FIELDS = ("key", "z", "top", "kind")   # an empty shell's SkyFloors row
ANCHORS = "BarAnchors"                       # the table the furnished floors published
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


def build(ctx, probe=None, mods=(FRAME, LOBBY, SKY)):
    """The frame, the lobbies and the sky floors (mods) on one writer; probe(rows, towers, sky) adds parts before the
    tables are read."""
    rows = ctx.rows()
    towers = ST.tower_records(ctx, rows)
    extra = {}
    for mod in mods:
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
        check(set(f) == set(FLOOR_FIELDS), "%s: an empty shell's SkyFloors row %s" % (key, sorted(f)))
    check(ANCHORS not in tables, "no BarAnchors table: the sky floors hold no bar or lounge")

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

    TL.SOURCE.update(dict.fromkeys(TL.SOURCE, TL.DESIGN))
    design(ctx)

    failed = results.count(False)
    print("ALL PASS" if failed == 0 else "%d FAILED" % failed)
    return failed == 0


def design(ctx):
    """The design floors (the module docstring's second paragraph)."""
    mods = (FRAME, LOBBY, CROWN, SKY)
    towers, tables = build(ctx, mods=mods)
    out = SKY["checks"](ctx, tables)
    bad = [m for ok, m in out if not ok]
    built = [t for t in towers if SF.kind(t) in SKY["DESIGN_BUILT"]]
    check(len(out) > 0 and not bad and len(built) == len(towers),
          "design: the sky floors' %d checks pass on %s%s" % (len(out), [t["key"] for t in built],
                                                              "" if not bad else ": " + "; ".join(bad)))
    floors = {f["key"]: f for f in tables[SKY["KEY_FLOORS"]]}
    LF = SKY["LF"]
    for t in towers:
        key = t["key"]
        kind = SF.kind(t)
        f = floors[key]
        if kind == SKY["KIND_ROOM"]:
            room = CROWN["needle_room"](ctx, t)
            z, top, want = room["level"], room["z1"] + ST.ROOF_SLAB_T, []
        elif kind == SKY["KIND_POD"]:
            pod = CROWN["sky_gate_pod"](ctx, t)
            z, top, want = pod["level"], pod["z1"], []
        else:
            z = SF.kit_sky_z(ctx, t)
            if z is None:
                z = ST.LOBBY_TOP + round((ctx.z(SKY["DESIGN_LEVEL_M"][key]) - ST.LOBBY_TOP) / ST.FLOOR) * ST.FLOOR
            top = z + SKY["BAND_H"]
            want = [dict(z0=z, z1=top)]
        check(f["kind"] == kind and f["z"] == z and f["top"] == top and tables[ST.CLEAR_BANDS][key] == want,
              "design %s: %s floor at %g to %g, clear bands %s" % (key, kind, f["z"], f["top"], want))
        row = tables[SKY["KEY_LIFTS"]][key][SKY["M_SKY"]]
        lobby = LF.lifts_row(LF.lift_layout(ctx, t), t, 0.0, "")
        fields = ("faceX", "inward", "door1Y", "pitch", "depth", "panelD", "bayWidth")
        check(row["z"] == z and row["storey"] == LF.storey(z) and all(row[k] == lobby[k] for k in fields),
              "design %s: SkyFloor storey %d, the Lobby row's lift wall %s" % (key, row["storey"],
                                                                             {k: row[k] for k in fields}))
        check(set(f) == set(FLOOR_FIELDS), "design %s: an empty shell's SkyFloors row %s" % (key, sorted(f)))

    def a_seat(rows, towers_, extra):
        fl = SKY["Floor"](ctx, built[0])
        rows.box(fl.centre[0], fl.centre[1], fl.z + PROBE, SKY["SEAT_PITCH"], PROBE, PROBE,
                 finish=SKY["FIN_STONE"], flags=SR.FLAG_SEAT, model=sky_model(rows, built[0]["key"]))

    _, t4 = build(ctx, a_seat, mods)
    check(len(fails(ctx, t4, "an empty shell")) == 1, "design: a Seat on the floor fails the empty shell's check")

    gate = next((t for t in towers if SF.kind(t) == SKY["KIND_POD"]), None)
    if gate is None:
        print("NOTE design: no tower's sky floor is a pod (%s): the pod door's check has nothing to catch"
              % {t["key"]: SF.kind(t) for t in towers})
        return

    def in_door(rows, towers_, extra):
        fl = SKY["Floor"](ctx, gate)
        x0, y0, z0, x1, y1, _ = fl.passage()
        rows.box((x0 + x1) / 2, (y0 + y1) / 2, z0 + PROBE, PROBE, PROBE, PROBE, finish=SKY["FIN_STONE"],
                 model=sky_model(rows, gate["key"]))

    _, t5 = build(ctx, in_door, mods)
    check(len(fails(ctx, t5, "the door's clear way")) == 1,
          "design: a part in SKY GATE's pod door fails the door check")


if __name__ == "__main__":
    sys.exit(0 if main() else 1)
