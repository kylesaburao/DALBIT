#!/usr/bin/env python3
"""The shared tower kit's sink (brief 60; docs/detail-notes/60-towers/kit.md "Pieces" 3): the one way every kit piece
writes parts. It wraps the section's row writer (seoul_rows.RowWriter) and its house ids (seoul_towers_rows.HouseIds),
puts every part in a chunk model of at most CHUNK_CAP parts, and counts parts per piece for the estimates. Pure
Python 3, stdlib plus seoul_towers_rows, seoul_towerkit_form (point types) and seoul_towerkit_values.

Units: plan studs; z is above the street (the writer's own transform, seoul_rows "The exact transform").

API
    Sink(rows, ids, parent_model, prefix, stream): parts go into chunk models `<prefix>_<n>` (n from 1), children of
        parent_model (a Models index, 0 the section's own model) with the stream given, each opened when the next
        write would pass CHUNK_CAP (a triangle's two wedges always share a chunk). The first chunk opens at the first
        part.
    meta(role, component) -> Meta index: rows.meta(ids.next(role), seoul_towers_rows.GROUP, component, prefix).
    box / wedge / cyl(piece, cx, cy, cz, sx, sy, sz, yaw=0, pitch=0, roll=0, *, finish, meta, flags="") -> Parts index
    member(piece, p0, p1, w, d, *, finish, meta, flags="", centre=None, up=None, extend=0) -> Parts index
        (seoul_towers_rows.member)
    triangle(piece, a, b, c, thickness, *, finish, meta, flags="", inside=None) -> [wedge, wedge]
        (seoul_towers_rows.triangle)
    right_triangle(piece, corner, a, b, thickness, *, finish, meta, flags="", inside=None) -> wedge
        (seoul_towers_rows.right_triangle)
    name(part, name); attr(part, name, value): the writer's.
    tally(piece, n): counts n parts written outside the chunks (show runs' own models) in counts().
    counts() -> {piece: parts}: parts written per piece (a copy).
    chunks() -> [Models index]: the chunk models opened, in order.
    `piece` is one of seoul_towerkit_values.PIECES; any other name raises ValueError. Each part carries at least the
    flags seoul_towerkit_values.required_flags(piece, finish) gives (the structural lock, docs/ops/gates.md): a part
    without them raises ValueError naming the piece, the finish and the missing flags, so no piece writes an unlocked
    part silently.

The suite: python3 studio/context/tests/seoul_towerkit_sink_test.py
"""
from __future__ import annotations

import sys
from pathlib import Path
from typing import Any, Optional

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

CHUNK_NAME = "%s_%d"      # a chunk model's name: the prefix and its 1-based number
TRIANGLE_PARTS = 2        # seoul_towers_rows.triangle writes two wedges


