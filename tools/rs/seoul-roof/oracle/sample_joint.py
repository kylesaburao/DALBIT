#!/usr/bin/env python3
"""The committed subset of dump_joint.py's output (tests/fixtures/joint.json, which tests/joint_oracle.rs reads by
default): the full dump is about 2.7 MB, so the fixture keeps every EVERY-th record of each sampled list (pairs,
turns, pads, fills, stations), counted from the first and always with the last, and the rules whole. Written
compact; floats stay their repr strings.

Run: python3 -I tools/rs/seoul-roof/oracle/sample_joint.py <full.json> tools/rs/seoul-roof/tests/fixtures/joint.json
"""
import json
import sys

EVERY = 4                                                  # keep every EVERY-th record (and the last): under 1 MB
LISTS = ("pairs", "turns", "pads", "fills", "stations")    # the dump's sampled lists


def every(records):
    """Every EVERY-th record from the first, and the last."""
    keep = sorted(set(range(0, len(records), EVERY)) | ({len(records) - 1} if records else set()))
    return [records[i] for i in keep]


def main(full, out):
    with open(full, encoding="utf-8") as f:
        dump = json.load(f)
    for name in LISTS:
        dump[name] = every(dump[name])
    with open(out, "w", encoding="utf-8") as f:
        json.dump(dump, f, separators=(",", ":"))
        f.write("\n")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
