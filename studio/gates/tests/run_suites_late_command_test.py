#!/usr/bin/env python3
"""Offline check that run_suites.late_commands finds a run command past HEADER_LINES and ignores a placeholder usage line.
Run from the repo root: python3 studio/gates/tests/run_suites_late_command_test.py
"""
import os
import sys
import tempfile

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import run_suites  # noqa: E402


def write(tmp, name, body):
    path = os.path.join(tmp, name)
    with open(path, "w", encoding="utf-8") as f:
        f.write(body)
    return path


def main():
    pad = "-- filler\n" * run_suites.HEADER_LINES
    with tempfile.TemporaryDirectory() as tmp:
        late = write(tmp, "late.luau", pad + "-- luau studio/x/tests/late.luau\n")
        held = write(tmp, "held.luau", "-- luau studio/x/tests/held.luau\n" + pad)
        usage = write(tmp, "usage.py", pad + "    python3 studio/gates/x.py <test>\n")
        got = run_suites.late_commands(late)
        ok = [n for n, _ in got] == [run_suites.HEADER_LINES + 1] and not run_suites.late_commands(held) \
            and not run_suites.late_commands(usage)
    print("PASS run_suites late command" if ok else "FAIL run_suites late command")
    sys.exit(0 if ok else 1)


main()
