"""Seekable rest-to-rest quintic motion and analytic periodic limits."""
from __future__ import annotations
from dataclasses import dataclass
import math


def smooth5(u: float) -> float:
    u = min(max(u, 0.0), 1.0)
    return 10 * u ** 3 - 15 * u ** 4 + 6 * u ** 5


def minimum_duration(distance: float, vmax: float, amax: float, jmax: float | None = None) -> float:
    """Exact derivative bounds for the specific quintic profile, not time-optimal control."""
    if not all(math.isfinite(x) for x in (distance, vmax, amax)) or vmax <= 0 or amax <= 0:
        raise ValueError("Positive finite limits required")
    d = abs(distance)
    result = max(1.875 * d / vmax, math.sqrt((10 / math.sqrt(3)) * d / amax))
    if jmax is not None:
        if not math.isfinite(jmax) or jmax <= 0:
            raise ValueError("Positive jerk limit required")
        result = max(result, (60 * d / jmax) ** (1 / 3))
    return result


@dataclass(frozen=True)
class AxisTransition:
    start: float
    end: float
    start_time: float
    duration: float

    def __post_init__(self) -> None:
        if not all(math.isfinite(x) for x in (self.start, self.end, self.start_time, self.duration)):
            raise ValueError("Finite transition required")
        if self.duration < 0 or (self.duration == 0 and self.start != self.end):
            raise ValueError("Nonzero travel needs positive duration")

    def sample(self, time: float) -> tuple[float, float, float, float]:
        """Position, velocity, acceleration, jerk. Exact endpoints use one-sided jerk."""
        if not math.isfinite(time):
            raise ValueError("Finite sample time required")
        if self.duration == 0 or time < self.start_time:
            return self.start, 0.0, 0.0, 0.0
        if time > self.start_time + self.duration:
            return self.end, 0.0, 0.0, 0.0
        u = min(max((time - self.start_time) / self.duration, 0.0), 1.0)
        d, t = self.end - self.start, self.duration
        return (self.start + d * smooth5(u),
                d * (30 * u ** 2 - 60 * u ** 3 + 30 * u ** 4) / t,
                d * (60 * u - 180 * u ** 2 + 120 * u ** 3) / t ** 2,
                d * (60 - 360 * u + 360 * u ** 2) / t ** 3)


def sinusoid_period(amplitude: float, vmax: float, amax: float, jmax: float | None = None) -> float:
    if not all(math.isfinite(x) for x in (amplitude, vmax, amax)) or vmax <= 0 or amax <= 0:
        raise ValueError("Invalid motion limits")
    a = abs(amplitude)
    result = max(2 * math.pi * a / vmax, 2 * math.pi * math.sqrt(a / amax))
    if jmax is not None:
        if jmax <= 0 or not math.isfinite(jmax):
            raise ValueError("Invalid jerk limit")
        result = max(result, 2 * math.pi * (a / jmax) ** (1 / 3))
    return result
