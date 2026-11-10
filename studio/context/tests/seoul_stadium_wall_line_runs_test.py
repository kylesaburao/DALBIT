#!/usr/bin/env python3
"""Offline test of the stadium walls' white show lines as show runs (seoul_stadium_wall_line_runs.py, brief 56 items
17, 23 and 63).

Run from the repo root: python3 studio/context/tests/seoul_stadium_wall_line_runs_test.py

On made-up line models in a row writer (no plan core): publish gives the runs present in the roles' contract order
(whatever order the models were written in), each strip's ShowDomain its run and ShowSample its row's place, each
domain a stadium path of its strips; add publishes only the ring roles, into WallLineDomains and Show, and {} with
none; line_checks passes on a complete role and names the absent roles PENDING; it fails a role short of its runs,
a strip not Tower white, a sampleCount off its strips, a run whose Show model is another model and a part outside a
run carrying its ShowDomain; checks reads the Towers' table. Ends `ALL PASS` (exit 0) or lists each FAIL (exit 1).
"""
from __future__ import annotations

import copy
import os
import sys
from typing import Any

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))

import seoul_rows as rows  # noqa: E402
import seoul_show_runs as show_runs  # noqa: E402
import seoul_stadium_wall_line_runs as line_runs  # noqa: E402
import seoul_stadium_wall_lines as lines  # noqa: E402

STRIPS = 3               # a made-up run's strips
A = rows.FIELDS[rows.KEY_PART_ATTRS]
A_PART, A_NAME, A_VALUE = A.index("part"), A.index("name"), A.index("value")

results: list[tuple[bool, str]] = []


def check(passed: bool, msg: str) -> None:
    results.append((bool(passed), msg))
    print("%s %s" % ("PASS" if passed else "FAIL", msg))


def emit(w: Any, role: str, n: int, finish: str = lines.WHITE) -> None:
    name = lines.line_model(role, n)
    model = w.model(name, stream=lines.STREAM)
    meta = w.meta(lines.run_id(role, n), lines.GROUP, lines.STRIP_COMPONENT, name)
    for k in range(STRIPS):
        w.box(k * 2.0, n * 10.0, 0.0, lines.LINE_W, lines.LINE_T, 4.0, finish=finish, meta=meta, flags=lines.LIT,
              model=model)


def attrs(w: Any) -> dict[int, dict[str, Any]]:
    out: dict[int, dict[str, Any]] = {}
    for a in w.decoded()[rows.KEY_PART_ATTRS]:
        out.setdefault(a[A_PART], {})[a[A_NAME]] = a[A_VALUE]
    return out


def section(w: Any, out: dict[str, Any]) -> dict[str, Any]:
    return dict(w.tables(), **out)


def stadium_table(w: Any, roles: tuple[str, ...]) -> dict[str, Any]:
    domains, show = line_runs.publish(w, roles)
    return section(w, {show_runs.DOMAINS_KEY: domains, show_runs.SHOW_KEY: {
        show_runs.SHOW_VENUE: rows.VENUE_ID, show_runs.SHOW_RUNS_KEY: show}})


def failing(tables: dict[str, Any], roles: tuple[str, ...]) -> list[str]:
    return [m for ok, m in line_runs.line_checks(tables, roles, show_runs.DOMAINS_KEY) if not ok]


def test_publish() -> None:
    w = rows.RowWriter()
    w.model("Other")
    for n in range(lines.count(lines.BAND), 0, -1):          # written backwards: published in id order
        emit(w, lines.BAND, n)
    emit(w, lines.ARCH_LINE, 1)
    domains, show = line_runs.publish(w, lines.STADIUM_ROLES)
    want = [lines.run_id(lines.BAND, n) for n in range(1, lines.count(lines.BAND) + 1)]
    want.append(lines.run_id(lines.ARCH_LINE, 1))
    check([r[show_runs.SHOW_RUN] for r in show] == want and [d["id"] for d in domains] == want,
          "the runs present in the roles' order, each role's from 1")
    check(all(d == show_runs.stadium_domain(d["id"], STRIPS) for d in domains), "each domain a path of its strips")
    names = [m[0] for m in w.decoded()[rows.KEY_MODELS]]
    check(all(names[r[show_runs.SHOW_MODEL] - 1] == lines.line_model(*show_runs.parse(r[show_runs.SHOW_RUN])[1:])
              for r in show), "each Show model its line model")
    marks = attrs(w)
    parts = w.decoded()[rows.KEY_PARTS]
    model_col = rows.FIELDS[rows.KEY_PARTS].index("model")
    ok = True
    for r in show:
        mine = [i for i, p in enumerate(parts, start=1) if p[model_col] == r[show_runs.SHOW_MODEL]]
        ok = ok and [marks[i][rows.ATTR_SHOW_SAMPLE] for i in mine] == list(range(1, STRIPS + 1))
        ok = ok and all(marks[i][rows.ATTR_SHOW_DOMAIN] == r[show_runs.SHOW_RUN] for i in mine)
    check(ok, "every strip carries its run and its row's place as its sample")
    tables = section(w, {show_runs.DOMAINS_KEY: domains, show_runs.SHOW_KEY: {
        show_runs.SHOW_VENUE: rows.VENUE_ID, show_runs.SHOW_RUNS_KEY: show}})
    got = line_runs.line_checks(tables, lines.STADIUM_ROLES, show_runs.DOMAINS_KEY)
    check(all(ok for ok, _ in got), "line_checks pass on complete roles (%s)" % [m for ok, m in got if not ok])
    pending = [m for _, m in got if line_runs.PENDING in m]
    absent = ", ".join((lines.BASE_GROOVE, lines.LOUVRE_EDGE, lines.RING_LINE, lines.INNER_PIER))
    check(len(pending) == 1 and pending[0].endswith(absent), "the absent roles named PENDING (%s)" % pending)


