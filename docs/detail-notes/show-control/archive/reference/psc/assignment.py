"""Rectangular minimum-cost matching with explicit unassigned outcomes."""
from __future__ import annotations
import math
from typing import Sequence


def hungarian(costs: Sequence[Sequence[float]]) -> list[int]:
    """Dense O(n^2*m) reference for n<=m. Returns one column per row.

    Finite costs only; caller uses solve_optional for forbidden edges. Stable
    iteration breaks exact ties by column index. Not intended per render frame.
    """
    n = len(costs)
    if n == 0:
        return []
    m = len(costs[0])
    if m < n or any(len(row) != m for row in costs):
        raise ValueError("Rectangular matrix must have columns >= rows")
    if not all(math.isfinite(x) for row in costs for x in row):
        raise ValueError("Costs must be finite")
    u, v = [0.0] * (n + 1), [0.0] * (m + 1)
    p, way = [0] * (m + 1), [0] * (m + 1)
    for i in range(1, n + 1):
        p[0] = i
        minimum, used = [math.inf] * (m + 1), [False] * (m + 1)
        j0 = 0
        while True:
            used[j0] = True
            i0, delta, j1 = p[j0], math.inf, 0
            for j in range(1, m + 1):
                if not used[j]:
                    current = costs[i0 - 1][j - 1] - u[i0] - v[j]
                    if current < minimum[j]:
                        minimum[j], way[j] = current, j0
                    if minimum[j] < delta:
                        delta, j1 = minimum[j], j
            for j in range(m + 1):
                if used[j]:
                    u[p[j]] += delta
                    v[j] -= delta
                else:
                    minimum[j] -= delta
            j0 = j1
            if p[j0] == 0:
                break
        while True:
            j1 = way[j0]
            p[j0] = p[j1]
            j0 = j1
            if j0 == 0:
                break
    assignment = [-1] * n
    for j in range(1, m + 1):
        if p[j] != 0:
            assignment[p[j] - 1] = j - 1
    return assignment


def solve_optional(costs: Sequence[Sequence[float | None]], unassigned_cost: float) -> list[int | None]:
    """Each row gets a real column or its own dummy option; None forbids an edge."""
    if not math.isfinite(unassigned_cost) or unassigned_cost < 0:
        raise ValueError("Unassigned cost must be finite and nonnegative")
    n = len(costs)
    if n == 0:
        return []
    m = len(costs[0])
    if any(len(row) != m for row in costs):
        raise ValueError("Ragged matrix")
    finite = [x for row in costs for x in row if x is not None]
    if not all(math.isfinite(x) and x >= 0 for x in finite):
        raise ValueError("Optional matching uses finite nonnegative costs")
    forbidden = (max(finite + [unassigned_cost, 1.0]) + 1.0) * (n + 1)
    matrix = [[forbidden if x is None else x for x in row] + [unassigned_cost] * n for row in costs]
    result = hungarian(matrix)
    return [j if j < m and costs[i][j] is not None else None for i, j in enumerate(result)]
