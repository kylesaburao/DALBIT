"""The reconciler's rules (brief 63 item 4), pure: what the check-ins say against what the server observes.

flags() marks each open task (running or blocked, no done) with, in this order:
    FLAG_LOST     its start gave a pid and that process is gone, or its run's status (statuses) has no done and its
                  pid is gone
    FLAG_LANDED   landed, not closed: its branch (never main itself) has work of its own since the task's start and
                  its head is on main or origin/main (watch.Watch decides: a branch made at main, or fast-forwarded
                  to it, has its head on main with no work of its own)
    FLAG_OVERDUE  its start gave expect_s and that long has passed since the start
The flags are an overlay: the folded tasks are never changed, so a late done clears them on the next pass.

run_status(task, status, alive, seen) is the status (runstatus.py) of the run behind the task's `--log`, or None when
it is a previous run's: written before the task's start, ended (a done, or its pid gone), and never seen alive for this
task. seen holds (task id, pid, started) of each run seen alive, which run_status adds to: a run is often started just
before its task, and once seen alive it stays the task's run after it ends.

untracked() lists the heavy runs no open task accounts for (the untracked runs). A heavy run is a process holding a
machine-lock slot (its holder line names its pid, worktree and start) or one procview.is_heavy names: a run of a heavy
tool in procview.NAMED (the python scripts by their interpreter, the Rust binaries and land.sh by name, so an editor or
a grep naming one is not one), itself or through its shell's `-c` script; a heavy process under another heavy one is
part of that one. An open task accounts for a run when its pid is the run's pid or an ancestor's,
when its log path is in the run's command line, or when its cwd is the worktree a slot holder line names.

shown() gives each untracked run as the page shows it, {pid, what, who, slots, started, cwd, log}: what and who from
procview.py (who is the place of the holder line's worktree, else of the first folder cwds gives for the run's
process or its descendants within CWD_DEPTH, else procview.UNKNOWN), started in unix seconds from the run's process
start, else its holder line's time, and log the first `--log` (runstatus.log_in) its process or its descendants within
CWD_DEPTH name, made absolute against cwd (None when it is relative and cwd unknown). cwd_pids(run, procs) names the
pids whose cwds shown() can use. own_status(run, status, procs) keeps a run's status only when its pid is the run's
process or under it.
"""
from __future__ import annotations

import datetime
import os

import events as ev
import fold
import procview
import runstatus

FLAG_LOST = "lost"
FLAG_LANDED = "landed-not-closed"
FLAG_OVERDUE = "overdue"
OPEN_STATES = (fold.STATE_RUNNING, fold.STATE_BLOCKED)
COMMAND_SHOWN = 200
SOURCE_SLOT = "slot"
SOURCE_PS = "ps"
CWD_DEPTH = 2   # a run's own process, its children and theirs: past a shell wrapper to the tool


def open_tasks(tasks: dict) -> list:
    return [t for t in tasks.values() if t["state"] in OPEN_STATES]


def run_status(task: dict, status: dict | None, alive, seen: set) -> dict | None:
    if status is None or not task["started"]:
        return status
    key = (task["task"], status["pid"], status["started"])
    if status["done"] is None and alive(status["pid"]):
        seen.add(key)
        return status
    return status if key in seen or runstatus.written(status) >= ev.epoch(task["started"]) else None


def flags(tasks: dict, now: float, alive, landed, statuses: dict | None = None) -> dict:
    """task id -> its flags, for the open tasks that have any. alive(pid) and landed(task) are the observations;
    statuses is task id -> its run's status (run_status), for the tasks that have one."""
    out = {}
    for task in open_tasks(tasks):
        found = []
        status = (statuses or {}).get(task["task"])
        if (task["pid"] is not None and not alive(task["pid"])) or (
                status is not None and status["done"] is None and not alive(status["pid"])):
            found.append(FLAG_LOST)
        if task["branch"] and task["started"] and landed(task):
            found.append(FLAG_LANDED)
        if task["expect_s"] is not None and task["started"] and now - ev.epoch(task["started"]) > task["expect_s"]:
            found.append(FLAG_OVERDUE)
        if found:
            out[task["task"]] = found
    return out


def ancestors(pid: int, procs: dict) -> list:
    """pid and its ancestors in procs (pid -> (ppid, command, ...), observe.processes), nearest first."""
    chain, seen = [], set()
    while pid in procs and pid not in seen:
        chain.append(pid)
        seen.add(pid)
        pid = procs[pid][0]
    return chain or [pid]


def heavy_runs(holders: list, procs: dict) -> list:
    """The heavy runs: slot holders (dicts with pid, cwd, since) and procview.is_heavy processes, each folded into its
    top-most heavy ancestor, one entry per run with its slot count."""
    heavy_pids = {pid for pid, value in procs.items() if procview.is_heavy(value[1])}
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


def untracked(tasks: dict, holders: list, procs: dict) -> list:
    """The heavy runs (heavy_runs) no open task accounts for."""
    live = open_tasks(tasks)
    return [run for run in heavy_runs(holders, procs) if not any(_accounts(t, run, procs) for t in live)]


def near(pid: int, procs: dict) -> list:
    """pid and its descendants within CWD_DEPTH, shallowest first."""
    level = {pid: 0}
    for child in procview.subtree(pid, procs)[1:]:
        parent = procs[child][0]
        if level.get(parent, CWD_DEPTH) < CWD_DEPTH:
            level[child] = level[parent] + 1
    return list(level)


def cwd_pids(run: dict, procs: dict) -> list:
    """The run's process and its descendants within CWD_DEPTH, shallowest first, when no holder line names its
    worktree."""
    return [] if run["cwd"] else near(run["pid"], procs)


def own_status(run: dict, status: dict | None, procs: dict) -> dict | None:
    """status when its pid is the run's process or one under it, else None (a previous run's file at the same log)."""
    return status if status is not None and status["pid"] in procview.subtree(run["pid"], procs) else None


def run_log(pid: int, procs: dict) -> str | None:
    """The first log a process near pid names with --log."""
    return next((log for p in near(pid, procs) if p in procs
                 for log in [runstatus.log_in(procview.tokens(procs[p][1]))] if log), None)


def _epoch(text: str | None) -> float | None:
    try:
        return datetime.datetime.fromisoformat(text).timestamp() if text else None
    except ValueError:
        return None


def shown(runs: list, procs: dict, cwds: dict, main_root: str) -> list:
    out = []
    for run in runs:
        cwd = run["cwd"] or next((cwds[p] for p in cwd_pids(run, procs) if cwds.get(p)), None)
        value = procs.get(run["pid"], ())
        started = value[2] if len(value) > 2 and value[2] is not None else _epoch(run["since"])
        log = run_log(run["pid"], procs)
        out.append({"pid": run["pid"], "what": procview.what(run["pid"], procs) if run["pid"] in procs else
                    procview.SHELL_LABEL, "who": procview.place(cwd, main_root) or procview.UNKNOWN,
                    "slots": run["slots"], "started": started, "cwd": cwd,
                    "log": runstatus.resolve(log, cwd) if log else None})
    return out
