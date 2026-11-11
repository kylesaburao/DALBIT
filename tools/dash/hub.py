"""The server's state behind one lock, and its Server-Sent Events subscribers.

The state (what GET /state returns and the page shows):
    tasks       task id -> the folded task (fold.py)
    needs_user  the open needs-user items, oldest first
    journals    writer -> {offset, malformed, resets, pending} (journal.Health)
    server      {started, snapshot (how the state was restored), notify_rejected}
    parts       the observed parts other modules set by key (set_part), each pushed when its value changes

Each change goes to every subscriber as one SSE message: `task` with {task, value} for a changed task, `part` with
{key, value} for any other top-level key, and `state` with the whole state when the subscriber connects. subscribe()
captures the whole state and registers the subscriber under the lock, so no change falls between them. Messages are
queued (Subscriber.queue, at most QUEUE_MAX); a subscriber whose queue is full is marked dropped, and its handler closes
the stream so the page reconnects and reads the whole state again. No socket is written under the lock.

on_event callbacks run after each new event is applied (outside the lock), with the event.
"""
from __future__ import annotations

import json
import queue
import threading
from dataclasses import asdict

import fold
import journal

QUEUE_MAX = 1000
MESSAGE = "event: {name}\ndata: {data}\n\n"
EVENT_STATE = "state"
EVENT_TASK = "task"
EVENT_PART = "part"
KEY_TASKS = "tasks"
KEY_NEEDS = "needs_user"
KEY_JOURNALS = "journals"
KEY_SERVER = "server"
FOLDED_KEYS = (KEY_TASKS, KEY_NEEDS, KEY_JOURNALS)


def message(name: str, data: object) -> str:
    return MESSAGE.format(name=name, data=json.dumps(data, separators=(",", ":")))


class Subscriber:
    def __init__(self) -> None:
        self.queue: queue.Queue = queue.Queue(maxsize=QUEUE_MAX)
        self.dropped = False


class Hub:
    def __init__(self, server_info: dict) -> None:
        self.lock = threading.Lock()
        self.fold = fold.Fold()
        self.health: dict = {}
        self.server = dict(server_info, notify_rejected=0)
        self.parts: dict = {}
        self.dirty = False   # a change not yet in the snapshot
        self.on_event: list = []
        self._subscribers: set = set()

    # The state

    def _state(self) -> dict:
        state = {KEY_TASKS: self.fold.tasks, KEY_NEEDS: self.fold.needs_user,
                 KEY_JOURNALS: {w: asdict(h) for w, h in self.health.items()}, KEY_SERVER: self.server}
        state.update(self.parts)
        return state

    def state_json(self) -> str:
        with self.lock:
            return json.dumps(self._state(), separators=(",", ":"), sort_keys=True)

    def folded(self) -> dict:
        """The parts of the state the journals alone decide (what `--once` prints)."""
        with self.lock:
            state = self._state()
            return json.loads(json.dumps({k: state[k] for k in FOLDED_KEYS}))

    # Changes

    def _broadcast(self, text: str) -> None:
        for sub in list(self._subscribers):
            try:
                sub.queue.put_nowait(text)
            except queue.Full:
                sub.dropped = True
                self._subscribers.discard(sub)

    def _apply_locked(self, new_events: list) -> list:
        applied, tasks, needs = [], [], False
        for event in new_events:
            change = self.fold.add(event)
            if change is None:
                continue
            applied.append(event)
            if change[0] == fold.CHANGED_NEEDS:
                needs = True
            elif change[1] not in tasks:
                tasks.append(change[1])
        for name in tasks:
            self._broadcast(message(EVENT_TASK, {"task": name, "value": self.fold.tasks[name]}))
        if needs:
            self._broadcast(message(EVENT_PART, {"key": KEY_NEEDS, "value": self.fold.needs_user}))
        self.dirty = self.dirty or bool(applied)
        return applied

    def _after(self, applied: list) -> None:
        for event in applied:
            for callback in self.on_event:
                callback(event)

    def apply(self, new_events: list) -> int:
        """Applies parsed events (seen ids are no-ops); returns how many were new."""
        with self.lock:
            applied = self._apply_locked(new_events)
        self._after(applied)
        return len(applied)

    def apply_chunk(self, chunk: journal.Chunk) -> int:
        """Applies a journal read and records the journal's health after it, together."""
        with self.lock:
            applied = self._apply_locked(chunk.events)
            if self.health.get(chunk.writer) != chunk.health:
                self.health[chunk.writer] = chunk.health
                self.dirty = True
                self._broadcast(message(EVENT_PART, {"key": KEY_JOURNALS,
                                                     "value": {w: asdict(h) for w, h in self.health.items()}}))
        self._after(applied)
        return len(applied)

    def reject_notify(self) -> None:
        with self.lock:
            self.server["notify_rejected"] += 1
            self._broadcast(message(EVENT_PART, {"key": KEY_SERVER, "value": self.server}))

    def set_part(self, key: str, value: object) -> None:
        """Sets an observed top-level part; subscribers get it only when it changed."""
        with self.lock:
            if self.parts.get(key) == value:
                return
            self.parts[key] = value
            self._broadcast(message(EVENT_PART, {"key": key, "value": value}))

    # Snapshot and subscribers

    def capture(self) -> tuple:
        """(health copy, events) as of now, taken together, and clears dirty."""
        with self.lock:
            self.dirty = False
            return dict(self.health), list(self.fold.events.values())

    def restore(self, health: dict, seen: list) -> None:
        with self.lock:
            self.health = dict(health)
            self._apply_locked(seen)
            self.dirty = False

    def subscribe(self) -> tuple:
        """(subscriber, the whole state as a `state` message), registered together."""
        sub = Subscriber()
        with self.lock:
            self._subscribers.add(sub)
            text = message(EVENT_STATE, self._state())
        return sub, text

    def unsubscribe(self, sub: Subscriber) -> None:
        with self.lock:
            self._subscribers.discard(sub)
