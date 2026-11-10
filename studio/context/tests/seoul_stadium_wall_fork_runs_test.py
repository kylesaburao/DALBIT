"""Offline test of the stadium wall's fork show runs (seoul_stadium_wall_fork_runs.py, brief 56 items 10, 17 and 31).

Run from the repo root: python3 studio/context/tests/seoul_stadium_wall_fork_runs_test.py

samples() on made-up strips: a mirrored pair shares a sample, a lone strip and a strip of another size or gap open
their own, and a third mirror opens a new one. On the real plan core it builds the forks (seoul_stadium_wall_forks)
and then this module on the same writer, as the Stadium section would: the six runs' ids in the forks' mouth order,
each family's Show.Runs model its line model, the venue, each domain's fields (seoul_show_runs' stadium form) and
sampleCount (half its strips), every strip's ShowDomain and ShowSample rising along its run from 1, a repeat build
writing the same tables, every line of checks() passing on the merged table, and checks() failing on a strip
without its sample and on a run without its model; a wall line model (the arch's) on the same writer published after
the six fork runs, its checks passing; with no fork line model it publishes nothing and checks() reads PENDING.
Ends `ALL PASS` (exit 0) or lists each FAIL (exit 1).
"""
from __future__ import annotations

import copy
import os
import sys
from typing import Any

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)

import seoul_plan  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_show_runs as show_runs  # noqa: E402
import seoul_stadium_wall_fork_runs as fork_runs  # noqa: E402
import seoul_stadium_wall_forks as forks  # noqa: E402
import seoul_stadium_wall_lines as lines  # noqa: E402

RUNS = 6                 # two run families per mouth, three mouths
P = rows.FIELDS[rows.KEY_PARTS]
F_MODEL = P.index("model")
M_NAME = rows.FIELDS[rows.KEY_MODELS].index("name")
A = rows.FIELDS[rows.KEY_PART_ATTRS]
A_PART, A_NAME, A_VALUE = A.index("part"), A.index("name"), A.index("value")
STRIP = (1.0, 0.2, 4.0)  # a made-up strip's size

results: list[tuple[bool, str]] = []


def check(passed: bool, msg: str) -> None:
    results.append((bool(passed), msg))
    print("%s %s" % ("PASS" if passed else "FAIL", msg))


def strip(z: float, x: float = 0.0, size: tuple[float, float, float] = STRIP) -> list[Any]:
    row = [0] * len(P)
    for f, v in zip(("cx", "cy", "cz", "sx", "sy", "sz"), (x, 0.0, z) + size):
        row[P.index(f)] = v
    return row


def test_samples() -> None:
    gap = fork_runs.FACE_GAP
    pair = [strip(0.0), strip(0.0, gap)]
    check(fork_runs.samples(pair) == [1, 1], "a mirrored pair shares its sample")
    check(fork_runs.samples(pair + pair) == [1, 1, 2, 2], "two pairs take samples 1 and 2")
    check(fork_runs.samples([strip(0.0), strip(0.0, gap), strip(0.0, 2 * gap)]) == [1, 1, 2],
          "a third mirror opens a new sample")
    check(fork_runs.samples([strip(0.0), strip(10.0)] + pair) == [1, 2, 3, 3], "a lone strip opens its own sample")
    check(fork_runs.samples([strip(0.0), strip(0.0, gap, (1.0, 0.2, 5.0))]) == [1, 2],
          "a strip of another size opens its own sample")
    check(fork_runs.samples([strip(0.0), strip(0.0, gap / 2)]) == [1, 2], "a strip at another gap opens its own")
    check(fork_runs.samples([]) == [], "no strips, no samples")


def attrs_by_part(tables: dict[str, Any]) -> dict[int, dict[str, Any]]:
    out: dict[int, dict[str, Any]] = {}
    for a in rows.reader(tables).decoded()[rows.KEY_PART_ATTRS]:
        out.setdefault(a[A_PART], {})[a[A_NAME]] = a[A_VALUE]
    return out


