#!/usr/bin/env python3
"""The committed subset of dump_ribframes.py's output (tests/fixtures/ribframes.json, which tests/ribframes_oracle.rs
reads by default): the full dump is about 1.9 MB, so the fixture keeps every run's place, ends, inner crossings,
stations and move whole, but a run's end faces by kind and key only (their planes are the spans' and lines', which
it keeps whole) and its frames only for every EVERY-th run of a lobe, counted from the first, the lobe's last run and
every run past_end moved or re-laid (the others' frames are null). Written compact; floats stay their repr.

Run: python3 -I tools/rs/seoul-roof/oracle/sample_ribframes.py <full.json> tools/rs/seoul-roof/tests/fixtures/ribframes.json
"""
import json
import sys

EVERY = 3   # keep every EVERY-th run's frames (and the last's, the moved ones' and the re-laid ones'): under 1 MB


def keeps_frames(i, runs):
    run = runs[i]
    return i % EVERY == 0 or i == len(runs) - 1 or run["moved"] is not None or not run["again"]


def kind_key(face):
    return None if face is None else {"kind": face["kind"], "key": face["key"]}


def main(full, out):
    with open(full, encoding="utf-8") as f:
        dump = json.load(f)
    for lobe in dump["lobes"]:
        runs = lobe["runs"]
        for i, run in enumerate(runs):
            run["start"], run["end"] = kind_key(run["start"]), kind_key(run["end"])
            if not keeps_frames(i, runs):
                run["frames"] = None
    with open(out, "w", encoding="utf-8") as f:
        json.dump(dump, f, separators=(",", ":"))
        f.write("\n")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
