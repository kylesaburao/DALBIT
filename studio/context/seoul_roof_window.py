"""The stadium roof shell's outline window at a return's two corners (brief 59 item 4), split from seoul_roof_geom:
the R the window reads where R itself turns a corner, so S doesn't crease along the corner's ray. Pure Python, stdlib
only: no ctx, no repo modules; seoul_roof_geom.Shell passes R in as a function of bearing.
The suite: python3 studio/context/tests/seoul_roof_geom_test.py (test_return_smooth, test_window_bridge)

Frame: seoul_roof_geom's (bearings in radians counter-clockwise about the shell's root, radii in plan studs).

- E's ease: where E's corner points at the root (where it points away, a beak, E is bridged as J is, from as far
  before E's ray to the return's middle) (R's slope rises across E's ray by `jump`), the window reads R less
  jump x (1 - x / span) ** 2 over the return's first half (x past E's ray, span half the return's bearing width), so
  its slope runs on unbroken across E (corner_rise, eased).
- J's bridge: where J's corner points away from the root (a beak: R's slope falls across J's ray, the return's chord
  rising to J and the tower edge's first chord falling back from it), the window reads, from the return's middle to
  as far again past J's ray, a cubic (Hermite) bridge across the beak meeting R and its slope at both ends (Bridge,
  bridge_of); it may stand over R past the beak, which only widens the window inside the outline. Blended in with the depth in from the outline over the outline band (blended: smoothstep from
  R on the outline to the bridge a band in), so the window still closes exactly on the outline and S meets Z there.
  The window stays open inside the outline while the band exceeds BLEND_PEAK times the bridge's depth under R (the
  blend takes back at most 1 / BLEND_PEAK of the depth in, at three quarters of the band).

API
    corner_rise(radius, ray, h) -> how much R's slope rises across the ray over the step h (0 when it falls)
    corner_fall(radius, ray, h) -> how much R's slope falls across the ray (0 when it rises)
    eased(radius_at, jump, x, span) -> R less E's ease at x past E's ray (radius_at once x reaches span)
    Bridge(start, width, r0, r1, d0, d1): .radius(off) the bridge's R at off past start (0 to width)
    bridge_of(radius, start, end, h) -> Bridge from bearing start to end, meeting R's value and slope there (R's slope
        at start from both sides, at end from past it)
    blended(radius_at, bridged, depth, band) -> the R the window reads depth in from the outline
"""
from __future__ import annotations

from typing import Callable, NamedTuple

Radius = Callable[[float], float]

BLEND_PEAK = 1.125        # the most smoothstep(u) takes back over u (at u = 3/4): 1 / max(u / (3u^2 - 2u^3))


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
    """The R the window reads depth in from the outline under a bridge: R on the outline, easing (smoothstep) to the
    bridge's R a band in and past it; R itself without a band."""
    if band <= 0.0 or depth <= 0.0:
        return radius_at
    u = min(1.0, depth / band)
    return radius_at - (radius_at - bridged) * u * u * (3.0 - 2.0 * u)
