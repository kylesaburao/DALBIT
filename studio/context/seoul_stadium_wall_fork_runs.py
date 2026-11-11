"""The stadium wall's show runs (brief 56 items 10, 17, 23, 31 and 63; w1's contract,
docs/detail-notes/56-stadium-walls/contract.md): a Stadium section module (seoul_stadium's module contract) that
publishes the forks' white strips (seoul_stadium_wall_forks' line models) as Hanmadang show runs, in the towers' run
pattern (seoul_towers_lines), then the wall's drum and arch lines and, with the face seam on, the towers' collar bands
(seoul_stadium_wall_line_runs.publish on its stadium_roles()), after the forks' in ArchDomains and Show.Runs. It runs last of the Stadium's
modules, after every line's emitter, on the same writer, and writes no part.
The suite: python3 studio/context/tests/seoul_stadium_wall_fork_runs_test.py

Each run (seoul_show_runs' stadium form):
- its id house.stadium.fork_line.NNN (seoul_show_runs.STADIUM_RUN_ID with FORK_ROLE), NNN from 001 in the forks'
  mouth order (seoul_roof_edges.plan's mouths, the forks layout's beams), per mouth FAMILIES' order: the through
  branches rising counter-clockwise (FAMILY.CCW), then the stopped ones (FAMILY.CW);
- its model the forks' line model (line_model(key, family)), listed in the section's Show.Runs as {Model, Run}, with
  Show = {Venue: seoul_rows.VENUE_ID, Runs}. SeoulStadium.luau marks each run model through SeoulShow.markRuns
  (VenueNames.Tag.Fixture, Attr.Run and Attr.Venue), so StadiumStrips drives its parts;
- one ArchDomains row {id, group STADIUM_GROUP, topology path, sampleCount, origin, direction, radius STADIUM_RADIUS}
  (seoul_show_runs' values), which seoul_production_client exports to SeoulShowPlan.Production.ArchDomains after the
  rig's rows (seoul_show_runs.client_domains), so SeoulRoom gives each run an LED wall;
- every strip part PartAttrs ShowDomain (the run id) and ShowSample, 1-based along the run in the model's row order:
  the forks write a family's strips in bearing order from the beam's first end face, each branch foot to top, outer
  face first. A strip that mirrors the one before it across its branch (the inner face's: centres FACE_GAP apart,
  the same size) shares that one's sample, so a branch's two faces light as one. So u runs up each branch in turn.
The strips are built lit Tower white (the forks' WHITE and LIT), so they stay steadily lit until the show drives them.

API
    FAMILIES: the run families in id order per mouth.
    run_id(n) -> str: the n-th run's id.
    samples(parts) -> [int]: each decoded Parts row's sample along its run (above).
    build(ctx, w, openings) -> dict: the attributes above written through w, and {ArchDomains, Show}: the forks' runs,
        then the wall lines'; a PENDING line when the writer holds no fork line model (seoul_stadium_wall_forks hasn't
        run), and {} when it holds no run at all.
    checks(ctx, tables) -> [(passed, message)]: on the built Stadium table: the fork runs against
        seoul_show_runs.validate with the forks' STADIUM_RUNS; Show's venue; each run's model its line model; every
        part of a run's model carrying its run's ShowDomain and a ShowSample, the samples 1..sampleCount each a
        branch's two faces; no other part carrying a run's ShowDomain; then seoul_stadium_wall_line_runs.line_checks
        on stadium_roles(). One PENDING line when the table has no Show.
"""
from __future__ import annotations

import collections
import math
from typing import Any, NamedTuple, Sequence

import seoul_rows as rows
import seoul_show_runs as show_runs
import seoul_stadium_wall_forks as forks
import seoul_stadium_wall_line_runs as line_runs
import seoul_stadium_wall_forks_geom as geom

Check = tuple[bool, str]
Row = Sequence[Any]

MODULE = "seoul_stadium_wall_fork_runs"
PREFIX = "wall fork runs: "
FAMILIES = (forks.FAMILY.CCW, forks.FAMILY.CW)
FACE_GAP = geom.H + forks.STRIP_T          # a branch's outer and inner strips' centres apart (forks.strips)
FACES = 2                                  # the strips a sample holds: a branch piece's outer and inner face
FORK = (show_runs.FORK_ROLE,)              # the roles this module's own runs and checks cover

