"""The folded check-in state: every event seen, by id, and the tasks and needs-user items derived from them.

A task is derived from its own events sorted by events.sort_key, so the result depends only on the set of events, never
on their arrival order (journal tail and notify race, and writers interleave). An id already seen is a no-op, so replay
and a notify of a line the tail already read change nothing.

A task's state is STATE_RUNNING after its start, STATE_BLOCKED after a block until the next step, and STATE_DONE_PASS or
STATE_DONE_FAIL after its done, which ends it: a later step, block or note leaves the done in place, and only a later
start opens the task again. A task with events but no start yet is shown under its writer with no title. Times stay as
the events' own `t` strings: elapsed and age are the page's to compute, so the state holds no clock.
"""
from __future__ import annotations

import events as ev

STATE_RUNNING = "running"
STATE_BLOCKED = "blocked"
STATE_DONE_PASS = "done-pass"
STATE_DONE_FAIL = "done-fail"
DONE_STATES = {ev.RESULT_PASS: STATE_DONE_PASS, ev.RESULT_FAIL: STATE_DONE_FAIL}
NOTES_KEPT = 5
CHANGED_TASK = "task"
CHANGED_NEEDS = "needs"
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


def derive_task(name: str, task_events: list) -> dict:
    """The task called name from its events (any order)."""
    ordered = sorted(task_events, key=ev.sort_key)
    task = _new_task(name, ordered[0]["writer"])
    for event in ordered:
        _apply(task, event)
        task["updated"] = event["t"]
    task["events"] = len(ordered)
    return task


def derive_needs(needs_events: list) -> list:
    """The open needs-user items, oldest first: each needs-user line until a later needs-user-clear of its nid."""
    items = {}
    for event in sorted(needs_events, key=ev.sort_key):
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
        self._by_task: dict = {}
        self._needs_events: list = []
        self.tasks: dict = {}
        self.needs_user: list = []

    def add(self, event: dict) -> tuple | None:
        """Adds a parsed event. Returns what it changed, (CHANGED_TASK, task name) or (CHANGED_NEEDS, None), or None
        when its id was already seen."""
        if event["id"] in self.events:
            return None
        self.events[event["id"]] = event
        if event["kind"] in ev.NEEDS_KINDS:
            self._needs_events.append(event)
            self.needs_user = derive_needs(self._needs_events)
            return (CHANGED_NEEDS, None)
        name = event["task"]
        self._by_task.setdefault(name, []).append(event)
        self.tasks[name] = derive_task(name, self._by_task[name])
        return (CHANGED_TASK, name)
