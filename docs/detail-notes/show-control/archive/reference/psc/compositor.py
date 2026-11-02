"""Scalar channel authority; direction channels use a separate single owner."""
from __future__ import annotations
from dataclasses import dataclass
import math


@dataclass(frozen=True)
class Layer:
    id: str
    priority: int
    operation: str
    value: float


def compose_scalar(base: float, layers: list[Layer], hard_max: float = 1.0,
                   accessibility_max: float = 1.0) -> float:
    if not all(math.isfinite(x) and x >= 0 for x in (base, hard_max, accessibility_max)):
        raise ValueError("Invalid scalar limits")
    if len({x.id for x in layers}) != len(layers):
        raise ValueError("Duplicate layer IDs")
    cap = min(hard_max, accessibility_max)
    value = base
    for layer in sorted(layers, key=lambda x: (x.priority, x.id)):
        if not math.isfinite(layer.value) or layer.value < 0:
            raise ValueError("Invalid layer value")
        if layer.operation == "replace":
            value = layer.value
        elif layer.operation == "multiply":
            value *= layer.value
        elif layer.operation == "add":
            value += layer.value
        elif layer.operation == "cap":
            cap = min(cap, layer.value)
        else:
            raise ValueError("Unknown layer operation")
    return min(max(value, 0.0), cap)
