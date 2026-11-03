"""Offline test of the Seoul 2100 stadium's section facade (seoul_stadium.py) and its cross-module checks
(seoul_stadium_checks.py), on the real plan core's ctx (seoul_plan.Ctx over the archive) and rows writer.

Run from the repo root: python3 studio/context/tests/seoul_stadium_test.py

It unit-tests seoul_stadium_checks.coplanar() on hand-made rows (an overlapping shared top plane is an offender; faces
touching but facing opposite ways, and a Kit.Detail.COPLANAR_SET stand-off, are fine) and solids() (boxes overlapping
by a quarter of their side, or one turned 30 degrees across another, are offenders; boxes touching face to face or
overlapping by half the tolerance, and a box above a wedge's slope inside its bounding box, are fine; a cylinder is
left out and counted), then checks peer_openings(),
builds section(ctx) with whichever section modules exist (the others print PENDING), runs checks(ctx, tables), prints
the parts per model and the totals, and ends `ALL PASS` (exit 0) or lists each FAIL (exit 1).
"""
from __future__ import annotations

import os
import sys
from typing import Any

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)

import seoul_plan  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_geom as geom  # noqa: E402

FINISH = rows.FINISH_PALETTE + "Concrete"  # any finish key; the check reads geometry only
UNIT = 4.0                                 # the hand-made boxes' size, studs
STAND_OFF = sc.kit_detail("COPLANAR_SET")  # the house's one offset that keeps two faces out of one plane
EXPECTED_DECK = 2                          # the lift's and the spiral's openings
DEEP = UNIT / 4                            # the offending boxes' overlap, studs: far past the tolerance
TURN = 30.0                                # the crossing box's yaw, degrees: off every axis of the other

results: list[tuple[bool, str]] = []


def check(passed: bool, msg: str) -> None:
    results.append((bool(passed), msg))
    print("%s %s" % ("PASS" if passed else "FAIL", msg))


def _box(cx: float, cy: float, cz: float, sx: float, sy: float, sz: float, yaw: float = 0.0) -> list[Any]:
    return [rows.SHAPE_BOX, cx, cy, cz, sx, sy, sz, yaw, 0.0, 0.0, FINISH, 1, "", 0]


def _offenders(parts: list[list[Any]]) -> list[tuple[int, int, float]]:
    return sc.coplanar(parts, rows.corners)["offenders"]


def test_coplanar() -> None:
    # two boxes whose tops share one plane and overlap by half
    shared = [_box(0, 0, 0, UNIT, UNIT, UNIT), _box(UNIT / 2, 0, 0, UNIT, UNIT, UNIT, yaw=90.0)]
    found = _offenders(shared)
    check(len(found) == 1 and found[0][:2] == (1, 2), "coplanar: two boxes sharing a top plane are an offender %s"
          % found)
    # one box on another: the lower's top and the upper's bottom touch, facing opposite ways
    stacked = [_box(0, 0, 0, UNIT, UNIT, UNIT), _box(0, 0, UNIT, UNIT, UNIT, UNIT)]
    check(len(_offenders(stacked)) == 0, "coplanar: faces touching back to back are fine")
    # a thin plate standing COPLANAR_SET proud of a slab's top
    plate = [_box(0, 0, 0, UNIT, UNIT, UNIT), _box(0, 0, UNIT / 2 + STAND_OFF - UNIT / 8, UNIT / 2, UNIT / 2,
                                                    UNIT / 4)]
    check(len(_offenders(plate)) == 0, "coplanar: a %.2f stand-off is fine" % STAND_OFF)
    flush = [_box(0, 0, 0, UNIT, UNIT, UNIT), _box(0, 0, UNIT / 2 - UNIT / 8, UNIT / 2, UNIT / 2, UNIT / 4)]
    check(len(_offenders(flush)) == 1, "coplanar: the same plate flush with the top is an offender")
    wedge = [rows.SHAPE_WEDGE, 0, 0, 0, UNIT, UNIT, UNIT, 0.0, 0.0, 0.0, FINISH, 1, "", 0]
    check(len(sc.faces(rows.corners(wedge))) == 5, "coplanar: a wedge has five faces")


def _solid_offenders(parts: list[list[Any]]) -> list[tuple[int, int, float]]:
    return sc.solids(parts, rows.corners)["offenders"]


