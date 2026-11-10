"""The mouth edge beams' uplight housings slid clear of the stadium wall's top shoes (brief 56 items 14 and 41; b1's
section `Roof`): pure geometry for seoul_roof_edges, values passed in, no rows and no ctx. Plan studs, z above the
street. A position along a beam is studs from its first end face along its axis polyline (the end faces, the oak's two
ends and every station between, the lengths bridged across the reveals: the line the wall's forks land on). The light
line runs unbroken through the shoes (each shoe straddles it); only the housings move.
The suite: python3 studio/context/tests/seoul_roof_edge_slides_test.py

What it lays
- Each shoe's centre (crossings): where the radial from the root at a pier bearing's plan angle meets the beam's axis
  in plan; a radial that misses the beam has no shoe on it.
- The stretches the shoes block (shoe_spans): each shoe's centre plus and minus its reach along the beam (the wall's:
  every shoe's, the first and last shoe on the beam their own, longer one) and the caller's reveal, overlapping
  stretches merged.
- A housing clear of the shoes (slide): the nearest position to its own whose extent lies inside one allowed stretch
  of the beam and overlaps no blocked interval (the shoes' stretches, the housings already placed).
- The clear windows (windows): the beam's housing extent less the shoes' stretches; one housing in each (centred), at
  the nearest place on a stretch to the window's middle (its middle unless that straddles a gap between stretches).

API
    Shoes(angles, reach, end_reach): the radials' plan angles (degrees), every shoe's reach along the beam each way of
      its centre and the end shoes' (the first and last on a beam); NO_SHOES none.
    marks(axis) -> each axis point's position along the beam.
    along(axis, at, i, p) -> point p's position along the beam, read square to axis segment i.
    crossings(root, axis, at, angles) -> the sorted positions along the beam where the radials meet its axis.
    shoe_spans(centres, shoes, reveal) -> the merged (lo, hi) intervals the shoes at centres block.
    slide(centre, half_w, stretches, blocked) -> the nearest clear position, or None when there is none.
    place(picks, spans, gaps, half_w, reveal) -> per pick (a key of spans: a stretch's ends along the beam) its
      (stretch key, shift from the stretch's middle) slid clear of the gaps and of the picks placed before it by
      reveal, or None when there is no room.
    windows(lo, hi, gaps) -> the (lo, hi) stretches of lo..hi outside the merged, ordered gaps.
    centred(wins, spans, gaps, half_w) -> per window its housing's (stretch key, shift from the stretch's middle), the
      place nearest the window's middle clear of the gaps, or None when the window holds none.
"""
from __future__ import annotations

import math
from typing import NamedTuple, Optional, Sequence

import seoul_roof_geom as geom

Vec = tuple[float, float, float]
Span = tuple[float, float]


class Shoes(NamedTuple):
    angles: tuple[float, ...]   # the radials' plan angles about the root, degrees
    reach: float                # how far any shoe reaches along the beam each way of its centre, studs
    end_reach: float            # how far the first and last shoe on a beam reach, studs


NO_SHOES = Shoes((), 0.0, 0.0)  # no wall shoes: the housings stay where they are


def _sub(a: Sequence[float], b: Sequence[float]) -> Vec:
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _unit(a: Vec) -> Vec:
    n = math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2])
    return (a[0] / n, a[1] / n, a[2] / n)


def marks(axis: Sequence[Vec]) -> list[float]:
    """Each axis point's position along the beam (the first point at 0)."""
    out = [0.0]
    for a, b in zip(axis, axis[1:]):
        out.append(out[-1] + math.dist(a, b))
    return out


def along(axis: Sequence[Vec], at: Sequence[float], i: int, p: Sequence[float]) -> float:
    """Point p's position along the beam, read square to axis segment i (a point under or beside the segment, such as
    a strip's or a housing's end, reads where it stands along the beam)."""
    u = _unit(_sub(axis[i + 1], axis[i]))
    d = _sub(p, axis[i])
    return at[i] + d[0] * u[0] + d[1] * u[1] + d[2] * u[2]


