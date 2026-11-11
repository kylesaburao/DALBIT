#!/usr/bin/env python3
"""The committed subset of dump_shell.py's output (tests/fixtures/shell.json, which tests/oracle.rs reads by default):
the full dump is about 1.1 MB, so the fixture keeps every EVERY-th point of each lobe's S grid, counted from the
first and always with the last. Everything else is kept whole (the test checks the K table's and the outline's
lengths). Written compact; json writes each float as its repr, so the values round-trip exactly.

Run: python3 -I tools/rs/seoul-roofshell/oracle/sample_shell.py <full.json> tools/rs/seoul-roofshell/tests/fixtures/shell.json
"""
import json
import sys

EVERY = 4    # keep every EVERY-th grid point (and the last), so the fixture is under 1 MB


def every(records):
    """Every EVERY-th record from the first, and the last."""
    keep = sorted(set(range(0, len(records), EVERY)) | ({len(records) - 1} if records else set()))
    return [records[i] for i in keep]


def main(full, out):
    with open(full, encoding="utf-8") as f:
        dump = json.load(f)
    dump["lobes"] = [every(lobe) for lobe in dump["lobes"]]
    with open(out, "w", encoding="utf-8") as f:
        json.dump(dump, f, separators=(",", ":"))
        f.write("\n")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
