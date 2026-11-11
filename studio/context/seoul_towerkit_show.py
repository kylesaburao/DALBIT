#!/usr/bin/env python3
"""The shared tower kit's show lines (brief 60 item 14; docs/detail-notes/60-towers/kit.md "Pieces" 17): the thin
cool-white lines on the eave corners and the tower chamfers, as show runs on seoul_towers_lines' Runs API (one run
per line: its own model, ArchDomains row and ShowDomain/ShowSample attributes). Finish ACCENT, ACCENT_LINE_W across,
ACCENT_LINE_T proud. The warm lines, the screens and the seals stay steady and are not show runs.

Units: plan studs; z is above the street.

API (body not implemented yet)
    Node = (point, normal): a plan point (x, y, z) and the unit outward normal of the surface there, as Runs.path
        takes them.
    show_line(sink, runs, role, polyline) -> str: one run of `role` along polyline (nodes bottom up or counter-
        clockwise, as Runs' sample order wants), through `runs` (a seoul_towers_lines.Runs for the tower); a polyline
        whose last point equals its first is a ring (Runs.ring), else a path (Runs.path). Returns the run id. The
        sink counts the run's parts under PIECE_SHOW. The roles are new entries in seoul_show_runs.TOWER_RUNS, added
        once for all three towers (kit.md question 8; the movement-data procedure applies).

The suite: python3 studio/context/tests/seoul_towerkit_show_test.py (with the body)
"""
from __future__ import annotations

import sys
from pathlib import Path
from typing import Any, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402

Node = Tuple[F.Point3, F.Point3]


def show_line(sink: SK.Sink, runs: Any, role: str, polyline: list[Node]) -> str:
    """One show run along polyline (module docstring). Not implemented yet."""
    raise NotImplementedError("seoul_towerkit_show.show_line: not implemented yet")