class Sink:
    """The kit pieces' writer (module docstring)."""

    def __init__(self, rows: Any, ids: TR.HouseIds, parent_model: int, prefix: str, stream: str) -> None:
        if prefix == "":
            raise ValueError("seoul_towerkit_sink.Sink: prefix must be a non-empty string")
        self.rows = rows
        self.ids = ids
        self.parent_model = parent_model
        self.prefix = prefix
        self.stream = stream
        self._chunks: list[int] = []
        self._in_chunk = 0
        self._counts: dict[str, int] = {}

    # ------------------------------------------------------------------------------------------------ bookkeeping
    def _chunk(self, piece: str, n: int, finish: str, flags: str) -> int:
        """The chunk model the next n parts of `piece` go into (a new one when they would pass CHUNK_CAP), once the
        parts' flags are checked against the piece's required flags."""
        if piece not in V.PIECES:
            raise ValueError("seoul_towerkit_sink: unknown piece %r (seoul_towerkit_values.PIECES)" % (piece,))
        missing = [f for f in V.required_flags(piece, finish) if f not in flags]
        if len(missing) > 0:
            raise ValueError("seoul_towerkit_sink: a %s part in %s has flags %r, without %r (seoul_towerkit_values."
                             "PIECE_FLAGS; docs/ops/gates.md \"Structural lock\")"
                             % (piece, finish, flags, "".join(missing)))
        if len(self._chunks) == 0 or self._in_chunk + n > V.CHUNK_CAP:
            name = CHUNK_NAME % (self.prefix, len(self._chunks) + 1)
            self._chunks.append(self.rows.model(name, parent=self.parent_model, stream=self.stream))
            self._in_chunk = 0
        return self._chunks[-1]

    def _wrote(self, piece: str, n: int) -> None:
        """Counts n parts of `piece` written into the current chunk."""
        self._in_chunk += n
        self._counts[piece] = self._counts.get(piece, 0) + n

    def tally(self, piece: str, n: int) -> None:
        """Counts n parts of `piece` written outside the sink's chunk models (a show run's own model), so counts()
        covers them; opens no chunk."""
        if n < 0:
            raise ValueError("seoul_towerkit_sink.Sink.tally: negative count %r for %r" % (n, piece))
        self._counts[piece] = self._counts.get(piece, 0) + n

    def counts(self) -> dict[str, int]:
        return dict(self._counts)

    def chunks(self) -> list[int]:
        return list(self._chunks)

    def meta(self, role: str, component: str) -> int:
        return self.rows.meta(self.ids.next(role), TR.GROUP, component, self.prefix)

    # ------------------------------------------------------------------------------------------------ parts
    def box(self, piece: str, cx: float, cy: float, cz: float, sx: float, sy: float, sz: float, yaw: float = 0.0,
            pitch: float = 0.0, roll: float = 0.0, *, finish: str, meta: int, flags: str = "") -> int:
        model = self._chunk(piece, 1, finish, flags)
        part = self.rows.box(cx, cy, cz, sx, sy, sz, yaw, pitch, roll, finish=finish, meta=meta, flags=flags,
                             model=model)
        self._wrote(piece, 1)
        return part

    def wedge(self, piece: str, cx: float, cy: float, cz: float, sx: float, sy: float, sz: float, yaw: float = 0.0,
              pitch: float = 0.0, roll: float = 0.0, *, finish: str, meta: int, flags: str = "") -> int:
        model = self._chunk(piece, 1, finish, flags)
        part = self.rows.wedge(cx, cy, cz, sx, sy, sz, yaw, pitch, roll, finish=finish, meta=meta, flags=flags,
                               model=model)
        self._wrote(piece, 1)
        return part

    def cyl(self, piece: str, cx: float, cy: float, cz: float, sx: float, sy: float, sz: float, yaw: float = 0.0,
            pitch: float = 0.0, roll: float = 0.0, *, finish: str, meta: int, flags: str = "") -> int:
        model = self._chunk(piece, 1, finish, flags)
        part = self.rows.cyl(cx, cy, cz, sx, sy, sz, yaw, pitch, roll, finish=finish, meta=meta, flags=flags,
                             model=model)
        self._wrote(piece, 1)
        return part

    def member(self, piece: str, p0: F.Point3, p1: F.Point3, w: float, d: float, *, finish: str, meta: int,
               flags: str = "", centre: Optional[F.Point2] = None, up: Optional[F.Point3] = None,
               extend: float = 0.0) -> int:
        model = self._chunk(piece, 1, finish, flags)
        part = TR.member(self.rows, p0, p1, w, d, finish=finish, meta=meta, flags=flags, model=model, centre=centre,
                         up=up, extend=extend)
        self._wrote(piece, 1)
        return part

    def triangle(self, piece: str, a: F.Point3, b: F.Point3, c: F.Point3, thickness: float, *, finish: str,
                 meta: int, flags: str = "", inside: Optional[F.Point3] = None) -> list[int]:
        model = self._chunk(piece, TRIANGLE_PARTS, finish, flags)
        parts = TR.triangle(self.rows, a, b, c, thickness, finish=finish, meta=meta, flags=flags, model=model,
                           inside=inside)
        self._wrote(piece, TRIANGLE_PARTS)
        return parts

    def right_triangle(self, piece: str, corner: F.Point3, a: F.Point3, b: F.Point3, thickness: float, *,
                       finish: str, meta: int, flags: str = "", inside: Optional[F.Point3] = None) -> int:
        """seoul_towers_rows.right_triangle through the sink: one wedge, the right angle at corner (its leg and
        squareness limits are that function's)."""
        model = self._chunk(piece, 1, finish, flags)
        part = TR.right_triangle(self.rows, corner, a, b, thickness, finish=finish, meta=meta, flags=flags,
                                 model=model, inside=inside)
        self._wrote(piece, 1)
        return part

    def name(self, part: int, name: str) -> int:
        return self.rows.name(part, name)

    def attr(self, part: int, name: str, value: Any) -> int:
        return self.rows.attr(part, name, value)
