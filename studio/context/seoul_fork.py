"""Runs independent jobs of the Seoul plan in forked processes, in a fixed order (seoul_plan.run_sections' checks and
clients): each job reads the parent's state as it stood at the fork and hands back a picklable value; what a job prints
is held and written out in job order, so the output reads as if the jobs had run one after another.

API
    run_ordered(jobs) -> [value]: jobs a list of callables taking no arguments; each value in job order. Each job runs
        in a child of its own forked from this process (at most WORKERS_MAX at once, never more than the jobs or the
        CPUs), its stdout and stderr captured; after all finish, each job's stdout, then its stderr, is written to this
        process's streams in job order. A job that raises makes run_ordered raise JobError (its traceback in the
        message) once the output of the jobs before it is written. Where fork is unavailable, or for a single job, the
        jobs run here in order, unchanged. Edits a job makes to the parent's objects stay in its child, and no other job
        sees them. A pool worker is daemonic and can't start children, so a job never calls run_ordered: a caller
        with sub-jobs lists them all in one call (seoul_plan.run_sections).

A stop takes the whole tree (docs/BUILDER.md "Heavy runs" item 4). Each pool worker leads a process group of its own,
so the processes a job starts (stylua, luau, git) share its group, and resets SIGTERM and SIGINT to their defaults.
While the pool runs, this process (on the main thread) traps SIGTERM and SIGINT: on either it marks the run stopped (a
worker the pool forks after that exits before it takes a job), sends SIGTERM to every worker's group, sends SIGKILL to
the groups still alive after STOP_GRACE_S, writes `seoul_fork: STOPPED by signal <name>: ended <n> worker groups` to
stderr and exits with SIGNAL_EXIT_BASE plus the signal's number, at once, through no handler of its caller's (a caller
that catches SystemExit can't hold the run open). The previous handlers come back when the pool ends. A caller that
stops this process's tree from outside waits longer than STOP_GRACE_S before it sends SIGKILL, so the workers' groups,
which its own group no longer reaches, end here first.

The suites: python3 studio/context/tests/seoul_fork_test.py and python3 studio/context/tests/seoul_fork_stop_test.py
"""
from __future__ import annotations

import io
import multiprocessing
import os
import signal
import sys
import threading
import time
import traceback
from typing import Any, Callable, Optional, Sequence

FORK = "fork"           # the start method: children share the parent's state as it stands
WORKERS_MAX = 8         # children at once, at most
TASKS_PER_CHILD = 1     # a worker runs one job and is replaced, so more jobs than workers never share a process
_JOBS: Optional[Sequence[Callable[[], Any]]] = None   # the jobs of the run_ordered call in progress (forked children read it)
STOP_SIGNALS = (signal.SIGTERM, signal.SIGINT)   # the signals that stop a run and its whole tree
STOP_GRACE_S = 2.0      # a worker group's time to end on SIGTERM before it gets SIGKILL
STOP_POLL_S = 0.05      # how often a stop checks whether the worker groups have ended
SIGNAL_EXIT_BASE = 128  # a stopped run exits with this plus the signal's number, as a shell reports a signal
STOPPED_LINE = "seoul_fork: STOPPED by signal %s: ended %d worker groups\n"
UNTRAPPED_LINE = "seoul_fork: not on the main thread, so a SIGTERM or SIGINT won't end the pool's workers\n"


class JobError(RuntimeError):
    """A forked job raised; the message holds its traceback."""


def _run(index: int) -> tuple[bool, Any, str, str]:
    """In a child: job index run with its streams captured: (ok, value or traceback text, stdout, stderr)."""
    assert _JOBS is not None
    out, err = io.StringIO(), io.StringIO()
    sys.stdout, sys.stderr = out, err
    try:
        value: Any = _JOBS[index]()
        ok = True
    except BaseException:   # handed to the parent, which raises JobError with it
        value, ok = traceback.format_exc(), False
    finally:
        sys.stdout, sys.stderr = sys.__stdout__, sys.__stderr__
    return ok, value, out.getvalue(), err.getvalue()


class _Stop:
    """The stop of one run_ordered call's pool: the process that owns it, and the signal that stopped it, if one did
    (a worker forked after that reads it in _worker_start and exits)."""

    def __init__(self) -> None:
        self.owner = os.getpid()
        self.signum: Optional[int] = None


_STOP: Optional[_Stop] = None   # the stop of the run_ordered call in progress (forked workers read it)


