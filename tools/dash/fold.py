"""The folded check-in state: every event seen, by id, and the tasks and needs-user items derived from them.

A task is derived from its own events in events.sort_key order (each task's list is kept sorted as events arrive), so
the result depends only on the set of events, never on their arrival order (journal tail and notify race, and writers
interleave). An id already seen is a no-op, so replay and a notify of a line the tail already read change nothing. A
batch of events derives each task it touches once.

A task's state is STATE_RUNNING after its start, STATE_BLOCKED after a block until the next step, and STATE_DONE_PASS or
STATE_DONE_FAIL after its done, which ends it: a later step, block or note leaves the done in place, and only a later
start opens the task again. A task with events but no start yet is shown under its writer with no title. Times stay as
the events' own `t` strings: elapsed and age are the page's to compute, so the state holds no clock.
"""
from __future__ import annotations

import bisect

import events as ev

STATE_RUNNING = "running"
STATE_BLOCKED = "blocked"
STATE_DONE_PASS = "done-pass"
STATE_DONE_FAIL = "done-fail"
DONE_STATES = {ev.RESULT_PASS: STATE_DONE_PASS, ev.RESULT_FAIL: STATE_DONE_FAIL}
NOTES_KEPT = 5
START_FIELDS = ("owner", "title", "pid", "log", "expect_s", "cwd", "branch", "host_pid")


def _new_task(name: str, writer: str) -> dict:
    task = dict.fromkeys(START_FIELDS)
    task.update(task=name, writer=writer, owner=writer, title="", state=STATE_RUNNING, stage=None, n=None, total=None,
                started=None, updated=None, ended=None, result=None, sha=None, reason=None, notes=[], events=0)
    return task


def _apply_start(task: dict, event: dict) -> None:
    for field in START_FIELDS:
        task[field] = event.get(field)
    task.update(writer=event["writer"], state=STATE_RUNNING, started=event["t"], stage=None, n=None, total=None,
                ended=None, result=None, sha=None, reason=None)


def _apply(task: dict, event: dict) -> None:
    kind = event["kind"]
    done = task["ended"] is not None
    if kind == ev.KIND_START:
        _apply_start(task, event)
    elif kind == ev.KIND_NOTE:
        task["notes"] = (task["notes"] + [{"t": event["t"], "text": event["text"]}])[-NOTES_KEPT:]
    elif done:
        return
    elif kind == ev.KIND_STEP:
        task.update(state=STATE_RUNNING, stage=event["stage"], n=event["n"], total=event["total"], reason=None)
    elif kind == ev.KIND_BLOCK:
        task.update(state=STATE_BLOCKED, reason=event["reason"])
    elif kind == ev.KIND_DONE:
        task.update(state=DONE_STATES[event["result"]], result=event["result"], ended=event["t"],
                    sha=event.get("sha"), reason=None)


def derive_task(name: str, ordered: list) -> dict:
    """The task called name from its events in events.sort_key order."""
    task = _new_task(name, ordered[0]["writer"])
    for event in ordered:
        _apply(task, event)
        task["updated"] = event["t"]
    task["events"] = len(ordered)
    return task


def derive_needs(ordered: list) -> list:
    """The open needs-user items, oldest first, from the needs-user kinds in events.sort_key order: each needs-user line
    until a later needs-user-clear of its nid."""
    items = {}
    for event in ordered:
        if event["kind"] == ev.KIND_NEEDS:
            items[event["nid"]] = {"nid": event["nid"], "writer": event["writer"], "t": event["t"],
                                   "text": event["text"]}
        else:
            items.pop(event["nid"], None)
    return list(items.values())


class Fold:
    """Every event seen, by id, with the derived tasks and needs-user items kept current. Not thread-safe: its owner
    (hub.Hub) locks around it."""

    def __init__(self) -> None:
        self.events: dict = {}
        self._by_task: dict = {}   # task id -> [(sort key, event)], sorted
        self._needs: list = []     # [(sort key, event)] of the needs-user kinds, sorted
        self.tasks: dict = {}
        self.needs_user: list = []

    def add_many(self, new_events: list) -> tuple:
        """Adds parsed events (seen ids are no-ops). Returns (the new events, the task ids they changed in order,
        whether the needs-user items changed)."""
        applied, touched, needs = [], {}, False
        for event in new_events:
            if event["id"] in self.events:
                continue
            self.events[event["id"]] = event
            applied.append(event)
            entry = (ev.sort_key(event), event)  # the key is unique per (writer, seq), so events are never compared
            if event["kind"] in ev.NEEDS_KINDS:
                bisect.insort(self._needs, entry)
                needs = True
            else:
                bisect.insort(self._by_task.setdefault(event["task"], []), entry)
                touched[event["task"]] = None
        for name in touched:
            self.tasks[name] = derive_task(name, [e for _, e in self._by_task[name]])
        if needs:
            self.needs_user = derive_needs([e for _, e in self._needs])
        return applied, list(touched), needs

    def add(self, event: dict) -> bool:
        """Adds one parsed event; False when its id was already seen."""
        return bool(self.add_many([event])[0])
