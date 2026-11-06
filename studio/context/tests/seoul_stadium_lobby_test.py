#!/usr/bin/env python3
"""Offline test of studio/context/seoul_stadium_lobby.py (the arrival lobby's walnut slat ceiling) and of
seoul_stadium_checks.kit_number, the Kit reader it uses, on the real plan core (seoul_plan.Ctx over the archive), the
real rows writer and the real Kit source.

It checks the reader on Kit's own text (the slat values in `local d = Kit.Detail` blocks resolve, Kit.LiftHall's
entries resolve through their `LH.` and `Kit.Detail.` references to the same numbers, and a table's entries stay
apart from another's of the same name) and on small made-up texts (a `d.` assignment and reference inside the block,
a top-level alias, nothing read outside an alias's block, a name assigned twice refused). Then it builds the whole
section through the facade, runs the module's checks, and checks what those don't: every part decor, shadowless and
in one of the two finishes, the backing's top COPLANAR_SET under the soffit, the band over the cove left open, every
part inside the lobby's width, the panel's hangers REVEAL clear. Last, on a writer with only the entrances and the
lobby, a part put under the LobbyCeiling light fails its check, and the lobby without the entrances' Arrival model
raises. Ends `ALL PASS` (exit 0), or lists each FAIL (exit 1).

Run from the repo root: python3 studio/context/tests/seoul_stadium_lobby_test.py
"""
from __future__ import annotations

import os
import sys
from typing import Any, Callable

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))

import seoul_plan  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium as st  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_entrances as ent  # noqa: E402
import seoul_stadium_lobby as lobby  # noqa: E402
from kit_source import kit_text  # noqa: E402

EPS = 1e-6
LIGHT_CHECK = "LobbyCeiling light"   # the words the light check's line carries (ent.LOBBY_LIGHT's kind)
DETAIL_SLATS = ("SLAT_W", "SLAT_T", "SLAT_PITCH", "PANELLING_D")   # Kit.Detail's slat values, in `d.` blocks
# Kit.LiftHall entries that are a plain reference to a Kit.Detail entry (Kit's own lines), and the chair's back, a
# Kit.Detail entry of the same name as the hall's backing
HALL_REFERENCES = (("SLAT_W", "SLAT_W"), ("SLAT_D", "SLAT_T"), ("SLAT_PITCH", "SLAT_PITCH"), ("REVEAL", "RECESS"))
SHARED_NAME = "BACK_T"
F_FINISH, F_FLAGS = "finish", "flags"   # seoul_rows FIELDS["Parts"] names
OTHER = "Other"          # a made-up Kit table in the texts below

# Made-up Kit texts. DETAIL_TEXT: a constructor entry, a `d.` block whose entries refer to it and to each other, and
# a top-level alias of another table; `d.C` after the block's end and `d.E` under a `local d` that is not Kit's are
# not Kit.Detail's.
DETAIL_TEXT = """Kit.Detail = {
\tA = 2, -- a constructor entry
}
do
\tlocal d = Kit.Detail
\td.B = d.A * 3 -- a block entry referring to the constructor's
\t-- a comment inside the block
\td.D = Kit.Detail.B / 4
end
d.C = 5
do
\tlocal d = other
\td.E = 7
end
Kit.Other = {}
local O = Kit.Other
O.X = d.B * O.Y
O.Y = Kit.Detail.D * 2
"""
TWICE_TEXT = DETAIL_TEXT + "do\n\tlocal d = Kit.Detail\n\td.A = 1\nend\n"

results: list[tuple[bool, str]] = []


def check(passed: bool, msg: str) -> None:
    results.append((bool(passed), msg))
    print("%s %s" % ("PASS" if passed else "FAIL", msg))


def _raises(fn: Callable[[], Any]) -> bool:
    try:
        fn()
    except ValueError:
        return True
    return False