def test_build(ctx: Any) -> dict[str, Any]:
    w = ctx.rows()
    forks.build(ctx, w, None)
    out = fork_runs.build(ctx, w, None)
    check(set(out) == {show_runs.DOMAINS_KEY, show_runs.SHOW_KEY}, "build returns ArchDomains and Show")
    show, domains = out[show_runs.SHOW_KEY], out[show_runs.DOMAINS_KEY]
    listed = show[show_runs.SHOW_RUNS_KEY]
    want = [fork_runs.run_id(n) for n in range(1, RUNS + 1)]
    check([r[show_runs.SHOW_RUN] for r in listed] == want and [d["id"] for d in domains] == want,
          "the six runs in id order, Show.Runs and ArchDomains alike")
    check(want == show_runs.stadium_run_ids(show_runs.stadium_expected(fork_runs.FORK)),
          "the ids are the contract's fork runs")
    dec = w.decoded()
    names = [m[M_NAME] for m in dec[rows.KEY_MODELS]]
    lay = forks.layout(ctx)
    models = [forks.line_model(b.key, f) for b in lay.beams for f in fork_runs.FAMILIES]
    check([names[r[show_runs.SHOW_MODEL] - 1] for r in listed] == models,
          "each run's model is its line model, mouths in the roof's order, Ccw then Cw (%s)" % ", ".join(models))
    check(show[show_runs.SHOW_VENUE] == rows.VENUE_ID, "Show's venue is %s" % rows.VENUE_ID)
    check(all(d["group"] == show_runs.STADIUM_GROUP and d["topology"] == show_runs.TOPOLOGY_PATH
              and d["radius"] == show_runs.STADIUM_RADIUS for d in domains), "every domain a stadium path, radius 1")
    attrs = attrs_by_part(w.tables())
    rising = True
    for r, d in zip(listed, domains):
        mine = [i for i, p in enumerate(dec[rows.KEY_PARTS], start=1) if p[F_MODEL] == r[show_runs.SHOW_MODEL]]
        got = [attrs.get(i, {}).get(rows.ATTR_SHOW_SAMPLE) for i in mine]
        rising = rising and got[0] == 1 and all(b in (a, a + 1) for a, b in zip(got, got[1:]))
        rising = rising and d["sampleCount"] * fork_runs.FACES == len(mine) == len(got)
        rising = rising and all(attrs[i][rows.ATTR_SHOW_DOMAIN] == r[show_runs.SHOW_RUN] for i in mine)
    check(rising, "every strip carries its run and a sample rising from 1, two faces a sample")
    again = ctx.rows()
    forks.build(ctx, again, None)
    check(fork_runs.build(ctx, again, None) == out and again.tables() == w.tables(),
          "a repeat build writes the same tables")
    merged = dict(w.tables(), **out)
    for ok, msg in fork_runs.checks(ctx, merged):
        check(ok, "checks: " + msg)
    return merged


def test_lines_after(ctx: Any) -> None:
    """A wall line model on the same writer publishes after the forks' runs, and the checks take it."""
    w = ctx.rows()
    forks.build(ctx, w, None)
    name = lines.line_model(lines.ARCH_LINE, 1)
    model = w.model(name, stream=lines.STREAM)
    meta = w.meta(lines.run_id(lines.ARCH_LINE, 1), lines.GROUP, lines.STRIP_COMPONENT, name)
    for k in range(3):
        w.box(k * 2.0, 0.0, 0.0, *STRIP, finish=lines.WHITE, meta=meta, flags=lines.LIT, model=model)
    out = fork_runs.build(ctx, w, None)
    ids = [r[show_runs.SHOW_RUN] for r in out[show_runs.SHOW_KEY][show_runs.SHOW_RUNS_KEY]]
    want = [fork_runs.run_id(n) for n in range(1, RUNS + 1)] + [lines.run_id(lines.ARCH_LINE, 1)]
    check(ids == want and [d["id"] for d in out[show_runs.DOMAINS_KEY]] == want,
          "the arch's line run follows the six fork runs in Show.Runs and ArchDomains")
    bad = [m for ok, m in fork_runs.checks(ctx, dict(w.tables(), **out)) if not ok]
    check(bad == [], "checks pass with the forks and the arch's line (%s)" % bad)


def failing(ctx: Any, tables: dict[str, Any]) -> list[str]:
    return [m for ok, m in fork_runs.checks(ctx, tables) if not ok]


def test_faults(ctx: Any, merged: dict[str, Any]) -> None:
    lost = copy.deepcopy(merged)
    strings = lost[rows.KEY_STRINGS]
    name_col = rows.COLUMNS[rows.KEY_PART_ATTRS].index("name")
    sample = strings.index(rows.ATTR_SHOW_SAMPLE) + 1
    at = next(k for k, a in enumerate(lost[rows.KEY_PART_ATTRS]) if a[name_col] == sample)
    del lost[rows.KEY_PART_ATTRS][at]
    bad = failing(ctx, lost)
    check(len(bad) == 1 and "ShowSample" in bad[0], "a strip without its sample fails the strips' line only")
    moved = copy.deepcopy(merged)
    moved[show_runs.SHOW_KEY][show_runs.SHOW_RUNS_KEY][0][show_runs.SHOW_MODEL] = 1
    bad = failing(ctx, moved)
    check(len(bad) == 1 and "fork line model" in bad[0], "a run without its model fails the models' line only")


def test_pending(ctx: Any) -> None:
    w = ctx.rows()
    check(fork_runs.build(ctx, w, None) == {} and w.count() == 0, "with no fork line model nothing is published")
    got = fork_runs.checks(ctx, w.tables())
    check(len(got) == 1 and got[0][0] and forks.PENDING in got[0][1], "checks read PENDING with no Show")


def main() -> int:
    test_samples()
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    merged = test_build(ctx)
    test_faults(ctx, merged)
    test_lines_after(ctx)
    test_pending(ctx)
    failed = [m for ok, m in results if not ok]
    if failed:
        print("%d FAIL" % len(failed))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
