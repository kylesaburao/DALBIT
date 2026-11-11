#!/usr/bin/env python3
"""Resolves a merge conflict in the code-quality baseline by taking the lower count per entry (docs/ops/rules.md "No
working around the gate": "A baseline merge conflict takes the lower count per entry, then the code is fixed").

    python3 tools/gate/merge_baseline_lower.py <ours> <theirs> <out>

In a conflicted merge or rebase, the two sides are git's stages 2 and 3:
    git show :2:studio/gates/code_quality_baseline.json > <scratch>/ours.json
    git show :3:studio/gates/code_quality_baseline.json > <scratch>/theirs.json
    python3 tools/gate/merge_baseline_lower.py <scratch>/ours.json <scratch>/theirs.json studio/gates/code_quality_baseline.json
then `git add` the baseline. The gate's next run fails any file whose code is above the merged count: fix the code.

Per file entry:
  - each count takes the lower of the two sides;
  - analyze takes a number over the gate's too-complex mark (the gate fails a numeric count that becomes too complex,
    and accepts anything once an entry is too complex, so the number is the stricter);
  - strict is true when either side is true (strict only goes from false to true);
  - an entry on one side only is kept as it is (a file one side added; a deleted file's entry leaves at the next
    downward --rebaseline, which removes deleted files).
The keys, the too-complex mark and the file format are the gate's own (studio/gates/tests/code_quality_test.py): the
output is written by the gate's write_baseline, one line per entry, sorted. Nothing else is read or written.
"""
from __future__ import annotations

import json
import os
import sys

sys.dont_write_bytecode = True  # no __pycache__ under studio/gates, which Rojo watches
REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(REPO, "studio", "gates", "tests"))
sys.path.insert(0, os.path.join(REPO, "studio", "gates"))
import code_quality_test as gate  # noqa: E402

USAGE = "usage: merge_baseline_lower.py <ours> <theirs> <out>"


def lower(key: str, a, b):
    """The stricter of two recorded values for one key."""
    if key == gate.STRICT:
        return bool(a) or bool(b)
    if a == gate.TOO_COMPLEX:
        return b
    if b == gate.TOO_COMPLEX:
        return a
    return min(a, b)


def merge(ours: dict, theirs: dict) -> dict:
    out = {}
    for path in sorted(set(ours) | set(theirs)):
        if path not in theirs or path not in ours:
            out[path] = dict(ours.get(path) or theirs[path])
            continue
        a, b = ours[path], theirs[path]
        entry = {}
        for key in (gate.STRICT, *gate.COUNTS):
            if key in a and key in b:
                entry[key] = lower(key, a[key], b[key])
            elif key in a or key in b:
                entry[key] = a.get(key, b.get(key))
        out[path] = entry
    return out


def main(argv: list[str]) -> int:
    if len(argv) != 3:
        print(USAGE)
        return 2
    sides = []
    for path in argv[:2]:
        with open(path, encoding="utf-8") as f:
            sides.append(json.load(f))
    merged = merge(*sides)
    missing = [p for p, e in merged.items() if any(k not in e for k in (gate.STRICT, *gate.COUNTS))]
    if missing:
        print(f"FAIL {len(missing)} entries lack a key on both sides (first: {missing[0]}); the gate's --rebaseline "
              f"fills a missing key")
        return 1
    gate.BASELINE = argv[2]  # write_baseline writes to the gate's module-level path; point it at <out>
    gate.write_baseline(merged)
    changed = sum(1 for p in merged if p in sides[0] and merged[p] != sides[0][p])
    print(f"wrote {argv[2]}: {len(merged)} entries, {changed} taken lower than ours")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
