"""Deterministic bundle-level greedy budgets and a conservative flash scheduler."""
from __future__ import annotations
from collections import deque
from dataclasses import dataclass
import math


@dataclass(frozen=True)
class Bundle:
    id: str
    utility: float
    costs: dict[str, float]
    members: tuple[str, ...] = ()


def allocate(bundles: list[Bundle], capacities: dict[str, float]) -> list[Bundle]:
    """Preserve whole pairs/groups. Heuristic, not an optimal multidimensional knapsack.

    Costs use measurable resource units, not an arbitrary universal GPU number.
    Unknown resource keys are rejected. A resource with zero capacity cannot be
    consumed. Sort order is deterministic; visibility utility may differ locally.
    """
    if len({b.id for b in bundles}) != len(bundles):
        raise ValueError("Duplicate bundle ID")
    if not all(math.isfinite(x) and x >= 0 for x in capacities.values()):
        raise ValueError("Invalid capacities")
    for b in bundles:
        if not math.isfinite(b.utility) or b.utility < 0:
            raise ValueError("Invalid utility")
        if any(k not in capacities or not math.isfinite(v) or v < 0 for k, v in b.costs.items()):
            raise ValueError("Invalid resource cost")
    def priority(b: Bundle) -> tuple[float, str]:
        cost = sum(value / capacities[key] if capacities[key] > 0 else (math.inf if value > 0 else 0)
                   for key, value in b.costs.items())
        return (-b.utility / max(cost, 1e-12), b.id)
    remaining = dict(capacities)
    result = []
    for bundle in sorted(bundles, key=priority):
        if all(value <= remaining[key] + 1e-12 for key, value in bundle.costs.items()):
            result.append(bundle)
            for key, value in bundle.costs.items():
                remaining[key] -= value
    return result


def flash_schedule(times: list[float], maximum: int = 3, window: float = 1.0) -> list[float]:
    """Count aggregate flash-cluster starts in (t-window,t].

    This is only a conservative planning guard. It is NOT a WCAG evaluator, and
    does not capture luminance, red flash, moving beams or screen-space area.
    Simultaneous requests are one cluster; gate fade duration is a separate rule.
    """
    if maximum < 0 or window <= 0 or not math.isfinite(window):
        raise ValueError("Invalid flash window")
    if not all(math.isfinite(t) for t in times):
        raise ValueError("Invalid flash time")
    accepted: list[float] = []
    active: deque[float] = deque()
    for time in sorted(set(times)):
        while active and active[0] <= time - window + 1e-12:
            active.popleft()
        if len(active) < maximum:
            active.append(time)
            accepted.append(time)
    return accepted