P = rows.FIELDS[rows.KEY_PARTS]
F_CENTRE = tuple(P.index(f) for f in ("cx", "cy", "cz"))
F_SIZE = tuple(P.index(f) for f in ("sx", "sy", "sz"))
F_MODEL = P.index("model")
M_NAME = rows.FIELDS[rows.KEY_MODELS].index("name")
A = rows.FIELDS[rows.KEY_PART_ATTRS]
A_PART, A_NAME, A_VALUE = A.index("part"), A.index("name"), A.index("value")
SHOWN = 5                                  # offenders a message names at most


class Run(NamedTuple):
    id: str
    model: int                 # its line model's Models index in the section
    name: str                  # that model's name
    parts: list[int]           # its strips' Parts indices, in row order


def run_id(n: int) -> str:
    return show_runs.STADIUM_RUN_ID % (show_runs.FORK_ROLE, n)


def _mirrors(a: Row, b: Row) -> bool:
    """Whether b is a's strip on the branch's other face: the same size, its centre FACE_GAP from a's."""
    same = all(math.isclose(a[f], b[f]) for f in F_SIZE)
    return same and math.isclose(math.dist([a[f] for f in F_CENTRE], [b[f] for f in F_CENTRE]), FACE_GAP)


def samples(parts: Sequence[Row]) -> list[int]:
    """The module docstring's samples."""
    out: list[int] = []
    waiting = False            # the previous strip opened a sample its mirror hasn't joined yet
    for k, row in enumerate(parts):
        if waiting and _mirrors(parts[k - 1], row):
            out.append(out[-1])
            waiting = False
        else:
            out.append(out[-1] + 1 if out else 1)
            waiting = True
    return out


def _runs(ctx: Any, models: Sequence[Row], parts: Sequence[Row]) -> list[Run]:
    """The fork line models the section holds, as runs in id order (a model the forks didn't write is left out)."""
    index = {m[M_NAME]: k for k, m in enumerate(models, start=1)}
    by_model: dict[int, list[int]] = collections.defaultdict(list)
    for i, p in enumerate(parts, start=1):
        by_model[p[F_MODEL]].append(i)
    out = []
    names = [forks.line_model(beam.key, family) for beam in forks.layout(ctx).beams for family in FAMILIES]
    for n, name in enumerate(names, start=1):
        if name in index:
            out.append(Run(run_id(n), index[name], name, by_model.get(index[name], [])))
    return out


def build(ctx: Any, w: Any, openings: Any) -> dict[str, Any]:
    dec = w.decoded()
    parts = dec[rows.KEY_PARTS]
    found = _runs(ctx, dec[rows.KEY_MODELS], parts)
    if len(found) == 0:
        print("%s %s: the writer holds no fork line model (seoul_stadium_wall_forks hasn't run), so no fork run is "
              "published" % (forks.PENDING, MODULE))
    domains, show = [], []
    for run in found:
        marks = samples([parts[i - 1] for i in run.parts])
        for part, sample in zip(run.parts, marks):
            w.attr(part, rows.ATTR_SHOW_DOMAIN, run.id)
            w.attr(part, rows.ATTR_SHOW_SAMPLE, sample)
        domains.append(show_runs.stadium_domain(run.id, max(marks, default=0)))
        show.append({show_runs.SHOW_MODEL: run.model, show_runs.SHOW_RUN: run.id})
    line_domains, line_show = line_runs.publish(w, line_runs.stadium_roles())
    if len(show) + len(line_show) == 0:
        return {}
    return {show_runs.DOMAINS_KEY: domains + line_domains,
            show_runs.SHOW_KEY: {show_runs.SHOW_VENUE: rows.VENUE_ID, show_runs.SHOW_RUNS_KEY: show + line_show}}


# --- the checks -------------------------------------------------------------------------------------------------------
def _named(items: Sequence[Any]) -> str:
    items = sorted(str(i) for i in items)
    more = " and %d more" % (len(items) - SHOWN) if len(items) > SHOWN else ""
    return "" if len(items) == 0 else ": " + ", ".join(items[:SHOWN]) + more


