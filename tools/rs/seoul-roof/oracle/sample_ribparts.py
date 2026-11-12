#!/usr/bin/env python3
"""The committed subset of dump_ribparts.py's output (tests/fixtures/ribparts.json, which tests/ribparts_oracle.rs
reads by default): the full dump is about 18 MB, so the fixture keeps the Shell's inputs, the values, the cross piece
tries and the counts whole; the members' real rows with their numbers on the output lattice (their rows as the plan
writes them, DIGITS places), each a list (shape, the nine numbers, its component, its model); every EVERY_RUN-th laid run of the dump's order, counted from the first, with its frames,
draw-backs, end stops, fills and emitted parts (each part's shape, centre, size, axes and component); and every
EVERY_NODE-th node with its frames and parts, and every node left out. The stand-in boxes and the runs' stations and
faces are left out (the tests rebuild them). Written compact; floats stay their repr.

Run: python3 -I tools/rs/seoul-roof/oracle/sample_ribparts.py <full.json> tools/rs/seoul-roof/tests/fixtures/ribparts.json
A whole sample (every run and node, the tests' shape) for SEOUL_ORACLE_RIBPARTS: add the rates 1 1 after the paths.
"""
import json
import sys

EVERY_RUN = 25   # keep every EVERY_RUN-th laid run: under 1 MB with the rest
EVERY_NODE = 40  # keep every EVERY_NODE-th node (and every node left out)
DIGITS = 3       # seoul_plan_luau.DIGITS: the rows' places on the output lattice
PART_KEYS = ("shape", "c", "size", "ex", "ey", "component")


def lattice_row(r):
    """[shape, cx, cy, cz, sx, sy, sz, yaw, pitch, roll, component, model], the numbers on the lattice."""
    row = r["row"]
    return [row[0]] + [round(v, DIGITS) for v in row[1:10]] + [r["component"], r["model"]]


def part(p):
    return {k: p[k] for k in PART_KEYS}


def run_of(run):
    out = {k: run[k] for k in ("lobe", "family", "index", "frames", "full")}
    out["ends"] = [{"high": e["high"], "kind": e["kind"], "after": e["after"], "stops": e["stops"],
                    "fills": [{"part": part(f["part"]), "back": f["back"]} for f in e["fills"]]}
                   for e in run["ends"]]
    em = run["emit"]
    out["emit"] = {"backs": em["backs"], "pieces": em["pieces"], "parts": [part(p) for p in em["parts"]]}
    return out


def main(full, out, every_run=EVERY_RUN, every_node=EVERY_NODE):
    with open(full, encoding="utf-8") as f:
        dump = json.load(f)
    laid = [r for r in dump["runs"] if r["emit"] is not None]
    nodes = [n for i, n in enumerate(dump["nodes"]) if i % every_node == 0 or len(n["parts"]) == 0]
    for n in nodes:
        n["parts"] = [part(p) for p in n["parts"]]
    sample = {k: dump[k] for k in ("root", "params", "seats", "values", "lobes", "cross", "before", "after",
                                   "holed")}
    sample["structure"] = {k: [lattice_row(r) for r in v] for k, v in dump["structure"].items()}
    sample["runs"] = [run_of(r) for i, r in enumerate(laid) if i % every_run == 0]
    sample["runs_laid"] = len(laid)
    sample["nodes"] = nodes
    sample["nodes_all"] = len(dump["nodes"])
    with open(out, "w", encoding="utf-8") as f:
        json.dump(sample, f, separators=(",", ":"))
        f.write("\n")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], *[int(a) for a in sys.argv[3:5]])
