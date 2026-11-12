#!/usr/bin/env python3
"""The server: a kill mid-run replays to a fresh fold's state, SSE carries a change by the notify alone (posted before
the journal holds its line, so the tail can't apply it first), by mcheck's order of journal write then notify (answered
"applied" or "seen", whichever of notify and tail came first) and by the tail alone, the snapshot is atomic, and a
damaged snapshot means a full refold. Every wait is on a state or a pushed message; its only deadline is the hang
guard. How soon a change reaches the page (server.LIVE_TARGET_S) is a latency, not asserted here.
Run from the repo root: python3 tools/dash/tests/test_server.py
"""
from __future__ import annotations

import json
import os
import tempfile
import threading
import unittest

import dashtest as dt

import hub
import journal
import server

FOLD_WAIT_S = dt.HANG_GUARD_S
NOTIFY_APPLIED = "applied\n"   # POST /notify's answers (server.Handler.do_POST): a new id, and an id already applied
NOTIFY_SEEN = "seen\n"


def folded_part(state: dict) -> dict:
    return {k: state[k] for k in hub.FOLDED_KEYS}


class ServerTest(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.root = self.temp.name
        self.servers: list = []

    def tearDown(self) -> None:
        for s in self.servers:
            s.stop()
        self.temp.cleanup()

    def start(self) -> dt.Server:
        s = dt.Server(self.root)
        self.servers.append(s)
        return s

    def batch(self, writer: str, first: int, count: int) -> None:
        data = b""
        for seq in range(first, first + count):
            task = f"{writer}-task{seq % 4}"
            data += dt.line(writer, seq, task, "step", stage=f"s{seq}", n=seq, total=first + count)
        dt.append(self.root, writer, data)

    def test_kill_mid_run_replays_to_a_fresh_fold(self) -> None:
        for writer in ("b4", "main", "mjob"):
            dt.append(self.root, writer, dt.line(writer, 1, f"{writer}-task1", "start", owner=writer, title="t"))
            self.batch(writer, 2, 30)
        first = self.start()
        first.wait_state(lambda s: sum(t["events"] for t in s["tasks"].values()) == 93, FOLD_WAIT_S)
        self.batch("b4", 32, 10)
        dt.append(self.root, "b4", b"garbage\n")
        first.wait_state(lambda s: sum(t["events"] for t in s["tasks"].values()) == 103
                         and s["journals"]["b4"]["malformed"] == 1, FOLD_WAIT_S)   # the kill comes mid-run
        first.kill()
        self.batch("b4", 42, 10)
        self.batch("main", 32, 5)
        dt.append(self.root, "mjob", dt.line("mjob", 32, "mjob-task1", "done", result="fail"))
        second = self.start()
        reference = dt.once(self.root)
        state = second.wait_state(lambda s: folded_part(s) == reference, FOLD_WAIT_S)
        self.assertEqual(state["server"]["snapshot"], server.SNAPSHOT_LOADED)
        self.assertEqual(state["journals"]["b4"]["malformed"], 1)
        self.assertEqual(state["tasks"]["mjob-task1"]["state"], "done-fail")

    def test_sse_change_after_notify_and_by_tail(self) -> None:
        s = self.start()
        sse = dt.Sse(s.port)

        def task_event(task: str):
            return lambda name, data: name == hub.EVENT_TASK and data["task"] == task

        try:
            sse.wait(lambda name, data: name == hub.EVENT_STATE, FOLD_WAIT_S)

            # the notify alone: posted before its line is in the journal, so the tail can't apply it first
            body = dt.line("b4", 1, "notified", "start", owner="b4", title="notify path")
            self.assertEqual(s.notify(body), (200, NOTIFY_APPLIED))
            _, _, data = sse.wait(task_event("notified"), FOLD_WAIT_S)
            self.assertEqual(data["value"]["title"], "notify path")
            dt.append(self.root, "b4", body)
            self.assertEqual(s.notify(body), (200, NOTIFY_SEEN))

            # mcheck's order, the journal write then the notify: the tail may apply the line first, and then the
            # notify is a no-op by id, so either answer is right
            body = dt.line("b4", 2, "live", "start", owner="b4", title="journal then notify")
            dt.append(self.root, "b4", body)
            status, answer = s.notify(body)
            self.assertEqual(status, 200)
            self.assertIn(answer, (NOTIFY_APPLIED, NOTIFY_SEEN))
            _, _, data = sse.wait(task_event("live"), FOLD_WAIT_S)
            self.assertEqual(data["value"]["title"], "journal then notify")

            dt.append(self.root, "b4", dt.line("b4", 3, "live", "step", stage="tail", n=1, total=2))
            sse.wait(lambda name, data: task_event("live")(name, data) and data["value"]["stage"] == "tail",
                     FOLD_WAIT_S)
        finally:
            sse.close()

    def test_notify_only_event_not_kept_across_restart(self) -> None:
        dt.append(self.root, "b4", dt.line("b4", 1, "kept", "start", owner="b4", title="journal"))
        first = self.start()
        first.notify(dt.line("b4", 2, "ghost", "start", owner="b4", title="notify only"))
        first.wait_state(lambda s: "ghost" in s["tasks"] and "kept" in s["tasks"], FOLD_WAIT_S)
        first.stop()   # its exit writes a snapshot while ghost is in its state
        second = self.start()
        state = second.wait_state(lambda s: "kept" in s["tasks"], FOLD_WAIT_S)
        self.assertEqual(state["server"]["snapshot"], server.SNAPSHOT_LOADED)
        self.assertNotIn("ghost", state["tasks"])
        self.assertEqual(folded_part(state), dt.once(self.root))

    def test_bad_notify_rejected(self) -> None:
        s = self.start()
        self.assertEqual(s.notify(b"{\"id\":\"x\"}")[0], 400)
        self.assertEqual(s.state()["server"]["notify_rejected"], 1)
        self.assertEqual(s.state()["tasks"], {})

    def test_page_and_state_served(self) -> None:
        s = self.start()
        status, page = s.get("/")
        self.assertEqual(status, 200)
        self.assertIn(b"EventSource", page)
        self.assertNotIn(b"http://", page.replace(b"http://127.0.0.1", b""))
        self.assertEqual(s.get("/nope")[0], 404)

    def test_damaged_snapshot_refolds(self) -> None:
        dt.append(self.root, "b4", dt.line("b4", 1, "t", "start", owner="b4", title="x"))
        os.makedirs(os.path.dirname(journal.snapshot_path(self.root)), exist_ok=True)
        with open(journal.snapshot_path(self.root), "w") as f:
            f.write("{\"version\": 1, \"journals\": ")
        s = self.start()
        state = s.wait_state(lambda st: "t" in st["tasks"], FOLD_WAIT_S)
        self.assertTrue(state["server"]["snapshot"].startswith("refolded: unreadable snapshot"))


class SnapshotTest(unittest.TestCase):
    def test_atomic_under_concurrent_reads(self) -> None:
        with tempfile.TemporaryDirectory() as root:
            path = journal.snapshot_path(root)
            seen = [json.loads(dt.line("b4", n, "t", "note", text="x" * 2000)) for n in range(1, 200)]
            health = {"b4": journal.Health(offset=10)}
            journal.write_snapshot(path, health, seen[:1])
            stop = threading.Event()
            problems: list = []

            def read_loop() -> None:
                while not stop.is_set():
                    try:
                        journal.load_snapshot(path)
                    except journal.SnapshotError as e:
                        problems.append(str(e))

            reader = threading.Thread(target=read_loop)
            reader.start()
            for n in range(1, 120):
                journal.write_snapshot(path, health, seen[: n % len(seen) + 1])
            stop.set()
            reader.join()
            self.assertEqual(problems, [])
            self.assertEqual(os.listdir(os.path.dirname(path)), [journal.SNAPSHOT_NAME])

    def test_leftover_temp_is_harmless(self) -> None:
        with tempfile.TemporaryDirectory() as root:
            path = journal.snapshot_path(root)
            journal.write_snapshot(path, {}, [])
            leftover = os.path.join(os.path.dirname(path), journal.SNAPSHOT_TEMP_PREFIX + "x" +
                                    journal.SNAPSHOT_TEMP_SUFFIX)
            with open(leftover, "w") as f:
                f.write("{half")
            self.assertEqual(journal.load_snapshot(path), ({}, []))


if __name__ == "__main__":
    unittest.main()
