#!/usr/bin/env python3
"""The shared tower kit's bracket sets (brief 60 item 9; docs/detail-notes/60-towers/kit.md "Pieces" 7): a dark
bronze gongpo cluster, machined and scaled up, under a band, one over each stone pier. Writes through a
seoul_towerkit_sink.Sink (piece PIECE_BRACKET), finish BRONZE (dark bronze metal: the towers carry no wood, the user).

Units: plan studs; z is above the street. A set's frame: d out from the pier face along the face's outward normal, t
along the face, z up.

What one set is (BRACKET_SET_PARTS parts)
- A bronze bearing plate (BRONZE) on the pier face, the set's full width and height (set COPLANAR_SET down, so its
  top and bottom share no plane with the top and bottom arms'), EDGE_BRONZE_D proud, set COPLANAR_SET into the pier
  so its back shares no plane with the pier face.
- BRACKET_TIERS stacked bronze arms (BRONZE), each BRACKET_TIER_H tall, projecting from the plate (set COPLANAR_SET into it).
  The top arm reaches BAND_PROUD, the band's proud face, its top at top_z (the band's underside), so the band bears on
  it, and is COPLANAR_SET narrower each side than the plate; each arm below reaches BRACKET_STEP less and is
  BRACKET_STEP narrower each side, so seen from the front the arms widen as they rise and from the side they step out.
- Between two tiers a bronze so-ro (bearing block, BRONZE), SORO_SHARE of a tier tall, sitting on the outer end of
  the arm below (BRACKET_STEP deep, back to the plate at most) and bearing the arm above; as wide as the mean of the two
  arms', so it crosses the arm below and stands inside the arm above, sharing no side plane with either.
- The set is as wide as its pier's face at most (the rhythm's PIER_W where the pier is wider).
Every part is structure, locked (FLAGS: seoul_rows.FLAG_STRUCTURAL).

The arms need room: (BRACKET_TIERS - 1) * BRACKET_STEP + EDGE_BRONZE_D < BAND_PROUD, so the bottom arm reaches out of
its plate, and the bottom arm keeps a width; otherwise layout raises ValueError naming the values.

API
    PierLike: what brackets reads of a pier (seoul_towerkit_skin.Pier fits): centre (Point3, on the pier's outer face;
        its z is ignored), width (along the face), normal (Point2, the face's outward normal).
    bracket(sink, at, normal, top_z, *, width=PIER_W) -> list[int]: one set on the pier face point `at` (its z is
        ignored), reaching out along `normal`, its top at top_z (the band's underside), `width` wide at most.
    brackets(sink, piers, top_z) -> list[int]: one set over each pier the caller passes, min(pier width, PIER_W) wide.
    layout(width) -> Layout: pure: the set's boxes in its frame, z measured down from top_z (raises as above).
    Box(t, d, z): one box's spans (t across the face about its centre, d out from the face, z down from top_z),
        Layout(plate, arms, soros).

The suite: python3 studio/context/tests/seoul_towerkit_bracket_test.py
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Iterable, Protocol, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_rhythm as R  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

PIECE = V.PIECE_BRACKET
COMPONENT_PLATE = "bracket_plate"
COMPONENT_ARM = "bracket_arm"
COMPONENT_SORO = "bracket_soro"
PIER_W = R.PIER_W
PLATE_T = V.EDGE_BRONZE_D       # the bearing plate: the kit's bronze trim depth
SET = TV.SET                    # Kit.Detail.COPLANAR_SET: lapped faces this far into each other
FLAGS = SR.FLAG_STRUCTURAL      # bronze is structure, locked
SORO_SHARE = 0.5                # a so-ro is half an arm's height: a block, not a beam
BRACKET_SET_PARTS = 1 + V.BRACKET_TIERS + (V.BRACKET_TIERS - 1)
TOL = 1e-9

Span = Tuple[float, float]


class PierLike(Protocol):
    @property
    def centre(self) -> F.Point3: ...

    @property
    def width(self) -> float: ...

    @property
    def normal(self) -> F.Point2: ...


@dataclass(frozen=True)
class Box:
    t: Span      # across the face, about the set's centre
    d: Span      # out from the pier face
    z: Span      # down from top_z (0 at the top)


@dataclass(frozen=True)
class Layout:
    plate: Box
    arms: Tuple[Box, ...]      # bottom first
    soros: Tuple[Box, ...]     # between arm k and k + 1


def layout(width: float) -> Layout:
    """One set's boxes in its frame (module docstring)."""
    tiers, step, tier_h = V.BRACKET_TIERS, V.BRACKET_STEP, V.BRACKET_TIER_H
    reach = [V.BAND_PROUD - (tiers - 1 - k) * step for k in range(tiers)]
    if reach[0] <= PLATE_T:
        raise ValueError("seoul_towerkit_bracket: BRACKET_TIERS %d arms stepping BRACKET_STEP %r under a top arm at "
                         "BAND_PROUD %r leave the bottom arm reaching %r, not out of its EDGE_BRONZE_D %r plate: "
                         "Kit.SeoulTowerKit needs (BRACKET_TIERS - 1) * BRACKET_STEP + EDGE_BRONZE_D < BAND_PROUD"
                         % (tiers, step, V.BAND_PROUD, reach[0], PLATE_T))
    widths = [width - 2 * (SET + step * (tiers - 1 - k)) for k in range(tiers)]
    if widths[0] <= TOL:
        raise ValueError("seoul_towerkit_bracket: a set %r wide leaves its bottom arm no width (each tier BRACKET_STEP "
                         "%r narrower each side)" % (width, step))
    soro_h = tier_h * SORO_SHARE
    arms, soros = [], []
    for k in range(tiers):
        top = (tiers - 1 - k) * (tier_h + soro_h)
        arms.append(Box((-widths[k] / 2, widths[k] / 2), (PLATE_T - SET, reach[k]), (top, top + tier_h)))
    for k in range(tiers - 1):
        w = (widths[k] + widths[k + 1]) / 2
        soros.append(Box((-w / 2, w / 2), (max(PLATE_T - SET, reach[k] - step), reach[k]),
                         (arms[k + 1].z[1], arms[k].z[0])))
    height = arms[0].z[1]
    plate = Box((-width / 2, width / 2), (-SET, PLATE_T), (SET, height + SET))
    return Layout(plate, tuple(arms), tuple(soros))


