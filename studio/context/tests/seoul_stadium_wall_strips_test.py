"""Offline test of the outer wall's show strip collector (seoul_stadium_wall_strips.py, brief 56 items 50 to 56 and 63),
on the real plan core's ctx and rows writer.

Run from the repo root: python3 studio/context/tests/seoul_stadium_wall_strips_test.py

It checks place() on and either side of a sector boundary, band_z, edge_w and the line sizes against their sources,
then writes strips added out of order and reads the rows back: every run of ROLES gets its model, each run's strips
come out in sample order (clockwise, then up, then the builder's order) with the run's Meta, Tower white and LIT, and
the arch's run runs clockwise from its counter-clockwise spring. Ends `ALL PASS` (exit 0) or lists each FAIL (exit 1).
"""
from __future__ import annotations

import os
import sys
from typing import Any

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)

import seoul_plan  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_wall_dims as wdims  # noqa: E402
import seoul_stadium_wall_lines as lines  # noqa: E402
import seoul_stadium_wall_strips as strips  # noqa: E402

TOL = 1e-9
NUDGE = 1e-9          # degrees: a bearing this far off a boundary is on it
STEP = 1.0            # degrees: a bearing plainly inside a sector
P = rows.FIELDS[rows.KEY_PARTS]
F_CX, F_FINISH, F_FLAGS, F_META, F_MODEL = (P.index(f) for f in ("cx", "finish", "flags", "meta", "model"))
M = rows.FIELDS[rows.KEY_META]
M_SOURCE = M.index("sourceId")
NAME = rows.FIELDS[rows.KEY_MODELS].index("name")

results: list[tuple[bool, str]] = []


def check(passed: bool, msg: str) -> None:
    results.append((bool(passed), msg))
    print("%s %s" % ("PASS" if passed else "FAIL", msg))


class Rec:
    """The parts of seoul_stadium_wall.Record that Strips.write uses."""

    def __init__(self, w: Any):
        self.w = w
        self.names: dict[int, str] = {}
        self.counts: dict[str, int] = {}
        self.kinds: dict[int, str] = {}

    def add(self, model: int, indices: list[int]) -> None:
        self.counts[self.names[model]] += len(indices)


def _box(tag: float) -> tuple[float, ...]:
    """A unit box whose cx is its tag, so the rows show the order they were written in."""
    return (tag, 0.0, 0.0, 1.0, 1.0, 1.0, 0.0, 0.0, 0.0)


def test_values(ctx: Any) -> None:
    boundary = lines.sector_span(5)[0]
    on, ccw, cw = strips.place(boundary), strips.place(boundary + NUDGE), strips.place(boundary - NUDGE)
    inside = strips.place(boundary - STEP)
    check(on[0] == ccw[0] == cw[0] == inside[0] == 5 and abs(on[1]) < 1e-6 and abs(ccw[1]) < 1e-6
          and abs(inside[1] - STEP) < TOL, "a bearing on a sector boundary, or a hair either side, is the clockwise "
          "sector's and sorts first in it (%s, %s, %s)" % (on, ccw, cw))
    check(strips.place(boundary + STEP)[0] == 4, "a bearing a degree counter-clockwise of it is the sector before")
    z0, z1 = strips.band_z(ctx)
    check(abs(z1 - dims.CONCOURSE_ROOF_TOP) < TOL and abs(ctx.studs(z1 - z0) - lines.BAND_H) < TOL,
          "the band from %.3f to %.3f m: BAND_H under the concourse roof's top" % (z0, z1))
    check(abs(ctx.studs(strips.edge_w(ctx)) - (wdims.LOUVRE_T - 2 * strips.COPLANAR_SET)) < TOL,
          "a louvre's edge strip is %.3f studs across: LOUVRE_T less COPLANAR_SET each side"
          % ctx.studs(strips.edge_w(ctx)))
    check(abs(ctx.studs(strips.line_t(ctx)) - lines.LINE_T) < TOL and abs(ctx.studs(strips.line_w(ctx)) - lines.LINE_W)
          < TOL, "line_t and line_w are LINE_T and LINE_W in metres")


def test_write(ctx: Any) -> None:
    w = ctx.rows()
    rec = Rec(w)
    s = strips.Strips()
    start = lines.sector_span(2)[0]
    # added out of order: (bearing offset clockwise, z, sub, tag)
    for off, z, sub, tag in ((2.0, 0.0, 0, 4.0), (1.0, 5.0, 0, 3.0), (1.0, 1.0, 1, 2.0), (1.0, 1.0, 0, 1.0)):
        s.add(lines.BAND, start - off, z, _box(tag), sub)
    springs = (230.0, 310.0)
    for bearing, tag in ((250.0, 2.0), (300.0, 1.0), (240.0, 3.0)):
        s.add_arch(bearing, springs[1], _box(tag))
    written = s.write(rec)
    dec = w.decoded()
    models = {m[NAME]: k for k, m in enumerate(dec[rows.KEY_MODELS], start=1)}
    want = [lines.line_model(r, n) for r in strips.ROLES for n in range(1, lines.count(r) + 1)]
    check(all(name in models for name in want) and len(models) == len(want),
          "write makes every run's model of %s (%d)" % (", ".join(strips.ROLES), len(want)))
    for role, n, expect in ((lines.BAND, 2, [1.0, 2.0, 3.0, 4.0]), (lines.ARCH_LINE, 1, [1.0, 2.0, 3.0])):
        name = lines.line_model(role, n)
        mine = [p for p in dec[rows.KEY_PARTS] if p[F_MODEL] == models[name]]
        order = [p[F_CX] for p in mine]
        sources = {dec[rows.KEY_META][p[F_META] - 1][M_SOURCE] for p in mine}
        dressed = all(p[F_FINISH] == lines.WHITE and p[F_FLAGS] == lines.LIT for p in mine)
        check(order == expect and sources == {lines.run_id(role, n)} and dressed,
              "%s's strips in sample order %s (want %s), its run's Meta, Tower white and LIT" % (name, order, expect))
    check(written[lines.BAND] == 4 and written[lines.ARCH_LINE] == 3 and rec.counts[lines.line_model(lines.BAND, 2)]
          == 4, "write counts the strips per role and per model (%s)" % written)


def main() -> int:
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    test_values(ctx)
    test_write(ctx)
    failed = [m for ok, m in results if not ok]
    if len(failed) > 0:
        print("%d FAIL" % len(failed))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
