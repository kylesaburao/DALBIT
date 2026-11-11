"""The stadium walls' white show lines as show runs (brief 56 items 17, 23, 31 and 49 to 63; w1's contract,
docs/detail-notes/56-stadium-walls/contract.md): finds each run's line model (seoul_stadium_wall_lines' naming
contract) in a section's writer, stamps every strip's show data and gives the runs' domains and Show rows. It writes
no part. Two sections publish through it:
- the Stadium's drum and arch lines (STADIUM_ROLES), from seoul_stadium_wall_fork_runs.build, after the forks' runs,
  into the Stadium table's ArchDomains and Show;
- the towers' base rings' lines (TOWER_ROLES), as a towers module (seoul_towers' module contract: add() and checks()),
  into the Towers table's WALL_DOMAINS_KEY (kept out of its ArchDomains, so they export after the forks') and Show,
  which seoul_towers merges with seoul_towers_lines' runs. SeoulTowers.luau marks every Show.Runs model a fixture run.
The suite: python3 studio/context/tests/seoul_stadium_wall_line_runs_test.py

Each run present (its model, line_model(role, n), in the writer):
- every part of its model: PartAttrs ShowDomain (its run id) and ShowSample, its row's place in the model (one strip
  a sample, the naming contract's order);
- a domain row (seoul_show_runs.stadium_domain, sampleCount its strips) and a Show.Runs row {Model, Run};
- in the roles' order (seoul_stadium_wall_lines.ROLES), each role's runs from 1.
A role with no run model yet prints one PENDING line; a role with some but not all its runs is published as far as it
goes, and checks() fails it.

API
    publish(w, roles) -> (domains, runs): the stamping above on writer w; runs the Show.Runs rows.
    stadium_roles() -> roles, tower_roles() -> roles: the roles each section publishes. The towers' collar band
        (TOWER_ROLES) is the Towers section's while the face seam (seoul_stadium_wall_forks_faces.FACES_FROM_KIT) is
        off (the iteration 2 rings build it) and the Stadium's once it is on (seoul_stadium_wall_joints builds it).
    add(ctx, rows, towers) -> dict: the towers module's hook: {WALL_DOMAINS_KEY: domains, Show: {Venue, Runs}} for
        tower_roles(), {} when none is built.
    line_checks(tables, roles, domains_key) -> [(passed, message)]: on a built section table: its Show.Runs of roles
        against seoul_show_runs.validate with those roles' STADIUM_RUNS (the roles with any run; the others one
        PENDING line); each run's Show model its line model; every strip of a run's model Tower white and LIT (the
        structural lock's flag allowed on top), carrying its run's ShowDomain and its place as ShowSample, sampleCount its strips, at most seoul_plan.CHUNK; no other
        part carrying a line run's ShowDomain.
    checks(ctx, tables) -> [(passed, message)]: the towers module's: line_checks on tower_roles() and
        WALL_DOMAINS_KEY ([] when it has none).
"""
from __future__ import annotations

import collections
from typing import Any, NamedTuple, Sequence

import seoul_rows as rows
import seoul_show_runs as show_runs
import seoul_stadium_wall_lines as lines

Check = tuple[bool, str]
Row = Sequence[Any]

MODULE = "seoul_stadium_wall_line_runs"
PREFIX = "wall line runs: "
PENDING = "PENDING"
SHOWN = 5                                  # offenders a message names at most

P = rows.FIELDS[rows.KEY_PARTS]
F_MODEL, F_FINISH, F_FLAGS = P.index("model"), P.index("finish"), P.index("flags")
M_NAME = rows.FIELDS[rows.KEY_MODELS].index("name")
A = rows.FIELDS[rows.KEY_PART_ATTRS]
A_PART, A_NAME, A_VALUE = A.index("part"), A.index("name"), A.index("value")
SHOW_ATTRS = (rows.ATTR_SHOW_DOMAIN, rows.ATTR_SHOW_SAMPLE)


class Run(NamedTuple):
    id: str
    role: str
    model: int                 # its line model's Models index in the section
    name: str                  # that model's name
    parts: list[int]           # its strips' Parts indices, in row order (sample order)


