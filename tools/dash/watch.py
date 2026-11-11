"""The reconciler's pass (brief 63 item 4): every RECONCILE_S, so a state shows within RECONCILE_TARGET_S, the server
observes (observe.py), applies the rules (reconcile.py) and sets these parts of the state, each pushed only when it
changed:
    flags      task id -> its flags (lost, landed-not-closed, overdue)
    untracked  {runs: the heavy runs no open task accounts for (reconcile.shown), error}
    machine    {load (1, 5 and 15 min), pool {size, free, holders, unparsed} or {error},
                hold {line, summary, since, regen, error}}
    main       {ref, commits (the latest observe.MAIN_COMMITS), error}
every observe.PLACES_S the `places` part, {lines, error}, from `places.sh status`, and every TOP_S the `top` part,
{rows: [{who, cpu, kinds}] (procview.top), error}, from one ps call and at most one lsof call for the working folders
of the busiest processes (CPU% above 0) and their ancestors not yet known, at most TOP_LOOKUPS of them.
"""
from __future__ import annotations

import os
import subprocess
import time

import events as ev
import observe
import procview
import reconcile

# "the reconciler's states within 5 s" (the user, brief 63 item 3): the interval leaves room for the pass itself
RECONCILE_TARGET_S = 5.0
RECONCILE_S = RECONCILE_TARGET_S * 0.8
PART_FLAGS = "flags"
TOP_S = 5.0
# lsof costs about 20 ms plus 1 ms a pid on this machine, and a busy one starts more new processes between passes than
# a pass can ask about: the busiest TOP_LOOKUPS unknown ones are asked each pass, the rest on a later pass, and
# meanwhile go by their command line's paths or their ancestors' folders. ps itself takes 50 to 200 ms as the load
# rises, so the lookups are what a pass can keep small.
TOP_LOOKUPS = 16
PART_UNTRACKED = "untracked"
PART_TOP = "top"
PART_MACHINE = "machine"
PART_MAIN = "main"
PART_PLACES = "places"


class Watch:
    def __init__(self, root: str, hub, lock_path: str, places_command: list) -> None:
        self.root = root
        self.hub = hub
        self.lock_path = lock_path
        self.places_command = places_command
        self.git = observe.GitView(root)
        self.run_cwds = observe.Cwds()
        self.top_cwds = observe.Cwds()

    def _landed(self, task: dict) -> bool:
        """The task's branch (never main itself) holds work of its own since the task's start, and its head is on
        main: its reflog shows a commit since the start, or, with no reflog, its head was committed since then."""
        if task["branch"] == observe.MAIN_BRANCH:
            return False
        head = self.git.branch_head(task["branch"])
        if head is None:
            return False
        sha, committed = head
        since = int(ev.epoch(task["started"]))
        own = self.git.own_work_since(task["branch"], since)
        if own is None:
            own = committed >= since
        return own and self.git.on_main(sha)

    def _pool(self) -> dict:
        try:
            return observe.pool(self.lock_path)
        except OSError as e:
            return {"error": str(e), "holders": []}

    def _git(self) -> str | None:
        try:
            self.git.refresh()
        except (OSError, subprocess.SubprocessError, ValueError) as e:
            self.git.heads = {}
            return str(e)
        return None

    def reconcile(self) -> None:
        """One pass."""
        with self.hub.lock:
            tasks = dict(self.hub.fold.tasks)
        procs, procs_error = {}, None
        try:
            procs = observe.processes()
        except (OSError, subprocess.SubprocessError) as e:
            procs_error = str(e)
        pool = self._pool()
        git_error = self._git()
        landed = (lambda task: False) if git_error else self._landed
        self.hub.set_part(PART_FLAGS, reconcile.flags(tasks, time.time(), observe.pid_alive, landed))
        runs = reconcile.untracked(tasks, pool["holders"], procs)
        wanted = {pid: procs[pid][1] for run in runs for pid in reconcile.cwd_pids(run, procs)}
        cwds = self.run_cwds.lookup(wanted) if wanted else {}
        self.hub.set_part(PART_UNTRACKED, {"runs": reconcile.shown(runs, procs, cwds, self.root),
                                           "error": procs_error})
        self.hub.set_part(PART_MACHINE, {"load": [round(x, 2) for x in os.getloadavg()], "pool": pool,
                                         "hold": observe.hold_view()})
        main = {"ref": None, "commits": [], "error": git_error} if git_error else self.git.main_commits()
        self.hub.set_part(PART_MAIN, main)

    def top(self) -> None:
        """One top cpu pass."""
        try:
            rows = observe.top_rows()
            parents = {pid: ppid for pid, ppid, _, _ in rows}
            commands = {pid: command for pid, _, _, command in rows}
            busy = [pid for pid, _, cpu, _ in sorted(rows, key=lambda row: -row[2]) if cpu > 0]
            wanted = {p: commands[p] for pid in busy for p in (pid, *procview.ancestry(pid, parents)) if p in commands}
            who = procview.owners(rows, self.top_cwds.lookup(wanted, TOP_LOOKUPS), self.root)
        except (OSError, subprocess.SubprocessError) as e:
            self.hub.set_part(PART_TOP, {"rows": [], "error": str(e)})
            return
        self.hub.set_part(PART_TOP, {"rows": procview.top(rows, who), "error": None})

    def places(self) -> None:
        self.hub.set_part(PART_PLACES, observe.places(self.places_command))
