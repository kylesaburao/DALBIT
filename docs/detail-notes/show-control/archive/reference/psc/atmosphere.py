"""Art-directed density, conservative inter-zone mixing and analytic particles.

These are visual simulation references, NOT ventilation/physical safety models.
"""
from __future__ import annotations
import math
from .geometry import Vec3


def density_at(initial: float, source: float, loss: float, seconds: float) -> float:
    """Exact d(rho)/dt = source - loss*rho for a constant segment."""
    if not all(math.isfinite(x) and x >= 0 for x in (initial, source, loss, seconds)):
        raise ValueError("Nonnegative finite inputs required")
    if loss == 0:
        return initial + source * seconds
    decay = math.exp(-loss * seconds)
    return initial * decay + source * (-math.expm1(-loss * seconds)) / loss


def preparation_source(initial: float, desired: float, loss: float, seconds: float, cap: float) -> float:
    if seconds <= 0 or not all(math.isfinite(x) and x >= 0 for x in (initial, desired, loss, seconds, cap)):
        raise ValueError("Invalid preparation request")
    if loss == 0:
        source = (desired - initial) / seconds
    else:
        source = loss * (desired - initial * math.exp(-loss * seconds)) / (-math.expm1(-loss * seconds))
    return min(max(source, 0.0), cap)


def linear_solve(matrix: list[list[float]], rhs: list[float]) -> list[float]:
    """Partial-pivot Gaussian elimination for small reference zone systems."""
    n = len(rhs)
    if len(matrix) != n or any(len(row) != n for row in matrix):
        raise ValueError("Square matrix required")
    a = [list(row) + [value] for row, value in zip(matrix, rhs)]
    for i in range(n):
        pivot = max(range(i, n), key=lambda k: abs(a[k][i]))
        if abs(a[pivot][i]) < 1e-14:
            raise ValueError("Singular system")
        a[i], a[pivot] = a[pivot], a[i]
        divisor = a[i][i]
        for j in range(i, n + 1):
            a[i][j] /= divisor
        for k in range(n):
            if k != i:
                factor = a[k][i]
                for j in range(i, n + 1):
                    a[k][j] -= factor * a[i][j]
    return [row[-1] for row in a]


def mix_zones(densities: list[float], volumes: list[float], sources: list[float],
              losses: list[float], edges: list[tuple[int, int, float]], dt: float) -> list[float]:
    """Backward Euler. Edge conductance exchanges mass: g*(rho_j-rho_i).

    sources are concentration/time; masses are volume*density. Unconditional
    positivity for nonnegative inputs (up to float error); first-order temporal
    accuracy. Production graphs need sparse solves, not this dense reference.
    """
    n = len(densities)
    if any(len(x) != n for x in (volumes, sources, losses)) or dt < 0 or not math.isfinite(dt):
        raise ValueError("Inconsistent zones")
    for array in (densities, sources, losses):
        if not all(math.isfinite(x) and x >= 0 for x in array):
            raise ValueError("Nonnegative zone values required")
    if not all(math.isfinite(v) and v > 0 for v in volumes):
        raise ValueError("Positive volumes required")
    a = [[0.0] * n for _ in range(n)]
    rhs = [densities[i] + dt * sources[i] for i in range(n)]
    for i in range(n):
        a[i][i] = 1 + dt * losses[i]
    for i, j, g in edges:
        if i == j or not 0 <= i < n or not 0 <= j < n or g < 0 or not math.isfinite(g):
            raise ValueError("Invalid mixing edge")
        a[i][i] += dt * g / volumes[i]
        a[i][j] -= dt * g / volumes[i]
        a[j][j] += dt * g / volumes[j]
        a[j][i] -= dt * g / volumes[j]
    return linear_solve(a, rhs)


def optical_visibility(density: float, length: float, extinction: float) -> float:
    """1-exp(-optical depth), an artistic visibility proxy, not full scattering."""
    if not all(math.isfinite(x) and x >= 0 for x in (density, length, extinction)):
        raise ValueError("Invalid optical depth")
    return -math.expm1(-density * length * extinction)


def particle_position(origin: Vec3, velocity: Vec3, acceleration: Vec3, drag: float, age: float) -> Vec3:
    """Exact position for constant acceleration and linear drag; age in seconds."""
    if drag < 0 or age < 0 or not math.isfinite(drag + age):
        raise ValueError("Invalid drag/age")
    if drag < 1e-10:
        return tuple(p + v * age + a * age * age / 2 for p, v, a in zip(origin, velocity, acceleration))  # type: ignore[return-value]
    coefficient = -math.expm1(-drag * age) / drag
    return tuple(p + a / drag * age + (v - a / drag) * coefficient
                 for p, v, a in zip(origin, velocity, acceleration))  # type: ignore[return-value]
