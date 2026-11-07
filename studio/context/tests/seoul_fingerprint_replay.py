#!/usr/bin/env python3
"""The real deliveries through SeoulFingerprint (brief 47 step 3), on demand and not a suite: it needs old commits.

Give this file's path to python3, from the repo root, with no arguments. For each pair of commits below it archives what
the build needs at both into a temporary folder outside the repo (removed on exit), copies this tree's seoul_mock.luau and
seoul_patch_real.luau over each, and runs seoul_fingerprint_replay.luau in one luau process that holds a slot of the
machine pool. That process builds all six sections at both commits, each from its own commit's Kit, plan and constructors
(only Snapshot, SeoulTree, SeoulPatch and SeoulFingerprint come from this tree), and lists the changed chunks.

It compares them with seoul_plan_diff's chunks, per section: PASS when the count and names agree with the report's table
and the plan diff, FAIL with the extra and missing names otherwise. A loose unit counts under its parent's name, as the
plan diff's chunk of a model's direct parts does; the raw unit count is printed beside it. An unchanged section must stay
equal. In the console range, which holds d7687fa3, extra chunks print as EXPLAINED only when their names are exactly the
chunks the tag case finds in that section. The tag case, d7687fa3 against its parent, must differ only by tags
(SeoulPatch.plan's counts). A last DONE line ends the output; the exit status is 0 only with no FAIL.
"""
from __future__ import annotations

import concurrent.futures
import os
import shutil
import subprocess
import sys
import tempfile
from collections import defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
GATES = os.path.join(REPO, "studio", "gates")
sys.path.insert(0, GATES)
sys.path.insert(0, os.path.join(GATES, "tests"))
sys.path.insert(0, os.path.dirname(HERE))
import kit_source  # noqa: E402
import seoul_plan_diff  # noqa: E402
from build_mock_test import long_string  # noqa: E402
from machine_lock import FULL_RUN_LOCK, Pool  # noqa: E402

RIG = ("d837fd3b", "e09cb73c")
SECOND = ("e09cb73c", "574a99ca")
BELOW_TURN = ("574a99ca", "dce17eed")
CONSOLE = ("dce17eed", "7ff37e83")
TAGS = ("f9c1d19b", "d7687fa3")  # d7687fa3 changed SeoulRows only: Kit.dayNight's tags, no row
# the report's replay table, with Production corrected by the plan diff; a section left out must stay equal
EXPECTED = {
    RIG: {"Stadium": 23, "Production": 143, "Roof": 53},
    SECOND: {"Stadium": 1, "Production": 29, "Towers": 10, "Below": 7, "Roof": 56},
    BELOW_TURN: {"Below": 1},
    CONSOLE: {"Stadium": 10},
}
# The range holding d7687fa3 (TAGS below), which changed a constructor and no rows, so the plan diff can't see its
# chunks: there, the tag case's own chunks are the only extras allowed.
HOLDS_TAG_CHANGE = CONSOLE
# the report's tag counts for d7687fa3, by section
EXPECTED_TAGS = {"Roof": 139, "Towers": 51}
ARCHIVED = ("studio/context", "studio/build", "studio/club/client")
TESTS = "studio/context/tests"
OVERLAY = ("seoul_mock.luau", "seoul_patch_real.luau")
DRIVER = "seoul_fingerprint_replay.luau"
TEMP_PREFIX = "seoul_fingerprint_replay-"
ENCODING = "utf-8"
FIELD = "\t"
# Sources' key and each module's path, at each commit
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
    ("below", "studio/context/SeoulBelow.luau"),
    ("production", "studio/context/SeoulProduction.luau"),
    ("sound", "studio/context/SeoulProductionSound.luau"),
    ("street", "studio/context/StreetKit.luau"),
    ("site", "studio/context/SeoulSite.luau"),
    ("walls", "studio/build/Build/Walls.luau"),
)
# this tree's modules under test
MINE = (
    ("snapshot", "studio/build/Snapshot.luau"),
    ("tree", "studio/context/SeoulTree.luau"),
    ("patch", "studio/context/SeoulPatch.luau"),
    ("fingerprint", "studio/context/SeoulFingerprint.luau"),
)
# the driver's first field per line
KIND_SECTION, KIND_CHUNK, KIND_UNKNOWN, KIND_CROSS, KIND_TAGS = "SECTION", "CHUNK", "UNKNOWN", "CROSS", "TAGS"


