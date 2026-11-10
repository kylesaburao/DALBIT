#!/usr/bin/env python3
"""Offline test of the stadium walls' white show lines' naming contract (seoul_stadium_wall_lines.py, brief 56 items
49 to 63).

Run from the repo root: python3 studio/context/tests/seoul_stadium_wall_lines_test.py

The roles are seoul_show_runs' table in its order and split into the drum's, the arch's and the towers'; every run id
is in seoul_show_runs' stadium form and parses back to its role and number; the model names are unique and none is a
fork line model; out-of-range runs and unknown roles raise. The grouping holds the run table's counts: the drum
sectors are the rig's (seoul_production's count and arrival), a boundary bearing falls in the sector clockwise of it,
every pier bearing falls in a sector, each sector holds an equal share, sector_span's ends land in their own sector;
the tower rings number the galleries. The strips read the forks' sources: Tower white and LIT, LINE_W and LINE_T the
forks' STRIP_W and STRIP_T, the broad roles BAND_H across. Ends `ALL PASS` (exit 0) or lists each FAIL (exit 1).
"""
from __future__ import annotations

import collections
import os
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)

import seoul_show_runs as show_runs  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_wall_dims as wd  # noqa: E402
import seoul_stadium_wall_forks as forks  # noqa: E402
import seoul_stadium_wall_lines as lines  # noqa: E402

failures: list[str] = []


def check(ok: bool, what: str) -> None:
    if not ok:
        failures.append(what)
        print("FAIL " + what)


def raises(fn, *args) -> bool:
    try:
        fn(*args)
    except ValueError:
        return True
    return False


# --- the roles --------------------------------------------------------------------------------------------------------
check(lines.ROLES == tuple(show_runs.WALL_LINE_RUNS), "ROLES is seoul_show_runs.WALL_LINE_RUNS' order")
check(sorted(lines.STADIUM_ROLES + lines.TOWER_ROLES) == sorted(lines.ROLES),
      "every role is the Stadium's or the Towers', once")
check(set(lines.BROAD_ROLES) <= set(lines.ROLES), "the broad roles are roles")
check(show_runs.FORK_ROLE not in lines.ROLES, "no line role is the forks'")

# --- the runs ---------------------------------------------------------------------------------------------------------
ids = [i for role in lines.ROLES for i in lines.run_ids(role)]
check(len(ids) == len(set(ids)), "run ids unique (%d)" % len(ids))
check(all(show_runs.parse(lines.run_id(role, n)) == (show_runs.STADIUM_GROUP, role, n)
          for role in lines.ROLES for n in range(1, lines.count(role) + 1)),
      "every run id parses as the stadium's group, its role and number")
check(lines.run_id(lines.BAND, 1) == "house.stadium.band.001", "the band's first id is house.stadium.band.001")
names = [lines.line_model(role, n) for role in lines.ROLES for n in range(1, lines.count(role) + 1)]
check(len(names) == len(set(names)), "line model names unique (%d)" % len(names))
check(lines.line_model(lines.RING_BAND, 2) == "WallLineTowerRingBand02", "a ring band's model name")
check(not any(n.startswith(forks.FAMILY.MODEL_PREFIX) for n in names), "no line model reads as a fork model")
check(all(raises(fn, lines.BAND, n) for fn in (lines.run_id, lines.line_model)
          for n in (0, lines.count(lines.BAND) + 1)), "a run outside 1..count raises")
check(all(raises(fn, *a) for fn, a in ((lines.count, ("fork_line",)), (lines.run_id, ("nope", 1)),
                                       (lines.breadth, ("nope",)), (lines.ring_number, ("GalleryZ",)),
                                       (lines.sector_span, (0,)))), "unknown roles, galleries and sectors raise")

# --- the grouping -----------------------------------------------------------------------------------------------------
prod = runpy.run_path(os.path.join(CONTEXT, "seoul_production.py"), run_name="notmain")
check(lines.SECTOR_COUNT == prod["SECTOR_COUNT"] and lines.SECTOR_START == prod["ARRIVAL_AZIMUTH"],
      "the drum sectors are the rig's (%d from %s)" % (lines.SECTOR_COUNT, lines.SECTOR_START))
check(all(lines.count(r) == lines.SECTOR_COUNT for r in lines.DRUM_ROLES), "a drum role has a run per sector")
check(all(lines.count(r) == len(dims.GALLERIES) for r in lines.TOWER_ROLES), "a ring role has a run per tower")
check(all(lines.count(r) == 1 for r in lines.ARCH_ROLES), "the arch has one run")
check(lines.sector_of(lines.SECTOR_START) == 1, "the arrival's bearing is sector 1's")
check(lines.sector_of(lines.SECTOR_START - lines.SECTOR_DEG) == 2, "a boundary falls in the sector clockwise of it")
check(lines.sector_of(lines.SECTOR_START + 1e-9) == 1 and lines.sector_of(lines.SECTOR_START - 1e-9) == 1,
      "a bearing within ANGLE_TOL of a boundary lies on it")
check(lines.sector_of(lines.SECTOR_START + 1) == lines.SECTOR_COUNT, "just counter-clockwise of the arrival is last")
per = collections.Counter(lines.sector_of(b) for b in wd.pier_bearings())
check(sorted(per) == list(range(1, lines.SECTOR_COUNT + 1)) and len(set(per.values())) == 1,
      "the pier bearings fill the sectors equally (%s)" % dict(sorted(per.items())))
spans = [lines.sector_span(n) for n in range(1, lines.SECTOR_COUNT + 1)]
check(all(lines.sector_of(ccw) == n for n, (ccw, _) in enumerate(spans, start=1)),
      "a sector's counter-clockwise end is its own")
check(all(lines.sector_of(cw) == n % lines.SECTOR_COUNT + 1 for n, (_, cw) in enumerate(spans, start=1)),
      "a sector's clockwise end is the next sector's")
check(all(any(abs((deg - ccw + 180) % 360 - 180) < lines.ANGLE_TOL for ccw, _ in spans)
          for _, deg, _ in dims.GALLERIES), "every joint's bearing is a sector's end")
check([lines.ring_number(k) for k, _, _ in dims.GALLERIES] == list(range(1, len(dims.GALLERIES) + 1)),
      "the rings number the galleries in order")

# --- the strips -------------------------------------------------------------------------------------------------------
check((lines.WHITE, lines.LIT) == (forks.WHITE, forks.LIT), "the strips are the forks' Tower white, LIT")
check((lines.LINE_W, lines.LINE_T) == (forks.STRIP_W, forks.STRIP_T), "LINE_W and LINE_T are the forks' strip's")
check(lines.GROUP == forks.GROUP, "the strips' group is the forks'")
check(all(lines.breadth(r) == (lines.BAND_H if r in lines.BROAD_ROLES else lines.LINE_W) for r in lines.ROLES)
      and lines.BAND_H > lines.LINE_W, "a broad role is BAND_H across, the rest LINE_W")

if failures:
    print("%d FAIL" % len(failures))
    sys.exit(1)
print("ALL PASS")
