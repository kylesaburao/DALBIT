#!/usr/bin/env python3
"""Offline test of seoul_fork.run_ordered's stop (docs/BUILDER.md "Heavy runs" item 4): a fake run in a child process
(more jobs than workers, each job starting a long `sleep` and waiting on it) gets SIGTERM, then SIGINT in a second run,
once every worker holds its sleep. The run exits with SIGNAL_EXIT_BASE plus the signal and prints the STOPPED line,
no worker and no sleep survives, and the queued jobs never start. In this process, run_ordered puts back the
SIGTERM and SIGINT handlers it replaced. Runs no plan.
Run from the repo root: python3 studio/context/tests/seoul_fork_stop_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
from __future__ import annotations

import functools
import os
import signal
import subprocess
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_fork  # noqa: E402

CHILD_FLAG = "--child"
WORKERS = 2              # the fake run's pool size (its WORKERS_MAX)
JOBS = WORKERS * 2       # so jobs are queued behind the workers when the stop comes
SLEEP_S = "30"           # each job's sleep: far longer than the test, so only the stop can end it
READY_TIMEOUT_S = 20.0   # for the workers to start their sleeps, and for the run and its tree to end
POLL_S = 0.05
STOPPED_PREFIX = "seoul_fork: STOPPED by signal "

failures: list[str] = []


def check(ok: bool, what: str) -> None:
    if not ok:
        failures.append(what)
        print("FAIL " + what, flush=True)


def sleeping_job(pid_file: str, i: int) -> int:
    """In a worker: starts a sleep, records `<worker pid> <sleep pid>` in pid_file, and waits on the sleep."""
    sleeper = subprocess.Popen(["sleep", SLEEP_S], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    with open(pid_file, "a", encoding="utf-8") as f:
        f.write("%d %d\n" % (os.getpid(), sleeper.pid))
    sleeper.wait()
    return i


def child(pid_file: str) -> None:
    """The fake run: JOBS sleeping jobs on a pool of WORKERS."""
    seoul_fork.WORKERS_MAX = WORKERS
    seoul_fork.run_ordered([functools.partial(sleeping_job, pid_file, i) for i in range(JOBS)])


def recorded(pid_file: str) -> list[int]:
    if not os.path.exists(pid_file):
        return []
    with open(pid_file, encoding="utf-8") as f:
        return [int(pid) for line in f for pid in line.split()]


def alive(pid: int) -> bool:
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:   # a reused pid that isn't ours
        return False
    return True


def wait_until(condition, timeout_s: float) -> bool:
    deadline = time.monotonic() + timeout_s
    while not condition():
        if time.monotonic() > deadline:
            return False
        time.sleep(POLL_S)
    return True


def stop_run(signum: int) -> None:
    """One fake run stopped by signum, checked."""
    name = signal.Signals(signum).name
    with tempfile.TemporaryDirectory() as tmp:
        pid_file = os.path.join(tmp, "pids")
        run = subprocess.Popen([sys.executable, os.path.abspath(__file__), CHILD_FLAG, pid_file],
                               stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        pids: list[int] = []
        try:
            ready = wait_until(lambda: len(recorded(pid_file)) >= WORKERS * 2, READY_TIMEOUT_S)
            check(ready, "%s: the fake run's %d workers start their sleeps" % (name, WORKERS))
            pids = recorded(pid_file)
            run.send_signal(signum)
            try:
                _, err = run.communicate(timeout=READY_TIMEOUT_S)
            except subprocess.TimeoutExpired:
                err = "(still running after %s s)" % READY_TIMEOUT_S
            check(run.returncode == seoul_fork.SIGNAL_EXIT_BASE + signum,
                  "%s: the run exits %d (got %s)" % (name, seoul_fork.SIGNAL_EXIT_BASE + signum, run.returncode))
            check(STOPPED_PREFIX + name in err, "%s: the run prints its STOPPED line (stderr: %r)" % (name, err))
            gone = wait_until(lambda: not any(alive(pid) for pid in pids), READY_TIMEOUT_S)
            check(gone, "%s: no worker or sleep survives (alive: %s)" % (name, [p for p in pids if alive(p)]))
            check(recorded(pid_file) == pids, "%s: the queued jobs never start" % name)
        finally:
            if run.poll() is None:
                run.kill()
                run.wait()
            for pid in recorded(pid_file):   # a failed stop leaves nothing behind either
                if alive(pid):
                    os.kill(pid, signal.SIGKILL)


def handlers_put_back() -> None:
    before = {signum: signal.getsignal(signum) for signum in seoul_fork.STOP_SIGNALS}
    values = seoul_fork.run_ordered([functools.partial(int, i) for i in range(WORKERS)])
    after = {signum: signal.getsignal(signum) for signum in seoul_fork.STOP_SIGNALS}
    check(values == list(range(WORKERS)) and after == before, "run_ordered puts back the handlers it replaced")


def main() -> None:
    if len(sys.argv) == 3 and sys.argv[1] == CHILD_FLAG:
        child(sys.argv[2])
        return
    for signum in seoul_fork.STOP_SIGNALS:
        stop_run(signum)
    handlers_put_back()
    if failures:
        print("%d FAILED" % len(failures))
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
