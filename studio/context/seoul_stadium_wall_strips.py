"""The outer wall's white show strips (brief 56 items 50 to 53, 55, 56 and 63): every strip of the drum's and the arch's
lines (seoul_stadium_wall_lines.STADIUM_ROLES but INNER_PIER, which the inner wall builds) is gathered here as its
builder places it, then written run by run into its line model, one strip part a sample in the run's order, so
seoul_stadium_wall_line_runs stamps ShowSample by row order (seoul_stadium_wall_lines' naming contract).
The test: python3 studio/context/tests/seoul_stadium_wall_strips_test.py

Each strip: finish lines.WHITE (Tower white: item 53, white only) and flags lines.LIT, its Meta (its run's id,
lines.GROUP, lines.STRIP_COMPONENT, its model's name), in its run's model lines.line_model(role, n), stream
lines.STREAM.

Runs and sample order:
- a drum role's run is the sector (lines.sector_of) of the strip's nominal bearing, the bearing its builder places it
  on (a pier's own bearing for the band's strips round it), so a strip on a sector boundary is the clockwise sector's
  and sorts first in it; its samples run clockwise from the sector's counter-clockwise end (lines.sector_span), then
  up (z), then by the builder's own order for strips at one bearing and height;
- the arch's one run (ARCH_LINE) clockwise from its counter-clockwise spring.

API
- Strips(): add(role, bearing, z, box, sub=0) for a drum role; add_arch(bearing, ccw, box) for ARCH_LINE (ccw the
  arch's counter-clockwise spring); write(rec) writes every run of ROLES on rec (a seoul_stadium_wall.Record: its w,
  names, counts, kinds, add) and returns {role: strips written}.
- ROLES: the roles this module writes, in the naming contract's order.
- place(bearing) -> (n, key): a drum bearing's run and its clockwise place from the run's counter-clockwise end.
- band_z(ctx) -> (z0, z1): the band's height (item 51), lines.BAND_H under the concourse roof's top, metres.
- line_t(ctx), line_w(ctx), band_h(ctx): lines.LINE_T, LINE_W and BAND_H in metres.
- edge_w(ctx): a louvre's edge strip's width (item 52, w1's ruling), metres: the blade's thickness
  (seoul_stadium_wall_dims.LOUVRE_T) less Kit.Detail.COPLANAR_SET each side, so its sides stay off the blade's.

Units: archive metres and degrees; box arguments (seoul_stadium_drum.BoxArgs) are plan studs and degrees.
"""
from __future__ import annotations

from typing import Any, NamedTuple

import seoul_stadium_checks as sc
import seoul_stadium_dims as dims
import seoul_stadium_drum as drum
import seoul_stadium_wall_dims as wdims
import seoul_stadium_wall_lines as lines

ROLES = tuple(r for r in lines.STADIUM_ROLES if r != lines.INNER_PIER)
COPLANAR_SET = sc.kit_detail("COPLANAR_SET")   # Kit.Detail.COPLANAR_SET: two faces this far apart never read as one


class Strip(NamedTuple):
    key: tuple[float, float, int]   # its place in its run: clockwise from the run's start, then z, then its builder's
    box: drum.BoxArgs


def place(bearing: float) -> tuple[int, float]:
    """A drum bearing's run (its sector) and its clockwise place (degrees) from that sector's counter-clockwise end."""
    n = lines.sector_of(bearing)
    ccw = lines.sector_span(n)[0]
    return n, (ccw - bearing + lines.ANGLE_TOL) % lines.FULL_TURN - lines.ANGLE_TOL


def band_z(ctx: Any) -> tuple[float, float]:
    """The band's underside and top (metres): lines.BAND_H under the concourse roof's top, where the base meets the
    screen."""
    return dims.CONCOURSE_ROOF_TOP - band_h(ctx), dims.CONCOURSE_ROOF_TOP


def line_t(ctx: Any) -> float:
    return lines.LINE_T / ctx.studs(1.0)


def line_w(ctx: Any) -> float:
    return lines.LINE_W / ctx.studs(1.0)


def band_h(ctx: Any) -> float:
    return lines.BAND_H / ctx.studs(1.0)


def edge_w(ctx: Any) -> float:
    return (wdims.LOUVRE_T - 2 * COPLANAR_SET) / ctx.studs(1.0)


class Strips:
    """The strips gathered for each run, written by write()."""

    def __init__(self) -> None:
        self.held: dict[tuple[str, int], list[Strip]] = {}

    def add(self, role: str, bearing: float, z: float, box: drum.BoxArgs, sub: int = 0) -> None:
        """A drum role's strip on its nominal bearing, at height z (its centre's), sub its order at one place."""
        n, key = place(bearing)
        self.held.setdefault((role, n), []).append(Strip((key, z, sub), box))

    def add_arch(self, bearing: float, ccw: float, box: drum.BoxArgs) -> None:
        """An ARCH_LINE strip centred on bearing, ccw the arch's counter-clockwise spring."""
        key = (ccw - bearing) % lines.FULL_TURN
        self.held.setdefault((lines.ARCH_LINE, 1), []).append(Strip((key, 0.0, 0), box))

    def write(self, rec: Any) -> dict[str, int]:
        """Every run of ROLES into its model on rec's writer, in sample order; a run with no strip warns."""
        out: dict[str, int] = {}
        for role in ROLES:
            out[role] = 0
            for n in range(1, lines.count(role) + 1):
                name = lines.line_model(role, n)
                model = rec.w.model(name, stream=lines.STREAM)
                rec.names[model] = name
                rec.counts[name] = 0
                meta = rec.w.meta(lines.run_id(role, n), lines.GROUP, lines.STRIP_COMPONENT, name)
                held = sorted(self.held.get((role, n), []), key=lambda s: s.key)
                if len(held) == 0:
                    print("WARN seoul_stadium_wall_strips: %s has no strip, so its run is empty" % name)
                for strip in held:
                    i = rec.w.box(*strip.box, finish=lines.WHITE, meta=meta, flags=lines.LIT, model=model)
                    rec.add(model, [i])
                    rec.kinds[i] = role
                out[role] += len(held)
        return out
