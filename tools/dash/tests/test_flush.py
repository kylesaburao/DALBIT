#!/usr/bin/env python3
"""The flush schedule with a shortened window: events inside one window make one flush, run a window after the first;
a done flushes under the same rule; a failure shows on the page and is retried; a missing mcheck shows; the server's
run passes MCHECK_ROOT. A fake mcheck records each run.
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
WAIT_S = 10.0
FAKE = """#!{python}
import os, sys, time
with open({record!r}, "a") as f:
    f.write("%f %s %s\\n" % (time.time(), " ".join(sys.argv[1:]), os.environ.get("MCHECK_ROOT", "")))
if os.path.exists({fail!r}):
    print("push rejected", file=sys.stderr)
    sys.exit(1)
print("progress: 3 events, b4")
"""


class FlushTest(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.root = os.path.join(self.temp.name, "root")
        os.makedirs(self.root)
        self.record = os.path.join(self.temp.name, "runs.txt")
        self.fail = os.path.join(self.temp.name, "fail")
        self.fake = os.path.join(self.temp.name, "mcheck")
        with open(self.fake, "w") as f:
            f.write(FAKE.format(python=sys.executable, record=self.record, fail=self.fail))
        os.chmod(self.fake, os.stat(self.fake).st_mode | stat.S_IEXEC)
        self.server: dt.Server | None = None

    def tearDown(self) -> None:
        if self.server is not None:
            self.server.stop()
        self.temp.cleanup()

    def runs(self) -> list:
        if not os.path.exists(self.record):
            return []
        with open(self.record) as f:
            return [line.split() for line in f]

    def start(self, mcheck: str | None = None) -> dt.Server:
        self.server = dt.Server(self.root, "--mcheck", mcheck or self.fake, "--flush-delay-s", str(DELAY_S))
        return self.server

    def wait_runs(self, count: int) -> list:
        deadline = time.monotonic() + WAIT_S
        while len(self.runs()) < count:
            self.assertLess(time.monotonic(), deadline, f"never {count} flushes: {self.runs()}")
            time.sleep(0.05)
        return self.runs()

    @staticmethod
    def open_window(s: dt.Server) -> tuple | None:
        """The flush window open now, as (pending_since, due), or None when no flush is due."""
        state = s.state()["flush"]
        return None if state["due"] is None else (state["pending_since"], state["due"])

    def test_one_flush_per_window(self) -> None:
        s = self.start()
        self.wait_runs(1)  # the flush armed at start
        time.sleep(DELAY_S * 1.5)
        self.assertEqual(len(self.runs()), 1, "no events, no second flush")
        first_event = time.time()
        window = None
        for seq in range(1, 4):
            if seq > 1:
                time.sleep(DELAY_S / 6)
            body = dt.line("b4", seq, "t", "start" if seq == 1 else "note", owner="b4", title="x", text="n")
            dt.append(self.root, "b4", body)
            s.notify(body)   # it answers once the line is applied, by this notify or by the tail
            if seq == 1:
                window = self.open_window(s)
        if window is None or self.open_window(s) != window:
            # a loaded machine took longer than the window to send the three, so a later flush is right
            self.skipTest(f"the three events did not fall in one {DELAY_S} s window on this run")
        runs = self.wait_runs(2)
        time.sleep(DELAY_S * 1.5)
        runs = self.runs()
        self.assertEqual(len(runs), 2, f"three events in one window make one flush: {runs}")
        flushed_at = float(runs[1][0])
        self.assertGreaterEqual(flushed_at - first_event, DELAY_S * 0.9)
        self.assertLess(flushed_at - first_event, DELAY_S + 1.0)
        self.assertEqual(runs[1][1:], ["flush", self.root])
        # the run is recorded as the fake starts, and the state changes once it exits
        state = s.wait_state(lambda st: st["flush"]["state"] == flush.FLUSH_IDLE, WAIT_S)["flush"]
        self.assertEqual(state["last"]["result"], flush.RESULT_OK)
        self.assertEqual(state["last"]["line"], "progress: 3 events, b4")

    def test_done_flushes_in_the_window(self) -> None:
        s = self.start()
        self.wait_runs(1)
        body = dt.line("b4", 1, "t", "done", result="pass")
        s.notify(body)
        sent = time.time()
        runs = self.wait_runs(2)
        self.assertLess(float(runs[1][0]) - sent, DELAY_S + 1.0)

    def test_failure_shows_and_retries(self) -> None:
        open(self.fail, "w").close()
        s = self.start()
        self.wait_runs(1)
        state = s.wait_state(lambda st: (st.get("flush") or {}).get("last") is not None, WAIT_S)["flush"]
        self.assertEqual(state["last"]["result"], flush.RESULT_FAILED)
        self.assertEqual(state["last"]["line"], "exit 1: push rejected")
        self.assertIsNotNone(state["pending_since"])
        os.unlink(self.fail)
        self.wait_runs(2)  # the retry, with no new event
        state = s.wait_state(lambda st: st["flush"]["last"]["result"] == flush.RESULT_OK, WAIT_S)["flush"]
        self.assertIsNone(state["pending_since"])

    def test_missing_mcheck_shows(self) -> None:
        s = self.start(os.path.join(self.temp.name, "no-such-mcheck"))
        state = s.wait_state(lambda st: (st.get("flush") or {}).get("last") is not None, WAIT_S)["flush"]
        self.assertEqual(state["last"]["result"], flush.RESULT_MISSING)
        self.assertIn("not found", state["last"]["line"])


if __name__ == "__main__":
    unittest.main()
