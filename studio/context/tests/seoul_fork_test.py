#!/usr/bin/env python3
"""Offline test of studio/context/seoul_fork.py: run_ordered hands back each job's value in job order, writes what the
jobs print (stdout and stderr) in job order whichever finishes first, leaves the parent's state as it was when a job
edits it, keeps one job's edits from every other job when the jobs outnumber the workers, raises JobError for a job
that raises after writing the output of the jobs before it, and runs a single job in this process.
Run from the repo root: python3 studio/context/tests/seoul_fork_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
from __future__ import annotations

import contextlib
import functools
import io
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_fork  # noqa: E402

failures: list[str] = []
JOBS = 5
STAGGER_S = 0.05     # job i waits (JOBS - i) times this, so the later jobs finish first
STATE = {"edits": 0}
FAIL_AT = 2          # the job that raises in the error case


def check(ok: bool, what: str) -> None:
    if not ok:
        failures.append(what)
        sys.__stdout__.write("FAIL " + what + "\n")


def job(i: int) -> int:
    time.sleep((JOBS - i) * STAGGER_S)
    STATE["edits"] += 1
    print("out %d" % i)
    print("err %d" % i, file=sys.stderr)
    return i * i


def edits_and_reads() -> int:
    STATE["edits"] += 1
    return STATE["edits"]


def failing(i: int) -> int:
    print("out %d" % i)
    if i == FAIL_AT:
        raise ValueError("job %d fails" % i)
    return i


def captured(jobs):
    out, err = io.StringIO(), io.StringIO()
    raised = None
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
        try:
            values = seoul_fork.run_ordered(jobs)
        except seoul_fork.JobError as e:
            values, raised = None, e
    return values, out.getvalue(), err.getvalue(), raised


def main() -> None:
    values, out, err, _ = captured([functools.partial(job, i) for i in range(JOBS)])
    check(values == [i * i for i in range(JOBS)], "run_ordered: the values in job order")
    check(out == "".join("out %d\n" % i for i in range(JOBS)), "run_ordered: stdout in job order")
    check(err == "".join("err %d\n" % i for i in range(JOBS)), "run_ordered: stderr in job order")
    check(STATE["edits"] == 0, "run_ordered: a job's edits stay in its child")
    values, _, _, _ = captured([edits_and_reads] * (seoul_fork.WORKERS_MAX * 2))
    check(values == [1] * (seoul_fork.WORKERS_MAX * 2),
          "run_ordered: more jobs than workers, no job sees another's edits")
    values, out, _, raised = captured([functools.partial(failing, i) for i in range(JOBS)])
    check(raised is not None and "job %d fails" % FAIL_AT in str(raised), "run_ordered: a raising job raises JobError")
    check(out.startswith("".join("out %d\n" % i for i in range(FAIL_AT))), "run_ordered: the jobs before it are written")
    values, out, _, _ = captured([functools.partial(job, 0)])
    check(values == [0] and STATE["edits"] == 1, "run_ordered: a single job runs in this process")
    if failures:
        print("%d FAILED" % len(failures))
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
