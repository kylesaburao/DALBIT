"""Cardinality-independent spatial fields and distinct brightness envelopes."""
from __future__ import annotations
import math
from .geometry import Vec3, add
from .motion import smooth5
from .clock import keyed_unit


def orbit(center: Vec3, radii: tuple[float, float], phase: float, height: float = 0.0) -> Vec3:
    a = 2 * math.pi * phase
    return add(center, (radii[0] * math.cos(a), height, radii[1] * math.sin(a)))


def figure_eight(center: Vec3, radii: tuple[float, float], phase: float) -> Vec3:
    a = 2 * math.pi * phase
    return add(center, (radii[0] * math.sin(a), 0.0, radii[1] * math.sin(2 * a)))


def traveling_wave(coordinate: float, beat: float, period: float, cycles: float = 1.0) -> float:
    if period <= 0:
        raise ValueError("Period must be positive")
    return math.sin(2 * math.pi * (beat / period - cycles * coordinate))


def pulse(beat: float, every: float, width: float, phase: float = 0.0,
          base: float = 0.0, peak: float = 1.0) -> float:
    """Finite smooth pulse, zero slope at both ends. Not a flash-safety guarantee."""
    if every <= 0 or not 0 < width <= every or not 0 <= base <= peak <= 1:
        raise ValueError("Invalid pulse parameters")
    x = (beat - phase) % every
    if x >= width:
        return base
    envelope = math.sin(math.pi * x / width) ** 2
    return base + (peak - base) * envelope


def decay_pulse(beat: float, every: float, tau: float, phase: float = 0.0) -> float:
    if every <= 0 or tau <= 0:
        raise ValueError("Positive interval and decay required")
    return math.exp(-((beat - phase) % every) / tau)


def laser_fan(count: int, spread: float, center_pan: float, tilt: float) -> list[tuple[float, float]]:
    """Heterogeneous projector ray counts, including zero and one."""
    if count < 0 or spread < 0:
        raise ValueError("Invalid laser fan")
    if count == 0:
        return []
    return [(center_pan + spread * ((i / (count - 1) if count > 1 else 0.5) - 0.5), tilt)
            for i in range(count)]


def ring_distance(a: float, b: float) -> float:
    d = abs((a - b) % 1.0)
    return min(d, 1.0 - d)


def halo_lobe(coordinate: float, phase: float, width: float) -> float:
    if width <= 0:
        raise ValueError("Positive lobe width required")
    return math.exp(-0.5 * (ring_distance(coordinate, phase) / width) ** 2)


def smooth_noise(key: str, time: float, interval: float) -> float:
    """Seekable C2 value noise; no accumulated PRNG state or frame dependence."""
    if interval <= 0:
        raise ValueError("Positive noise interval required")
    index = math.floor(time / interval)
    a, b = keyed_unit(key, index), keyed_unit(key, index + 1)
    weight = smooth5(time / interval - index)
    return a + (b - a) * weight
