#!/usr/bin/env python3
"""The flush schedule: in-process on timers the test fires, events inside one window make one flush, run when the
window's timer fires and not before; no event, no second flush; a failure keeps its events pending and arms a retry
that succeeds. Through the server with a shortened window: the flush armed at start runs, a done flushes, a failure
shows on the page and is retried, a missing mcheck shows, and the server's run passes MCHECK_ROOT. A fake mcheck records
each run. Every wait is on a recorded run or a state the server shows; its only deadline is dashtest.HANG_GUARD_S. How
soon a flush follows its first event (the window) is a latency, not asserted here.
Run from the repo root: python3 tools/dash/tests/test_flush.py
"""
from __future__ import annotations

import os
import stat
import sys
import tempfile
import time
import unittest

import dashtest as dt

import flush

DELAY_S = 0.6
POLL_S = 0.05
FAKE = """#!{python}
import os, sys
with open({record!r}, "a") as f:
    f.write("%s %s\\n" % (" ".join(sys.argv[1:]), os.environ.get("MCHECK_ROOT", "")))
if os.path.exists({fail!r}):
    print("push rejected", file=sys.stderr)
    sys.exit(1)
print("progress: 3 events, b4")
"""


class FakeTimers:
    """threading.Timer's stand-in: each timer made is kept with its delay and function, and runs only when the test
    fires it."""

    class Timer:
        def __init__(self, delay_s: float, function) -> None:
            self.delay_s = delay_s
            self.function = function
            self.daemon = False
            self.cancelled = False

        def start(self) -> None:
            pass

        def cancel(self) -> None:
            self.cancelled = True

    def __init__(self) -> None:
        self.made: list = []

    def __call__(self, delay_s: float, function) -> "FakeTimers.Timer":
        timer = self.Timer(delay_s, function)
        self.made.append(timer)
        return timer

    def fire(self, index: int) -> None:
        self.made[index].function()


class FakeMcheck:
    """A temp folder with the fake mcheck, its run record and its fail switch."""

    def __init__(self, temp: str) -> None:
        self.record = os.path.join(temp, "runs.txt")
        self.fail = os.path.join(temp, "fail")
        self.path = os.path.join(temp, "mcheck")
        with open(self.path, "w") as f:
            f.write(FAKE.format(python=sys.executable, record=self.record, fail=self.fail))
        os.chmod(self.path, os.stat(self.path).st_mode | stat.S_IEXEC)

    def runs(self) -> list:
        if not os.path.exists(self.record):
            return []
        with open(self.record) as f:
            return [line.split() for line in f]


class FlusherTest(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.fake = FakeMcheck(self.temp.name)
        self.timers = FakeTimers()
        self.flusher = flush.Flusher([self.fake.path, *flush.FLUSH_ARGS], dict(os.environ), self.temp.name,
                                     lambda state: None, delay_s=DELAY_S, timer=self.timers)

    def tearDown(self) -> None:
        self.flusher.stop()
        self.temp.cleanup()

    def test_one_flush_per_window(self) -> None:
        for _ in range(3):
            self.flusher.arm()
        self.assertEqual([t.delay_s for t in self.timers.made], [DELAY_S], "three events in one window, one timer")
        self.assertEqual(self.flusher.state()["state"], flush.FLUSH_WAITING)
        self.assertEqual(self.fake.runs(), [], "a flush ran before its window's end")
        self.timers.fire(0)
        self.assertEqual(len(self.fake.runs()), 1)
        state = self.flusher.state()
        self.assertEqual((state["state"], state["pending_since"]), (flush.FLUSH_IDLE, None))
        self.assertEqual(state["last"]["result"], flush.RESULT_OK)
        self.assertEqual(state["last"]["line"], "progress: 3 events, b4")
        self.assertEqual(len(self.timers.made), 1, "no event, no second flush")

    def test_failure_keeps_its_events_pending_and_retries(self) -> None:
        open(self.fake.fail, "w").close()
        self.flusher.arm()
        since = self.flusher.state()["pending_since"]
        self.timers.fire(0)
        state = self.flusher.state()
        self.assertEqual(state["last"]["result"], flush.RESULT_FAILED)
        self.assertEqual(state["last"]["line"], "exit 1: push rejected")
        self.assertEqual((state["state"], state["pending_since"]), (flush.FLUSH_WAITING, since))
        self.assertEqual([t.delay_s for t in self.timers.made], [DELAY_S, DELAY_S], "the retry's window")
        os.unlink(self.fake.fail)
        self.timers.fire(1)
        state = self.flusher.state()
        self.assertEqual((state["last"]["result"], state["pending_since"]), (flush.RESULT_OK, None))
        self.assertEqual(len(self.fake.runs()), 2)


class ServerFlushTest(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.root = os.path.join(self.temp.name, "root")
        os.makedirs(self.root)
        self.fake = FakeMcheck(self.temp.name)
        self.server: dt.Server | None = None

    def tearDown(self) -> None:
        if self.server is not None:
            self.server.stop()
        self.temp.cleanup()

    def start(self, mcheck: str | None = None) -> dt.Server:
        self.server = dt.Server(self.root, "--mcheck", mcheck or self.fake.path, "--flush-delay-s", str(DELAY_S))
        return self.server

    def wait_runs(self, count: int) -> list:
        deadline = time.monotonic() + dt.HANG_GUARD_S
        while len(self.fake.runs()) < count:
            self.assertLess(time.monotonic(), deadline, f"hang: never {count} flushes: {self.fake.runs()}")
            time.sleep(POLL_S)
        return self.fake.runs()

    def test_done_flushes(self) -> None:
        s = self.start()
        self.wait_runs(1)  # the flush armed at start
        s.notify(dt.line("b4", 1, "t", "done", result="pass"))
        runs = self.wait_runs(2)
        self.assertEqual(runs[1], ["flush", self.root])

    def test_failure_shows_and_retries(self) -> None:
        open(self.fake.fail, "w").close()
        s = self.start()
        self.wait_runs(1)
        state = s.wait_state(lambda st: (st.get("flush") or {}).get("last") is not None, dt.HANG_GUARD_S)["flush"]
        self.assertEqual(state["last"]["result"], flush.RESULT_FAILED)
        self.assertEqual(state["last"]["line"], "exit 1: push rejected")
        os.unlink(self.fake.fail)
        self.wait_runs(2)  # the retry, with no new event
        state = s.wait_state(lambda st: st["flush"]["last"]["result"] == flush.RESULT_OK, dt.HANG_GUARD_S)["flush"]
        self.assertIsNone(state["pending_since"])

    def test_missing_mcheck_shows(self) -> None:
        s = self.start(os.path.join(self.temp.name, "no-such-mcheck"))
        state = s.wait_state(lambda st: (st.get("flush") or {}).get("last") is not None, dt.HANG_GUARD_S)["flush"]
        self.assertEqual(state["last"]["result"], flush.RESULT_MISSING)
        self.assertIn("not found", state["last"]["line"])


if __name__ == "__main__":
    unittest.main()
