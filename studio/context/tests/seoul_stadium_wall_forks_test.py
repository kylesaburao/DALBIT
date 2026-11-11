"""Offline test of the stadium wall's forks module (seoul_stadium_wall_forks.py and seoul_stadium_wall_forks_checks.py,
brief 56 items 10, 14, 17, 21, 26, 40, 41 and 68).

Run from the repo root: python3 studio/context/tests/seoul_stadium_wall_forks_test.py

On the real plan core it builds the forks through the module's build() as the Stadium section would: the models
(FAMILY's names, at most seoul_plan.CHUNK parts, the strips' six run models), every part stamped with a house Meta
id, the finishes and flags by component (oak, bronze, brass, Tower white; the strips decor without shadow), one
Kit.Light.GardenUplight facing up on each fork's bronze housing (so seoul_rows' builder tags it for the sky's
DayNight), each run's strips in foot to top order, a repeat build writing the same tables, and every line of
checks() passing on its own rows (the Roof's lines PENDING), then again with the roof edges' own rows
(seoul_roof_edges.emit) as the Roof section's: the shoes against the edge beams, the tops off the beams' light lines
and lit faces. face_cuts gives each tower, in the shell's seat order, its two tie plates' rects on its face, each a
before b along its facet and on the facet's line, as wide and tall as its plate and as high as a built TIE_SHOE row.
fork_clearances on made-up Roof rows (a mouth beam, a
tower edge, a rib) measures the distances it names. tower_lines on made-up Towers rows against a made-up top shoe
catches a fork row touching a tower's row (fails, the shoe listed), measures a clear one's gap (passes) and reads
PENDING before the Towers section has run. Ends `ALL PASS` (exit 0) or lists each FAIL (exit 1).
"""
from __future__ import annotations

import collections
import os
import sys
from typing import Any

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)

import seoul_plan  # noqa: E402
import seoul_roof as roof  # noqa: E402
import seoul_roof_dims as rdims  # noqa: E402
import seoul_roof_edges as redges  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium_wall_forks as forks  # noqa: E402
import seoul_stadium_wall_forks_checks as fork_checks  # noqa: E402
import seoul_stadium_wall_forks_tie as tie  # noqa: E402
import seoul_stadium_wall_forks_tie_checks as tie_checks  # noqa: E402

TOL = 1e-6
P = rows.FIELDS[rows.KEY_PARTS]
F_FINISH, F_FLAGS, F_MODEL, F_META = P.index("finish"), P.index("flags"), P.index("model"), P.index("meta")
F_CZ = P.index("cz")
M_NAME = rows.FIELDS[rows.KEY_MODELS].index("name")
META_SOURCE = rows.FIELDS[rows.KEY_META].index("sourceId")
META_COMPONENT = rows.FIELDS[rows.KEY_META].index("component")
L = rows.FIELDS[rows.KEY_LIGHTS]
L_PART, L_CLASS, L_FACE = L.index("part"), L.index("class"), L.index("face")
F = forks.FAMILY
OAK_PARTS = (F.BRANCH, F.FILL, F.TENON)
BRONZE_PARTS = (F.NODE_PLATE, F.PACKED_PLATE, F.SOCKET, F.SOCKET_CHEEK, F.KNUCKLE, F.BASE, F.UPLIGHT,
                F.TOP_SHOE, F.TIE, F.TIE_FILL, F.TIE_SHOE, F.TIE_SEAT)
RUNS = 6                 # two run families per mouth, three mouths
CLEAR_GAP = 7.0          # the made-up rib's gap over the made-up fork row
EDGE_GAP = 3.0           # the made-up tower edge's
SHOE_SIZE = 2.0          # the made-up top shoe's side (a cube at the origin)
TOWER_SIZE = 4.0         # the made-up Towers row's side
TOWER_MODEL = "TowerFake"

results: list[tuple[bool, str]] = []


def check(passed: bool, msg: str) -> None:
    results.append((bool(passed), msg))
    print("%s %s" % ("PASS" if passed else "FAIL", msg))


