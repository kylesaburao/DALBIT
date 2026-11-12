#!/usr/bin/env python3
"""The shared tower kit's sink (studio/context/seoul_towerkit_sink.py): chunk models, per-piece counts, meta, and the
structural lock's required flags per piece. Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_sink_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

PREFIX = "Test"
COMPONENT = "test_component"
SIZE = 1.0
NAME_COL = SR.FIELDS[SR.KEY_MODELS].index("name")
PARENT_COL = SR.FIELDS[SR.KEY_MODELS].index("parent")
MODEL_COL = SR.FIELDS[SR.KEY_PARTS].index("model")   # a decoded Parts row's model field


def fresh():
    rows = SR.RowWriter()
    parent = rows.model(PREFIX, stream=SR.STREAM_PERSISTENT)
    return rows, SK.Sink(rows, TR.HouseIds(), parent, PREFIX, SR.STREAM_PERSISTENT), parent


def check_chunks():
    """Catches a chunk past CHUNK_CAP, a chunk misnamed or under the wrong parent, or a triangle split across two."""
    rows, sink, parent = fresh()
    m = sink.meta(V.PIECE_CAP, COMPONENT)
    for k in range(V.CHUNK_CAP - 1):
        sink.box(V.PIECE_CAP, k, 0, 0, SIZE, SIZE, SIZE, finish=V.STONE, meta=m, flags=V.LOCKED)
    pair = sink.triangle(V.PIECE_FIN, (0, 0, 0), (10, 0, 0), (3, 7, 0), SIZE, finish=V.STONE, meta=m, flags=V.LOCKED)
    chunks = sink.chunks()
    models = rows.decoded()[SR.KEY_MODELS]
    ok = len(chunks) == 2 and all(rows.parts_in(c) <= V.CHUNK_CAP for c in chunks)
    ok = ok and [models[c - 1][NAME_COL] for c in chunks] == [SK.CHUNK_NAME % (PREFIX, n) for n in (1, 2)]
    ok = ok and all(models[c - 1][PARENT_COL] == parent for c in chunks)
    ok = ok and all(rows.part(i)[MODEL_COL] == chunks[1] for i in pair)
    return ok, f"chunks at most CHUNK_CAP, named prefix_n under the parent, a triangle in one chunk ({len(chunks)})"


def check_counts():
    """Catches parts uncounted per piece (the estimates) or an unknown piece accepted."""
    rows, sink, _ = fresh()
    m = sink.meta(V.PIECE_BAND, COMPONENT)
    sink.box(V.PIECE_BAND, 0, 0, 0, SIZE, SIZE, SIZE, finish=V.BAND, meta=m, flags=V.LOCKED)
    sink.wedge(V.PIECE_EAVE, 0, 0, 0, SIZE, SIZE, SIZE, finish=V.BAND, meta=m, flags=V.LOCKED)
    sink.cyl(V.PIECE_CROWN, 0, 0, 0, SIZE, SIZE, SIZE, finish=V.BRONZE, meta=m, flags=V.LOCKED)
    sink.member(V.PIECE_BRACKET, (0, 0, 0), (5, 0, 0), SIZE, SIZE, finish=V.BRONZE, meta=m, flags=V.LOCKED)
    sink.triangle(V.PIECE_FIN, (0, 0, 0), (10, 0, 0), (3, 7, 0), SIZE, finish=V.STONE, meta=m, flags=V.LOCKED)
    want = {V.PIECE_BAND: 1, V.PIECE_EAVE: 1, V.PIECE_CROWN: 1, V.PIECE_BRACKET: 1, V.PIECE_FIN: 2}
    ok = sink.counts() == want and sum(want.values()) == rows.count()
    try:
        sink.box("not_a_piece", 0, 0, 0, SIZE, SIZE, SIZE, finish=V.STONE, meta=m, flags=V.LOCKED)
        ok = False
    except ValueError:
        pass
    return ok, f"parts counted per piece {sink.counts()}, an unknown piece refused"


def check_meta():
    """Catches meta rows outside the towers' group or with the wrong placement or id form."""
    rows, sink, _ = fresh()
    i = sink.meta(V.PIECE_SEAL, COMPONENT)
    row = rows.decoded()[SR.KEY_META][i - 1]
    want = [TR.HouseIds().next(V.PIECE_SEAL), TR.GROUP, COMPONENT, PREFIX]
    return list(row) == want, f"meta row {list(row)}"


def _refused(write) -> bool:
    try:
        write()
    except ValueError:
        return True
    return False


def check_flags():
    """Catches a piece writing a part without the flags its kind requires (seoul_towerkit_values.PIECE_FLAGS): every
    piece but the lattice refuses an unlocked part, the lattice a part not both decor and structural; planting (a
    decor-only FOLIAGE shrub or LAWN on the planter) and light (a GLOW or ACCENT line, decor and no shadow only) are
    refused as any part is, so neither stays selectable (everything in DalbitSeoul is locked); the table names every
    piece."""
    rows, sink, _ = fresh()
    m = sink.meta(V.PIECE_BAND, COMPONENT)
    refused = [p for p in V.PIECES if _refused(lambda p=p: sink.box(p, 0, 0, 0, SIZE, SIZE, SIZE, finish=V.STONE,
                                                                    meta=m))]
    ok = sorted(refused) == sorted(V.PIECES) and rows.count() == 0 and set(V.PIECE_FLAGS) == set(V.PIECES)
    ok = ok and _refused(lambda: sink.member(V.PIECE_LATTICE, (0, 0, 0), (5, 0, 0), SIZE, SIZE, finish=V.BRONZE,
                                             meta=m, flags=SR.FLAG_DECOR))
    ok = ok and _refused(lambda: sink.triangle(V.PIECE_COLLAR, (0, 0, 0), (10, 0, 0), (3, 7, 0), SIZE,
                                               finish=V.GLASS, meta=m, flags=SR.FLAG_DECOR))
    planting = [f for f in (V.FOLIAGE, V.LAWN)
                if _refused(lambda f=f: sink.box(V.PIECE_PLANTER, 0, 0, 0, SIZE, SIZE, SIZE, finish=f, meta=m,
                                                 flags=SR.FLAG_DECOR))]
    ok = ok and len(planting) == 2
    lights = (V.GLOW, V.ACCENT)
    light = [f for f in lights
             if _refused(lambda f=f: sink.box(V.PIECE_BAND, 0, 0, 0, SIZE, SIZE, SIZE, finish=f, meta=m,
                                              flags=SR.FLAG_DECOR + SR.FLAG_NO_SHADOW))]
    ok = ok and len(light) == len(lights) and rows.count() == 0
    sink.member(V.PIECE_LATTICE, (0, 0, 0), (5, 0, 0), SIZE, SIZE, finish=V.BRONZE, meta=m, flags=V.FACADE_TRIM)
    for finish in lights:
        sink.box(V.PIECE_BAND, 0, 0, 0, SIZE, SIZE, SIZE, finish=finish, meta=m,
                 flags=SR.FLAG_DECOR + SR.FLAG_NO_SHADOW + SR.FLAG_STRUCTURAL)
    ok = ok and rows.count() == 1 + len(lights)
    return ok, (f"every piece refuses an unlocked part ({len(refused)} of {len(V.PIECES)}), the lattice a decor-only "
                f"one, the planter unlocked planting ({len(planting)} of 2), the band unlocked light ({len(light)} of "
                f"{len(lights)}); locked parts and locked lights written ({rows.count()})")


def main():
    results = [check_chunks(), check_counts(), check_meta(), check_flags()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
