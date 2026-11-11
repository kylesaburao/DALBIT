#!/usr/bin/env python3
"""The shared tower kit's seal (brief 60 item 10; docs/detail-notes/60-towers/kit.md "Pieces" 11): the lit red dojang
on each tower, high and facing the arrival. Writes through a seoul_towerkit_sink.Sink (piece PIECE_SEAL).

Units: plan studs; z is above the street.

What it builds, all steady (no show attributes), every part locked (FLAG_STRUCTURAL):
- the block: SEAL_SIZE square, SEAL_DEPTH deep, its back on the stone face, its front (the red face) SEAL_DEPTH proud
  (finish SEAL). It stands on its own on the stone face (a plaque under a band has nothing above it).
- the frame: four bars of the tower's accent metal (`accent`) round the block's edge, outside it, SEAL_FRAME_W wide
  in the face's plane, from the stone face to SEAL_RELIEF proud of the red face. Top and bottom bars run the full
  width with the corners; the side bars stand between them.
- the strokes: seoul_towerkit_glyphs.strokes(name_key), each a white bar (SEAL_STROKE_FINISH, a low-value Neon so the
  glow fills no gap) set into the red face and standing SEAL_RELIEF proud of it (each bar 2 * SEAL_RELIEF deep,
  centred on the red face's plane), so no stroke shares a face plane with the block. The glyph's grid fills the
  frame's inside less a margin of MARGIN_MODULES modules each side: a module is SEAL_SIZE / (modules + 2 *
  MARGIN_MODULES), the stroke's width (docs/ops/rules.md "Screen UI": a margin inside the frame, from the house's
  base unit).
- The face reads from in front, left to right: the glyph's x runs along the face's tangent to the right of a viewer
  facing it (the normal turned a quarter counter-clockwise), its y up, so the name's first syllable is on the
  viewer's left.

API
    MARGIN_MODULES: the margin inside the frame, in glyph modules.
    COMPONENT_BLOCK, COMPONENT_FRAME, COMPONENT_STROKE: the Meta components (role PIECE_SEAL).
    module(name_key) -> float: a stroke's width in studs on that name's seal.
    seal(sink, centre, normal, name_key, *, accent) -> list[int]: the seal centred on the stone face point `centre`,
        facing out along the plan direction `normal` (any length but zero; ValueError on zero), for name_key
        (seoul_towerkit_glyphs.NAME_*), its frame in `accent` (the tower's accent metal,
        seoul_towerkit_values.accent_metal(tower key)). Returns the Parts indices: the block, the four frame bars
        (top, bottom, left, right), then the strokes in glyph order.

The suite: python3 studio/context/tests/seoul_towerkit_seal_test.py
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_glyphs as G  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402

# One module each side: the house's padding inside a track and between its tabs is one base step
# (Kit.Display.TrackPadding = Unit), and a drawn glyph's bar is one step (Kit.Display.GlyphWeight = Unit), so the
# seal's margin is one stroke. A literal because seoul_stadium_checks.kit_number can't resolve Kit.Display's entries
# written over its local `U`; the module derives everything else from it.
MARGIN_MODULES = 1

COMPONENT_BLOCK = "seal_block"
COMPONENT_FRAME = "seal_frame"
COMPONENT_STROKE = "seal_stroke"
FLAGS = SR.FLAG_STRUCTURAL


def module(name_key: str) -> float:
    """A stroke's width in studs on that name's seal (module docstring)."""
    return V.SEAL_SIZE / (G.modules(name_key) + 2 * MARGIN_MODULES)


def _axes(normal: F.Point2) -> tuple[F.Point2, F.Point2, float]:
    """The unit normal, the face's tangent (the viewer's right) and the yaw that turns a box's local +X onto it."""
    length = math.hypot(normal[0], normal[1])
    if length == 0:
        raise ValueError("seoul_towerkit_seal: the normal is zero")
    n = (normal[0] / length, normal[1] / length)
    t = (-n[1], n[0])
    return n, t, math.degrees(math.atan2(t[1], t[0]))


def seal(sink: SK.Sink, centre: F.Point3, normal: F.Point2, name_key: str, *, accent: str) -> list[int]:
    """The seal block, its frame and its strokes (module docstring)."""
    n, t, yaw = _axes(normal)
    cx, cy, cz = centre
    size, depth, relief, frame_w = V.SEAL_SIZE, V.SEAL_DEPTH, V.SEAL_RELIEF, V.SEAL_FRAME_W

    def box(meta: int, finish: str, u: float, w: float, z: float, su: float, sw: float, sz: float) -> int:
        """A box centred u along the tangent, w out along the normal and at height z, su by sw by sz."""
        return sink.box(V.PIECE_SEAL, cx + t[0] * u + n[0] * w, cy + t[1] * u + n[1] * w, z, su, sw, sz, yaw,
                        finish=finish, meta=meta, flags=FLAGS)

    parts = [box(sink.meta(V.PIECE_SEAL, COMPONENT_BLOCK), V.SEAL, 0.0, depth / 2, cz, size, depth, size)]

    frame_meta = sink.meta(V.PIECE_SEAL, COMPONENT_FRAME)
    frame_d = depth + relief
    rim = size / 2 + frame_w / 2
    for dz in (rim, -rim):
        parts.append(box(frame_meta, accent, 0.0, frame_d / 2, cz + dz, size + 2 * frame_w, frame_d, frame_w))
    for du in (-rim, rim):
        parts.append(box(frame_meta, accent, du, frame_d / 2, cz, frame_w, frame_d, size))

    stroke_meta = sink.meta(V.PIECE_SEAL, COMPONENT_STROKE)
    m = module(name_key)
    span = G.modules(name_key) * m
    for x0, y0, x1, y1 in G.strokes(name_key):
        u = -span / 2 + span * (x0 + x1) / 2
        z = cz - span / 2 + span * (y0 + y1) / 2
        parts.append(box(stroke_meta, V.SEAL_STROKE_FINISH, u, depth, z, span * (x1 - x0), 2 * relief,
                         span * (y1 - y0)))
    return parts
