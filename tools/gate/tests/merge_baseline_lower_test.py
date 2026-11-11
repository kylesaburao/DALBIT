#!/usr/bin/env python3
"""Checks tools/gate/merge_baseline_lower.py on fixture baselines in a temp dir (never the real baseline).

Run from the repo root: python3 tools/gate/tests/merge_baseline_lower_test.py
Catches: a merge that keeps a higher count, loses strict, prefers too-complex over a number, drops a one-sided entry, or
writes a format the gate doesn't (the output is compared with the gate's own write_baseline of the expected records).
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
SCRIPT = os.path.join(REPO, "tools", "gate", "merge_baseline_lower.py")
sys.path.insert(0, os.path.join(REPO, "studio", "gates", "tests"))
sys.path.insert(0, os.path.join(REPO, "studio", "gates"))
import code_quality_test as gate  # noqa: E402


def entry(strict: bool, **counts) -> dict:
    rec = {gate.STRICT: strict, **{k: 0 for k in gate.COUNTS}}
    rec.update(counts)
    return rec


def main() -> int:
    lit, ana, sty = gate.LITERALS, gate.ANALYZE, gate.STYLUA_HUNKS
    ours = {"studio/a.luau": entry(False, **{lit: 3, ana: 2, sty: 9}),
            "studio/b.luau": entry(True, **{ana: gate.TOO_COMPLEX}),
            "studio/only_ours.luau": entry(True)}
    theirs = {"studio/a.luau": entry(True, **{lit: 5, ana: 1, sty: 9}),
              "studio/b.luau": entry(True, **{ana: 4}),
              "studio/only_theirs.luau": entry(False, **{lit: 2})}
    want = {"studio/a.luau": entry(True, **{lit: 3, ana: 1, sty: 9}),
            "studio/b.luau": entry(True, **{ana: 4}),
            "studio/only_ours.luau": entry(True),
            "studio/only_theirs.luau": entry(False, **{lit: 2})}
    failed = 0
    with tempfile.TemporaryDirectory() as tmp:
        paths = [os.path.join(tmp, n) for n in ("ours.json", "theirs.json", "out.json", "want.json")]
        for path, data in zip(paths, (ours, theirs)):
            with open(path, "w") as f:
                json.dump(data, f)
        run = subprocess.run([sys.executable, SCRIPT, *paths[:3]], capture_output=True, text=True)
        ok = run.returncode == 0
        print(f"{'PASS' if ok else 'FAIL'} merge runs ({run.stdout.strip() or run.stderr.strip()})")
        failed += not ok
        gate.BASELINE = paths[3]
        gate.write_baseline(want)
        with open(paths[2]) as got, open(paths[3]) as expected:
            same = got.read() == expected.read()
        print(f"{'PASS' if same else 'FAIL'} lower per entry, strict kept, a number over too-complex, one-sided "
              f"entries kept, in the gate's format")
        failed += not same
        bad = subprocess.run([sys.executable, SCRIPT, paths[0]], capture_output=True, text=True)
        ok = bad.returncode != 0
        print(f"{'PASS' if ok else 'FAIL'} wrong argument count is refused")
        failed += not ok
    print(f"DONE {3 - failed} passed, {failed} failed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