def test_faults() -> None:
    w = rows.RowWriter()
    for n in range(1, lines.count(lines.BAND) + 1):
        emit(w, lines.BAND, n)
    good = stadium_table(w, (lines.BAND,))
    check(failing(good, (lines.BAND,)) == [], "a complete band passes")
    short = rows.RowWriter()
    for n in range(1, lines.count(lines.BAND)):
        emit(short, lines.BAND, n)
    bad = failing(stadium_table(short, (lines.BAND,)), (lines.BAND,))
    check(len(bad) == 1 and "missing" in bad[0], "a role short of a run fails the agreed set only (%s)" % bad)
    grey = rows.RowWriter()
    emit(grey, lines.BAND, 1, finish=rows.FINISH_PALETTE + "Charcoal")
    for n in range(2, lines.count(lines.BAND) + 1):
        emit(grey, lines.BAND, n)
    bad = failing(stadium_table(grey, (lines.BAND,)), (lines.BAND,))
    check(len(bad) == 1 and "Tower white" in bad[0], "a strip not Tower white fails the strips' line")
    off = copy.deepcopy(good)
    off[show_runs.DOMAINS_KEY][0]["sampleCount"] = STRIPS + 1
    bad = failing(off, (lines.BAND,))
    check(len(bad) == 1 and "sampleCount" in bad[0], "a sampleCount off its strips fails the strips' line")
    moved = copy.deepcopy(good)
    runs = moved[show_runs.SHOW_KEY][show_runs.SHOW_RUNS_KEY]
    runs[0][show_runs.SHOW_MODEL] = runs[1][show_runs.SHOW_MODEL]
    bad = failing(moved, (lines.BAND,))
    check(len(bad) == 1 and "line model" in bad[0], "a run whose Show model is another fails the models' line")
    stray = rows.RowWriter()
    for n in range(1, lines.count(lines.BAND) + 1):
        emit(stray, lines.BAND, n)
    loose = stray.box(0, 0, 0, 1, 1, 1, finish=lines.WHITE, flags=lines.LIT, model=stray.model("Loose"))
    stray.attr(loose, rows.ATTR_SHOW_DOMAIN, lines.run_id(lines.BAND, 1))
    bad = failing(stadium_table(stray, (lines.BAND,)), (lines.BAND,))
    check(len(bad) == 1 and "outside" in bad[0], "a part outside a run with its ShowDomain fails the strays' line")


def test_towers() -> None:
    w = rows.RowWriter()
    check(line_runs.add(None, w, []) == {}, "add with no ring line model gives {}")
    for role in lines.TOWER_ROLES:
        for n in range(1, lines.count(role) + 1):
            emit(w, role, n)
    emit(w, lines.BAND, 1)
    out = line_runs.add(None, w, [])
    check(set(out) == {show_runs.WALL_DOMAINS_KEY, show_runs.SHOW_KEY}, "add gives WallLineDomains and Show")
    ids = [r[show_runs.SHOW_RUN] for r in out[show_runs.SHOW_KEY][show_runs.SHOW_RUNS_KEY]]
    check(ids == [i for role in lines.TOWER_ROLES for i in lines.run_ids(role)], "add publishes the ring roles only")
    got = line_runs.checks(None, section(w, out))
    check(all(ok for ok, _ in got) and not any(line_runs.PENDING in m for _, m in got),
          "checks pass on the Towers' table (%s)" % [m for ok, m in got if not ok])


def main() -> int:
    test_publish()
    test_faults()
    test_towers()
    failed = [m for ok, m in results if not ok]
    if failed:
        print("%d FAIL" % len(failed))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
