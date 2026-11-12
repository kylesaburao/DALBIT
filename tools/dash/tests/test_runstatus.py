#!/usr/bin/env python3
"""A run's status file as the dashboard reads it. Each test names the failure it catches:
- the format constants equal the Rust writer's (tools/rs/common/src/status), so a format change there fails here
  rather than being misread on the page;
- every shape the writer makes parses to its fields, and every cut-off prefix of a line (a half-written file), a second
  line, an unknown field or a bad number is skipped, never read as a status;
- a missing file is no status and not a skip, and the writer's temp file is never read;
- the log a run's command line names (`--log PATH`, `--log=PATH`, in a shell's `-c` script) is found, and a command
  with none gives none.
Run from the repo root: python3 tools/dash/tests/test_runstatus.py
"""
from __future__ import annotations

import os
import re
import tempfile
import unittest

import dashtest as dt

import procview
import runstatus as rs

STATUS_SRC = os.path.join(os.path.dirname(dt.DASH), "rs", "common", "src", "status")
RUST_CONST = re.compile(r'pub const (\w+): &str = "((?:[^"\\]|\\.)*)";')
MIRRORED = ("FIELD_SEPARATOR", "PID_FIELD", "STAGE_FIELD", "STEP_FIELD", "STEP_OF", "STARTED_FIELD", "ELAPSED_FIELD",
            "ELAPSED_UNIT", "SOURCES_LOADED", "DONE_FIELD", "STATUS_SUFFIX")
LINE = "pid 4242; stage build; step 2 of 6; started 1762900000; elapsed 41s"


def rust_consts() -> dict:
    found = {}
    for name in ("line.rs", "mod.rs"):
        with open(os.path.join(STATUS_SRC, name), encoding="utf-8") as f:
            found.update(RUST_CONST.findall(f.read()))
    return found


class FormatTest(unittest.TestCase):
    def test_constants_match_rust(self) -> None:
        rust = rust_consts()
        for name in MIRRORED:
            self.assertEqual(getattr(rs, name), rust[name], name)
        with open(os.path.join(STATUS_SRC, "line.rs"), encoding="utf-8") as f:
            self.assertIn("pub const LINE_END: char = '\\n';", f.read())

    def test_every_written_shape_parses(self) -> None:
        base = {"pid": 4242, "stage": "build", "step": 2, "steps": 6, "started": 1762900000, "elapsed": 41}
        for loaded, tail_loaded in ((False, ""), (True, "; sources loaded")):
            for done, tail_done in ((None, ""), (0, "; done exit 0"), (1, "; done exit 1"), (-9, "; done exit -9")):
                got = rs.parse(LINE + tail_loaded + tail_done + "\n")
                self.assertEqual(got, dict(base, sources_loaded=loaded, done=done))
        self.assertEqual(rs.parse(LINE.replace("build", "a;b") + "\n")["stage"], "a;b")
        self.assertEqual(rs.written(rs.parse(LINE + "\n")), 1762900041)

    def test_half_written_and_unknown_lines_are_skipped(self) -> None:
        whole = LINE + "; sources loaded; done exit 0\n"
        for cut in range(len(whole)):
            self.assertIsNone(rs.parse(whole[:cut]), whole[:cut])
        for bad in (LINE + "\n" + LINE + "\n", LINE + "; other\n", LINE + "; done exit 0; sources loaded\n",
                    LINE + "; done exit 0; done exit 1\n", LINE + "; done exit x\n", LINE.replace("4242", "-1") + "\n",
                    LINE.replace("2 of 6", "2/6") + "\n", LINE.replace("41s", "41") + "\n",
                    LINE.replace("4242", "4²") + "\n", LINE.replace("stage build", "stage ") + "\n",
                    LINE.replace("pid ", "id ") + "\n", LINE + "\r\n"):
            self.assertIsNone(rs.parse(bad), bad)


class ReadTest(unittest.TestCase):
    def test_read(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            log = os.path.join(temp, "run.log")
            self.assertEqual(rs.read(log), (None, False))
            with open(rs.status_path(log) + ".tmp", "w") as f:
                f.write(LINE + "\n")
            self.assertEqual(rs.read(log), (None, False))
            with open(rs.status_path(log), "w") as f:
                f.write(LINE[:20])
            self.assertEqual(rs.read(log), (None, True))
            with open(rs.status_path(log), "wb") as f:
                f.write(b"\xff\xfe\n")
            self.assertEqual(rs.read(log), (None, True))
            with open(rs.status_path(log), "w") as f:
                f.write(LINE + "\n")
            status, skipped = rs.read(log)
            self.assertEqual((status["stage"], status["step"], skipped), ("build", 2, False))


class LogTest(unittest.TestCase):
    def test_log_in(self) -> None:
        cases = {
            "run_suites --cache --log /w/r.log --only a": "/w/r.log",
            "run_suites --log=/w/r.log": "/w/r.log",
            "/bin/zsh -c cd /w && eval 'run_suites --only a --log r.log > o.txt 2>&1'": "r.log",
            "run_suites --only a > /w/r.log": None,
            "run_suites --log": None,
            "grep --logfile x": None,
        }
        for command, want in cases.items():
            self.assertEqual(rs.log_in(procview.tokens(command)), want, command)

    def test_resolve(self) -> None:
        self.assertEqual(rs.resolve("/a/r.log", None), "/a/r.log")
        self.assertEqual(rs.resolve("r.log", "/w"), "/w/r.log")
        self.assertIsNone(rs.resolve("r.log", None))


if __name__ == "__main__":
    unittest.main()
