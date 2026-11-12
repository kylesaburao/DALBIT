#!/usr/bin/env python3
"""The seat constants' and stadium dims' oracle (brief 62 order item 3; the Roof-first interface spec, section 3d):
the values as the Python modules hold them after import (seoul_towers_roof_seat's and seoul_roof_dims' heavy imports,
no build), dumped as JSON with every float as its repr (round-trip exact).

Run:  python3 -I tools/rs/seoul-core/oracle/dump_seat_datum.py <repo> <out.json>
Then: SEOUL_ORACLE_SEAT_DATUM=<out.json> cargo test -p seoul-core --test datum
(without the variable the test reads the committed copy, tests/fixtures/seat_datum.json)

After a new dump, copy (or sample) it into tests/fixtures/seat_datum.json, then record the inputs it was dumped from:
SEOUL_ORACLE_RECORD=1 cargo test -p seoul-core --test datum
(rewrites tests/fixtures/seat_datum.inputs; until then the test prints STALE ORACLE seat_datum and skips whenever the
repo inputs it names have moved since the last record).
"""
import json
import os
import sys

SEAT_NAMES = ("SLOT_W", "SHOE_DEPTH", "STONE_SHOE_DEPTH", "SHOE_MARGIN")
DIMS_NAMES = ("GLAZING_R", "GLAZING_T", "FIN_R0", "FIN_R1", "DRUM_TOP", "GALLERIES", "ARRIVAL")


def reprs(v):
    """v with every float as its repr string."""
    if isinstance(v, float):
        return repr(v)
    if isinstance(v, (list, tuple)):
        return [reprs(x) for x in v]
    return v


def main(repo, out):
    sys.path.insert(0, os.path.join(repo, "studio", "context"))   # -I drops the script's own folder
    import seoul_roof_dims as RD
    import seoul_stadium_dims as D
    import seoul_towers_roof_seat as S
    import seoul_towers_values as V
    dump = {name: reprs(getattr(S, name)) for name in SEAT_NAMES}
    dump["ROOF_DIMS_SHOE_MARGIN"] = reprs(RD.SHOE_MARGIN)
    dump["SET"] = reprs(V.SET)
    dump.update({name: reprs(getattr(D, name)) for name in DIMS_NAMES})
    with open(out, "w", encoding="utf-8") as f:
        json.dump(dump, f, indent=1)
        f.write("\n")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
