#!/usr/bin/env python3
"""Driver for studio/gates/tests/joints_test.luau, the offline tests of Kit.Joint.plan and Kit.Joint.audit.

The luau CLI has no file IO and Plan.luau with two Kit sources outgrow the command line, so this reads
studio/build/Plan.luau, Kit (studio/gates/kit_source.py's chunk) and the base Kit (the same chunk at origin/main,
optional: left out when git can't show it), wraps the test in a function that takes them as its arguments, runs the
chunk with luau and exits with its status. Run from the repo root:
    python3 studio/gates/tests/joints_test.py
"""
import os
import sys

import build_mock_test as bmt

sys.path.insert(0, os.path.dirname(bmt.HERE))
import kit_source  # noqa: E402

TEST = os.path.join(bmt.HERE, "joints_test.luau")
PLAN = os.path.join(bmt.BUILD, "Plan.luau")
BASE_KIT_REF = "origin/main"


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def base_kit():
    """The base Kit's source, or None (with a warning) when git can't show it."""
    try:
        return kit_source.kit_chunk(bmt.REPO, BASE_KIT_REF)
    except kit_source.KitSourceError as e:
        print("joints_test.py: no base Kit at %s (%s); the unchanged-values check is skipped" % (BASE_KIT_REF, e))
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
