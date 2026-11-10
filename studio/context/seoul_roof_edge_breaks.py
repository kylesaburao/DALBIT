"""The mouth edge beams' breaks at the stadium wall's top shoes (brief 56 items 14 and 41; b1's section `Roof`): pure
geometry for seoul_roof_edges, values passed in, no rows and no ctx. Plan studs, z above the street. A position along
a beam is studs from its first end face along its axis polyline (the end faces, the oak's two ends and every station
between, the lengths bridged across the reveals: the line the wall's forks land on).
The suite: python3 studio/context/tests/seoul_roof_edge_breaks_test.py

What it lays
- Each shoe's centre (crossings): where the radial from the root at a pier bearing's plan angle meets the beam's axis
  in plan; a radial that misses the beam has no shoe on it.
- The light line's breaks (breaks): each shoe's centre plus and minus a reach (the caller's: the shoe's half-length
  along the beam and the line's own end reveal), overlapping breaks merged.
- A strip cut by the breaks (cut): the pieces left between them, any piece shorter than the least length dropped,
  and whether the strip's start and end stay where they were (the caller keeps a station's glow fills only while
  both strips' ends there stay).
- A housing clear of the shoes (slide): the nearest position to its own whose extent lies inside one allowed stretch
  of the beam and overlaps no blocked interval (the shoes' breaks, the housings already placed).

API
    Shoes(angles, half): the radials' plan angles (degrees) and the shoe's half-length along the beam; NO_SHOES none.
    marks(axis) -> each axis point's position along the beam.
    along(axis, at, i, p) -> point p's position along the beam, read square to axis segment i.
    crossings(root, axis, at, angles) -> the sorted positions along the beam where the radials meet its axis.
    breaks(centres, reach) -> the merged (lo, hi) intervals.
    cut(ab, span, gaps, least) -> Cut: strip ab (its ends at positions span) less the gaps.
    slide(centre, half_w, stretches, blocked) -> the nearest clear position, or None when there is none.
    broken_line(beam, strips, fills, middles, gaps, least) -> (pieces, fills, middles): a whole line (strip j under
      axis segment j + 1, fills per station j between strips j - 1 and j, each strip's middle in the caller's
      measure) less the gaps: the pieces in order, the fills whose two strip ends stay, each piece's middle.
    place(picks, spans, gaps, half_w, reveal) -> per pick (a key of spans: a stretch's ends along the beam) its
      (stretch key, shift from the stretch's middle) slid clear of the gaps and of the picks placed before it by
      reveal, or None when there is no room.
"""
from __future__ import annotations

import math
from typing import NamedTuple, Optional, Sequence, TypeVar

import seoul_roof_geom as geom

Vec = tuple[float, float, float]
Span = tuple[float, float]
F = TypeVar("F")   # a station's fill, as the caller holds it


class Shoes(NamedTuple):
    angles: tuple[float, ...]   # the radials' plan angles about the root, degrees
    half: float                 # the shoe's half-length along the beam, studs


NO_SHOES = Shoes((), 0.0)       # no wall shoes: the line runs unbroken and the housings stay where they are


class Cut(NamedTuple):
    pieces: list[tuple[Vec, Vec]]   # the strip's pieces left, in order
    spans: list[Span]               # each piece's ends along the beam
    keeps_start: bool               # the strip's start stays where it was
    keeps_end: bool                 # the strip's end stays where it was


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


def breaks(centres: Sequence[float], reach: float) -> list[Span]:
    """Each centre plus and minus reach, overlapping intervals merged, in order."""
    out: list[Span] = []
    for c in sorted(centres):
        lo, hi = c - reach, c + reach
        if len(out) > 0 and lo <= out[-1][1]:
            out[-1] = (out[-1][0], max(out[-1][1], hi))
        else:
            out.append((lo, hi))
    return out


def _point(ab: tuple[Vec, Vec], span: Span, s: float) -> Vec:
    """The strip's point at position s along the beam (linear between its two ends; each end returned as given)."""
    a, b = ab
    if s == span[0]:
        return a
    if s == span[1]:
        return b
    t = (s - span[0]) / (span[1] - span[0])
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def cut(ab: tuple[Vec, Vec], span: Span, gaps: Sequence[Span], least: float) -> Cut:
    """Strip ab, its ends at positions span along the beam, less every gap: the pieces at least least long (in
    studs along the strip) and whether its two ends stay."""
    free = [span]
    for lo, hi in gaps:
        nxt: list[Span] = []
        for a, b in free:
            if hi <= a or lo >= b:
                nxt.append((a, b))
                continue
            if lo > a:
                nxt.append((a, lo))
            if hi < b:
                nxt.append((hi, b))
        free = nxt
    scale = math.dist(ab[0], ab[1]) / (span[1] - span[0])
    kept = [(a, b) for a, b in free if (b - a) * scale >= least]
    pieces = [(_point(ab, span, a), _point(ab, span, b)) for a, b in kept]
    return Cut(pieces, kept, any(a == span[0] for a, _ in kept), any(b == span[1] for _, b in kept))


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


def broken_line(beam: tuple[Sequence[Vec], Sequence[float]], strips: Sequence[tuple[Vec, Vec]],
                fills: dict[int, list[F]], middles: Sequence[float], gaps: Sequence[Span],
                least: float) -> tuple[list[tuple[Vec, Vec]], list[F], list[float]]:
    """A whole line less the gaps (the API's broken_line)."""
    axis, at = beam
    pieces: list[tuple[Vec, Vec]] = []
    mids: list[float] = []
    kept: list[tuple[bool, bool]] = []
    for j, ab in enumerate(strips):
        span = (along(axis, at, j + 1, ab[0]), along(axis, at, j + 1, ab[1]))
        c = cut(ab, span, gaps, least)
        pieces += c.pieces
        mids += [middles[j] + ((lo + hi) - (span[0] + span[1])) / 2 for lo, hi in c.spans]
        kept.append((c.keeps_start, c.keeps_end))
    held = [f for j, fs in fills.items() if kept[j - 1][1] and kept[j][0] for f in fs]
    return pieces, held, mids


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
        on = j if spans[j][0] + half_w <= x <= spans[j][1] - half_w else next(
            k for k, (lo, hi) in spans.items() if lo + half_w <= x <= hi - half_w)
        out.append((on, x - (spans[on][0] + spans[on][1]) / 2))
        blocked.append((x - half_w - reveal, x + half_w + reveal))
    return out
