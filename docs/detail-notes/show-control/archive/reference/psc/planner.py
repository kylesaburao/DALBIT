"""Small exact dynamic program illustrating scene selection with reserves."""
from __future__ import annotations
from dataclasses import dataclass
import math


@dataclass(frozen=True)
class Scene:
    id: str
    energy: float
    fluidity: float
    rare: bool = False


def scene_score(scene: Scene, features: dict[str, float]) -> float:
    """Proposed artistic scoring, not a learned or validated psychological model."""
    return -(2.0 * (scene.energy - features.get("energy", 0.5)) ** 2
             + (scene.fluidity - features.get("fluidity", 0.5)) ** 2)


def plan_scenes(features: list[dict[str, float]], scenes: list[Scene],
                transition_costs: dict[tuple[str, str], float | None] | None = None,
                rare_budget: int = 1, max_repeat: int = 2,
                repetition_penalty: float = 0.15) -> tuple[list[str], float]:
    """Forbidden transitions have explicit None; omitted transitions cost zero.

    State=(previous ID, consecutive run length, rare count). All phrase positions
    are compiled, so seek/join does not restart selection history. Constraints
    such as longer cooldowns need additional state; see architecture document.
    """
    if not scenes or rare_budget < 0 or max_repeat < 1 or repetition_penalty < 0:
        raise ValueError("Invalid planner configuration")
    if len({s.id for s in scenes}) != len(scenes):
        raise ValueError("Duplicate scene IDs")
    transition_costs = transition_costs or {}
    states: dict[tuple[str, int, int], tuple[float, tuple[str, ...]]] = {("", 0, 0): (0.0, ())}
    for feature in features:
        next_states: dict[tuple[str, int, int], tuple[float, tuple[str, ...]]] = {}
        for (previous, run, rare), (score, path) in sorted(states.items()):
            for scene in sorted(scenes, key=lambda s: s.id):
                new_run = run + 1 if previous == scene.id else 1
                new_rare = rare + int(scene.rare)
                transition = transition_costs.get((previous, scene.id), 0.0)
                if transition is None or new_run > max_repeat or new_rare > rare_budget:
                    continue
                if not math.isfinite(transition) or transition < 0:
                    raise ValueError("Invalid transition cost")
                value = score + scene_score(scene, feature) - transition
                if previous == scene.id:
                    value -= repetition_penalty
                candidate = (value, path + (scene.id,))
                key = (scene.id, new_run, new_rare)
                incumbent = next_states.get(key)
                if incumbent is None or candidate[0] > incumbent[0] or (candidate[0] == incumbent[0] and candidate[1] < incumbent[1]):
                    next_states[key] = candidate
        states = next_states
        if not states:
            raise ValueError("No feasible scene sequence; caller must apply fallback policy")
    best = min(states.values(), key=lambda result: (-result[0], result[1]))
    return list(best[1]), best[0]
