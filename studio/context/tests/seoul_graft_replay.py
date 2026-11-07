#!/usr/bin/env python3
"""The real deliveries through SeoulGraft (brief 47 step 5 prep), on demand and not a suite: it needs old commits.

Give this file's path to python3, from the repo root, with no arguments. It archives what the build needs at each commit of
STEPS into a temporary folder outside the repo (removed on exit), through seoul_fingerprint_replay's helpers, and runs
seoul_graft_replay.luau in one luau process that holds a slot of the machine pool. That process builds all six sections at
the first commit, then grafts them forward a commit at a time, each commit's full build being its kit (only Snapshot,
SeoulTree, SeoulFingerprint, SeoulNames and SeoulGraft come from this tree).

A section's line prints PASS or FAIL per step, with units and parts moved. A FAIL names the path or the row. A last DONE
line ends the output, with total parts moved against the parts a whole-section swap of each changed section would move; the
exit status is 0 only with no FAIL.
"""
from __future__ import annotations

import os
import shutil
import subprocess
import sys
import tempfile

import seoul_fingerprint_replay as replay

STEPS = ("d837fd3b", "e09cb73c", "574a99ca", "dce17eed", "7ff37e83")
MINE = (*replay.MINE, ("names", "studio/context/SeoulNames.luau"), ("rewire", "studio/context/SeoulRewire.luau"),
        ("graft", "studio/context/SeoulGraft.luau"))
DRIVER = "seoul_graft_replay.luau"
TEMP_PREFIX = "seoul_graft_replay-"
ENTRY = "entry.luau"
FAIL_PREFIX = "FAIL"


def write_entry(temp):
    mine = "".join(f"{key} = {replay.long_string(replay.read(os.path.join(replay.REPO, path)))},\n" for key, path in MINE)
    replay.write(os.path.join(temp, "mine.luau"), f"return {{\n{mine}}}\n")
    steps = ",\n".join(replay.side(sha) for sha in STEPS)
    replay.write(os.path.join(temp, "trees.luau"), f'return {{\nsteps = {{\n{steps},\n}},\nmine = require("./mine"),\n}}\n')
    driver = replay.read(os.path.join(replay.HERE, DRIVER))
    entry = os.path.join(temp, ENTRY)
    replay.write(entry, f'return (function(...) {driver}\nend)(require("./trees"))\n')
    return entry


def run(entry):
    """Streams the driver's lines; returns the FAIL count."""
    failed = 0
    with replay.Pool(replay.FULL_RUN_LOCK).slot():
        process = subprocess.Popen(["luau", entry], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        for line in process.stdout:
            print(line, end="", flush=True)
            failed += 1 if line.startswith(FAIL_PREFIX) else 0
        if process.wait() != 0:
            print(f"{FAIL_PREFIX} luau exited {process.returncode}", flush=True)
            failed += 1
    return failed


def main():
    temp = tempfile.mkdtemp(prefix=TEMP_PREFIX)
    try:
        for sha in STEPS:
            replay.archive(sha, temp)
        failed = run(write_entry(temp))
    finally:
        shutil.rmtree(temp)
    print(f"DONE {failed} failures", flush=True)
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
