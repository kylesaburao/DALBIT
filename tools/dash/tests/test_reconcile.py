#!/usr/bin/env python3
"""The reconciler: a task whose process dies without a done shows lost, and a late done clears it; overdue; landed, not closed (a temp git repo as the main checkout), never for a task on main or a branch
only fast-forwarded to main; an untracked run from a live holder of a temp machine-lock slot, shown with what, who,
slots and its start, and tracked once a task names its pid; the machine block (pool, hold), the top cpu rows and
main's commits.
Run statuses: a task whose run's status file names a dead pid with no done shows lost (a status with a done, or a
previous run's file at the same log, does not), the task's status is in the state for the page, a half-written status
file is skipped and listed, and an untracked run that names its log with --log shows its status when the status's pid
is the run's. Known red: a FAIL in
the temp repo's cache/run_suites at a commit on main is listed in main's block, one at a commit off main is not.
The server's passes read a fixture process listing (observe.PS_OUTPUT_ENV and TOP_OUTPUT_ENV) of the test's own
processes, never the machine's, so what runs around the test can't change what it sees. Every wait is on a state the
server shows; its only deadline is dashtest.HANG_GUARD_S. How soon a state shows (watch.RECONCILE_TARGET_S) is a latency,
not asserted here.
Run from the repo root: python3 tools/dash/tests/test_reconcile.py
"""
from __future__ import annotations

import fcntl
import hashlib
import json
import os
import subprocess
import sys
import tempfile
import time
import unittest

import dashtest as dt

import knownred
import procview
import reconcile
import runstatus
import watch

FIXTURE_ETIME = "00:05"   # every fixture process started five seconds before the listing
FIXTURE_CPU = "1.0"   # every fixture process is busy, so the top part lists them
HOLDER = """
import fcntl, os, sys, time
fd = os.open(sys.argv[1], os.O_RDWR | os.O_CREAT, 0o644)
fcntl.flock(fd, fcntl.LOCK_EX)
os.ftruncate(fd, 0)
os.write(fd, ("pid %d in %s since 2026-11-11T14:00:00-07:00\\n" % (os.getpid(), sys.argv[2])).encode())
print("held", flush=True)
time.sleep(3600)
"""
SLEEPER = "import time; time.sleep(3600)"   # outlives the test and its hang guard; the test ends it
STATUS_LINE = "pid {pid}; stage {stage}; step {n} of {total}; started {started}; elapsed {elapsed}s\n"
HOLD = {"suites": ["seoul_plan_check"], "user": "kyle", "where": "/x", "reason": "regen", "since": "2026-11-11",
        "regen": "r1"}


def task(name: str, **fields: object) -> dict:
    base = {"task": name, "state": "running", "pid": None, "branch": None, "started": "2026-11-11T20:00:00.000Z",
            "expect_s": None, "log": None, "cwd": None}
    base.update(fields)
    return base


