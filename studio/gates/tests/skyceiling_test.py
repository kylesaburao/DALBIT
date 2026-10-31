#!/usr/bin/env python3
"""Driver for studio/gates/tests/skyceiling_test.luau, the offline build of the Sky Garden's ceiling art (phase 5g).

It reuses build_mock_test.luau's Roblox mock (the file up to its build) and appends the test, then bundles the
sources of studio/build (keyed by their paths under studio/build, as build_mock_test.py does) and studio/context
(keyed context/<file>; with a stand-in BuildRoot when the repo has none yet) into one chunk in a temporary folder, runs it with luau and exits with its status. Run from
the repo root:
    python3 studio/gates/tests/skyceiling_test.py
"""
import glob
import os
import subprocess
import sys
import tempfile

from build_mock_test import BUILD, HERE, REPO, long_string

MOCK_END = "-- ---------------------------------------------------------------- the build and its counts"
# studio/context/BuildRoot.luau (the context constructors' DalbitBuild) when the repo has none yet: the live kit in
# ServerStorage, its documented fallback
BUILD_ROOT_STUB = 'return game:GetService("ServerStorage").DalbitBuild\n'


def main():
    paths = sorted(glob.glob(os.path.join(BUILD, "*.luau")) + glob.glob(os.path.join(BUILD, "Build", "*.luau")))
    entries = []
    for path in paths:
        key = os.path.relpath(path, BUILD).replace(os.sep, "/")
        with open(path, encoding="utf-8") as f:
            entries.append("[ %s ] = %s," % (long_string(key), long_string(f.read())))
    context = sorted(glob.glob(os.path.join(REPO, "studio", "context", "*.luau")))
    for path in context:
        with open(path, encoding="utf-8") as f:
            entries.append("[ %s ] = %s," % (long_string("context/" + os.path.basename(path)), long_string(f.read())))
    if not any(os.path.basename(p) == "BuildRoot.luau" for p in context):
        print("skyceiling_test: no studio/context/BuildRoot.luau; a stub returns ServerStorage.DalbitBuild")
        entries.append("[ %s ] = %s," % (long_string("context/BuildRoot.luau"), long_string(BUILD_ROOT_STUB)))
    with open(os.path.join(HERE, "build_mock_test.luau"), encoding="utf-8") as f:
        mock = f.read()
    assert mock.count(MOCK_END) == 1, "build_mock_test.luau: the build's heading moved"
    with open(os.path.join(HERE, "skyceiling_test.luau"), encoding="utf-8") as f:
        test = f.read()
    chunk = ("return (function(...)\n" + mock[:mock.index(MOCK_END)] + test + "\nend)({\n" + "\n".join(entries) +
             "\n})\n")
    with tempfile.TemporaryDirectory() as tmp:
        bundle = os.path.join(tmp, "skyceiling_bundle.luau")
        with open(bundle, "w", encoding="utf-8") as f:
            f.write(chunk)
        return subprocess.run(["luau", bundle]).returncode


if __name__ == "__main__":
    sys.exit(main())
