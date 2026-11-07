#!/usr/bin/env python3
"""A real district range through SeoulGraft (brief 47 step 7), on demand and not a suite: it needs old commits.

Give this file's path to python3, from the repo root, with no arguments. It archives what the build needs at both commits of
RANGE into a temporary folder outside the repo (removed on exit) and runs seoul_graft_roots_replay.luau in one luau process
that holds a slot of the machine pool. Each commit's district builds from that commit's Kit, plans and constructors on
build_mock_test's mock (this tree's); Snapshot, SeoulTree, SeoulFingerprint, SeoulNames, SeoulGraft and SwapMover come from
this tree. RANGE is the two most recent commits touching DistrictPlan.luau when written.

The driver's lines print PASS or FAIL with units and parts moved against the whole root. A last DONE line ends the output; the
exit status is 0 only with no FAIL.
"""
from __future__ import annotations

import os
import shutil
import subprocess
import sys
import tempfile

import seoul_graft_roots as roots

GATES = os.path.join(roots.REPO, "studio", "gates")
sys.path.insert(0, GATES)
from machine_lock import FULL_RUN_LOCK, Pool  # noqa: E402

# the older commit is the live tree, the newer the kit
RANGE = ("4465b69c", "c464d0e8")
TEST = "seoul_graft_roots_replay.luau"
TEMP_PREFIX = "seoul_graft_roots_replay-"
# what build_mock_test.entries and kit_source read
ARCHIVED = (
    "studio/build",
    "studio/context",
    "studio/npc",
    "studio/services/ReplicatedStorage/DalbitFood",
    "studio/services/ReplicatedStorage/DalbitShared",
    "studio/services/ServerScriptService/DalbitBars",
)


def archive(sha, temp):
    root = os.path.join(temp, sha)
    os.makedirs(root)
    tar = subprocess.Popen(["git", "archive", sha, *ARCHIVED], cwd=roots.REPO, stdout=subprocess.PIPE)
    subprocess.run(["tar", "-x", "-C", root], stdin=tar.stdout, check=True)
    if tar.wait() != 0:
        raise SystemExit(f"git archive {sha} failed")
    return root


def main():
    temp = tempfile.mkdtemp(prefix=TEMP_PREFIX)
    try:
        trees = [(sha, archive(sha, temp)) for sha in RANGE]
        with Pool(FULL_RUN_LOCK).slot():
            status = roots.run_harness(TEST, trees)
    finally:
        shutil.rmtree(temp)
    print(f"DONE exit {status}", flush=True)
    return status


if __name__ == "__main__":
    sys.exit(main())
