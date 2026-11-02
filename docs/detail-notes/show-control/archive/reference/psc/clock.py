"""Canonical beat interpolation, transport and explicit transient semantics."""
from __future__ import annotations
from bisect import bisect_right
from dataclasses import dataclass
import math
from typing import Iterable


def _finite(value: float) -> float:
    if not math.isfinite(value):
        raise ValueError("Expected a finite value")
    return value


@dataclass(frozen=True)
class BeatMap:
    """Strictly increasing time knots, each one musical beat apart.

    The piecewise-linear phase is appropriate for event lookup. Its derivative
    jumps at knots; motor paths must be validated in seconds, not assumed smooth.
    No extrapolation: outside the map is held at the nearest valid endpoint.
    """
    times: tuple[float, ...]
    first_beat: float = 0.0

    def __post_init__(self) -> None:
        if len(self.times) < 2:
            raise ValueError("At least two beat knots required")
        _finite(self.first_beat)
        for value in self.times:
            _finite(value)
        if any(b <= a for a, b in zip(self.times, self.times[1:])):
            raise ValueError("Beat times must be strictly increasing")

    def beat_at(self, time: float) -> float:
        _finite(time)
        if time <= self.times[0]:
            return self.first_beat
        if time >= self.times[-1]:
            return self.first_beat + len(self.times) - 1
        i = bisect_right(self.times, time) - 1
        return self.first_beat + i + (time - self.times[i]) / (self.times[i + 1] - self.times[i])

    def time_at(self, beat: float) -> float:
        _finite(beat)
        x = min(max(beat - self.first_beat, 0.0), len(self.times) - 1.0)
        i = min(int(x), len(self.times) - 2)
        return self.times[i] + (x - i) * (self.times[i + 1] - self.times[i])


@dataclass(frozen=True)
class Transport:
    epoch: int
    revision: int
    server_anchor: float
    song_anchor: float
    rate: float = 1.0
    paused: bool = False

    def __post_init__(self) -> None:
        for value in (self.server_anchor, self.song_anchor, self.rate):
            _finite(value)
        if self.rate <= 0 or self.epoch < 0 or self.revision < 0:
            raise ValueError("Invalid transport")

    def position(self, server_time: float) -> float:
        _finite(server_time)
        if self.paused:
            return self.song_anchor
        return self.song_anchor + (server_time - self.server_anchor) * self.rate


@dataclass(frozen=True)
class Event:
    id: str
    time: float
    max_late: float = 0.1

    def __post_init__(self) -> None:
        if not self.id or self.max_late < 0:
            raise ValueError("Invalid event")
        _finite(self.time)
        _finite(self.max_late)


class EventCursor:
    """Forward playback crosses (previous, current]; join/seek do not replay.

    A new epoch (track change, loop or seek) clears deduplication. An explicit
    reset at t=-epsilon is needed to fire events at t=0 on an intentional start.
    Pause does not reset. Expired late events are consumed, not replayed later.
    """
    def __init__(self, events: Iterable[Event]) -> None:
        self.events = tuple(sorted(events, key=lambda e: (e.time, e.id)))
        if len({e.id for e in self.events}) != len(self.events):
            raise ValueError("Duplicate event ID")
        self.times = tuple(e.time for e in self.events)
        self.epoch: int | None = None
        self.previous: float | None = None
        self.seen: set[str] = set()

    def reset(self, epoch: int, position: float) -> None:
        _finite(position)
        self.epoch, self.previous = epoch, position
        self.seen.clear()

    def advance(self, epoch: int, position: float, discontinuity: bool = False) -> list[Event]:
        _finite(position)
        if discontinuity or self.epoch != epoch or self.previous is None or position < self.previous:
            self.reset(epoch, position)
            return []
        start = bisect_right(self.times, self.previous)
        end = bisect_right(self.times, position)
        result = []
        for event in self.events[start:end]:
            if event.id not in self.seen:
                self.seen.add(event.id)
                if position - event.time <= event.max_late + 1e-12:
                    result.append(event)
        self.previous = position
        return result


def keyed_u32(*parts: str | int) -> int:
    """FNV-1a over UTF-8 fields with a 4-byte big-endian length prefix.

    Algorithm is for reproducible artistic variation, NOT authentication. Parts
    must use canonical decimal integer text; don't pass locale-formatted floats.
    """
    value = 2166136261
    for part in parts:
        if not isinstance(part, (str, int)):
            raise TypeError("Key fields must be strings or integers")
        encoded = str(part).encode("utf-8")
        payload = len(encoded).to_bytes(4, "big") + encoded
        for byte in payload:
            value = ((value ^ byte) * 16777619) & 0xFFFFFFFF
    return value


def keyed_unit(*parts: str | int) -> float:
    return keyed_u32(*parts) / 4294967296.0
