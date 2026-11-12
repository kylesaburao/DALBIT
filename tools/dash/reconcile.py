"""The reconciler's rules (brief 63 item 4), pure: what the check-ins say against what the server observes.

flags() marks each open task (running or blocked, no done) with, in this order:
    FLAG_LOST     its start gave a pid and that process is gone
    FLAG_LANDED   landed, not closed: its branch (never main itself) has work of its own since the task's start and
                  its head is on main or origin/main (watch.Watch decides: a branch made at main, or fast-forwarded
                  to it, has its head on main with no work of its own)
    FLAG_OVERDUE  its start gave expect_s and that long has passed since the start
The flags are an overlay: the folded tasks are never changed, so a late done clears them on the next pass.

unclaimed() lists the heavy runs no open task accounts for. A heavy run is a process holding a machine-lock slot (its
holder line names its pid, worktree and start) or one whose command runs a HEAVY_SCRIPTS script with an INTERPRETER
(so an editor or a grep naming the script is not one); a heavy process under
another heavy one is part of that one. An open task accounts for a run when its pid is the run's pid or an ancestor's,
when its log path is in the run's command line, or when its cwd is the worktree a slot holder line names.
"""
from __future__ import annotations

import os

import events as ev
import fold

FLAG_LOST = "lost"
FLAG_LANDED = "landed-not-closed"
FLAG_OVERDUE = "overdue"
OPEN_STATES = (fold.STATE_RUNNING, fold.STATE_BLOCKED)
HEAVY_SCRIPTS = ("seoul_plan.py", "run_suites.py", "code_quality_test.py")
INTERPRETER = "python"
COMMAND_SHOWN = 200
SOURCE_SLOT = "slot"
SOURCE_PS = "ps"


def open_tasks(tasks: dict) -> list:
    return [t for t in tasks.values() if t["state"] in OPEN_STATES]


def flags(tasks: dict, now: float, alive, landed) -> dict:
    """task id -> its flags, for the open tasks that have any. alive(pid) and landed(task) are the observations."""
    out = {}
    for task in open_tasks(tasks):
        found = []
        if task["pid"] is not None and not alive(task["pid"]):
            found.append(FLAG_LOST)
        if task["branch"] and task["started"] and landed(task):
            found.append(FLAG_LANDED)
        if task["expect_s"] is not None and task["started"] and now - ev.epoch(task["started"]) > task["expect_s"]:
            found.append(FLAG_OVERDUE)
        if found:
            out[task["task"]] = found
    return out


def ancestors(pid: int, procs: dict) -> list:
    """pid and its ancestors in procs (pid -> (ppid, command)), nearest first."""
    chain, seen = [], set()
    while pid in procs and pid not in seen:
        chain.append(pid)
        seen.add(pid)
        pid = procs[pid][0]
    return chain or [pid]


def is_heavy(command: str) -> bool:
    return INTERPRETER in command and any(script in command for script in HEAVY_SCRIPTS)


def heavy_runs(holders: list, procs: dict) -> list:
    """The heavy runs: slot holders (dicts with pid, cwd, since) and HEAVY_SCRIPTS processes, each folded into its
    top-most heavy ancestor, one entry per run with its slot count."""
    heavy_pids = {pid for pid, (_, command) in procs.items() if is_heavy(command)}
    runs: dict = {}

    def top(pid: int) -> int:
        chain = ancestors(pid, procs)
        heavy = [p for p in chain if p in heavy_pids or p == pid]
        return heavy[-1]

    for pid in sorted(heavy_pids):
        root = top(pid)
        runs.setdefault(root, {"pid": root, "source": SOURCE_PS, "cwd": None, "since": None, "slots": 0,
                               "command": procs[root][1][:COMMAND_SHOWN]})
    for holder in holders:
        root = top(holder["pid"])
        run = runs.setdefault(root, {"pid": root, "source": SOURCE_SLOT, "cwd": holder["cwd"], "since": holder["since"],
                                     "slots": 0, "command": procs.get(root, (0, ""))[1][:COMMAND_SHOWN]})
        run["slots"] += 1
        run["cwd"] = run["cwd"] or holder["cwd"]
        run["since"] = run["since"] or holder["since"]
    return [runs[pid] for pid in sorted(runs)]


def _accounts(task: dict, run: dict, procs: dict) -> bool:
    if task["pid"] is not None and task["pid"] in ancestors(run["pid"], procs):
        return True
    command = procs.get(run["pid"], (0, ""))[1]
    if task["log"] and task["log"] in command:
        return True
    return bool(task["cwd"] and run["cwd"] and os.path.normpath(task["cwd"]) == os.path.normpath(run["cwd"]))


def unclaimed(tasks: dict, holders: list, procs: dict) -> list:
    """The heavy runs (heavy_runs) no open task accounts for."""
    live = open_tasks(tasks)
    return [run for run in heavy_runs(holders, procs) if not any(_accounts(t, run, procs) for t in live)]
