#!/usr/bin/env python3
"""The kit towers in the Towers section (brief 60 "The order" 2; docs/detail-notes/60-towers/kit.md "Ownership"): which
of the three towers its own tower module builds from the shared tower kit, and the glue that runs one. A tower whose
module file exists (MODULES) is a kit tower: seoul_towers builds it through the module's add() and publishes its show
lines; its record, footprint, joint and raft follow from the module's spec(ctx). A tower whose module is absent keeps
the iteration 2 path (seoul_towers_loft's design loft), so the section builds on every branch while the modules land.
Pure Python 3 over the kit's form and spec; the tower modules are loaded by name when their file exists.

Units: plan studs; z is above the street. Outlines are counter-clockwise.

The tower module contract (each of MODULES' modules)
    spec(ctx) -> seoul_towerkit_spec.TowerSpec: its form placed in plan coordinates.
    add(ctx, rows, ids, parent_model, stream) -> AddOut: the tower's parts under parent_model (its Persistent tower
        model, seoul_towers.tower_records' owner) through the kit's Sink; AddOut carries `counts` ({piece: parts}) and
        its show lines by role (SHOW_LINES: the attribute holding each role's lines, each a polyline of
        seoul_towerkit_show.Node bottom up or counter-clockwise).
    RUN_COUNTS: {role: lines} for every role of seoul_towerkit_values.SHOW_ROLES: how many show lines add() returns
        of each, a module constant so the venue's exact run table needs no build (build() checks add's lines against
        it); a role Kit switches off (SHOW_ROLES_ON) draws no run.

API
    MODULES                     {tower key: module stem}
    module(key) -> module or None: the tower's module when its file exists (imported by stem)
    is_kit(key) -> bool         its module exists
    spec(ctx, key) -> TowerSpec or None
    grade_outline(spec) -> Outline: the form's one outline at seoul_towerkit_form.GRADE_Z (ValueError when it has
        another number)
    collar_outline(spec) -> Outline: the collar's outline at grade (form.meeting_outlines with MEETS_COLLAR), placed
    centre(spec) -> Point2: the grade outline's vertex mean (the centre each tower module builds its blocks about)
    rings(spec) -> [(z, [(x, y), ...])]: the form as an envelope the iteration 2 readers' envelope() takes: per run of
        heights over which the same blocks stand, their outline at its bottom and top (one block's own outline, else the
        convex hull of the blocks'), every ring brought to the most points any ring has by splitting its longest edges
        (each split on both rings of a run alike, so their points still pair up). A height two runs share holds two
        rings; envelope() answers the lower run there
    run_counts(key) -> {role: runs}: the module's RUN_COUNTS, checked to name every role of SHOW_ROLES once
    tower_runs(legacy) -> {tower key: {role: (topology, count)}}: legacy (seoul_show_runs.TOWER_RUNS' shape) for every
        tower without a module, and for a kit tower each kit role Kit switches on (SHOW_ROLES_ON) with its topology
        (KIT_TOPOLOGY) and run_counts' count
    show_lines(out) -> {role: [polyline]}: an AddOut's show lines by role (SHOW_LINES)
    build(ctx, rows, ids, record, ts) -> (tables, counts): the tower (ts its TowerSpec)'s add() under record["model"] (KIT_STREAM), its line
        counts checked against RUN_COUNTS (ValueError), then its show lines published through publish(); tables the
        runs' {ArchDomains, Show} for seoul_towers.merge_module ({} when no run was made), counts add's {piece: parts}
    publish(ctx, rows, ids, record, lines, outline) -> ShowRuns: every line through seoul_towerkit_show.show (its
        stable run order about outline, the grade outline; each role's KIT_TOPOLOGY, so a broken eave line is a ring
        with a gap) on one seoul_towerkit_show.ShowRuns for the tower, kept clear of the roof
        (seoul_towers_lines.roof_keepouts)

The suite: python3 studio/context/tests/seoul_towers_kit_test.py
"""
from __future__ import annotations

import importlib
import math
import sys
from pathlib import Path
from types import ModuleType
from typing import Any, Optional

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_show_runs as SRUN  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402

MODULES = {V.TOWER_NEEDLE: "seoul_tower_needle", V.TOWER_GUST: "seoul_tower_gust",
           V.TOWER_SKYGATE: "seoul_tower_skygate"}
