#!/usr/bin/env python3
"""Driver for studio/gates/tests/joints_test.luau, the offline tests of Kit.Joint.plan and Kit.Joint.audit.

The luau CLI has no file IO and Plan.luau with two Kit sources outgrow the command line, so this reads
studio/build/Plan.luau, Kit (studio/gates/kit_source.py's chunk) and the base Kit, the same chunk at the branch's
fork point (`git merge-base HEAD origin/main`; optional: left out when git can't produce it), wraps the test in a
function that takes them as its arguments, runs the chunk with luau and exits with its status. Run from the repo root:
    python3 studio/gates/tests/joints_test.py
"""
import os
import subprocess
import sys

import build_mock_test as bmt

sys.path.insert(0, os.path.dirname(bmt.HERE))
import kit_source  # noqa: E402

TEST = os.path.join(bmt.HERE, "joints_test.luau")
PLAN = os.path.join(bmt.BUILD, "Plan.luau")
BASE_REF = "origin/main"


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def git(*args):
    return subprocess.run(["git", *args], cwd=bmt.REPO, capture_output=True, text=True)


def base_kit():
    """Kit's chunk at the fork point of HEAD and origin/main (HEAD itself on main), or None (with a warning)
    when git can't produce it."""
    fork = git("merge-base", "HEAD", BASE_REF)
    if fork.returncode != 0:
        print("joints_test.py: no base Kit (git merge-base HEAD %s failed: %s); the unchanged-values check is skipped"
              % (BASE_REF, fork.stderr.strip()))
        return None
    try:
        return kit_source.kit_chunk(bmt.REPO, fork.stdout.strip())
    except kit_source.KitSourceError as e:
        print("joints_test.py: no base Kit (%s); the unchanged-values check is skipped" % e)
        return None


def main():
    args = [bmt.long_string(read(PLAN)), bmt.long_string(kit_source.kit_chunk())]
    base = base_kit()
    if base is not None:
        args.append(bmt.long_string(base))
    chunk = "return (function(...)\n" + read(TEST) + "\nend)(" + ", ".join(args) + ")\n"
    return bmt.run(chunk)


if __name__ == "__main__":
    sys.exit(main())