class RulesTest(unittest.TestCase):
    def test_flags(self) -> None:
        tasks = {"a": task("a", pid=1), "b": task("b", expect_s=60), "c": task("c", branch="x"),
                 "d": task("d", pid=2, state="done-pass"), "e": task("e", pid=3, expect_s=10 ** 9)}
        now = dt.journal.ev.epoch("2026-11-11T20:02:00.000Z")
        got = reconcile.flags(tasks, now, alive=lambda pid: pid == 3, landed=lambda t: t["branch"] == "x")
        self.assertEqual(got, {"a": [reconcile.FLAG_LOST], "b": [reconcile.FLAG_OVERDUE],
                               "c": [reconcile.FLAG_LANDED]})

    def test_status_flags(self) -> None:
        """A status whose pid is gone with no done is lost; one with a done is a run that ended, not lost."""
        tasks = {"f": task("f", log="/x/f.log"), "g": task("g", log="/x/g.log"), "h": task("h", log="/x/h.log")}
        status = {"pid": 7, "stage": "run", "step": 1, "steps": 3, "started": 0, "elapsed": 0, "done": None}
        statuses = {"f": status, "g": dict(status, done=0), "h": dict(status, pid=3)}
        got = reconcile.flags(tasks, 0, alive=lambda pid: pid == 3, landed=lambda t: False, statuses=statuses)
        self.assertEqual(got, {"f": [reconcile.FLAG_LOST]})

    def test_run_status_ignores_a_previous_run(self) -> None:
        """A file at the task's log from a run that ended before the task started, never seen alive, is not the
        task's run; a run seen alive stays the task's after it dies, so its death shows lost."""
        start = dt.journal.ev.epoch("2026-11-11T20:00:00.000Z")
        t = task("t", log="/x/t.log")
        before = {"pid": 7, "stage": "s", "step": 1, "steps": 2, "started": int(start) - 100, "elapsed": 10,
                  "done": None}
        live = {8}
        seen: set = set()

        def alive(pid: int) -> bool:
            return pid in live
        self.assertIsNone(reconcile.run_status(t, before, alive, seen))                  # died before the start
        self.assertIsNone(reconcile.run_status(t, dict(before, pid=8, done=0), alive, seen))   # ended before it
        running = dict(before, pid=8)
        self.assertEqual(reconcile.run_status(t, running, alive, seen), running)        # live: started just before
        live.clear()
        self.assertEqual(reconcile.run_status(t, running, alive, seen), running)        # seen alive, now dead
        self.assertEqual(reconcile.flags({"t": t}, 0, alive, lambda _: False, {"t": running}),
                         {"t": [reconcile.FLAG_LOST]})
        after = dict(before, elapsed=200)
        self.assertEqual(reconcile.run_status(t, after, alive, set()), after)           # written since the start

    def test_untracked(self) -> None:
        procs = {1: (0, "launchd"), 10: (1, "zsh -c python3 studio/gates/run_suites.py > /tmp/r.log"),
                 11: (10, "python3 studio/gates/run_suites.py"), 12: (11, "luau x"),
                 20: (1, "python3 studio/context/seoul_plan.py"), 30: (1, "vim run_suites.py"),
                 40: (1, "python3 other.py")}
        holders = [{"pid": 11, "cwd": "/wt/a", "since": "s"}, {"pid": 40, "cwd": "/wt/b", "since": "s"}]
        runs = reconcile.heavy_runs(holders, procs)
        self.assertEqual([(r["pid"], r["slots"]) for r in runs], [(10, 1), (20, 0), (40, 1)])
        tasks = {"t": task("t", log="/tmp/r.log"), "u": task("u", cwd="/wt/b"), "v": task("v", pid=20,
                                                                                         state="done-pass")}
        self.assertEqual([r["pid"] for r in reconcile.untracked(tasks, holders, procs)], [20])
        tasks["v"]["state"] = "running"
        self.assertEqual(reconcile.untracked(tasks, holders, procs), [])

    def test_shown(self) -> None:
        main = "/Users/k/M/k-bbq-roblox"
        procs = {1: (0, "launchd", None), 10: (1, "/bin/zsh -c source snap.sh && eval 'python3 run_suites.py'", 1000),
                 11: (10, "python3 studio/gates/run_suites.py --only a", 1001), 12: (11, "luau x", 1002),
                 13: (12, "luau y", 1003), 20: (1, "python3 studio/context/seoul_plan.py --check", None)}
        holders = [{"pid": 11, "cwd": main + "-b2-lk-site", "since": "2026-11-11T15:32:44-07:00"}]
        runs = reconcile.heavy_runs(holders, procs)
        self.assertEqual(reconcile.cwd_pids(runs[0], procs), [])    # its holder line names the worktree
        self.assertEqual(reconcile.cwd_pids(runs[1], procs), [20])
        self.assertEqual(reconcile.cwd_pids({"pid": 10, "cwd": None}, procs), [10, 11, 12])
        got = reconcile.shown(runs, procs, {20: main}, main)
        self.assertEqual(got, [
            {"pid": 10, "what": "run_suites (1 suite)", "who": "b2-lk-site", "slots": 1, "started": 1000,
             "cwd": main + "-b2-lk-site", "log": None},
            {"pid": 20, "what": "seoul_plan --check", "who": "main", "slots": 0, "started": None, "cwd": main,
             "log": None}])
        procs[11] = (10, "run_suites --only a --log out/r.log", 1001)   # relative: against the run's worktree
        got = reconcile.shown(reconcile.heavy_runs(holders, procs), procs, {20: main}, main)
        self.assertEqual(got[0]["log"], main + "-b2-lk-site/out/r.log")
        status = {"pid": 11, "done": None}
        self.assertEqual(reconcile.own_status(got[0], status, procs), status)   # the run's own process
        self.assertIsNone(reconcile.own_status(got[0], dict(status, pid=20), procs))   # another run's
        runs[0]["pid"] = 99   # gone from procs: its holder line's start
        self.assertEqual(reconcile.shown(runs[:1], procs, {}, main)[0]["started"],
                         reconcile._epoch("2026-11-11T15:32:44-07:00"))