def test_solids() -> None:
    tol = sc.PENETRATION_TOL
    deep = [_box(0, 0, 0, UNIT, UNIT, UNIT), _box(UNIT - DEEP, 0, 0, UNIT, UNIT, UNIT)]
    found = _solid_offenders(deep)
    check(len(found) == 1 and found[0][:2] == (1, 2) and abs(found[0][2] - DEEP) <= tol,
          "solids: two boxes overlapping by %g studs are an offender %s" % (DEEP, found))
    touching = [_box(0, 0, 0, UNIT, UNIT, UNIT), _box(UNIT, 0, 0, UNIT, UNIT, UNIT)]
    check(len(_solid_offenders(touching)) == 0, "solids: boxes touching face to face are fine")
    shallow = [_box(0, 0, 0, UNIT, UNIT, UNIT), _box(UNIT - tol / 2, 0, 0, UNIT, UNIT, UNIT)]
    check(len(_solid_offenders(shallow)) == 0, "solids: boxes overlapping by %g (under the tolerance) are fine"
          % (tol / 2))
    # the wedge's full-height face is at plan -y, its slope falling toward +y: a box high on the +y side sits inside
    # the wedge's bounding box and clear of its slope
    wedge = [rows.SHAPE_WEDGE, 0, 0, 0, UNIT, UNIT, UNIT, 0.0, 0.0, 0.0, FINISH, 1, "", 0]
    above = _box(0, UNIT / 4, UNIT / 4, UNIT / 4, UNIT / 4, UNIT / 4)
    check(len(_solid_offenders([wedge, above])) == 0, "solids: a box above a wedge's slope, inside its bounds, is fine")
    turned = [_box(0, 0, 0, UNIT, UNIT, UNIT), _box(UNIT / 2, 0, 0, UNIT, UNIT, UNIT, yaw=TURN)]
    check(len(_solid_offenders(turned)) == 1, "solids: a box turned %g degrees crossing another is an offender"
          % TURN)
    rod = [rows.SHAPE_CYL, 0, 0, 0, UNIT, UNIT, UNIT, 0.0, 0.0, 0.0, FINISH, 1, "", 0]
    counted = sc.solids(deep + [rod], rows.corners)
    check(counted["skipped"] == 1 and counted["checked"] == len(deep) and len(counted["offenders"]) == 1,
          "solids: a cylinder through two boxes is left out and counted")


def test_openings(ctx: Any) -> None:
    openings = seoul_stadium.peer_openings(ctx)
    for key, polys in sorted(openings.items()):
        ccw = all(geom._signed_area(p) > 0 for p in polys)
        check(len(polys) > 0 and ccw, "openings: %s has %d CCW polygons" % (key, len(polys)))
    check(len(openings[seoul_stadium.OPEN_RISERS]) == len(ctx.role(seoul_stadium.SHAFT_ROLE)),
          "openings: one riser per archive production shaft")
    check(len(openings[seoul_stadium.OPEN_WELLS]) == len(seoul_stadium.WELL_DEGS), "openings: three stair wells")
    check(len(openings[seoul_stadium.OPEN_DECK]) == EXPECTED_DECK, "openings: the deck's two openings")


def _print_counts(tables: dict[str, Any]) -> None:
    decoded = rows.reader(tables).decoded()
    models = decoded[rows.KEY_MODELS]
    model_col = rows.FIELDS[rows.KEY_PARTS].index("model")
    name_col = rows.FIELDS[rows.KEY_MODELS].index("name")
    counts: dict[int, int] = {}
    for row in decoded[rows.KEY_PARTS]:
        counts[row[model_col]] = counts.get(row[model_col], 0) + 1
    for index, n in sorted(counts.items()):
        print("  model %s: %d parts" % ("(section)" if index == 0 else models[index - 1][name_col], n))
    for b in tables[seoul_stadium.BUILT_KEY]:
        print("  module %s: %d parts" % (b[seoul_stadium.BUILT_MODULE], b[seoul_stadium.BUILT_PARTS]))
    print("  totals: %d models, %d parts, %d metas, %d omitted, %d entrances" % (
        len(models), len(decoded[rows.KEY_PARTS]), len(decoded[rows.KEY_META]),
        len(tables[seoul_stadium.OMITTED_KEY]), len(tables[seoul_stadium.ENTRANCES_KEY])))


def test_section(ctx: Any) -> None:
    tables = seoul_stadium.section(ctx)
    check(isinstance(tables, dict), "section returns a dict")
    seoul_plan.normalise(tables)  # raises on a value SeoulPlan.luau can't hold
    check(True, "section: every value normalises for SeoulPlan.luau")
    for key in (seoul_stadium.ENTRANCES_KEY, seoul_stadium.INTERFACES_KEY, seoul_stadium.OMITTED_KEY):
        check(key in tables, "section: has %s" % key)
    _print_counts(tables)
    for passed, msg in seoul_stadium.checks(ctx, tables):
        check(passed, msg)


def main() -> int:
    test_coplanar()
    test_solids()
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    test_openings(ctx)
    test_section(ctx)
    failed = [msg for passed, msg in results if not passed]
    if len(failed) > 0:
        print("%d FAIL" % len(failed))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
