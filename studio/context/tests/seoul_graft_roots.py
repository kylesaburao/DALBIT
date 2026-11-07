#!/usr/bin/env python3
"""Driver for studio/context/tests/seoul_graft_roots.luau: SeoulGraft on the real ground district and Sky Garden.

Bundles build_mock_test's sources with seoul_graft_roots_lib.luau, the test and this tree's sources (build_mock_test.entries'
list), and runs the chunk with luau. Run from the repo root:
    python3 studio/context/tests/seoul_graft_roots.py
Prints PASS or FAIL per check; the last line is "DONE ALL PASS", and it exits nonzero on a failure.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
sys.path.insert(0, os.path.join(REPO, "studio", "gates"))
sys.path.insert(0, os.path.join(REPO, "studio", "gates", "tests"))
import build_mock_test as bmt  # noqa: E402

LIB = "seoul_graft_roots_lib.luau"
TEST = "seoul_graft_roots.luau"
# the modules the proofs run, always from this checkout
TOOLS = {
    "Snapshot": "studio/build/Snapshot.luau",
    "SeoulTree": "studio/context/SeoulTree.luau",
    "SeoulFingerprint": "studio/context/SeoulFingerprint.luau",
    "SeoulNames": "studio/context/SeoulNames.luau",
    "SeoulRewire": "studio/context/SeoulRewire.luau",
    "SeoulGraft": "studio/context/SeoulGraft.luau",
    "SwapMover": "studio/context/SwapMover.luau",
}


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def run_harness(test, trees):
    """Runs test (a file in this folder) on build_mock's mock; trees maps a label to a checkout to read sources from."""
    tools = "\n".join(f"{name} = {bmt.long_string(read(os.path.join(REPO, path)))}," for name, path in TOOLS.items())
    sides = "\n".join(f"{{ label = {bmt.long_string(label)}, sources = {{\n" + "\n".join(bmt.entries(repo)) + "\n} },"
                      for label, repo in trees)
    args = (f"return {{ lib = {bmt.long_string(read(os.path.join(HERE, LIB)))},\n"
            f"tools = {{\n{tools}\n}},\ntrees = {{\n{sides}\n}} }}")
    # -O2: the district is about a hundred thousand parts
    return bmt.run(bmt.bundle({"harness": read(os.path.join(HERE, test)), "gate": args}), ["-O2"])


def main():
    return run_harness(TEST, [("working tree", REPO)])


if __name__ == "__main__":
    sys.exit(main())
