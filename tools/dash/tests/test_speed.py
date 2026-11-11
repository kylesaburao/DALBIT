#!/usr/bin/env python3
"""The speed figures from fixture progress files: per task duration, step times, time blocked, waits and result; sums
per kind, builder and brief; the kind and brief conventions; reading from a worktree and from a git ref.
Run from the repo root: python3 tools/dash/tests/test_speed.py
"""
from __future__ import annotations

import os
import subprocess
import tempfile
import unittest

import dashtest as dt

import speed

DAY = "2026-11-11"


def at(minute: int, second: int = 0) -> str:
    return f"{DAY}T20:{minute:02d}:{second:02d}.000Z"


def fixture() -> dict:
    """progress path -> bytes: a landing with a lock wait and a block, a failed suite run, an open brief task."""
    b4 = b"".join([
        dt.line("b4", 1, "land:b4-63-dash", "start", t=at(0), owner="b4", title="land the dashboard"),
        dt.line("b4", 2, "land:b4-63-dash", "step", t=at(1), stage="slots", n=1, total=3),
        dt.line("b4", 3, "land:b4-63-dash", "step", t=at(4), stage="suites", n=2, total=3),
        dt.line("b4", 4, "land:b4-63-dash", "block", t=at(5), reason="main moved"),
        dt.line("b4", 5, "land:b4-63-dash", "step", t=at(7), stage="push", n=3, total=3),
        dt.line("b4", 6, "land:b4-63-dash", "done", t=at(8), result="pass", sha="abc"),
        dt.line("b4", 7, "brief63:speed", "start", t=at(9), owner="b4", title="speed view"),
        dt.line("b4", 8, "brief63:speed", "step", t=at(10), stage="write", n=1, total=2),
    ])
    mjob = b"".join([
        dt.line("mjob", 1, "suites:full", "start", t=at(2), owner="b5", title="full suite"),
        dt.line("mjob", 2, "suites:full", "step", t=at(2, 30), stage="run", n=1, total=1),
        dt.line("mjob", 3, "suites:full", "done", t=at(6, 30), result="fail"),
        b"{\"half\n",
    ])
    main = dt.line("main", 1, "x", "start", t=at(3), owner="main", title="Brief 60 MOONLIGHT turn") + \
        dt.line("main", 2, "x", "done", t=at(3, 45), result="pass")
    return {f"progress/{DAY}/b4.jsonl": b4, f"progress/{DAY}/mjob.jsonl": mjob, f"progress/{DAY}/main.jsonl": main}


class SpeedTest(unittest.TestCase):
    def figures(self) -> dict:
        events, malformed = speed.parse_files(fixture())
        self.assertEqual(malformed, 1)
        return {f["task"]: f for f in speed.figures(events)}

    def test_task_figures(self) -> None:
        land = self.figures()["land:b4-63-dash"]
        self.assertEqual((land["kind"], land["owner"], land["result"]), ("landing", "b4", "pass"))
        self.assertEqual(land["duration_s"], 8 * 60)
        self.assertEqual(land["steps"], [{"stage": "slots", "s": 180.0}, {"stage": "suites", "s": 180.0},
                                         {"stage": "push", "s": 60.0}])
        self.assertEqual(land["blocked_s"], 120.0)
        self.assertEqual((land["waits"], land["wait_s"]), (1, 180.0))

    def test_open_task_has_no_duration(self) -> None:
        open_task = self.figures()["brief63:speed"]
        self.assertEqual((open_task["duration_s"], open_task["result"], open_task["brief"]), (None, None, "63"))
        self.assertEqual(open_task["steps"], [{"stage": "write", "s": None}])

    def test_conventions(self) -> None:
        self.assertEqual(speed.task_kind("regen:seoul", ""), "regeneration")
        self.assertEqual(speed.task_kind("turn:12", ""), "turn")
        self.assertEqual(speed.task_kind("suites:x", ""), "suites")
        self.assertEqual(speed.task_kind("x", "land b4-63-dash"), "landing")
        self.assertEqual(speed.task_kind("brief62:docs", "trim docs"), speed.KIND_OTHER)
        self.assertEqual(speed.task_brief("brief62:docs", ""), "62")
        self.assertEqual(speed.task_brief("x", "Brief 60 MOONLIGHT turn"), "60")
        self.assertEqual(speed.task_brief("briefcase", ""), speed.BRIEF_NONE)
        self.assertTrue(speed.is_wait("waiting for lock"))
        self.assertFalse(speed.is_wait("run"))

    def test_a_childs_wait_under_its_parent_is_a_wait(self) -> None:
        # Catches: a child tool's wait step under its parent's task (`run_suites: lock`, `mjob: slots`) counted as work.
        self.assertTrue(speed.is_wait("run_suites: lock"))
        self.assertTrue(speed.is_wait("mjob: slots"))
        self.assertFalse(speed.is_wait("run_suites: suites, last a 1.0s, slot wait 0.0s"))
        self.assertFalse(speed.is_wait("mjob: run"))
        self.assertFalse(speed.is_wait("check.sh"))

    def test_sums(self) -> None:
        sums = speed.summaries(list(self.figures().values()))
        self.assertEqual(sums["kind"]["landing"]["total_s"], 480.0)
        self.assertEqual(sums["kind"]["suites"]["fail"], 1)
        self.assertEqual(sums["builder"]["b4"]["tasks"], 2)
        self.assertEqual(sums["builder"]["b4"]["done"], 1)
        self.assertEqual(sums["builder"]["b5"]["total_s"], 270.0)
        self.assertEqual(sums["brief"]["60"]["total_s"], 45.0)
        self.assertEqual(sums["brief"]["63"]["done"], 0)

    def test_read_worktree(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            worktree = os.path.join(temp, "root" + speed.PROGRESS_SUFFIX)
            for rel, data in fixture().items():
                os.makedirs(os.path.dirname(os.path.join(worktree, rel)), exist_ok=True)
                with open(os.path.join(worktree, rel), "wb") as f:
                    f.write(data)
            os.makedirs(os.path.join(temp, "root"))
            reader = speed.SpeedReader(os.path.join(temp, "root"))
            got = reader.read()
            self.assertIsNone(got["error"])
            self.assertEqual(got["source"], speed.SOURCE_WORKTREE.format(path=worktree))
            self.assertEqual([f["task"] for f in got["recent"]], ["land:b4-63-dash", "suites:full", "x"])
            self.assertIs(reader.read(), got, "unchanged files are not read again")

    def test_read_ref(self) -> None:
        with tempfile.TemporaryDirectory() as repo:
            git = ["git", "-C", repo, "-c", "user.name=t", "-c", "user.email=t@t"]
            subprocess.run(git + ["init", "-q", "-b", "progress"], check=True)
            for rel, data in fixture().items():
                os.makedirs(os.path.dirname(os.path.join(repo, rel)), exist_ok=True)
                with open(os.path.join(repo, rel), "wb") as f:
                    f.write(data)
            subprocess.run(git + ["add", "progress"], check=True)
            subprocess.run(git + ["commit", "-q", "-m", "progress"], check=True)
            self.assertEqual(speed.read_ref(repo, "progress"), fixture())

    def test_missing_source_is_an_error_line(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            got = speed.SpeedReader(temp).read()
            self.assertTrue(got["error"])


if __name__ == "__main__":
    unittest.main()