def _ordered(roles: Sequence[str]) -> list[str]:
    return [role for role in lines.ROLES if role in roles]


def _runs(dec: dict[str, list[Any]], roles: Sequence[str]) -> list[Run]:
    """The line models of roles the rows hold, as runs in id order (a run with no model is left out)."""
    index = {m[M_NAME]: k for k, m in enumerate(dec[rows.KEY_MODELS], start=1)}
    by_model: dict[int, list[int]] = collections.defaultdict(list)
    for i, p in enumerate(dec[rows.KEY_PARTS], start=1):
        by_model[p[F_MODEL]].append(i)
    out = []
    for role in _ordered(roles):
        for n in range(1, lines.count(role) + 1):
            name = lines.line_model(role, n)
            if name in index:
                out.append(Run(lines.run_id(role, n), role, index[name], name, by_model.get(index[name], [])))
    return out


def publish(w: Any, roles: Sequence[str]) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    """The module docstring's publish."""
    found = _runs(w.decoded(), roles)
    have = {run.role for run in found}
    waiting = [role for role in _ordered(roles) if role not in have]
    if waiting:
        print("%s %s: no line model yet for %s, so those lines are not published" % (PENDING, MODULE,
                                                                                    ", ".join(waiting)))
    domains, show = [], []
    for run in found:
        for sample, part in enumerate(run.parts, start=1):
            w.attr(part, rows.ATTR_SHOW_DOMAIN, run.id)
            w.attr(part, rows.ATTR_SHOW_SAMPLE, sample)
        domains.append(show_runs.stadium_domain(run.id, len(run.parts)))
        show.append({show_runs.SHOW_MODEL: run.model, show_runs.SHOW_RUN: run.id})
    return domains, show


def _kit_faces() -> bool:
    import seoul_stadium_wall_forks_faces as faces   # lazily: the seam reads the roof and the towers' kit

    return faces.FACES_FROM_KIT


def stadium_roles() -> tuple[str, ...]:
    return lines.STADIUM_ROLES + (lines.TOWER_ROLES if _kit_faces() else ())


def tower_roles() -> tuple[str, ...]:
    return () if _kit_faces() else lines.TOWER_ROLES


def add(ctx: Any, rows_w: Any, towers: Any) -> dict[str, Any]:
    """The module docstring's add."""
    roles = tower_roles()
    if len(roles) == 0:
        return {}
    domains, show = publish(rows_w, roles)
    if len(show) == 0:
        return {}
    return {show_runs.WALL_DOMAINS_KEY: domains,
            show_runs.SHOW_KEY: {show_runs.SHOW_VENUE: rows.VENUE_ID, show_runs.SHOW_RUNS_KEY: show}}


# --- the checks -------------------------------------------------------------------------------------------------------
def _named(items: Any) -> str:
    items = sorted(str(i) for i in items)
    more = " and %d more" % (len(items) - SHOWN) if len(items) > SHOWN else ""
    return "" if len(items) == 0 else ": " + ", ".join(items[:SHOWN]) + more


def _attrs(dec: dict[str, list[Any]]) -> dict[int, dict[str, Any]]:
    out: dict[int, dict[str, Any]] = collections.defaultdict(dict)
    for a in dec[rows.KEY_PART_ATTRS]:
        if a[A_NAME] in SHOW_ATTRS:
            out[a[A_PART]][a[A_NAME]] = a[A_VALUE]
    return out


def _lit(flags: str) -> bool:
    """Whether a strip's flags are lines.LIT's, with or without the structural lock's flag (the Stadium section's
    structural_all adds it to every part outside the stage's models)."""
    return set(flags) - {rows.FLAG_STRUCTURAL} == set(lines.LIT)


