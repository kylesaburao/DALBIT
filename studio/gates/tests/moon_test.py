#!/usr/bin/env python3
"""Driver for studio/gates/tests/moon_test.luau, the offline build of the detailed moon (Build/Moon, brief 15 item 32).

It reuses build_mock_test.luau's Roblox mock (the file up to its build) and appends the test, then bundles the
sources of studio/build (keyed by their paths under studio/build, as build_mock_test.py does) into one chunk in a
temporary folder, runs it with luau and exits with its status. Run from the repo root:
    python3 studio/gates/tests/moon_test.py
"""
import glob
import os
import subprocess
import sys
import tempfile

from build_mock_test import BUILD, HERE, long_string

MOCK_END = "-- ---------------------------------------------------------------- the build and its counts"


def main():
    paths = sorted(glob.glob(os.path.join(BUILD, "*.luau")) + glob.glob(os.path.join(BUILD, "Build", "*.luau")))
    entries = []
    for path in paths:
        key = os.path.relpath(path, BUILD).replace(os.sep, "/")
        with open(path, encoding="utf-8") as f:
            entries.append("[ %s ] = %s," % (long_string(key), long_string(f.read())))
    with open(os.path.join(HERE, "build_mock_test.luau"), encoding="utf-8") as f:
        mock = f.read()
    assert mock.count(MOCK_END) == 1, "build_mock_test.luau: the build's heading moved"
    with open(os.path.join(HERE, "moon_test.luau"), encoding="utf-8") as f:
        test = f.read()
    chunk = ("return (function(...)\n" + mock[:mock.index(MOCK_END)] + test + "\nend)({\n" + "\n".join(entries) +
             "\n})\n")
    with tempfile.TemporaryDirectory() as tmp:
        bundle = os.path.join(tmp, "moon_bundle.luau")
        with open(bundle, "w", encoding="utf-8") as f:
            f.write(chunk)
        return subprocess.run(["luau", bundle]).returncode


if __name__ == "__main__":
    sys.exit(main())
