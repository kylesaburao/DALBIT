#!/usr/bin/env python3
"""The real lock delivery through SeoulPatch.plan (brief 47 step 2), on demand and not a suite: it needs old commits.

Give this file's path to python3, from the repo root, with no arguments. It archives what the build needs at the two
commits of docs/reviews/2026-11-06-partial-rebuilds.md's rig delivery into a temporary folder outside the repo (removed
on exit), copies this tree's seoul_mock.luau and seoul_patch_real.luau over each, and runs
seoul_patch_delivery.luau in one luau process that holds a slot of the machine pool. That process builds Stadium and
Roof at both commits from each commit's own Kit, plan and constructors, with this tree's Snapshot, SeoulTree and
SeoulPatch. It prints its numbers, PASS or FAIL per check and a last DONE line; the exit status is luau's.
"""
import os
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
GATES = os.path.join(REPO, "studio", "gates")
sys.path.insert(0, GATES)
sys.path.insert(0, os.path.join(GATES, "tests"))
import kit_source  # noqa: E402
from build_mock_test import long_string  # noqa: E402
from machine_lock import FULL_RUN_LOCK, Pool  # noqa: E402

# (the tree's folder and module key, the commit): the delivery's old and new sides
SIDES = (("old", "d837fd3b"), ("new", "e09cb73c"))
ARCHIVED = ("studio/context", "studio/build", "studio/club/client/VenueNames.luau")
TESTS = "studio/context/tests"
OVERLAY = ("seoul_mock.luau", "seoul_patch_real.luau")
DRIVER = "seoul_patch_delivery.luau"
ENTRY = "main.luau"
SOURCES_MODULE = "sources.luau"
TREES_MODULE = "trees.luau"
TEMP_PREFIX = "seoul_patch_delivery-"
ENCODING = "utf-8"
# Real.Sources' key and each module's path, at each commit
TREE_SOURCES = (
    ("parts", "studio/context/SeoulParts.luau"),
    ("read", "studio/context/SeoulRowsRead.luau"),
    ("rows", "studio/context/SeoulRows.luau"),
    ("show", "studio/context/SeoulShow.luau"),
    ("facade", "studio/context/SeoulTowersFacade.luau"),
    ("towers", "studio/context/SeoulTowers.luau"),
    ("stadium", "studio/context/SeoulStadium.luau"),
    ("roof", "studio/context/SeoulRoof.luau"),
    ("context", "studio/context/Context.luau"),
)
# this tree's modules under test
PATCH_SOURCES = (
    ("snapshot", "studio/build/Snapshot.luau"),
    ("tree", "studio/context/SeoulTree.luau"),
    ("patch", "studio/context/SeoulPatch.luau"),
)


def read(path):
    with open(path, encoding=ENCODING) as f:
        return f.read()


def write(path, text):
    with open(path, "w", encoding=ENCODING) as f:
        f.write(text)


def archive(side, sha, temp):
    root = os.path.join(temp, side)
    os.makedirs(root)
    tar = subprocess.Popen(["git", "archive", sha, *ARCHIVED], cwd=REPO, stdout=subprocess.PIPE)
    subprocess.run(["tar", "-x", "-C", root], stdin=tar.stdout, check=True)
    if tar.wait() != 0:
        raise SystemExit(f"git archive {sha} failed")
    for name in OVERLAY:
        shutil.copy(os.path.join(REPO, TESTS, name), os.path.join(root, TESTS, name))


def table(entries):
    return "{\n" + "".join(f"{key} = {long_string(text)},\n" for key, text in entries) + "}"


def tree_sources(side, sha, temp):
    entries = [("kit", kit_source.kit_chunk(REPO, sha))]
    entries += [(key, read(os.path.join(temp, side, path))) for key, path in TREE_SOURCES]
    return f"{side} = {table(entries)},\n"


def write_modules(temp):
    sides = "".join(tree_sources(side, sha, temp) for side, sha in SIDES)
    mine = "".join(f"{key} = {long_string(read(os.path.join(REPO, path)))},\n" for key, path in PATCH_SOURCES)
    write(os.path.join(temp, SOURCES_MODULE), f"return {{\n{sides}{mine}}}\n")
    requires = ""
    for side, sha in SIDES:
        base = f"./{side}/studio"
        requires += (
            f'{side} = {{ sha = "{sha}", Mock = require("{base}/context/tests/seoul_mock"), '
            f'Real = require("{base}/context/tests/seoul_patch_real"), '
            f'SeoulNames = require("{base}/context/SeoulNames"), SeoulPlan = require("{base}/context/SeoulPlan"), '
            f'VenueNames = require("{base}/club/client/VenueNames") }},\n'
        )
    write(os.path.join(temp, TREES_MODULE), f'return {{\n{requires}sources = require("./sources"),\n}}\n')
    driver = read(os.path.join(HERE, DRIVER))
    entry = f'return (function(...) {driver}\nend)(require("./trees"))\n'
    write(os.path.join(temp, ENTRY), entry)


def main():
    temp = tempfile.mkdtemp(prefix=TEMP_PREFIX)
    try:
        for side, sha in SIDES:
            archive(side, sha, temp)
        write_modules(temp)
        with Pool(FULL_RUN_LOCK).slot():
            return subprocess.run(["luau", os.path.join(temp, ENTRY)]).returncode
    finally:
        shutil.rmtree(temp)


if __name__ == "__main__":
    sys.exit(main())
