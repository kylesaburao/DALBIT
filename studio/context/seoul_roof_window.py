"""The stadium roof shell's outline window at a return's two corners (brief 59 item 4) and at a beak inside a tower
edge (brief 60), split from seoul_roof_geom: the R the window reads where R itself turns a corner, so S doesn't crease
along the corner's ray. Pure Python, stdlib only: no ctx, no repo modules; seoul_roof_geom.Shell passes R in as a
function of bearing.
The suite: python3 studio/context/tests/seoul_roof_geom_test.py (test_return_smooth, test_window_bridge,
test_tower_bridge)

Frame: seoul_roof_geom's (bearings in radians counter-clockwise about the shell's root, radii in plan studs).

- E's ease: where E's corner points at the root (where it points away, a beak, E is bridged as J is, from as far
  before E's ray to the return's middle) (R's slope rises across E's ray by `jump`), the window reads R less
  jump x (1 - x / span) ** 2 over the return's first half (x past E's ray, span half the return's bearing width), so
  its slope runs on unbroken across E (corner_rise, eased).
- J's bridge: where J's corner points away from the root (a beak: R's slope falls across J's ray, the return's chord
  rising to J and the tower edge's first chord falling back from it), the window reads, from the return's middle to
  as far again past J's ray, a cubic (Hermite) bridge across the beak meeting R and its slope at both ends (Bridge,
  bridge_of); it may stand over R past the beak, which only widens the window inside the outline. Blended in with the
  depth in from the outline on the bridge's own scale (blended: R less c (1 - e^(-depth / |c|)), c the bridge's depth
  under R there), so the window closes exactly on the outline (S meets Z there), stays open everywhere inside it
  (1 - e^-x < x: the blend never takes back the whole depth in) and reads the bridge a few of its depths in, so the
  corner turns smoothly from just inside the outline, its reach turning across the ray by at most 1 / e of R's turn
  (x e^-x) instead of all of it at the outline.
- A tower edge's beak (a chain point where R's slope falls, that no bridge spans): the same bridge and blend, across
  the beak's ray (seoul_roof_geom.Shell picks its span).

API
    corner_rise(radius, ray, h) -> how much R's slope rises across the ray over the step h (0 when it falls)
    corner_fall(radius, ray, h) -> how much R's slope falls across the ray (0 when it rises)
    eased(radius_at, jump, x, span) -> R less E's ease at x past E's ray (radius_at once x reaches span)
    Bridge(start, width, r0, r1, d0, d1): .radius(off) the bridge's R at off past start (0 to width)
    bridge_of(radius, start, end, h) -> Bridge from bearing start to end, meeting R's value and slope there (R's slope
        at start from both sides, at end from past it)
    blended(radius_at, bridged, depth, band) -> the R the window reads depth in from the outline (R where band is 0: no
        outline window)
"""
from __future__ import annotations

import math
from typing import Callable, NamedTuple

Radius = Callable[[float], float]


def corner_rise(radius: Radius, ray: float, h: float) -> float:
    """How much R's slope in bearing rises across the ray (its second difference over h), else 0."""
    return max(0.0, (radius(ray + h) - 2.0 * radius(ray) + radius(ray - h)) / h)


def corner_fall(radius: Radius, ray: float, h: float) -> float:
    """How much R's slope in bearing falls across the ray, else 0."""
    return max(0.0, -(radius(ray + h) - 2.0 * radius(ray) + radius(ray - h)) / h)


def eased(radius_at: float, jump: float, x: float, span: float) -> float:
    """R (radius_at) less E's ease x past E's ray: jump x (1 - x / span) ** 2, nothing from span on."""
    if x >= span:
        return radius_at
    return radius_at - jump * x * (1.0 - x / span) ** 2


class Bridge(NamedTuple):
    """The window's R under J's beak: a cubic Hermite over `width` radians from bearing `start`, R r0 and slope d0
    (per radian) at its start, r1 and d1 at its end."""
    start: float
    width: float
    r0: float
    r1: float
    d0: float
    d1: float

    def radius(self, off: float) -> float:
        t = off / self.width
        t2, t3 = t * t, t * t * t
        return ((2.0 * t3 - 3.0 * t2 + 1.0) * self.r0 + (t3 - 2.0 * t2 + t) * self.width * self.d0
                + (3.0 * t2 - 2.0 * t3) * self.r1 + (t3 - t2) * self.width * self.d1)


def bridge_of(radius: Radius, start: float, end: float, h: float) -> Bridge:
    """The bridge from bearing start to end (end past start, under a turn): R's value at both, its slope at start
    across it (a smooth stretch: the return's chord) and at end from past it (the stretch the window hands back to),
    each over the step h."""
    width = end - start
    return Bridge(start, width, radius(start), radius(end), (radius(start + h) - radius(start - h)) / (2.0 * h),
                  (radius(end + h) - radius(end)) / h)


def blended(radius_at: float, bridged: float, depth: float, band: float) -> float:
    """The R the window reads depth in from the outline under a bridge: R on the outline, easing to the bridge's R
    on the bridge's own depth under R (c): R less c (1 - e^(-depth / |c|)); R itself without a band or a depth."""
    c = radius_at - bridged
    if band <= 0.0 or depth <= 0.0 or c == 0.0:
        return radius_at
    return radius_at - c * (1.0 - math.exp(-depth / abs(c)))
