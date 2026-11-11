"""The stadium roof deck's writing (b1's section `Roof`): the layout's parts through a writer in DeckNN models, and the
lines its build and checks print. seoul_roof_deck's docstring is the deck's design ("Models") and its contract.
The suite: python3 studio/context/tests/seoul_roof_deck_test.py

API
    write(w, d, chunk) -> ([part index], [model index]): the deck's parts in order, a new MODEL_DECK model every chunk.
    _chunk() -> int: seoul_plan.CHUNK.
    _counts_line(counts) -> str, _misfit_line(d) -> str: the counts and the misfit boards as printed.
"""
from __future__ import annotations

from typing import Any

import seoul_roof_ribs as ribs
import seoul_rows as rows
from seoul_roof_deck_base import MODEL_DECK, Deck


# --------------------------------------------------------------------------------------------- writing
def write(w: Any, d: Deck, chunk: int) -> tuple[list[int], list[int]]:
    """Writes the deck's parts through w in order, a new MODEL_DECK model every `chunk` parts: (the Parts indices,
    the Models indices)."""
    models: list[int] = []
    name = ""
    out = []
    for i, p in enumerate(d.parts):
        if i % chunk == 0:
            name = MODEL_DECK % (len(models) + 1)
            models.append(w.model(name, stream=rows.STREAM_ATOMIC))
        yaw, pitch, roll = ribs.angles(p.ex, p.ey)
        meta = w.meta(p.sid, ribs.GROUP, p.component, name)
        out.append(getattr(w, ribs.WRITERS[p.shape])(p.c[0], p.c[1], p.c[2], p.sx, p.sy, p.sz, yaw, pitch, roll,
                                                      finish=p.finish, meta=meta, flags=p.flags, model=models[-1]))
    return out, models


def _chunk() -> int:
    import seoul_plan  # the core's chunk cap, read where it is used (the ribs do the same)
    return seoul_plan.CHUNK


def _counts_line(counts: dict[str, int]) -> str:
    return ", ".join("%s %d" % (k, v) for k, v in counts.items())


def _misfit_line(d: Deck) -> str:
    bad = [b for b in d.boards if b.misfit]
    return ("%d misfit boards (S strays past DECK_SAG_SHARE at BOARD_MIN or creases under them; id at plan point, "
            "stray, bend): %s" % (len(bad), ["%s at (%.1f, %.1f) %.2f %.3f" % (b.sid, b.centre[0], b.centre[1], b.sag,
                                                                               b.bend) for b in bad[:12]]))
