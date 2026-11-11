#!/usr/bin/env python3
"""The fold and the journal tail: replay, idempotence, out-of-order arrival, a half-written line, malformed lines.
Run from the repo root: python3 tools/dash/tests/test_fold.py
"""
from __future__ import annotations

import os
import random
import tempfile
import unittest

import dashtest as dt

import events as ev
import fold
import journal


def parsed(*lines: bytes) -> list:
    return [ev.parse_line(raw) for raw in lines]


class FoldTest(unittest.TestCase):
    def lines(self) -> list:
        return [
            dt.line("b4", 1, "brief63:server", "start", t="2026-11-11T20:00:00.000Z", owner="b4", title="server",
                    pid=123, log="/tmp/x.log", expect_s=600, branch="b4-63-dash"),
            dt.line("b4", 2, "brief63:server", "step", t="2026-11-11T20:01:00.000Z", stage="core", n=1, total=3),
            dt.line("b4", 3, "brief63:server", "block", t="2026-11-11T20:02:00.000Z", reason="waiting on mcheck"),
            dt.line("b4", 4, "brief63:server", "step", t="2026-11-11T20:03:00.000Z", stage="flush", n=2, total=3),
            dt.line("b4", 5, "brief63:server", "note", t="2026-11-11T20:03:30.000Z", text="half way"),
            dt.line("b4", 6, "brief63:server", "done", t="2026-11-11T20:04:00.000Z", result="pass", sha="abc123"),
            dt.line("main", 1, None, "needs-user", t="2026-11-11T20:00:10.000Z", nid="main:1", text="upload"),
            dt.line("main", 2, None, "needs-user", t="2026-11-11T20:00:20.000Z", nid="main:2", text="badge"),
            dt.line("main", 3, None, "needs-user-clear", t="2026-11-11T20:00:30.000Z", nid="main:1"),
        ]

    def folded(self, events: list) -> fold.Fold:
        result = fold.Fold()
        for event in events:
            result.add(event)
        return result

    def test_fold(self) -> None:
        result = self.folded(parsed(*self.lines()))
        task = result.tasks["brief63:server"]
        self.assertEqual(task["state"], fold.STATE_DONE_PASS)
        self.assertEqual((task["stage"], task["n"], task["total"]), ("flush", 2, 3))
        self.assertEqual(task["sha"], "abc123")
        self.assertEqual(task["started"], "2026-11-11T20:00:00.000Z")
        self.assertEqual(task["ended"], "2026-11-11T20:04:00.000Z")
        self.assertEqual(task["notes"][-1]["text"], "half way")
        self.assertEqual([n["nid"] for n in result.needs_user], ["main:2"])

    def test_seq_zero_accepted(self) -> None:
        self.assertEqual(ev.parse_line(dt.line("b4", 0, "t", "note", text="first"))["seq"], 0)

    def test_blocked_until_next_step(self) -> None:
        result = self.folded(parsed(*self.lines()[:3]))
        task = result.tasks["brief63:server"]
        self.assertEqual((task["state"], task["reason"]), (fold.STATE_BLOCKED, "waiting on mcheck"))

    def test_idempotent_replay(self) -> None:
        events = parsed(*self.lines())
        once = self.folded(events)
        twice = self.folded(events + parsed(*self.lines()))
        self.assertEqual(once.tasks, twice.tasks)
        self.assertEqual(once.needs_user, twice.needs_user)
        self.assertFalse(twice.add(events[0]))

    def test_out_of_order(self) -> None:
        events = parsed(*self.lines())
        reference = self.folded(events)
        for seed in range(20):
            shuffled = list(events)
            random.Random(seed).shuffle(shuffled)
            result = self.folded(shuffled)
            self.assertEqual(result.tasks, reference.tasks, f"seed {seed}")
            self.assertEqual(result.needs_user, reference.needs_user, f"seed {seed}")

    def test_done_is_final_until_a_new_start(self) -> None:
        events = parsed(*self.lines())
        late = parsed(dt.line("b4", 7, "brief63:server", "step", t="2026-11-11T20:05:00.000Z", stage="x", n=3,
                              total=3))
        result = self.folded(events + late)
        self.assertEqual(result.tasks["brief63:server"]["state"], fold.STATE_DONE_PASS)
        again = parsed(dt.line("b4", 8, "brief63:server", "start", t="2026-11-11T20:06:00.000Z", owner="b4",
                               title="again"))
        result.add(again[0])
        self.assertEqual(result.tasks["brief63:server"]["state"], fold.STATE_RUNNING)
        self.assertIsNone(result.tasks["brief63:server"]["sha"])