def test_build(ctx: Any) -> None:
    w = ctx.rows()
    out = forks.build(ctx, w, None)
    check(out == {}, "build returns no extra tables")
    dec = w.decoded()
    parts, models, metas = dec[rows.KEY_PARTS], dec[rows.KEY_MODELS], dec[rows.KEY_META]
    names = [m[M_NAME] for m in models]
    check(all(n.startswith(F.MODEL_PREFIX) for n in names), "every model's name starts with %s" % F.MODEL_PREFIX)
    per = collections.Counter(p[F_MODEL] for p in parts)
    check(max(per.values()) <= seoul_plan.CHUNK, "every model at most %d parts" % seoul_plan.CHUNK)
    lines = [n for n in names if n.startswith(F.LINE.split("%")[0])]
    check(len(lines) == RUNS, "%d strip models, one per future run (%s)" % (len(lines), lines))
    comp = [metas[p[F_META] - 1][META_COMPONENT] for p in parts]
    sources = {metas[p[F_META] - 1][META_SOURCE] for p in parts}
    stem = os.path.commonprefix([forks.FORK_ID, forks.NODE_ID, forks.SHOE_ID])
    check(all(s.startswith(stem) for s in sources), "every part stamped with a house fork id (%d ids)" % len(sources))
    oak = all(p[F_FINISH] == forks.OAK for p, c in zip(parts, comp) if c in OAK_PARTS)
    bronze = all(p[F_FINISH] == forks.BRONZE for p, c in zip(parts, comp) if c in BRONZE_PARTS)
    brass = all(p[F_FINISH] == forks.BRASS for p, c in zip(parts, comp) if c == F.BOLT)
    white = all(p[F_FINISH] == forks.WHITE and p[F_FLAGS] == forks.LIT for p, c in zip(parts, comp)
                if c == F.LINE_STRIP)
    check(oak and bronze and brass and white, "finishes by component: oak, bronze, brass, lit Tower white")
    lights = dec[rows.KEY_LIGHTS]
    ups = [i for i, c in enumerate(comp, start=1) if c == F.UPLIGHT]
    lit = sorted(lt[L_PART] for lt in lights if lt[L_CLASS] == forks.UPLIGHT_KIND and lt[L_FACE] == redges.UPLIGHT_FACE)
    check(lit == ups and len(ups) == 45, "one %s facing %s on each fork's housing (%d)" % (
        forks.UPLIGHT_KIND, redges.UPLIGHT_FACE, len(lit)))
    check(rdims.UPLIGHT_KIND == forks.UPLIGHT_KIND[len(rows.LIGHT_KIT):], "the uplight is the roof's kind")
    order_ok = True
    for name in lines:
        k = names.index(name) + 1
        zs = [(metas[p[F_META] - 1][META_SOURCE], p[F_CZ]) for p in parts if p[F_MODEL] == k]
        for (s0, z0), (s1, z1) in zip(zs, zs[1:]):
            if s0 == s1 and z1 < z0 - geom_h():
                order_ok = False
    check(order_ok, "each run's strips foot to top within a branch")
    again = ctx.rows()
    forks.build(ctx, again, None)
    check(again.tables() == w.tables(), "a repeat build writes the same tables")
    ctx.tables[forks.STADIUM] = w.tables()
    for ok, msg in forks.checks(ctx, ctx.tables[forks.STADIUM]):
        check(ok, "checks: " + msg)
    roof_rows = rows.RowWriter()
    redges.emit(roof_rows, roof.shell(ctx), rdims)
    ctx.tables[forks.ROOF] = roof_rows.tables()
    lines = forks.checks(ctx, ctx.tables[forks.STADIUM])
    check(not any(forks.PENDING in msg and fork_checks.TOWERS not in msg for _, msg in lines),
          "checks: the Roof's lines measured on the edges' rows (the Towers' rows aren't built here)")
    for ok, msg in lines:
        check(ok, "checks with the roof edges: " + msg)
    del ctx.tables[forks.ROOF]


def test_face_cuts(ctx: Any) -> None:
    cuts = forks.face_cuts(ctx)
    keys = [t.key for t in roof.inputs(ctx).towers]
    check(list(cuts) == keys and all(len(cuts[k]) == 2 for k in keys),
          "face_cuts: each tower in the shell's seat order gets its 2 plate rects (%s)" % (
              {k: len(v) for k, v in cuts.items()}))
    dec = fork_checks.Decoded(ctx.tables[forks.STADIUM])
    built = []
    for i in range(1, len(dec.parts) + 1):
        if dec.meta(i)[META_COMPONENT] == F.TIE_SHOE:
            zs = [p[2] for p in rows.corners(dec.parts[i - 1])]
            built.append((min(zs), max(zs)))
    shoes = {k: [s for t in forks.layout(ctx).ties for key, s in t.shoes if key == k] for k in keys}
    bad = []
    for k in keys:
        for (a, b, z0, z1), shoe in zip(cuts[k], shoes[k]):
            fa, fb = shoe.face.facet
            e = (fb[0] - fa[0], fb[1] - fa[1])
            el = (e[0] ** 2 + e[1] ** 2) ** 0.5
            on = max(abs((q[0] - fa[0]) * e[1] - (q[1] - fa[1]) * e[0]) / el for q in (a, b))
            along = ((b[0] - a[0]) * e[0] + (b[1] - a[1]) * e[1]) / el
            high = min(abs(z0 - lo) + abs(z1 - hi) for lo, hi in built) if built else float("inf")
            if not (along > 0 and on <= TOL and abs(along - shoe.plate.sx) <= TOL
                    and abs(z1 - z0 - shoe.plate.sy) <= TOL and high <= 2 * tie.FIT_TOL):
                bad.append((k, round(along, 4), round(on, 6), round(high, 4)))
    check(not bad, "face_cuts: each rect a before b along its facet and on the facet's line, its plate's width and "
          "height, at a built TIE_SHOE row's height (off: %s)" % bad)