def _worker_start() -> None:
    """In a new pool worker: its own process group, the default SIGTERM and SIGINT, and an exit before any job when
    the run has stopped."""
    for signum in STOP_SIGNALS:
        signal.signal(signum, signal.SIG_DFL)
    if _STOP is not None and _STOP.signum is not None:
        os._exit(SIGNAL_EXIT_BASE + _STOP.signum)
    os.setpgid(0, 0)


def _signal_group(pid: int, signum: int) -> bool:
    """Sends signum to the group pid leads, or to pid alone when it doesn't lead one yet; False when neither is
    alive."""
    for send in (os.killpg, os.kill):
        try:
            send(pid, signum)
            return True
        except ProcessLookupError:
            continue
        except PermissionError:   # a reused pid that isn't ours: nothing of this run's is left there
            return False
    return False


def _end_groups(pids: list[int], grace_s: float) -> None:
    """SIGTERM to each worker's group, then SIGKILL to the groups still alive after grace_s, counted as grace_s /
    STOP_POLL_S polls of STOP_POLL_S each (no clock is read)."""
    alive = [pid for pid in pids if _signal_group(pid, signal.SIGTERM)]
    for _ in range(round(grace_s / STOP_POLL_S)):
        if not alive:
            break
        multiprocessing.active_children()   # reaps the workers that have ended
        time.sleep(STOP_POLL_S)
        alive = [pid for pid in alive if _signal_group(pid, 0)]
    for pid in alive:
        _signal_group(pid, signal.SIGKILL)


def _stop_tree(stop: _Stop, signum: int) -> None:
    """The handler's work: every worker's group ended, the line on stderr, and the exit."""
    if os.getpid() != stop.owner:   # a worker that hasn't reset the handler yet ends as the default would end it
        os._exit(SIGNAL_EXIT_BASE + signum)
    stop.signum = signum
    seen = [p.pid for p in multiprocessing.active_children() if p.pid is not None]
    _end_groups(seen, STOP_GRACE_S)
    late = [p.pid for p in multiprocessing.active_children() if p.pid is not None and p.pid not in seen]
    _end_groups(late, 0.0)   # forked while the first pass ran, before it saw the stop
    os.write(sys.__stderr__.fileno(), (STOPPED_LINE % (signal.Signals(signum).name, len(seen) + len(late))).encode())
    os._exit(SIGNAL_EXIT_BASE + signum)


def _trap(stop: _Stop) -> Optional[dict[int, Any]]:
    """Traps STOP_SIGNALS for stop's pool; the handlers they replace, or None off the main thread (signal.signal only
    works there), which is said on stderr."""
    if threading.current_thread() is not threading.main_thread():
        sys.stderr.write(UNTRAPPED_LINE)
        return None
    previous = {}
    for signum in STOP_SIGNALS:
        previous[signum] = signal.signal(signum, lambda got, _frame: _stop_tree(stop, got))
    return previous


def _untrap(previous: Optional[dict[int, Any]]) -> None:
    """Puts back the handlers _trap replaced (the default where one was set outside Python)."""
    for signum, handler in (previous or {}).items():
        signal.signal(signum, signal.SIG_DFL if handler is None else handler)


def _fork_context() -> Optional[Any]:
    try:
        return multiprocessing.get_context(FORK)
    except ValueError:
        return None


def run_ordered(jobs: Sequence[Callable[[], Any]]) -> list[Any]:
    global _JOBS, _STOP
    context = _fork_context()
    if context is None or len(jobs) <= 1:
        return [job() for job in jobs]
    sys.stdout.flush()
    sys.stderr.flush()
    _JOBS, _STOP = jobs, _Stop()
    previous = _trap(_STOP)
    try:
        with context.Pool(min(len(jobs), WORKERS_MAX, os.cpu_count() or 1), initializer=_worker_start,
                          maxtasksperchild=TASKS_PER_CHILD) as pool:
            done = pool.map(_run, range(len(jobs)), chunksize=1)
    finally:
        _untrap(previous)
        _JOBS, _STOP = None, None
    values = []
    for ok, value, out, err in done:
        sys.stdout.write(out)
        sys.stdout.flush()
        sys.stderr.write(err)
        sys.stderr.flush()
        if not ok:
            raise JobError("seoul_fork: a job raised in its child:\n%s" % value)
        values.append(value)
    return values