def test_reader_kit() -> None:
    text = kit_text()
    values = {name: sc.kit_detail(name, text) for name in DETAIL_SLATS}
    check(all(v > 0 for v in values.values()) and values["SLAT_W"] < values["SLAT_PITCH"],
          "kit_detail reads Kit.Detail's slat values from its `d.` blocks: %s" % values)
    same = [(hall, detail) for hall, detail in HALL_REFERENCES
            if abs(sc.kit_number(lobby.LIFT_HALL, hall, text) - sc.kit_detail(detail, text)) < EPS]
    check(len(same) == len(HALL_REFERENCES), "Kit.LiftHall's references to Kit.Detail resolve to their targets "
          "(%d of %d)" % (len(same), len(HALL_REFERENCES)))
    hall, chair = sc.kit_number(lobby.LIFT_HALL, SHARED_NAME, text), sc.kit_detail(SHARED_NAME, text)
    check(hall < sc.kit_detail("PANELLING_D", text) and abs(hall - chair) > EPS,
          "Kit.LiftHall.%s (%.3f, from PANELLING_D) and Kit.Detail.%s (%.3f) stay apart" % (
              SHARED_NAME, hall, SHARED_NAME, chair))
    for name in ("COPLANAR_TOL", "COPLANAR_SET", "INLAY_STEP", "SHOE_H", "SHOE_D", "GLASS_T"):
        check(sc.kit_detail(name, text) > 0, "kit_detail still reads %s" % name)


def test_reader_texts() -> None:
    b, d = sc.kit_detail("B", DETAIL_TEXT), sc.kit_detail("D", DETAIL_TEXT)
    a = sc.kit_detail("A", DETAIL_TEXT)
    check(abs(b - 3 * a) < EPS and abs(d - b / 4) < EPS, "a `d.` block's entries and references resolve (B %g, D %g)"
          % (b, d))
    y = sc.kit_number(OTHER, "Y", DETAIL_TEXT)
    check(abs(y - 2 * d) < EPS, "a top-level alias's entry resolves (Other.Y %g)" % y)
    check(_raises(lambda: sc.kit_number(OTHER, "X", DETAIL_TEXT)), "a `d.` reference outside its block is refused")
    check(_raises(lambda: sc.kit_detail("C", DETAIL_TEXT)), "a `d.` assignment after its block's end is not read")
    check(_raises(lambda: sc.kit_detail("E", DETAIL_TEXT)), "a `local d` that is not Kit.Detail is not read")
    check(_raises(lambda: sc.kit_detail("A", TWICE_TEXT)), "a name assigned twice is refused")


def _lobby_rows(d: dict[str, list[Any]]) -> tuple[list[Any], list[Any]]:
    """The backing's and the slats' Parts rows."""
    source = rows.FIELDS[rows.KEY_META].index(lobby.F_SOURCE)
    meta = rows.FIELDS[rows.KEY_PARTS].index(lobby.F_META)
    ids = {i: row[source] for i, row in enumerate(d[rows.KEY_META], start=1)}
    parts = d[rows.KEY_PARTS]
    return ([p for p in parts if ids.get(p[meta]) == lobby.BACKING_ID],
            [p for p in parts if ids.get(p[meta]) == lobby.SLAT_ID])


def _gap(a: lobby.Rect, b: lobby.Rect) -> float:
    """The clear distance between two axis rects (0 when they touch or overlap)."""
    dt = max(a[0] - b[1], b[0] - a[1], 0.0)
    dr = max(a[2] - b[3], b[2] - a[3], 0.0)
    return max(dt, dr)