def _attrs(dec: dict[str, list[Any]]) -> dict[int, dict[str, Any]]:
    out: dict[int, dict[str, Any]] = collections.defaultdict(dict)
    for a in dec[rows.KEY_PART_ATTRS]:
        if a[A_NAME] in (rows.ATTR_SHOW_DOMAIN, rows.ATTR_SHOW_SAMPLE):
            out[a[A_PART]][a[A_NAME]] = a[A_VALUE]
    return out


def _run_faults(run: Run, count: int, attrs: dict[int, dict[str, Any]]) -> list[str]:
    """What is wrong with one run's parts (empty when nothing is)."""
    marked = [attrs.get(i, {}) for i in run.parts]
    out = []
    if any(m.get(rows.ATTR_SHOW_DOMAIN) != run.id for m in marked):
        out.append("parts without its ShowDomain")
    found = [m.get(rows.ATTR_SHOW_SAMPLE) for m in marked]
    if any(s is None for s in found):
        out.append("parts without a ShowSample")
    per = collections.Counter(s for s in found if s is not None)
    if sorted(per) != list(range(1, count + 1)):
        out.append("samples not 1..%d" % count)
    if any(n != FACES for n in per.values()):
        out.append("samples not each %d faces" % FACES)
    return out


def checks(ctx: Any, tables: dict[str, Any]) -> list[Check]:
    show = tables.get(show_runs.SHOW_KEY)
    if not isinstance(show, dict):
        return [(True, PREFIX + "%s the Stadium table has no %s: the forks and this module haven't both run"
                 % (forks.PENDING, show_runs.SHOW_KEY))]
    domains = [d for d in tables.get(show_runs.DOMAINS_KEY, []) if show_runs.stadium_role(d.get("id")) in FORK]
    listed = [r for r in show.get(show_runs.SHOW_RUNS_KEY, []) if show_runs.stadium_role(r[show_runs.SHOW_RUN]) in FORK]
    out = [(ok, PREFIX + msg) for ok, msg in show_runs.validate([r[show_runs.SHOW_RUN] for r in listed], domains,
                                                                show_runs.stadium_expected(FORK))]
    out.append((show.get(show_runs.SHOW_VENUE) == rows.VENUE_ID,
                PREFIX + "Show's venue is %s (%s)" % (rows.VENUE_ID, show.get(show_runs.SHOW_VENUE))))
    dec = rows.reader(tables).decoded()
    runs = {r.id: r for r in _runs(ctx, dec[rows.KEY_MODELS], dec[rows.KEY_PARTS])}
    wrong_model = [r[show_runs.SHOW_RUN] for r in listed if r[show_runs.SHOW_RUN] not in runs
                   or runs[r[show_runs.SHOW_RUN]].model != r[show_runs.SHOW_MODEL]]
    out.append((len(wrong_model) == 0, PREFIX + "each run's model is its fork line model (%s)%s"
                % (", ".join(r.name for r in runs.values()), _named(wrong_model))))
    attrs = _attrs(dec)
    counts = {d["id"]: d["sampleCount"] for d in domains}
    faults = {rid: _run_faults(run, counts.get(rid, 0), attrs) for rid, run in runs.items()}
    faults = {rid: f for rid, f in faults.items() if f}
    out.append((len(faults) == 0, PREFIX + "every strip carries its run's ShowDomain and a ShowSample, samples 1..its "
                "sampleCount, each a branch's %d faces (%s strips)%s"
                % (FACES, sum(len(r.parts) for r in runs.values()),
                   _named("%s %s" % (rid, "; ".join(f)) for rid, f in faults.items()))))
    mine = {i for r in runs.values() for i in r.parts}
    strays = sorted({a[rows.ATTR_SHOW_DOMAIN] for i, a in attrs.items()
                     if i not in mine and a.get(rows.ATTR_SHOW_DOMAIN) in runs})
    out.append((len(strays) == 0, PREFIX + "no part outside its run's model carries a fork run's ShowDomain%s"
                % _named(strays)))
    return out + line_runs.line_checks(tables, line_runs.stadium_roles(), show_runs.DOMAINS_KEY)