def _write(sink: SK.Sink, at: F.Point3, n: F.Point2, top_z: float, b: Box, finish: str, meta: int) -> int:
    tc, dc, zc = (b.t[0] + b.t[1]) / 2, (b.d[0] + b.d[1]) / 2, top_z - (b.z[0] + b.z[1]) / 2
    along = (-n[1], n[0])
    x = at[0] + along[0] * tc + n[0] * dc
    y = at[1] + along[1] * tc + n[1] * dc
    yaw = math.degrees(math.atan2(along[1], along[0]))
    return sink.box(PIECE, x, y, zc, b.t[1] - b.t[0], b.d[1] - b.d[0], b.z[1] - b.z[0], yaw, finish=finish,
                    meta=meta, flags=FLAGS)


def bracket(sink: SK.Sink, at: F.Point3, normal: F.Point2, top_z: float, *, width: float = PIER_W) -> list[int]:
    """One bracket set (module docstring)."""
    length = math.hypot(normal[0], normal[1])
    if length <= TOL:
        raise ValueError("seoul_towerkit_bracket.bracket: a zero normal at %r" % (at,))
    n = (normal[0] / length, normal[1] / length)
    lay = layout(width)
    out = [_write(sink, at, n, top_z, lay.plate, V.BRONZE, sink.meta(PIECE, COMPONENT_PLATE))]
    arm = sink.meta(PIECE, COMPONENT_ARM)
    out += [_write(sink, at, n, top_z, b, V.BRONZE, arm) for b in lay.arms]
    soro = sink.meta(PIECE, COMPONENT_SORO)
    out += [_write(sink, at, n, top_z, b, V.BRONZE, soro) for b in lay.soros]
    return out


def brackets(sink: SK.Sink, piers: Iterable[PierLike], top_z: float) -> list[int]:
    """One set over each pier passed (module docstring)."""
    out: list[int] = []
    for p in piers:
        out += bracket(sink, p.centre, p.normal, top_z, width=min(p.width, PIER_W))
    return out