def crossings(root: geom.Point2, axis: Sequence[Vec], at: Sequence[float], angles: Sequence[float]) -> list[float]:
    """Where each radial from root (plan angles in degrees) first meets the axis in plan, as positions along the
    beam, sorted; a radial that meets no segment is left out."""
    out = []
    for deg in angles:
        a = math.radians(deg)
        d = (math.cos(a), math.sin(a))
        best: Optional[tuple[float, float]] = None
        for i in range(len(axis) - 1):
            p, q = axis[i], axis[i + 1]
            hit = geom.ray_hit(root, d, (p[0], p[1]), (q[0], q[1]))
            if hit is None or hit[0] <= 0.0:
                continue
            if best is None or hit[0] < best[0]:
                best = (hit[0], at[i] + hit[1] * (at[i + 1] - at[i]))
        if best is not None:
            out.append(best[1])
    return sorted(out)


def shoe_spans(centres: Sequence[float], shoes: Shoes, reveal: float) -> list[Span]:
    """Each shoe's stretch along the beam, its reach plus reveal each way of its centre (the first and last centre's
    end_reach), overlapping stretches merged, in order."""
    at = sorted(centres)
    out: list[Span] = []
    for k, c in enumerate(at):
        reach = (shoes.end_reach if k == 0 or k == len(at) - 1 else shoes.reach) + reveal
        lo, hi = c - reach, c + reach
        if len(out) > 0 and lo <= out[-1][1]:
            out[-1] = (out[-1][0], max(out[-1][1], hi))
        else:
            out.append((lo, hi))
    return out


def slide(centre: float, half_w: float, stretches: Sequence[Span], blocked: Sequence[Span]) -> Optional[float]:
    """The position nearest centre whose extent (half_w either side) lies inside one stretch and overlaps no blocked
    interval (touching allowed), or None when no stretch has room."""
    best: Optional[float] = None
    for lo, hi in stretches:
        free = [(lo + half_w, hi - half_w)] if hi - lo >= 2 * half_w else []
        for b0, b1 in blocked:
            nxt: list[Span] = []
            for a, b in free:
                if b <= b0 - half_w or a >= b1 + half_w:
                    nxt.append((a, b))
                    continue
                if a <= b0 - half_w:
                    nxt.append((a, b0 - half_w))
                if b >= b1 + half_w:
                    nxt.append((b1 + half_w, b))
            free = nxt
        for a, b in free:
            x = min(max(centre, a), b)
            if best is None or abs(x - centre) < abs(best - centre):
                best = x
    return best


def place(picks: Sequence[int], spans: dict[int, Span], gaps: Sequence[Span], half_w: float,
          reveal: float) -> list[Optional[tuple[int, float]]]:
    """Each pick placed clear of the gaps and the picks before it (the API's place): its own stretch's middle when
    that is clear, else the nearest clear place on any stretch."""
    blocked = list(gaps)
    stretches = list(spans.values())
    out: list[Optional[tuple[int, float]]] = []
    for j in picks:
        mid = (spans[j][0] + spans[j][1]) / 2
        x = slide(mid, half_w, stretches, blocked)
        if x is None:
            out.append(None)
            continue
        on = j if spans[j][0] + half_w <= x <= spans[j][1] - half_w else _on(x, spans, half_w)
        out.append((on, x - (spans[on][0] + spans[on][1]) / 2))
        blocked.append((x - half_w - reveal, x + half_w + reveal))
    return out


def _on(x: float, spans: dict[int, Span], half_w: float) -> int:
    """The key of a stretch that holds a housing centred at x whole."""
    return next(k for k, (lo, hi) in spans.items() if lo + half_w <= x <= hi - half_w)


def windows(lo: float, hi: float, gaps: Sequence[Span]) -> list[Span]:
    """The stretches of lo..hi outside the gaps (merged and in order, as shoe_spans returns them), in order."""
    out: list[Span] = []
    at = lo
    for g0, g1 in gaps:
        if min(g0, hi) > at:
            out.append((at, min(g0, hi)))
        at = max(at, g1)
    if hi > at:
        out.append((at, hi))
    return out


def centred(wins: Sequence[Span], spans: dict[int, Span], gaps: Sequence[Span],
            half_w: float) -> list[Optional[tuple[int, float]]]:
    """One housing per window (the API's centred): the place nearest the window's middle whose extent lies on one
    stretch and clear of the gaps, inside the window; None when there is none."""
    stretches = list(spans.values())
    out: list[Optional[tuple[int, float]]] = []
    for a, b in wins:
        x = slide((a + b) / 2, half_w, stretches, gaps)
        if x is None or not a + half_w <= x <= b - half_w:
            out.append(None)
            continue
        on = _on(x, spans, half_w)
        out.append((on, x - (spans[on][0] + spans[on][1]) / 2))
    return out