def read(path):
    with open(path, encoding=ENCODING) as f:
        return f.read()


def write(path, text):
    with open(path, "w", encoding=ENCODING) as f:
        f.write(text)


def archive(sha, temp):
    root = os.path.join(temp, sha)
    os.makedirs(root)
    tar = subprocess.Popen(["git", "archive", sha, *ARCHIVED], cwd=REPO, stdout=subprocess.PIPE)
    subprocess.run(["tar", "-x", "-C", root], stdin=tar.stdout, check=True)
    if tar.wait() != 0:
        raise SystemExit(f"git archive {sha} failed")
    for name in OVERLAY:
        shutil.copy(os.path.join(REPO, TESTS, name), os.path.join(root, TESTS, name))
    entries = [("kit", kit_source.kit_chunk(REPO, sha))]
    entries += [(key, read(os.path.join(root, path))) for key, path in TREE_SOURCES]
    table = "".join(f"{key} = {long_string(text)},\n" for key, text in entries)
    write(os.path.join(temp, f"sources_{sha}.luau"), f"return {{\n{table}}}\n")


def side(sha):
    base = f"./{sha}/studio"
    return (
        f'{{ sha = "{sha}", sources = require("./sources_{sha}"), Mock = require("{base}/context/tests/seoul_mock"), '
        f'Real = require("{base}/context/tests/seoul_patch_real"), SeoulNames = require("{base}/context/SeoulNames"), '
        f'SeoulPlan = require("{base}/context/SeoulPlan"), DistrictPlan = require("{base}/context/DistrictPlan"), '
        f'BuildNames = require("{base}/build/BuildNames"), VenueNames = require("{base}/club/client/VenueNames") }}'
    )


def write_entry(pair, temp):
    old, new = pair
    tag_case = "true" if pair == TAGS else "false"
    trees = f'return {{\nold = {side(old)},\nnew = {side(new)},\nmine = require("./mine"),\ntagCase = {tag_case},\n}}\n'
    write(os.path.join(temp, f"trees_{old}.luau"), trees)
    driver = read(os.path.join(HERE, DRIVER))
    entry = os.path.join(temp, f"entry_{old}.luau")
    write(entry, f'return (function(...) {driver}\nend)(require("./trees_{old}"))\n')
    return entry


def run_pair(pair, temp):
    entry = write_entry(pair, temp)
    with Pool(FULL_RUN_LOCK).slot():
        return subprocess.run(["luau", entry], capture_output=True, text=True)


class SectionResult:
    def __init__(self):
        self.raw = 0
        self.names = set()
        self.total = ""
        self.lines = []


def parse(stdout):
    """(sections by name, the unknown lines, the cross-chunk lines, the tag lines) from the driver's output."""
    sections = defaultdict(SectionResult)
    unknown, cross, tags = [], [], []
    for line in stdout.splitlines():
        fields = line.split(FIELD)
        if fields[0] == KIND_CHUNK:
            _, section, _kind, _reason, _live, _kit, parent, path = fields
            result = sections[section]
            result.raw += 1
            result.names.add(parent if parent != "" else path)
        elif fields[0] == KIND_SECTION:
            sections[fields[1]].total = fields[2]
        elif fields[0] == KIND_UNKNOWN:
            unknown.append(line)
        elif fields[0] == KIND_CROSS:
            cross.append(line)
        elif fields[0] == KIND_TAGS:
            tags.append(fields[1:])
    return sections, unknown, cross, tags


