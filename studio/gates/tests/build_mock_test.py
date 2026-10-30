#!/usr/bin/env python3
"""Driver for studio/gates/tests/build_mock_test.luau, the offline smoke build of Build.building and Build.slice.

The luau CLI has no file IO and the kit's sources outgrow the command line, so this bundles the sources of
studio/build/*.luau and studio/build/Build/*.luau (keyed by their paths under studio/build) with the test into one
chunk in a temporary folder, runs it with luau and exits with its status. Run from the repo root:
    python3 studio/gates/tests/build_mock_test.py
"""
import glob
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
BUILD = os.path.join(REPO, "studio", "build")


def long_string(text):
    """text as a Lua long bracket string whose level appears nowhere in it."""
    level = 1
    while "]" + "=" * level + "]" in text:
        level += 1
    return "[" + "=" * level + "[\n" + text + "]" + "=" * level + "]"


def main():
    paths = sorted(glob.glob(os.path.join(BUILD, "*.luau")) + glob.glob(os.path.join(BUILD, "Build", "*.luau")))
    entries = []
    for path in paths:
        key = os.path.relpath(path, BUILD).replace(os.sep, "/")
        with open(path, encoding="utf-8") as f:
            entries.append("[ %s ] = %s," % (long_string(key), long_string(f.read())))
    with open(os.path.join(HERE, "build_mock_test.luau"), encoding="utf-8") as f:
        test = f.read()
    chunk = "return (function(...)\n" + test + "\nend)({\n" + "\n".join(entries) + "\n})\n"
    with tempfile.TemporaryDirectory() as tmp:
        bundle = os.path.join(tmp, "build_mock_bundle.luau")
        with open(bundle, "w", encoding="utf-8") as f:
            f.write(chunk)
        return subprocess.run(["luau", bundle]).returncode


if __name__ == "__main__":
    sys.exit(main())