class TailTest(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.root = self.temp.name
        self.path = os.path.join(journal.journal_dir(self.root), "b4.jsonl")

    def tearDown(self) -> None:
        self.temp.cleanup()

    def test_half_written_then_completed(self) -> None:
        first = dt.line("b4", 1, "t1", "start", owner="b4", title="one")
        second = dt.line("b4", 2, "t1", "step", stage="s", n=1, total=2)
        dt.append(self.root, "b4", first + second[:20])
        chunk = journal.read_new("b4", self.path, journal.Health())
        self.assertEqual([e["id"] for e in chunk.events], ["b4:1"])
        self.assertEqual((chunk.health.offset, chunk.health.pending, chunk.health.malformed), (len(first), 20, 0))
        self.assertIsNone(journal.read_new("b4", self.path, chunk.health), "an unchanged half line is not re-read")
        dt.append(self.root, "b4", second[20:])
        later = journal.read_new("b4", self.path, chunk.health)
        self.assertEqual([e["id"] for e in later.events], ["b4:2"])
        self.assertEqual((later.health.offset, later.health.pending, later.health.malformed),
                         (len(first) + len(second), 0, 0))

    def test_malformed_counted(self) -> None:
        good = dt.line("b4", 1, "t1", "start", owner="b4", title="one")
        bad = [b"not json\n", b"{\"id\":\"b4:2\"}\n", b"[1,2]\n", b"\xff\xfe\n",
               dt.line("b4", 3, "t1", "done", result="maybe"),
               dt.line("b5", 1, "t1", "note", text="another writer's line"),
               dt.line("b4", 4, "t1", "step", stage="s", n="1", total=2)]
        dt.append(self.root, "b4", good + b"".join(bad) + dt.line("b4", 5, "t1", "note", text="ok"))
        chunk = journal.read_new("b4", self.path, journal.Health())
        self.assertEqual([e["id"] for e in chunk.events], ["b4:1", "b4:5"])
        self.assertEqual(chunk.health.malformed, len(bad))

    def test_partial_then_new_line_is_one_malformed(self) -> None:
        # mcheck starts its next line on a fresh line after a trailing partial one (the contract)
        partial = dt.line("b4", 1, "t1", "start", owner="b4", title="one")[:15]
        dt.append(self.root, "b4", partial + b"\n" + dt.line("b4", 2, "t1", "start", owner="b4", title="two"))
        chunk = journal.read_new("b4", self.path, journal.Health())
        self.assertEqual(([e["id"] for e in chunk.events], chunk.health.malformed), (["b4:2"], 1))

    def test_truncated_journal_is_read_again(self) -> None:
        dt.append(self.root, "b4", dt.line("b4", 1, "t1", "start", owner="b4", title="one") * 3)
        chunk = journal.read_new("b4", self.path, journal.Health())
        os.truncate(self.path, 0)
        dt.append(self.root, "b4", dt.line("b4", 2, "t1", "note", text="n"))
        again = journal.read_new("b4", self.path, chunk.health)
        self.assertEqual(([e["id"] for e in again.events], again.health.resets), (["b4:2"], 1))


if __name__ == "__main__":
    unittest.main()
