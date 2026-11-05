#!/usr/bin/env python3
"""The plan core's part compaction step (brief 43): every section's tables through seoul_rows_compact, once, after
the checks and clients and before the Luau writer, so the generators and their checks see the rows as built and the
written pages hold the compacted rows. Python 3, stdlib plus the modules it names.

Each section's Spec comes from its tables and module, never from its name:
- keep_components: the section module's COMPACT_KEEP (a tuple of Meta components never removed or joined; the plan
  core gathers it as ctx.compact_keep);
- ranges, no join crossing their edges, rewritten to the rows after: the Roof's ModuleRows {module: [first, last]}
  and the Stadium's built [{module, parts}] (module k owns the rows after the first k - 1 counts);
- extra_refs, protected and remapped: the Towers' ShowLines [{part, ...}];
- moving models (with Gates' models, which the pass reads itself): the Show table's Rig model and every Runs entry's
  Model (SeoulNames.Production.Show's shape, the Production's and the Towers').
Unused Meta rows stay (the Stadium's coverage check reads them).

API
    compact_sections(tables, keep, normalise, digits, log=print, finishes=None, environ=os.environ) -> {key: tables}
        tables the run's tables by section key (left unchanged); keep {key: its COMPACT_KEEP}; normalise and digits the
        writer's; logs one INFO line per section with parts (LOG_FORMAT) and nothing else. When environ names
        TSV_ENV, it also writes that path: TSV_HEADER's columns, one ROW_MODEL row per chunk model (its path by names)
        and one ROW_COMPONENT row per component the pass changed.
"""
from __future__ import annotations

import os
import sys
from typing import Any, Callable, Optional

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import seoul_rows as SR  # noqa: E402
import seoul_rows_compact as CORE  # noqa: E402
import seoul_rows_finish as FINISH  # noqa: E402
import seoul_roof as ROOF  # noqa: E402
import seoul_stadium as STADIUM  # noqa: E402
import seoul_towers as TOWERS  # noqa: E402
import seoul_towers_frame_values as FRAME  # noqa: E402

TSV_ENV = "SEOUL_COMPACT_TSV"     # the path of the per-model and per-component TSV, written only when set
SHOW_KEY, SHOW_RUNS = TOWERS.SHOW, TOWERS.SHOW_RUNS
SHOW_RIG = "Rig"                  # mirrors SeoulNames.Production.Show.Rig: the rig's Models index
RUN_MODEL = "Model"               # mirrors SeoulNames.Production.Show's run Model: a run's Models index
LINE_PART = "part"                # a ShowLines row's Parts index (seoul_towers_frame_writer's line rows)
MODULE_ROWS = ROOF.MODULE_ROWS
BUILT_KEY, BUILT_PARTS = STADIUM.BUILT_KEY, STADIUM.BUILT_PARTS
LINES_KEY = FRAME.LINES_KEY
MODEL_NAME = SR.COLUMNS[SR.KEY_MODELS].index("name")
PATH_SEP = "/"
TSV_SEP = "\t"
TSV_HEADER = ("section", "kind", "name", "before", "after", "joined", "hidden", "duplicates")
ROW_MODEL, ROW_COMPONENT = "model", "component"
NO_COMPONENT = "-"                # a row with no Meta
LOG_FORMAT = ("INFO compact %s: parts %d -> %d (joined %d, hidden %d, duplicates %d); flags/model-only duplicate "
              "pairs left %d; protected %s")
PROTECT_FORMAT = "%s %d"


def _ranges(t: dict) -> tuple:
    """The section's row ranges: ModuleRows' entries in key order, then built's cumulative counts."""
    out = [tuple(v) for v in t.get(MODULE_ROWS, {}).values()]
    first = 1
    for entry in t.get(BUILT_KEY, []):
        out.append((first, first + entry[BUILT_PARTS] - 1))
        first += entry[BUILT_PARTS]
    return tuple(out)


