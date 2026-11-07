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

The suite: python3 studio/context/tests/seoul_fork_test.py
"""
from __future__ import annotations

import io
import multiprocessing
import os
import sys
import traceback
from typing import Any, Callable, Optional, Sequence

FORK = "fork"           # the start method: children share the parent's state as it stands
WORKERS_MAX = 8         # children at once, at most
TASKS_PER_CHILD = 1     # a worker runs one job and is replaced, so more jobs than workers never share a process
_JOBS: Optional[Sequence[Callable[[], Any]]] = None   # the jobs of the run_ordered call in progress (forked children read it)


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


def _fork_context() -> Optional[Any]:
    try:
        return multiprocessing.get_context(FORK)
    except ValueError:
        return None


def run_ordered(jobs: Sequence[Callable[[], Any]]) -> list[Any]:
    global _JOBS
    context = _fork_context()
    if context is None or len(jobs) <= 1:
        return [job() for job in jobs]
    sys.stdout.flush()
    sys.stderr.flush()
    _JOBS = jobs
    try:
        with context.Pool(min(len(jobs), WORKERS_MAX, os.cpu_count() or 1), maxtasksperchild=TASKS_PER_CHILD) as pool:
            done = pool.map(_run, range(len(jobs)), chunksize=1)
    finally:
        _JOBS = None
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