def _run_faults(run: Run, count: Any, dec: dict[str, list[Any]], attrs: dict[int, dict[str, Any]],
                cap: int) -> list[str]:
    """What is wrong with one run's strips (empty when nothing is)."""
    parts = dec[rows.KEY_PARTS]
    out = []
    if count != len(run.parts):
        out.append("sampleCount %s for %d strips" % (count, len(run.parts)))
    if len(run.parts) > cap:
        out.append("%d strips, past %d" % (len(run.parts), cap))
    if any(parts[i - 1][F_FINISH] != lines.WHITE or not _lit(parts[i - 1][F_FLAGS]) for i in run.parts):
        out.append("a strip not Tower white and LIT")
    if any(attrs.get(i, {}).get(rows.ATTR_SHOW_DOMAIN) != run.id for i in run.parts):
        out.append("strips without its ShowDomain")
    if [attrs.get(i, {}).get(rows.ATTR_SHOW_SAMPLE) for i in run.parts] != list(range(1, len(run.parts) + 1)):
        out.append("samples not 1..%d in row order" % len(run.parts))
    return out


def line_checks(tables: dict[str, Any], roles: Sequence[str], domains_key: str) -> list[Check]:
    """The module docstring's line_checks."""
    import seoul_plan  # CHUNK, the models' part cap; loaded here, as seoul_stadium_innerwall does

    show = tables.get(show_runs.SHOW_KEY)
    listed = show.get(show_runs.SHOW_RUNS_KEY, []) if isinstance(show, dict) else []
    mine = [r for r in listed if show_runs.stadium_role(r[show_runs.SHOW_RUN]) in roles]
    built = {show_runs.stadium_role(r[show_runs.SHOW_RUN]) for r in mine}
    waiting = [role for role in _ordered(roles) if role not in built]
    out: list[Check] = []
    if waiting:
        out.append((True, PREFIX + "%s no run yet for %s" % (PENDING, ", ".join(waiting))))
    if len(mine) == 0:
        return out
    domains = [d for d in tables.get(domains_key, []) if show_runs.stadium_role(d.get("id")) in roles]
    expected = show_runs.stadium_expected([role for role in roles if role in built])
    out += [(ok, PREFIX + msg) for ok, msg in show_runs.validate([r[show_runs.SHOW_RUN] for r in mine], domains,
                                                                 expected)]
    out.append((show.get(show_runs.SHOW_VENUE) == rows.VENUE_ID,
                PREFIX + "Show's venue is %s (%s)" % (rows.VENUE_ID, show.get(show_runs.SHOW_VENUE))))
    dec = rows.reader(tables).decoded()
    runs = {r.id: r for r in _runs(dec, roles)}
    wrong_model = [r[show_runs.SHOW_RUN] for r in mine if r[show_runs.SHOW_RUN] not in runs
                   or runs[r[show_runs.SHOW_RUN]].model != r[show_runs.SHOW_MODEL]]
    out.append((len(wrong_model) == 0, PREFIX + "each run's model is its line model (%d runs)%s"
                % (len(mine), _named(wrong_model))))
    attrs = _attrs(dec)
    counts = {d["id"]: d.get("sampleCount") for d in domains}
    faults = {rid: _run_faults(run, counts.get(rid), dec, attrs, seoul_plan.CHUNK) for rid, run in runs.items()}
    faults = {rid: f for rid, f in faults.items() if f}
    out.append((len(faults) == 0, PREFIX + "every strip Tower white and LIT, carrying its run's ShowDomain and its "
                "place as ShowSample, sampleCount its strips, at most %d a run (%d strips)%s"
                % (seoul_plan.CHUNK, sum(len(r.parts) for r in runs.values()),
                   _named("%s %s" % (rid, "; ".join(f)) for rid, f in faults.items()))))
    held = {i for r in runs.values() for i in r.parts}
    strays = sorted({a[rows.ATTR_SHOW_DOMAIN] for i, a in attrs.items()
                     if i not in held and a.get(rows.ATTR_SHOW_DOMAIN) in runs})
    out.append((len(strays) == 0, PREFIX + "no part outside its run's model carries a line run's ShowDomain%s"
                % _named(strays)))
    return out


def checks(ctx: Any, tables: dict[str, Any]) -> list[Check]:
    """The module docstring's checks."""
    roles = tower_roles()
    return line_checks(tables, roles, show_runs.WALL_DOMAINS_KEY) if len(roles) > 0 else []
