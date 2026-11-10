"""The stadium roof lattice's fit to S from under (brief 42 answer 121, b1's section `Roof`): pure geometry for
seoul_roof_ribs_layout, so a rib's top keeps to the deck line (seoul_roof_deck: S to S + DECK_T is the deck's layer, and
every member's top stays under it). Values passed in, no rows and no ctx.
The suite: python3 studio/context/tests/seoul_roof_ribs_test.py

API
    rise_split(height, xy, s0, s1, least, rise) -> [s0, ..., s1]: stations along a plan line for a chord lifted onto S:
        a chord over a hollow or a crease of S takes a station where it stands highest, then again on each side, until
        none stands more than `rise` over S or a span is `least` short of splitting. A crease takes one station, on its
        line, so only the spans that need them gain pieces.
    pitch_down(height, tops, pivot, along, up, rise) -> radians: how far to turn a straight run about `pivot`, tip down,
        so its top points (`tops`, 3D) stand at most `rise` over S; 0 when they already do.
    turned(p, pivot, along, up, angle) -> the point p after that turn (along and up unit and square to each other).
    stands_over(height, o, t, span, rise) -> whether the line o + s t stands more than `rise` over S for s over span.
    Turn(pivot, along, up, angle, depth): a wedge fill's turn, tip down about its base's bottom edge (`pivot`, the
        piece end's bottom edge): back() how far the base and the piece's end draw back along the piece together, so
        their bottom edges stay met and the base's top stays off whatever the end landed on; centre(leg) the wedge's
        centre for its along leg `leg`; along2() and up2() its turned axes.
"""
from __future__ import annotations

import math
from typing import Callable, NamedTuple, Sequence

Vec = tuple[float, float, float]
Height = Callable[[float, float], float]
Line = Callable[[float], tuple[float, float]]

SAMPLES = 16                # samples along a chord for the point it stands highest over S
REFINE = 24                 # golden-section steps closing on that point (a crease's line, to far under a stud)
GOLDEN = (math.sqrt(5.0) - 1.0) / 2.0
PITCH_PASSES = 3            # fixed-point passes of a run's turn (each measures the rise left after the last)
PITCH_BASE_SHARE = 0.125    # top points this share of the run's reach from the pivot don't set its turn: what stands
                            # over S there is the piece's own width, not the run's length


def _add(a: Vec, b: Vec) -> Vec:
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def _sub(a: Vec, b: Vec) -> Vec:
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _mul(a: Vec, k: float) -> Vec:
    return (a[0] * k, a[1] * k, a[2] * k)


def _dot(a: Vec, b: Vec) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _cross(a: Vec, b: Vec) -> Vec:
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _unit(a: Vec) -> Vec:
    n = math.sqrt(_dot(a, a))
    return (a[0] / n, a[1] / n, a[2] / n)


def _at(o: Vec, *terms: tuple[Vec, float]) -> Vec:
    """o plus each vector times its factor."""
    x, y, z = o
    for v, k in terms:
        x, y, z = x + v[0] * k, y + v[1] * k, z + v[2] * k
    return (x, y, z)


def _mid(a: Sequence[float], b: Sequence[float]) -> Vec:
    return ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2)


def _golden_top(f: Callable[[float], float], lo: float, hi: float) -> float:
    """Where f peaks between lo and hi (golden section)."""
    x1, x2 = hi - GOLDEN * (hi - lo), lo + GOLDEN * (hi - lo)
    f1, f2 = f(x1), f(x2)
    for _ in range(REFINE):
        if f1 > f2:
            hi, x2, f2 = x2, x1, f1
            x1 = hi - GOLDEN * (hi - lo)
            f1 = f(x1)
        else:
            lo, x1, f1 = x1, x2, f2
            x2 = lo + GOLDEN * (hi - lo)
            f2 = f(x2)
    return (lo + hi) / 2


def stands_over(height: Height, o: Vec, t: Vec, span: tuple[float, float], rise: float) -> bool:
    """Whether the straight line o + s t (a piece's top centre line) stands more than `rise` over S anywhere for s
    over span (SAMPLES steps)."""
    for k in range(SAMPLES + 1):
        p = _at(o, (t, span[0] + (span[1] - span[0]) * k / SAMPLES))
        if p[2] - height(p[0], p[1]) > rise:
            return True
    return False


def rise_split(height: Height, xy: Line, s0: float, s1: float, least: float, rise: float) -> list[float]:
    if s1 - s0 < 2 * least:
        return [s0, s1]
    p0, p1 = xy(s0), xy(s1)
    z0, z1 = height(p0[0], p0[1]), height(p1[0], p1[1])

    def over(s: float) -> float:
        p = xy(s)
        return z0 + (z1 - z0) * (s - s0) / (s1 - s0) - height(p[0], p[1])
    step = (s1 - s0) / SAMPLES
    rises = [over(s0 + k * step) for k in range(1, SAMPLES)]
    top = max(range(len(rises)), key=lambda k: rises[k])
    if rises[top] <= rise:
        return [s0, s1]
    at = _golden_top(over, s0 + top * step, s0 + (top + 2) * step)
    at = min(max(at, s0 + least), s1 - least)
    return rise_split(height, xy, s0, at, least, rise) + rise_split(height, xy, at, s1, least, rise)[1:]


def turned(p: Vec, pivot: Vec, along: Vec, up: Vec, angle: float) -> Vec:
    d = (p[0] - pivot[0], p[1] - pivot[1], p[2] - pivot[2])
    x = d[0] * along[0] + d[1] * along[1] + d[2] * along[2]
    y = d[0] * up[0] + d[1] * up[1] + d[2] * up[2]
    c, s = math.cos(angle), math.sin(angle)
    dx, dy = x * (c - 1.0) + y * s, -x * s + y * (c - 1.0)
    return (p[0] + along[0] * dx + up[0] * dy, p[1] + along[1] * dx + up[1] * dy, p[2] + along[2] * dx + up[2] * dy)


def pitch_down(height: Height, tops: Sequence[Vec], pivot: Vec, along: Vec, up: Vec, rise: float) -> float:
    reach = [sum((q[k] - pivot[k]) * along[k] for k in range(3)) for q in tops]
    far = max(reach, default=0.0)
    if far <= 0.0:
        return 0.0
    angle = 0.0
    for _ in range(PITCH_PASSES):
        more = 0.0
        for q, x in zip(tops, reach):
            if x < far * PITCH_BASE_SHARE:
                continue
            at = turned(q, pivot, along, up, angle)
            more = max(more, (at[2] - height(at[0], at[1]) - rise) / x)
        if more <= 0.0:
            break
        angle += math.atan(more)
    return angle


class Turn(NamedTuple):
    pivot: Vec
    along: Vec
    up: Vec
    angle: float
    depth: float

    def back(self) -> float:
        return self.depth * math.sin(self.angle)

    def along2(self) -> Vec:
        return _at((0.0, 0.0, 0.0), (self.along, math.cos(self.angle)), (self.up, -math.sin(self.angle)))

    def up2(self) -> Vec:
        return _at((0.0, 0.0, 0.0), (self.up, math.cos(self.angle)), (self.along, math.sin(self.angle)))

    def centre(self, leg: float) -> Vec:
        return _at(self.pivot, (self.along, -self.back()), (self.along2(), leg / 2), (self.up2(), self.depth / 2))