def plan_chunks(store, pair):
    out = {}
    for name, diff in seoul_plan_diff.plan_diff(store, pair[0], pair[1]).sections.items():
        chunks = () if diff is None else diff.changed_chunks
        out[name] = {seoul_plan_diff.chunk_name(name, path) for path in chunks}
    return out


def report_delivery(pair, sections, store, explained):
    """Prints a delivery's sections against the report and the plan diff; returns the FAIL count."""
    planned = plan_chunks(store, pair)
    expected = EXPECTED.get(pair, {})
    failed = 0
    for name in sorted(planned):
        got = sections[name]
        want = expected.get(name, 0)
        extra, missing = sorted(got.names - planned[name]), sorted(planned[name] - got.names)
        ok = len(got.names) == want and len(extra) == 0 and len(missing) == 0
        allowed = explained.get(name)
        is_explained = allowed is not None and set(extra) == allowed.names and len(missing) == 0
        failed += 0 if ok or is_explained else 1
        verdict = "PASS" if ok else ("EXPLAINED" if is_explained else "FAIL")
        print(f"{verdict} {pair[0]}>{pair[1]} {name}: {len(got.names)} chunks ({got.raw} units), "
              f"report {want}, plan diff {len(planned[name])}, {got.total}", flush=True)
        for label, names in (("extra", extra), ("missing", missing)):
            for n in names:
                print(f"  {label} {n}")
    return failed


def report_tags(stdout):
    sections, _, _, tags = parse(stdout)
    failed = 0
    for section, tag_lines in ((name, [t for t in tags if t[0] == name]) for name in sorted(sections)):
        want = EXPECTED_TAGS.get(section, 0)
        got = sections[section]
        adds = sum(int(t[2]) for t in tag_lines if t[1] == "tag")
        other = [t for t in tag_lines if t[1] != "tag" and int(t[2]) != 0]
        ok = adds == want and len(other) == 0 and (want > 0 or got.raw == 0)
        failed += 0 if ok else 1
        print(f"{'PASS' if ok else 'FAIL'} tags {TAGS[1]} {section}: {adds} tags in {len(got.names)} chunks "
              f"({got.raw} units), report {want} tags, {got.total}", flush=True)
        for t in other:
            print(f"  other {t}")
        for n in sorted(got.names):
            print(f"  chunk {n}")
    return failed


def main():
    temp = tempfile.mkdtemp(prefix=TEMP_PREFIX)
    failed = 0
    try:
        pairs = (*EXPECTED, TAGS)
        for sha in sorted({sha for pair in pairs for sha in pair}):
            archive(sha, temp)
        mine = "".join(f"{key} = {long_string(read(os.path.join(REPO, path)))},\n" for key, path in MINE)
        write(os.path.join(temp, "mine.luau"), f"return {{\n{mine}}}\n")
        with concurrent.futures.ThreadPoolExecutor(max_workers=len(pairs)) as pool:
            runs = list(pool.map(lambda pair: run_pair(pair, temp), pairs))
        store = seoul_plan_diff.PlanStore()
        tag_run = runs[pairs.index(TAGS)]
        tagged = parse(tag_run.stdout)[0] if tag_run.returncode == 0 else {}
        for pair, run in zip(pairs, runs):
            print(f"-- {pair[0]}>{pair[1]} exit {run.returncode}", flush=True)
            if run.returncode != 0:
                print(f"FAIL {pair[0]}>{pair[1]}: luau exited {run.returncode}\n{run.stderr[-2000:]}", flush=True)
                failed += 1
                continue
            sections, unknown, cross, _ = parse(run.stdout)
            for line in unknown + cross:
                print(f"FAIL {line}")
            failed += len(unknown) + len(cross)
            failed += report_tags(run.stdout) if pair == TAGS else report_delivery(
                pair, sections, store, tagged if pair == HOLDS_TAG_CHANGE else {})
    finally:
        shutil.rmtree(temp)
    print(f"DONE {failed} failures", flush=True)
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
