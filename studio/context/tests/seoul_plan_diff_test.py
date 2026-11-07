#!/usr/bin/env python3
"""Offline test of studio/context/seoul_plan_diff.py against real commits: it reproduces the replay and cross-check
tables of docs/reviews/2026-11-06-partial-rebuilds.md section 2. The numbers here are read from that report (the test's
independent oracle), so they stay literals; the two Production rows and one light count that differ from it say why.
Run from the repo root: python3 studio/context/tests/seoul_plan_diff_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
from __future__ import annotations

import os
import sys
from collections import Counter
from typing import NamedTuple

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_plan_diff  # noqa: E402
from seoul_plan_diff import LIMITS, PlanStore, SectionDiff, plan_diff, render  # noqa: E402
from seoul_rows import KEY_PART_ATTRS  # noqa: E402

failures: list[str] = []

RIG = ("d837fd3b", "e09cb73c")
SECOND = ("e09cb73c", "574a99ca")
BELOW_TURN = ("574a99ca", "dce17eed")
TODAY = ("dce17eed", "7ff37e83")  # the report's "dce17eed to b3-console"
PAIRS = (RIG, SECOND, BELOW_TURN, TODAY)

BELOW, PRODUCTION, ROOF, STADIUM, TOWERS = "Below", "Production", "Roof", "Stadium", "Towers"
FACADE = "Facade"


class Replay(NamedTuple):
    pair: tuple[str, str]
    section: str
    rows: tuple[int, int]  # removed, added
    same_geometry: tuple[int, int]  # flags only, other
    chunks: tuple[int, int]  # changed, of
    chunk_parts: int


# The report's replay table. Its two Production rows are corrected. The report gives rig 2,536 / 1,176, 271 / 249, 144
# of 319, 1,711 and second 290 / 305, 0 / 275, 30 of 319, 677: it compared PartAttrs by their encoded cells, so the 247
# LED strip parts' string ShowDomain counted as changed whenever its Strings index moved, though the text is the same.
# test_report_production_method shows that method gives exactly the report's figures. The cross-check column is
# unaffected, since those 247 rows are same geometry and are subtracted again.
REPLAY = (
    Replay(RIG, STADIUM, (2380, 2380), (2380, 0), (23, 61), 7283),
    Replay(RIG, PRODUCTION, (2289, 929), (271, 2), (143, 319), 1464),
    Replay(RIG, ROOF, (11788, 11788), (11788, 0), (53, 62), 40767),
    Replay(SECOND, STADIUM, (23, 34), (0, 0), (1, 61), 810),
    Replay(SECOND, PRODUCTION, (43, 58), (0, 28), (29, 319), 430),
    Replay(SECOND, TOWERS, (51, 89), (0, 8), (10, 82), 2486),
    Replay(SECOND, BELOW, (513, 468), (0, 435), (7, 152), 1273),
    Replay(SECOND, ROOF, (31552, 31162), (0, 1916), (56, 61), 48044),
    Replay(BELOW_TURN, BELOW, (16, 16), (0, 0), (1, 152), 413),
    Replay(TODAY, STADIUM, (10, 200), (0, 10), (10, 61), 910),
)

# The report's cross-check table: pair, section, offline, Studio's trial diff. Studio's lines also hold the light lines.
CROSS_CHECK = (
    (SECOND, STADIUM, (23, 34), (23, 34)),
    (SECOND, PRODUCTION, (15, 30), (15, 30)),
    (SECOND, TOWERS, (43, 81), (43, 81)),
    (SECOND, BELOW, (78, 33), (78, 33)),
    (BELOW_TURN, BELOW, (16, 16), (16, 16)),
    (RIG, STADIUM, (0, 0), (0, 0)),
    (RIG, ROOF, (0, 0), (0, 0)),
    (RIG, PRODUCTION, (2016, 656), (2112, 656)),
    (SECOND, ROOF, (29636, 29246), (29701, 29311)),
)

# The report's encoded-cell Production rows removed / added, which test_report_production_method derives.
REPORT_PRODUCTION = ((RIG, (2536, 1176)), (SECOND, (290, 305)))


def check(ok: bool, what: str) -> None:
    if not ok:
        failures.append(what)
        print("FAIL " + what)


def equal(got: object, want: object, what: str) -> None:
    check(got == want, "%s: got %r, want %r" % (what, got, want))


def changed(diffs: dict[tuple[str, str], seoul_plan_diff.PlanDiff], pair: tuple[str, str], section: str) -> SectionDiff:
    diff = diffs[pair].sections[section]
    assert diff is not None, "%s %s has no change" % (pair, section)
    return diff


def test_replay(diffs: dict[tuple[str, str], seoul_plan_diff.PlanDiff]) -> None:
    for row in REPLAY:
        got = changed(diffs, row.pair, row.section)
        what = "%s>%s %s" % (row.pair[0], row.pair[1], row.section)
        equal((got.rows_removed, got.rows_added), row.rows, what + " rows")
        equal((got.flags_only, got.same_geometry_other), row.same_geometry, what + " same geometry")
        equal((got.chunks_changed, got.chunks_total), row.chunks, what + " chunks")
        equal(got.chunk_parts, row.chunk_parts, what + " chunk parts")
    for pair in PAIRS:
        listed = {row.section for row in REPLAY if row.pair == pair}
        moved = {name for name, diff in diffs[pair].sections.items() if diff is not None}
        equal(moved, listed, "%s>%s sections with a change" % pair)


def test_cross_check(diffs: dict[tuple[str, str], seoul_plan_diff.PlanDiff]) -> None:
    for pair, section, offline, studio in CROSS_CHECK:
        got = changed(diffs, pair, section)
        what = "%s>%s %s" % (pair[0], pair[1], section)
        equal(got.not_same_geometry, offline, what + " not same geometry")
        lines = (offline[0] + got.light_lines_removed, offline[1] + got.light_lines_added)
        equal(lines, studio, what + " rows and light lines against Studio's trial diff")


def test_lights(diffs: dict[tuple[str, str], seoul_plan_diff.PlanDiff]) -> None:
    rig = changed(diffs, RIG, PRODUCTION)
    equal((rig.lights_removed, rig.lights_added), (96, 0), "the rig's Production lights")
    roof = changed(diffs, SECOND, ROOF)
    # 66 Lights rows' hosts changed; the report's 65 is the Snapshot light line, which carries only the host's position.
    # One GardenUplight host only tipped (pitch), staying in place, so its line didn't change.
    equal((roof.lights_removed, roof.lights_added), (66, 66), "the second delivery's Roof lights")
    equal((roof.light_lines_removed, roof.light_lines_added), (65, 65), "the second delivery's Roof light lines")


def test_report_production_method(store: PlanStore) -> None:
    """Adding each row's encoded PartAttrs cells to its identity gives the report's Production rows exactly."""
    def encoded(sha: str) -> Counter:
        cells: dict[int, list[tuple]] = {}
        for part, *rest in store.tables(sha, PRODUCTION)[KEY_PART_ATTRS]:
            cells.setdefault(part, []).append(tuple(rest))
        rows = store.section(sha, PRODUCTION).rows
        return Counter((row, tuple(cells.get(i, ()))) for i, row in enumerate(rows, 1))

    for pair, want in REPORT_PRODUCTION:
        old, new = encoded(pair[0]), encoded(pair[1])
        got = (sum((old - new).values()), sum((new - old).values()))
        equal(got, want, "%s>%s Production by encoded PartAttrs" % pair)


def test_report_lines(store: PlanStore, diffs: dict[tuple[str, str], seoul_plan_diff.PlanDiff]) -> None:
    for pair in PAIRS:
        lines = render(diffs[pair])
        equal(lines.count(LIMITS), 1, "%s>%s prints the limit once" % pair)
        for name, section in diffs[pair].sections.items():
            check(section is None or FACADE not in section.other_keys, "%s changed in %s" % (FACADE, name))
    equal(changed(diffs, SECOND, ROOF).other_keys, ("ModuleRows",), "the second delivery's Roof names its other key")
    one = plan_diff(store, *BELOW_TURN, BELOW)
    equal(list(one.sections), [BELOW], "--section keeps one section")
    rows = [line for line in render(one, True) if line.startswith("    ")]
    chunks = [line.strip() for line in render(one, False, True) if line.startswith("    chunk ")]
    section_diff = next(d for d in one.sections.values() if d is not None)
    equal(len(chunks), section_diff.chunks_changed, "--chunks lists each changed chunk")
    equal(Counter(line.split()[0] for line in rows), Counter({"-": 16, "+": 16}), "--rows lists the changed rows")


def main() -> None:
    store = PlanStore()
    diffs = {pair: plan_diff(store, *pair) for pair in PAIRS}
    test_replay(diffs)
    test_cross_check(diffs)
    test_lights(diffs)
    test_report_production_method(store)
    test_report_lines(store, diffs)
    if failures:
        print("%d FAILED" % len(failures))
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
