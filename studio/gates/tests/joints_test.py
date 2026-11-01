#!/usr/bin/env python3
"""Driver for studio/gates/tests/joints_test.luau, the offline tests of Kit.Joint.plan and Kit.Joint.audit.

The luau CLI has no file IO and Plan.luau with two Kit sources outgrow the command line, so this reads
studio/build/Plan.luau, studio/build/Kit.luau and the base Kit (`git show origin/main:studio/build/Kit.luau`,
optional: left out when git can't show it), wraps the test in a function that takes them as its arguments, runs the
chunk with luau and exits with its status. Run from the repo root:
    python3 studio/gates/tests/joints_test.py
"""
import os
import subprocess
import sys

import build_mock_test as bmt

TEST = os.path.join(bmt.HERE, "joints_test.luau")
PLAN = os.path.join(bmt.BUILD, "Plan.luau")
KIT = os.path.join(bmt.BUILD, "Kit.luau")
BASE_KIT_REV = "origin/main:studio/build/Kit.luau"


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def base_kit():
    """The base Kit's source, or None (with a warning) when git can't show it."""
    result = subprocess.run(["git", "show", BASE_KIT_REV], cwd=bmt.REPO, capture_output=True, text=True)
    if result.returncode != 0:
        print("joints_test.py: no base Kit (git show %s failed: %s); the unchanged-values check is skipped"
              % (BASE_KIT_REV, result.stderr.strip()))
        return None
    return result.stdout


def main():
    args = [bmt.long_string(read(PLAN)), bmt.long_string(read(KIT))]
    base = base_kit()
    if base is not None:
        args.append(bmt.long_string(base))
    chunk = "return (function(...)\n" + read(TEST) + "\nend)(" + ", ".join(args) + ")\n"
    return bmt.run(chunk)


if __name__ == "__main__":
    sys.exit(main())