def geom_h() -> float:
    import seoul_stadium_wall_forks_geom as geom

    return geom.H


class FakeCtx:
    def __init__(self, tables: dict[str, Any]):
        self.tables = tables


def test_clearances() -> None:
    st = rows.RowWriter()
    m = st.model(forks.structure_model("Fake", 1))
    meta = st.meta(forks.FORK_ID % 1, forks.GROUP, F.BRANCH, "x")
    st.box(0.0, 0.0, 0.0, 10.0, 2.0, 2.0, finish=forks.OAK, meta=meta, model=m)
    rf = rows.RowWriter()
    rm = rf.meta("house.roof.x.001", "roof", "x", "x")
    mouth = rf.model(redges.MODEL_MOUTH % ("A", "B"))
    rf.box(0.0, 0.0, 1.5, 10.0, 2.0, 1.0, finish=forks.OAK, meta=rm, model=mouth)         # touching: left out
    edge = rf.model(redges.MODEL_TOWER % "A")
    rf.box(0.0, 1.0 + EDGE_GAP + 1.0, 0.0, 10.0, 2.0, 2.0, finish=forks.OAK, meta=rm, model=edge)
    lattice = rf.model("Lattice01")
    rf.box(0.0, 0.0, 1.0 + CLEAR_GAP + 0.5, 10.0, 2.0, 1.0, finish=forks.OAK, meta=rm, model=lattice)
    got = fork_checks.fork_clearances(FakeCtx({forks.STADIUM: st.tables(), forks.ROOF: rf.tables()}))
    check(abs(got[forks.RIB_CLEAR] - CLEAR_GAP) < TOL and abs(got[forks.TOWER_EDGE_CLEAR] - EDGE_GAP) < TOL,
          "fork_clearances: the made-up rib %.3f and tower edge %.3f (want %g and %g; the mouth beam left out)" % (
              got[forks.RIB_CLEAR], got[forks.TOWER_EDGE_CLEAR], CLEAR_GAP, EDGE_GAP))


def tower_at(gap: float) -> Any:
    """Made-up Towers rows: one cube gap off the made-up shoe's +x face."""
    tw = rows.RowWriter()
    m = tw.model(TOWER_MODEL)
    meta = tw.meta("house.towers.x.001", "towers", "x", "x")
    x = SHOE_SIZE / 2 + gap + TOWER_SIZE / 2
    tw.box(x, 0.0, 0.0, TOWER_SIZE, TOWER_SIZE, TOWER_SIZE, finish=forks.OAK, meta=meta, model=m)
    return tw.tables()


def test_towers() -> None:
    """A fork row touching a Towers row (a shoe landed on a new tower face) fails and is listed; one clear passes."""
    st = rows.RowWriter()
    m = st.model(forks.structure_model("Fake", 1))
    meta = st.meta(forks.SHOE_ID % 1, forks.GROUP, F.TOP_SHOE, "x")
    st.box(0.0, 0.0, 0.0, SHOE_SIZE, SHOE_SIZE, SHOE_SIZE, finish=forks.BRONZE, meta=meta, model=m)
    dec = fork_checks.Decoded(st.tables())
    touching = FakeCtx({fork_checks.TOWERS: tower_at(0.0)})
    [(ok, msg)] = fork_checks.tower_lines(touching, dec, [1])
    gap = fork_checks.tower_gap(touching, dec, [1])
    check(not ok and gap is not None and [r[0] for r in gap.near] == [1] and gap.near[0][1] == TOWER_MODEL
          and forks.SHOE_ID % 1 in msg,
          "tower_lines: a top shoe touching a Towers row fails, the shoe and its Towers model listed (%s)" % msg)
    clear = forks.REACH / 2
    away = FakeCtx({fork_checks.TOWERS: tower_at(clear)})
    [(ok, msg)] = fork_checks.tower_lines(away, dec, [1])
    gap = fork_checks.tower_gap(away, dec, [1])
    check(ok and gap is not None and abs(gap.least - clear) < TOL and gap.near == [],
          "tower_lines: a Towers row %g clear passes, its gap measured (%s)" % (clear, msg))
    [(ok, msg)] = fork_checks.tower_lines(FakeCtx({}), dec, [1])
    check(ok and forks.PENDING in msg and fork_checks.tower_gap(FakeCtx({}), dec, [1]) is None,
          "tower_lines: PENDING before the Towers section has run (%s)" % msg)


def main() -> int:
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    test_build(ctx)
    test_face_cuts(ctx)
    test_clearances()
    test_towers()
    failed = [m for ok, m in results if not ok]
    if failed:
        print("%d FAIL" % len(failed))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