class ServerReconcileTest(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.root = os.path.join(self.temp.name, "main")
        os.makedirs(self.root)
        self.children: list = []
        self.server: dt.Server | None = None

    def tearDown(self) -> None:
        if self.server is not None:
            self.server.stop()
        for child in self.children:
            child.kill()
            child.wait()
            if child.stdout:
                child.stdout.close()
        self.temp.cleanup()

    def git(self, *args: str, when: str | None = None) -> str:
        env = dict(os.environ, GIT_AUTHOR_NAME="t", GIT_AUTHOR_EMAIL="t@t", GIT_COMMITTER_NAME="t",
                   GIT_COMMITTER_EMAIL="t@t")
        if when:
            env.update(GIT_AUTHOR_DATE=when, GIT_COMMITTER_DATE=when)
        return subprocess.run(["git", "-C", self.root, *args], env=env, check=True, capture_output=True,
                              text=True).stdout.strip()

    def commit(self, name: str, when: str | None = None) -> None:
        with open(os.path.join(self.root, name), "w") as f:
            f.write(name)
        self.git("add", name)
        self.git("commit", "-q", "-m", name, when=when)

    def spawn(self, *args: str) -> subprocess.Popen:
        child = subprocess.Popen([sys.executable, *args], stdout=subprocess.PIPE, text=True)
        self.children.append(child)
        return child

    def post(self, body: bytes) -> None:
        dt.append(self.root, "b4", body)
        self.assertEqual(self.server.notify(body)[0], 200)

    def state_when(self, check) -> dict:
        return self.server.wait_state(check, dt.HANG_GUARD_S)

    def flags_when(self, check) -> dict:
        return self.state_when(lambda s: check(s.get("flags") or {}))

    def listing(self, *rows: tuple) -> dict:
        """The server's environment with a fixture process listing of rows (pid, ppid, command) under this test's
        process, which heads it (its parent outside the listing), for both ps calls."""
        rows = ((os.getpid(), 1, "python3 test_reconcile.py"), *rows)
        ps = os.path.join(self.temp.name, "ps.txt")
        top = os.path.join(self.temp.name, "top.txt")
        with open(ps, "w") as f:
            f.writelines(f"{pid} {ppid} {FIXTURE_ETIME} {command}\n" for pid, ppid, command in rows)
        with open(top, "w") as f:
            f.writelines(f"{pid} {ppid} {FIXTURE_CPU} {command}\n" for pid, ppid, command in rows)
        return {dt.observe.PS_OUTPUT_ENV: ps, dt.observe.TOP_OUTPUT_ENV: top}

    @staticmethod
    def holder_command(*args: str) -> str:
        """A holder's command line in the listing (its script shown by name, as ps would show one line)."""
        return " ".join((sys.executable, "-c", "holder", *args))

    def test_reconciled_states(self) -> None:
        self.git("init", "-q", "-b", "main")
        self.commit("base", when="2026-01-01T00:00:00")
        for branch in ("feat", "fresh", "follow"):
            self.git("branch", branch)
        with open(os.path.join(self.root, dt.TEST_HOLD), "w") as f:
            json.dump(HOLD, f)
        sleeper = self.spawn("-c", SLEEPER)
        slot = os.path.join(self.root, dt.TEST_POOL + ".slot0")
        holder = self.spawn("-c", HOLDER, slot, "/wt/nobody")
        self.assertEqual(holder.stdout.readline().strip(), "held")
        env = self.listing((sleeper.pid, os.getpid(), f"{sys.executable} -c sleeper"),
                           (holder.pid, os.getpid(), self.holder_command(slot, "/wt/nobody")))
        self.server = dt.Server(self.root, env=env)

        self.post(dt.line("b4", 1, "work", "start", owner="b4", title="w", pid=sleeper.pid))
        self.post(dt.line("b4", 2, "late", "start", owner="b4", title="l", expect_s=1, t=dt.stamp(-30)))
        self.post(dt.line("b4", 3, "landing", "start", owner="b4", title="land", branch="feat"))
        self.post(dt.line("b4", 4, "fresh", "start", owner="b4", title="new", branch="fresh"))
        self.post(dt.line("b4", 5, "follow", "start", owner="b4", title="ff only", branch="follow"))
        self.post(dt.line("b4", 6, "director", "start", owner="main", title="on main", branch="main"))
        self.flags_when(lambda f: f.get("late") == [reconcile.FLAG_OVERDUE])

        # untracked: the slot holder until a task names its pid
        # a pass sets its parts one after another, so the wait asks for every part it reads
        state = self.state_when(
            lambda s: holder.pid in [r["pid"] for r in (s.get(watch.PART_UNTRACKED) or {}).get("runs", [])]
            and s.get(watch.PART_MACHINE) and s.get(watch.PART_MAIN))
        run = next(r for r in state[watch.PART_UNTRACKED]["runs"] if r["pid"] == holder.pid)
        self.assertEqual((run["what"], run["who"], run["slots"]), ("python3 -c", "other", 1))
        self.assertIsNotNone(run["started"])
        pool = state["machine"]["pool"]
        self.assertEqual(pool["free"], pool["size"] - 1)
        self.assertIn({"pid": holder.pid, "cwd": "/wt/nobody", "since": "2026-11-11T14:00:00-07:00"}, pool["holders"])
        self.assertEqual(state["machine"]["hold"]["regen"], "r1")
        self.assertEqual(state["machine"]["hold"]["since"], HOLD["since"])
        self.assertIn("seoul_plan_check", state["machine"]["hold"]["line"])
        self.assertEqual([c["subject"] for c in state["main"]["commits"]], ["base"])
        self.post(dt.line("b4", 7, "claim", "start", owner="b4", title="c", pid=holder.pid))
        self.state_when(lambda s: holder.pid not in [r["pid"] for r in s[watch.PART_UNTRACKED]["runs"]])
        top = self.state_when(lambda s: (s.get(watch.PART_TOP) or {}).get("rows"))
        self.assertIsNone(top[watch.PART_TOP]["error"])
        self.assertLessEqual(len(top[watch.PART_TOP]["rows"]), procview.TOP_SHOWN)

        # lost: the task's process dies without a done
        sleeper.kill()
        sleeper.wait()
        self.flags_when(lambda f: f.get("work") == [reconcile.FLAG_LOST])
        self.post(dt.line("b4", 8, "work", "done", result="fail"))
        self.flags_when(lambda f: "work" not in f)

        # landed, not closed: a commit of the branch's own lands on main; the fresh branch at main is not flagged
        self.git("checkout", "-q", "feat")
        self.commit("feature")
        self.git("checkout", "-q", "main")
        self.git("merge", "-q", "--ff-only", "feat")
        self.git("checkout", "-q", "follow")
        self.git("merge", "-q", "--ff-only", "main")
        self.git("checkout", "-q", "main")
        # a sentinel posted after every git change: the pass that flags it overdue read git after them all
        self.post(dt.line("b4", 9, "sentinel", "start", owner="b4", title="s", expect_s=1, t=dt.stamp(-30)))
        state = self.flags_when(lambda f: f.get("landing") == [reconcile.FLAG_LANDED]
                                and f.get("sentinel") == [reconcile.FLAG_OVERDUE])
        for name in ("fresh", "follow", "director"):
            self.assertNotIn(name, state["flags"])
        self.state_when(lambda s: s[watch.PART_MAIN]["commits"][0]["subject"] == "feature")

    def write_status(self, log: str, text: str) -> None:
        os.makedirs(os.path.dirname(log), exist_ok=True)
        with open(runstatus.status_path(log), "w") as f:
            f.write(text)

    def write_result(self, suite: str, outcome: str, sha: str) -> None:
        folder = knownred.results_dir(self.root)
        os.makedirs(folder, exist_ok=True)
        body = f"{knownred.RECORD_HEADER}\noutcome {outcome}\nsha {sha}\nseconds 1.5\nlines 0\n".encode()
        data = (knownred.ENTRY_MAGIC + len(body).to_bytes(knownred.LENGTH_BYTES, "little")
                + hashlib.sha256(body).digest() + body)
        encoded = "".join(c if c in knownred.ITEM_CHARS else "%%%02x" % ord(c) for c in suite + "#000000000000")
        with open(os.path.join(folder, f"{encoded}.{'0' * knownred.FINGERPRINT_HEX_LEN}.bin"), "wb") as f:
            f.write(data)

    def test_run_status_and_known_red(self) -> None:
        self.git("init", "-q", "-b", "main")
        self.commit("base")
        base = self.git("rev-parse", "HEAD")
        side = self.git("commit-tree", "HEAD^{tree}", "-p", "HEAD", "-m", "side")   # a commit off main
        self.write_result("x/tests/red.luau", "fail", base)
        self.write_result("x/tests/side.luau", "fail", side)
        self.write_result("x/tests/ok.luau", "pass", base)
        runner = self.spawn("-c", SLEEPER)
        now = int(time.time())
        log = os.path.join(self.root, "out", "r.log")
        self.write_status(log, STATUS_LINE.format(pid=runner.pid, stage="suites", n=2, total=5, started=now - 5,
                                                  elapsed=5))
        half = os.path.join(self.root, "out", "half.log")
        self.write_status(half, STATUS_LINE.format(pid=runner.pid, stage="x", n=1, total=2, started=now,
                                                   elapsed=0)[:25])
        ulog = os.path.join(self.root, "out", "u.log")
        slot = os.path.join(self.root, dt.TEST_POOL + ".slot0")
        holder = self.spawn("-c", HOLDER, slot, "/wt/nobody", "--log", ulog)
        self.assertEqual(holder.stdout.readline().strip(), "held")
        self.write_status(ulog, STATUS_LINE.format(pid=holder.pid, stage="lock", n=0, total=9, started=now, elapsed=0))
        env = self.listing((runner.pid, os.getpid(), f"{sys.executable} -c sleeper"),
                           (holder.pid, os.getpid(), self.holder_command(slot, "/wt/nobody", "--log", ulog)))
        self.server = dt.Server(self.root, env=env)
        self.post(dt.line("b4", 1, "suite", "start", owner="b4", title="s", log=log, t=dt.stamp(-1)))
        self.post(dt.line("b4", 2, "half", "start", owner="b4", title="h", log=half))

        def ready(s: dict) -> bool:
            runs = (s.get(watch.PART_UNTRACKED) or {}).get("runs", [])
            rs = s.get(watch.PART_RUNSTATUS) or {}
            return bool(rs.get("tasks", {}).get("suite") and rs.get("skipped")
                        and any(r["pid"] == holder.pid and r["status"] for r in runs)
                        and (s.get(watch.PART_MAIN) or {}).get("red"))
        state = self.state_when(ready)
        got = state[watch.PART_RUNSTATUS]
        self.assertEqual((got["tasks"]["suite"]["stage"], got["tasks"]["suite"]["step"]), ("suites", 2))
        self.assertNotIn("half", got["tasks"])
        self.assertEqual(got["skipped"], [runstatus.status_path(half)])
        run = next(r for r in state[watch.PART_UNTRACKED]["runs"] if r["pid"] == holder.pid)
        self.assertEqual((run["log"], run["status"]["stage"], run["status"]["steps"]), (ulog, "lock", 9))
        main = state[watch.PART_MAIN]
        self.assertEqual([(r["name"], r["sha"]) for r in main["red"]], [("x/tests/red.luau", base)])
        self.assertEqual((main["red_skipped"], main["red_error"]), ([], None))
        self.assertNotIn("suite", state.get("flags") or {})

        runner.kill()
        runner.wait()
        self.flags_when(lambda f: f.get("suite") == [reconcile.FLAG_LOST])

    def test_held_slot_probe_leaves_free_slots_alone(self) -> None:
        lock = os.path.join(self.root, "pool.lock")
        stale = lock + ".slot1"
        with open(stale, "w") as f:
            f.write("pid 999999 in /gone since then\n")   # a released slot keeps its old line
        got = dt.observe.pool(lock)
        self.assertEqual((got["free"], got["holders"]), (got["size"], []))
        fd = os.open(stale, os.O_RDWR)
        try:
            fcntl.flock(fd, fcntl.LOCK_SH | fcntl.LOCK_NB)  # the probe left it unlocked
        finally:
            os.close(fd)


if __name__ == "__main__":
    unittest.main()