ADD_FN = "add"                       # the tower module's build: add(ctx, rows, ids, parent_model, stream)
RUN_COUNTS = "RUN_COUNTS"            # the tower module's {role: runs}
COUNTS = "counts"                    # AddOut's {piece: parts}
SHOW_LINES = {V.SHOW_EAVE: "eave_lines", V.SHOW_CHAMFER: "chamfer_lines"}   # AddOut's lines, by role
KIT_TOPOLOGY = {V.SHOW_EAVE: SRUN.TOPOLOGY_RING, V.SHOW_CHAMFER: SRUN.TOPOLOGY_PATH}   # item 14's runs' shapes
KIT_STREAM = SR.STREAM_PERSISTENT    # the kit's chunk models under the Persistent tower model, as the shells were
SHOW_PREFIX = "%s_Show"              # the show step's sink prefix: the tower key
SOURCE_SUFFIX = ".py"

Ring = tuple[float, list[F.Point2]]


# ---------------------------------------------------------------------------------------------------- the registry
def module(key: str) -> Optional[ModuleType]:
    """The tower's module when its file exists, else None."""
    stem = MODULES[key]
    if not (HERE / (stem + SOURCE_SUFFIX)).exists():
        return None
    return importlib.import_module(stem)


def is_kit(key: str) -> bool:
    return (HERE / (MODULES[key] + SOURCE_SUFFIX)).exists()


def spec(ctx: Any, key: str) -> Optional[SP.TowerSpec]:
    mod = module(key)
    if mod is None:
        return None
    got = getattr(mod, SP.SPEC_FN)(ctx)
    if not isinstance(got, SP.TowerSpec) or got.key != key:
        raise ValueError("seoul_towers_kit: %s.%s gives %r, not %s's TowerSpec" % (MODULES[key], SP.SPEC_FN, got, key))
    return got


# ---------------------------------------------------------------------------------------------------- the form
def _one(outlines: list[F.Outline], what: str, key: str) -> F.Outline:
    if len(outlines) != 1:
        raise ValueError("seoul_towers_kit: %s has %d %s outlines at grade, not one" % (key, len(outlines), what))
    return tuple(outlines[0])


def grade_outline(ts: SP.TowerSpec) -> F.Outline:
    return _one(ts.form.outlines_at(F.GRADE_Z), "form", ts.key)


def collar_outline(ts: SP.TowerSpec) -> F.Outline:
    return _one(F.meeting_outlines(ts.form, F.MEETS_COLLAR), "collar", ts.key)


def centre(ts: SP.TowerSpec) -> F.Point2:
    pts = grade_outline(ts)
    return (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))


def _cross(o: F.Point2, a: F.Point2, b: F.Point2) -> float:
    return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])


def _hull(points: list[F.Point2]) -> list[F.Point2]:
    """The convex hull, counter-clockwise, without collinear points (monotone chain)."""
    pts = sorted(set(points))
    lower: list[F.Point2] = []
    upper: list[F.Point2] = []
    for p in pts:
        while len(lower) >= 2 and _cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and _cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def _runs(form: F.Form) -> list[tuple[float, float, list[int]]]:
    """(z0, z1, blocks) per run of heights over which the same blocks stand (a gap's run has none)."""
    zs = sorted({b.z0 for b in form.blocks} | {b.z1 for b in form.blocks})
    out = []
    for za, zb in zip(zs, zs[1:]):
        mid = (za + zb) / 2
        out.append((za, zb, [i for i, b in enumerate(form.blocks) if b.z0 <= mid < b.z1]))
    return out


def _pair(form: F.Form, za: float, zb: float, blocks: list[int]) -> tuple[list[F.Point2], list[F.Point2]]:
    """A run's bottom and top outlines: one block's own (its points pair up), else the hull of the blocks' (prisms)."""
    if len(blocks) == 1:
        b = form.blocks[blocks[0]]
        return list(b.outline_at(za)), list(b.outline_at(zb))
    lo = _hull([p for i in blocks for p in form.blocks[i].outline_at(za)])
    hi = _hull([p for i in blocks for p in form.blocks[i].outline_at(zb)])
    if len(lo) != len(hi):
        raise ValueError("seoul_towers_kit: the hull of blocks %r has %d points at %r and %d at %r"
                         % (blocks, len(lo), za, len(hi), zb))
    return lo, hi