def _moving(t: dict) -> tuple:
    show = t.get(SHOW_KEY)
    if not isinstance(show, dict):
        return ()
    out = [show[SHOW_RIG]] if SHOW_RIG in show else []
    return tuple(out + [run[RUN_MODEL] for run in show.get(SHOW_RUNS, [])])


def spec(t: dict, keep: tuple, normalise: Callable, digits: int, opaque: Callable[[str], bool]) -> CORE.Spec:
    """A section's Spec (the module's docstring)."""
    return CORE.Spec(normalise=normalise, digits=digits, opaque=opaque, keep_components=frozenset(keep),
                     ranges=_ranges(t), extra_refs=tuple(line[LINE_PART] for line in t.get(LINES_KEY, [])),
                     moving=_moving(t))


def _rewrite(t: dict, result: CORE.Result) -> dict:
    """result's tables with the range and ShowLines keys rewritten to the rows after."""
    out = result.tables
    ranges = list(result.ranges)
    if MODULE_ROWS in t:
        out[MODULE_ROWS] = {name: list(ranges.pop(0)) for name in t[MODULE_ROWS]}
    if BUILT_KEY in t:
        out[BUILT_KEY] = [dict(entry, **{BUILT_PARTS: last - first + 1})
                          for entry, (first, last) in zip(t[BUILT_KEY], ranges)]
    if LINES_KEY in t:
        out[LINES_KEY] = [dict(line, **{LINE_PART: result.new_index[line[LINE_PART]]}) for line in t[LINES_KEY]]
    return out


def _model_paths(key: str, t: dict) -> dict:
    strings, models = t.get(SR.KEY_STRINGS, []), t.get(SR.KEY_MODELS, [])
    paths = {0: key}

    def path(i: int) -> str:
        if i not in paths:
            row = models[i - 1]
            paths[i] = path(int(row[CORE.MODEL_PARENT])) + PATH_SEP + strings[int(row[MODEL_NAME]) - 1]
        return paths[i]

    for i in range(1, len(models) + 1):
        path(i)
    return paths


def _tsv_rows(key: str, t: dict, stats: CORE.Stats) -> list:
    paths = _model_paths(key, t)
    out = [(key, ROW_MODEL, paths[m], b, a, "", "", "") for m, (b, a) in sorted(stats.models.items())]
    for comp, (j, h, d) in sorted(stats.components.items()):
        out.append((key, ROW_COMPONENT, comp if comp != "" else NO_COMPONENT, "", "", j, h, d))
    return out


def _line(key: str, stats: CORE.Stats) -> str:
    protected = ", ".join(PROTECT_FORMAT % (r, stats.protected.get(r, 0)) for r in CORE.PROTECT_REASONS)
    return LOG_FORMAT % (key, stats.before, stats.after, stats.joined, stats.hidden, stats.duplicates,
                         stats.near_duplicates, protected)


def compact_sections(tables: dict, keep: dict, normalise: Callable, digits: int, log: Callable[[str], Any] = print,
                     finishes: Optional[FINISH.Finishes] = None, environ: Any = os.environ) -> dict:
    """Every section's tables compacted (the module's docstring)."""
    finishes = FINISH.Finishes() if finishes is None else finishes
    out, tsv = {}, []
    for key, t in tables.items():
        if len(t.get(SR.KEY_PARTS, [])) == 0:
            out[key] = t
            continue
        result = CORE.compact(t, spec(t, keep.get(key, ()), normalise, digits, finishes.opaque))
        out[key] = _rewrite(t, result)
        log(_line(key, result.stats))
        tsv += _tsv_rows(key, t, result.stats)
    path = environ.get(TSV_ENV)
    if path is not None and path != "":
        with open(path, "w", encoding="utf-8") as fh:
            fh.write(TSV_SEP.join(TSV_HEADER) + "\n")
            for row in tsv:
                fh.write(TSV_SEP.join(str(v) for v in row) + "\n")
    return out
