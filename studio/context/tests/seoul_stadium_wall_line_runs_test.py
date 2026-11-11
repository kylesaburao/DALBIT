#!/usr/bin/env python3
"""Offline test of the stadium walls' white show lines as show runs (seoul_stadium_wall_line_runs.py, brief 56 items
17, 23 and 63).

Run from the repo root: python3 studio/context/tests/seoul_stadium_wall_line_runs_test.py

On made-up line models in a row writer (no plan core): publish gives the runs present in the roles' contract order
(whatever order the models were written in), each strip's ShowDomain its run and ShowSample its row's place, each domain
a stadium path of its strips; add publishes only tower_roles() into WallLineDomains and Show, and {} with none (with the
face seam on it has none, and stadium_roles() holds the ring roles); line_checks passes on a complete role (its strips
with or without the structural lock's flag) and names the absent roles PENDING; it fails a role short of its runs, a
strip not Tower white, a strip not LIT, a sampleCount off its strips, a run whose Show model is another model and a part
outside a run carrying its ShowDomain; checks reads the Towers' table; loaded by runpy and merged through
seoul_towers.merge_module after a tower lines' Show, the ring runs follow the tower runs and their domains stay apart.
Ends `ALL PASS` (exit 0) or lists each FAIL (exit 1).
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


def emit(w: Any, role: str, n: int, finish: str = lines.WHITE, flags: str = lines.LIT) -> None:
    name = lines.line_model(role, n)
    model = w.model(name, stream=lines.STREAM)
    meta = w.meta(lines.run_id(role, n), lines.GROUP, lines.STRIP_COMPONENT, name)
    for k in range(STRIPS):
        w.box(k * 2.0, n * 10.0, 0.0, lines.LINE_W, lines.LINE_T, 4.0, finish=finish, meta=meta, flags=flags,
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
    locked = rows.RowWriter()
    for n in range(1, lines.count(lines.BAND) + 1):
        emit(locked, lines.BAND, n)
    locked.structural_all()
    check(failing(stadium_table(locked, (lines.BAND,)), (lines.BAND,)) == [],
          "a strip with the structural lock's flag on top of LIT passes")
    unlit = rows.RowWriter()
    for n in range(1, lines.count(lines.BAND) + 1):
        emit(unlit, lines.BAND, n, flags=rows.FLAG_STRUCTURAL)
    bad = failing(stadium_table(unlit, (lines.BAND,)), (lines.BAND,))
    check(len(bad) == 1 and "LIT" in bad[0], "a structural strip without LIT fails the strips' line")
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
    if len(line_runs.tower_roles()) == 0:
        check(out == {} and set(lines.TOWER_ROLES) <= set(line_runs.stadium_roles()),
              "the face seam on: add gives {} with the ring models present, the Stadium publishes the ring roles")
        return
    check(set(out) == {show_runs.WALL_DOMAINS_KEY, show_runs.SHOW_KEY}, "add gives WallLineDomains and Show")
    ids = [r[show_runs.SHOW_RUN] for r in out[show_runs.SHOW_KEY][show_runs.SHOW_RUNS_KEY]]
    check(ids == [i for role in lines.TOWER_ROLES for i in lines.run_ids(role)], "add publishes the ring roles only")
    got = line_runs.checks(None, section(w, out))
    check(all(ok for ok, _ in got) and not any(line_runs.PENDING in m for _, m in got),
          "checks pass on the Towers' table (%s)" % [m for ok, m in got if not ok])


def test_towers_hook() -> None:
    """The module as seoul_towers loads it (runpy, add called positionally on the section's writer), merged through
    seoul_towers.merge_module onto a section whose tower lines already gave a Show and ArchDomains."""
    import runpy

    import seoul_towers

    path = os.path.join(os.path.dirname(HERE), "seoul_stadium_wall_line_runs.py")
    mod = runpy.run_path(path, run_name="notmain")
    w = rows.RowWriter()
    tower_run = "house.Gust.outline.001"
    tower_model = w.model("GustLines")
    extra: dict[str, Any] = {}
    bands: dict[str, list[Any]] = {}
    before = {show_runs.DOMAINS_KEY: [show_runs.stadium_domain(tower_run, 1)], show_runs.SHOW_KEY: {
        show_runs.SHOW_VENUE: rows.VENUE_ID, show_runs.SHOW_RUNS_KEY: [{show_runs.SHOW_MODEL: tower_model,
                                                                       show_runs.SHOW_RUN: tower_run}]}}
    seoul_towers.merge_module(extra, bands, "seoul_towers_lines", before)
    for role in lines.TOWER_ROLES:
        for n in range(1, lines.count(role) + 1):
            emit(w, role, n)
    seoul_towers.merge_module(extra, bands, "seoul_stadium_wall_line_runs", mod["add"](None, w, []))
    runs = [r[show_runs.SHOW_RUN] for r in extra[show_runs.SHOW_KEY][show_runs.SHOW_RUNS_KEY]]
    rings = [i for role in line_runs.tower_roles() for i in lines.run_ids(role)]     # none with the face seam on
    check(runs == [tower_run] + rings and [d["id"] for d in extra[show_runs.DOMAINS_KEY]] == [tower_run]
          and [d["id"] for d in extra.get(show_runs.WALL_DOMAINS_KEY, [])] == rings,
          "merged by seoul_towers: the ring runs after the tower lines' in Show, their domains apart from ArchDomains")
    got = mod["checks"](None, dict(w.tables(), **extra))
    check(all(ok for ok, _ in got), "the runpy-loaded checks pass on the merged Towers table (%s)"
          % [m for ok, m in got if not ok])


def main() -> int:
    test_publish()
    test_faults()
    test_towers()
    test_towers_hook()
    failed = [m for ok, m in results if not ok]
    if failed:
        print("%d FAIL" % len(failed))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
