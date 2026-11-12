"""The reconciler's pass (brief 63 item 4): every RECONCILE_S, so a state shows within RECONCILE_TARGET_S, the server
observes (observe.py), applies the rules (reconcile.py) and sets these parts of the state, each pushed only when it
changed:
    flags      task id -> its flags (lost, landed-not-closed, overdue)
    runstatus  {tasks: task id -> the status (runstatus.py) of the run behind its `--log`, for the open tasks with
                one (reconcile.run_status), skipped: the status files this pass could not parse}
    untracked  {runs: the heavy runs no open task accounts for (reconcile.shown), each with status (its log's when
                reconcile.own_status keeps it, else None), error}
    machine    {load (1, 5 and 15 min), pool {size, free, holders, unparsed} or {error},
                hold {line, summary, since, regen, error}}
    main       {ref, commits (the latest observe.MAIN_COMMITS), error, red: main's known red suites (knownred.red,
                judged on KNOWN_RED_REFS), red_skipped: cache entries that did not decode, red_error}
every observe.PLACES_S the `places` part, {lines, error}, from `places.sh status`, and every TOP_S the `top` part,
{rows: [{who, cpu, kinds}] (procview.top), error}, from one ps call and at most one lsof call for the working folders
of the busiest processes (CPU% above 0) and their ancestors not yet known, at most TOP_LOOKUPS of them.
"""
from __future__ import annotations

import os
import subprocess
import time

import events as ev
import knownred
import observe
import procview
import reconcile
import runstatus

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
PART_RUNSTATUS = "runstatus"
# run_suites judges a known red against the local main branch (tools/rs/suites/src/hooks.rs MAIN_REF)
KNOWN_RED_REFS = (observe.MAIN_REFS[0],)


class Watch:
    def __init__(self, root: str, hub, lock_path: str, places_command: list) -> None:
        self.root = root
        self.hub = hub
        self.lock_path = lock_path
        self.places_command = places_command
        self.git = observe.GitView(root)
        self.run_cwds = observe.Cwds()
        self.top_cwds = observe.Cwds()
        self.red: knownred.Reader | None = None
        self.seen_runs: set = set()   # reconcile.run_status's runs seen alive, for the open tasks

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

    def _statuses(self, tasks: dict, skipped: list) -> dict:
        out = {}
        live = {task["task"] for task in reconcile.open_tasks(tasks)}
        self.seen_runs = {key for key in self.seen_runs if key[0] in live}
        for task in reconcile.open_tasks(tasks):
            if not task["log"]:
                continue
            status, bad = runstatus.read(task["log"])
            if bad:
                skipped.append(runstatus.status_path(task["log"]))
            status = reconcile.run_status(task, status, observe.pid_alive, self.seen_runs)
            if status is not None:
                out[task["task"]] = status
        return out

    def _run_statuses(self, runs: list, procs: dict, skipped: list) -> list:
        out = []
        for run in runs:
            status, bad = runstatus.read(run["log"]) if run["log"] else (None, False)
            if bad:
                skipped.append(runstatus.status_path(run["log"]))
            out.append(dict(run, status=reconcile.own_status(run, status, procs)))
        return out

    def _main(self, git_error: str | None) -> dict:
        if git_error:
            return {"ref": None, "commits": [], "error": git_error, "red": [], "red_skipped": [], "red_error": None}
        main = dict(self.git.main_commits(), red=[], red_skipped=[], red_error=None)
        if self.red is None:
            self.red = knownred.Reader(knownred.results_dir(os.path.dirname(self.git.common_dir)))
        try:
            records, main["red_skipped"] = self.red.scan()
            main["red"] = knownred.red(records, lambda sha: self.git.on_main(sha, KNOWN_RED_REFS))
        except (OSError, subprocess.SubprocessError) as e:
            main["red_error"] = str(e)
        return main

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
        skipped: list = []
        statuses = self._statuses(tasks, skipped)
        self.hub.set_part(PART_FLAGS, reconcile.flags(tasks, time.time(), observe.pid_alive, landed, statuses))
        runs = reconcile.untracked(tasks, pool["holders"], procs)
        wanted = {pid: procs[pid][1] for run in runs for pid in reconcile.cwd_pids(run, procs)}
        cwds = self.run_cwds.lookup(wanted) if wanted else {}
        shown = self._run_statuses(reconcile.shown(runs, procs, cwds, self.root), procs, skipped)
        self.hub.set_part(PART_UNTRACKED, {"runs": shown, "error": procs_error})
        self.hub.set_part(PART_RUNSTATUS, {"tasks": statuses, "skipped": sorted(skipped)})
        self.hub.set_part(PART_MACHINE, {"load": [round(x, 2) for x in os.getloadavg()], "pool": pool,
                                         "hold": observe.hold_view()})
        self.hub.set_part(PART_MAIN, self._main(git_error))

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
