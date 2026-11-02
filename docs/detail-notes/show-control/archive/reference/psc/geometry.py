"""Right-handed coordinates: +Y up; neutral optical direction -Z; radians."""
from __future__ import annotations
import math
from typing import Sequence

Vec3 = tuple[float, float, float]


def dot(a: Vec3, b: Vec3) -> float:
    return sum(x * y for x, y in zip(a, b))


def add(a: Vec3, b: Vec3) -> Vec3:
    return tuple(x + y for x, y in zip(a, b))  # type: ignore[return-value]


def sub(a: Vec3, b: Vec3) -> Vec3:
    return tuple(x - y for x, y in zip(a, b))  # type: ignore[return-value]


def scale(a: Vec3, k: float) -> Vec3:
    return tuple(x * k for x in a)  # type: ignore[return-value]


def norm(a: Vec3) -> float:
    return math.sqrt(dot(a, a))


def unit(a: Vec3) -> Vec3:
    n = norm(a)
    if not math.isfinite(n) or n < 1e-12:
        raise ValueError("Direction must be finite and nonzero")
    return scale(a, 1 / n)


def direction(pan: float, tilt: float) -> Vec3:
    return (math.sin(pan) * math.cos(tilt), math.sin(tilt), -math.cos(pan) * math.cos(tilt))


def _wrap_candidates(angle: float, limits: tuple[float, float]) -> list[float]:
    lo, hi = limits
    if not all(math.isfinite(v) for v in (angle, lo, hi)) or lo > hi:
        raise ValueError("Finite ordered limits required")
    tau = 2 * math.pi
    k0 = math.ceil((lo - angle - 1e-12) / tau)
    k1 = math.floor((hi - angle + 1e-12) / tau)
    if k1 - k0 > 10000:
        raise ValueError("Unreasonably broad mechanical range")
    return [angle + k * tau for k in range(k0, k1 + 1)]


def inverse_aim(target_direction: Vec3, previous: tuple[float, float],
                pan_limits: tuple[float, float], tilt_limits: tuple[float, float]) -> tuple[float, float] | None:
    """Return nearest reachable equivalent pan/tilt branch, or None.

    Inputs must already be in the mount's optical coordinate frame. At a vertical
    singularity preserve previous pan (clipped to the mechanical range).
    Never silently clamp an unreachable target into a different visible target.
    """
    x, y, z = unit(target_direction)
    if not all(math.isfinite(v) for v in previous):
        raise ValueError("Invalid previous pose")
    horizontal = math.hypot(x, z)
    if horizontal < 1e-10:
        p = min(max(previous[0], pan_limits[0]), pan_limits[1])
        choices = [(p, t) for t in _wrap_candidates(math.copysign(math.pi / 2, y), tilt_limits)]
    else:
        p, t = math.atan2(x, -z), math.atan2(y, horizontal)
        choices = []
        for pa, ti in ((p, t), (p + math.pi, math.pi - t)):
            for pan in _wrap_candidates(pa, pan_limits):
                for tilt in _wrap_candidates(ti, tilt_limits):
                    choices.append((pan, tilt))
    if not choices:
        return None
    return min(choices, key=lambda q: ((q[0] - previous[0]) ** 2 + (q[1] - previous[1]) ** 2, q))


def reflect(point: Vec3, plane_point: Vec3, normal: Vec3) -> Vec3:
    n = unit(normal)
    return sub(point, scale(n, 2 * dot(sub(point, plane_point), n)))


def ray_aabb(origin: Vec3, ray: Vec3, lower: Vec3, upper: Vec3, max_distance: float) -> float | None:
    """Nearest box intersection. Inside-origin returns exit, not zero."""
    d = unit(ray)
    if max_distance < 0 or not math.isfinite(max_distance) or any(a > b for a, b in zip(lower, upper)):
        raise ValueError("Invalid box or range")
    near, far = -math.inf, math.inf
    for o, v, lo, hi in zip(origin, d, lower, upper):
        if abs(v) < 1e-12:
            if o < lo or o > hi:
                return None
            continue
        a, b = (lo - o) / v, (hi - o) / v
        near, far = max(near, min(a, b)), min(far, max(a, b))
        if near > far:
            return None
    hit = near if near >= 0 else far
    return hit if 0 <= hit <= max_distance else None


def ring_phases(positions: Sequence[Vec3], center: Vec3 = (0, 0, 0)) -> list[float]:
    """Spatial azimuth, not rank; stable for a manifest even if renderers unload."""
    return [(math.atan2(p[2] - center[2], p[0] - center[0]) / (2 * math.pi)) % 1 for p in positions]


def ellipse_targets(count: int, radius_x: float, radius_z: float, height: float = 0,
                    resolution: int = 4096) -> list[Vec3]:
    """Approximate equal-arclength samples, avoiding ellipse angular bunching."""
    if count < 0 or radius_x <= 0 or radius_z <= 0 or resolution < 16:
        raise ValueError("Invalid ellipse")
    if count == 0:
        return []
    angles = [2 * math.pi * i / resolution for i in range(resolution + 1)]
    cumulative = [0.0]
    for a, b in zip(angles, angles[1:]):
        speed_a = math.hypot(radius_x * math.sin(a), radius_z * math.cos(a))
        speed_b = math.hypot(radius_x * math.sin(b), radius_z * math.cos(b))
        cumulative.append(cumulative[-1] + (b - a) * (speed_a + speed_b) / 2)
    import bisect
    out = []
    for i in range(count):
        distance = cumulative[-1] * i / count
        k = min(bisect.bisect_right(cumulative, distance) - 1, resolution - 1)
        fraction = (distance - cumulative[k]) / (cumulative[k + 1] - cumulative[k])
        angle = angles[k] + fraction * (angles[k + 1] - angles[k])
        out.append((radius_x * math.cos(angle), height, radius_z * math.sin(angle)))
    return out