def _split(lo: list[F.Point2], hi: list[F.Point2], n: int) -> tuple[list[F.Point2], list[F.Point2]]:
    """Both rings brought to n points by halving the bottom ring's longest edge, on both rings alike, until they have."""
    lo, hi = list(lo), list(hi)
    while len(lo) < n:
        k = max(range(len(lo)), key=lambda i: math.dist(lo[i], lo[(i + 1) % len(lo)]))
        for ring in (lo, hi):
            a, b = ring[k], ring[(k + 1) % len(ring)]
            ring.insert(k + 1, ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2))
    return lo, hi


def rings(ts: SP.TowerSpec) -> list[Ring]:
    pairs = [(za, zb) + _pair(ts.form, za, zb, blocks) for za, zb, blocks in _runs(ts.form) if blocks]
    n = max(len(lo) for _, _, lo, _ in pairs)
    out: list[Ring] = []
    for za, zb, lo, hi in pairs:
        lo, hi = _split(lo, hi, n)
        out += [(za, lo), (zb, hi)]
    return out


# ---------------------------------------------------------------------------------------------------- show runs
def run_counts(key: str) -> dict[str, int]:
    mod = module(key)
    if mod is None or not hasattr(mod, RUN_COUNTS):
        raise ValueError("seoul_towers_kit: %s has no %s {role: runs} (the kit's show roles %r)"
                         % (MODULES[key], RUN_COUNTS, V.SHOW_ROLES))
    counts = dict(getattr(mod, RUN_COUNTS))
    if sorted(counts) != sorted(V.SHOW_ROLES) or any(not isinstance(n, int) or n < 0 for n in counts.values()):
        raise ValueError("seoul_towers_kit: %s.%s is %r, not a count for each of %r"
                         % (MODULES[key], RUN_COUNTS, counts, V.SHOW_ROLES))
    return counts


def tower_runs(legacy: Any) -> dict[str, dict[str, tuple[str, int]]]:
    out: dict[str, dict[str, tuple[str, int]]] = {}
    for key, roles in legacy.items():
        if not is_kit(key):
            out[key] = dict(roles)
            continue
        counts = run_counts(key)
        out[key] = {role: (KIT_TOPOLOGY[role], counts[role]) for role in V.SHOW_ROLES if role in V.SHOW_ROLES_ON}
    return out


def show_lines(out: Any) -> dict[str, list[Any]]:
    missing = [attr for attr in SHOW_LINES.values() if not hasattr(out, attr)]
    if missing:
        raise ValueError("seoul_towers_kit: the AddOut %r has no %s (its show lines by role)" % (type(out), missing))
    return {role: list(getattr(out, attr)) for role, attr in SHOW_LINES.items()}


def publish(ctx: Any, rows: Any, ids: Any, record: dict[str, Any], lines: dict[str, list[Any]],
            outline: F.Outline) -> Any:
    import seoul_towerkit_show as SH   # lazily: it imports seoul_towers_lines, which imports seoul_towers
    import seoul_towers_lines as LN

    runs = SH.ShowRuns(rows, ids, record, LN.roof_keepouts(ctx, record["key"]))
    sink = SK.Sink(rows, ids, record["model"], SHOW_PREFIX % record["key"], KIT_STREAM)
    SH.show(sink, runs, lines, outline, KIT_TOPOLOGY)
    return runs


def build(ctx: Any, rows: Any, ids: Any, record: dict[str, Any],
          ts: SP.TowerSpec) -> tuple[dict[str, Any], dict[str, int]]:
    key = record["key"]
    mod = module(key)
    if mod is None:
        raise ValueError("seoul_towers_kit: %s has no module %s" % (key, MODULES[key]))
    out = getattr(mod, ADD_FN)(ctx, rows, ids, record["model"], KIT_STREAM)
    lines = show_lines(out)
    want = run_counts(key)
    got = {role: len(lines[role]) for role in V.SHOW_ROLES}
    if got != want:
        raise ValueError("seoul_towers_kit: %s's add gives %r show lines by role, its %s says %r"
                         % (key, got, RUN_COUNTS, want))
    runs = publish(ctx, rows, ids, record, lines, grade_outline(ts))
    tables: dict[str, Any] = {}
    if len(runs.show) > 0:
        tables = {SRUN.DOMAINS_KEY: runs.domains,
                  SRUN.SHOW_KEY: {SRUN.SHOW_VENUE: SR.VENUE_ID, SRUN.SHOW_RUNS_KEY: runs.show}}
    return tables, dict(getattr(out, COUNTS))
