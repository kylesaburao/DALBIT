#!/usr/bin/env python3
"""The committed subset of dump_face_query.py's output (tests/fixtures/face_query.json, which tests/oracle.rs reads
by default): the full dump is about 19 MB, so the fixture keeps, per tower, every EVERY-th query height and every
EVERY-th sample of each proud solid, counted from the first and always with the last. Everything else (the root,
the band, the kit, each tower's spec and shadows) is kept whole. Written compact; floats stay their repr strings.

Run: python3 -I tools/rs/seoul-towerkit/oracle/sample_face_query.py <full.json> tools/rs/seoul-towerkit/tests/fixtures/face_query.json
"""
import json
import sys

EVERY = 25    # keep every EVERY-th record (and the last), so the fixture is under 1 MB


def every(records):
    """Every EVERY-th record from the first, and the last."""
    keep = sorted(set(range(0, len(records), EVERY)) | ({len(records) - 1} if records else set()))
    return [records[i] for i in keep]


def main(full, out):
    with open(full, encoding="utf-8") as f:
        dump = json.load(f)
    for tower in dump["towers"]:
        tower["queries"] = every(tower["queries"])
        for proud in tower["proud"]:
            proud["samples"] = every(proud["samples"])
    with open(out, "w", encoding="utf-8") as f:
        json.dump(dump, f, separators=(",", ":"))
        f.write("\n")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