def test_section(ctx: Any) -> None:
    tables = st.section(ctx)
    built = {b[st.BUILT_MODULE]: b[st.BUILT_PARTS] for b in tables[st.BUILT_KEY]}
    print("the lobby ceiling: %d parts" % built.get(st.LOBBY, 0))
    for passed, msg in lobby.checks(ctx, tables):
        check(passed, msg)
    d = rows.reader(tables).decoded()
    backing, slats = _lobby_rows(d)
    finish, flags = rows.FIELDS[rows.KEY_PARTS].index(F_FINISH), rows.FIELDS[rows.KEY_PARTS].index(F_FLAGS)
    bad = [p for p in backing + slats
           if set(p[flags]) != set(lobby.DECOR) | {rows.FLAG_STRUCTURAL}
           or p[finish] != (lobby.BACKING if p in backing else lobby.WALNUT)]
    check(len(bad) == 0, "every lobby part decor, shadowless and locked (brief 46 item 20), the backing %s and the slats %s (%d not)" % (
        lobby.BACKING, lobby.WALNUT, len(bad)))
    s = lobby.slat_set(ctx)
    lv = lobby.levels(s)
    tops = {round(max(c[2] for c in rows.corners(p)), 6) for p in backing}
    check(tops == {round(ctx.z(dims.CONCOURSE_CLEAR - s.stand_off), 6)},
          "the backing's top COPLANAR_SET under the soffit (%s studs)" % sorted(tops))
    rects = [lobby.axis_box(ctx, rows.corners(p))[0] for p in backing]
    band = lobby.cove_band(s)
    over = [r for r in rects if r[2] < band[3] - EPS and band[2] < r[3] - EPS]
    check(len(over) == 0, "the backing leaves the band over the cove open (r %.3f to %.3f m; %d pieces in it)" % (
        band[2], band[3], len(over)))
    every = rects + [lobby.axis_box(ctx, rows.corners(p))[0] for p in slats]
    wide = [r for r in every if r[0] < -lobby.HALF_WIDTH - EPS or r[1] > lobby.HALF_WIDTH + EPS]
    check(len(wide) == 0, "every lobby part within the portal's width, %.2f m each side (%d not)" % (
        lobby.HALF_WIDTH, len(wide)))
    hangers = [lobby.axis_box(ctx, rows.corners(p))[0] for p in _panel_parts(d)
               if max(c[2] for c in rows.corners(p)) > ctx.z(lv.under)]
    near = min(_gap(h, r) for h in hangers for r in every)
    check(len(hangers) > 0 and near >= s.reveal - EPS, "the lobby panel's %d hangers at least REVEAL (%.3f m) clear "
          "of the ceiling (nearest %.3f m)" % (len(hangers), s.reveal, near))


def _panel_parts(d: dict[str, list[Any]]) -> list[Any]:
    source = rows.FIELDS[rows.KEY_META].index(lobby.F_SOURCE)
    meta = rows.FIELDS[rows.KEY_PARTS].index(lobby.F_META)
    panel = {i for i, row in enumerate(d[rows.KEY_META], start=1) if row[source] == ent.LOBBY_PANEL_ID}
    return [p for p in d[rows.KEY_PARTS] if p[meta] in panel]


def test_refusals(ctx: Any) -> None:
    openings = st.peer_openings(ctx, log=lambda _line: None)
    w = ctx.rows()
    ent.build(ctx, w, openings)
    lobby.build(ctx, w, openings)
    s = lobby.slat_set(ctx)
    o = ent.Out(ctx, w)
    o.models[lobby.ARRIVAL_KEY] = lobby.arrival_model(w)
    o.use(lobby.ARRIVAL_KEY, lobby.SLAT_ID)
    mid = (lobby.inner_edge(s) + lobby.cove_band(s)[2]) / 2
    o.box(dims.ARRIVAL[1], -s.width, s.width, mid - s.width, mid + s.width, ent.DOOR_HEAD_HOUSE,
          ent.DOOR_HEAD_HOUSE + s.depth, lobby.WALNUT, lobby.DECOR)
    light = [(ok, msg) for ok, msg in lobby.checks(ctx, w.tables()) if LIGHT_CHECK in msg]
    check(len(light) == 1 and not light[0][0], "a part under the LobbyCeiling light fails its check")
    check(_raises(lambda: lobby.build(ctx, ctx.rows(), openings)), "the lobby without the Arrival model raises")


def main() -> int:
    test_reader_kit()
    test_reader_texts()
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    test_section(ctx)
    test_refusals(ctx)
    failed = [m for ok, m in results if not ok]
    if len(failed) > 0:
        print("%d FAIL" % len(failed))
        for m in failed:
            print("FAIL %s" % m)
        return 1
    print("ALL PASS (%d checks)" % len(results))
    return 0


if __name__ == "__main__":
    sys.exit(main())
