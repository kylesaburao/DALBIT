#!/usr/bin/env python3
"""Scratch generators for the brief 60 tower kit's look checks, run through seoul_scratch.py (fn(ctx, writer)) into a
test place only: no section, SeoulPlan page or MOONLIGHT build reads this module.

    seals(ctx, writer): the three towers' seals side by side, each on its own stone panel facing SEAL_FACING (plan
        west), so one face-on capture per seal shows its glyphs, its frame in that tower's accent metal and its
        strokes. Placed on clear site ground at SEALS_AT (the sample bay's patch, clear of every section row).

Usage: python3 studio/context/seoul_scratch.py seoul_towerkit_sample:seals --name SealCheck --out <served checkout>
"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towerkit_glyphs as G  # noqa: E402
import seoul_towerkit_seal as SL  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402

MODEL = "SealCheck"                       # the scratch model's name
SEALS_AT = (2150.0, -660.0)               # plan (x, y): the sample bay's clear patch (b2-60-bay's survey)
SEAL_FACING = (-1.0, 0.0)                 # each seal's outward normal: plan west, toward a camera west of it
PANEL_MARGIN = 2.0                        # (in seal sizes) a stone panel this many SEAL_SIZEs square behind each seal
PANEL_T = V.CAP_T                         # the panel's thickness: the kit's horizontal stone thickness
SPACING = 3.0                             # (in seal sizes) centre to centre along plan y
SEAL_Z = 2.0                              # (in seal sizes) each seal's centre height above the street
ORDER = (G.NAME_GUST, G.NAME_NEEDLE, G.NAME_SKYGATE)


def seals(ctx, writer) -> None:
    """The three seals on their panels (module docstring)."""
    model = writer.model(MODEL, stream=SR.STREAM_PERSISTENT)
    sink = SK.Sink(writer, TR.HouseIds(), model, MODEL, SR.STREAM_PERSISTENT)
    size = V.SEAL_SIZE
    panel = PANEL_MARGIN * size
    meta = sink.meta(V.PIECE_SEAL, MODEL)
    for i, key in enumerate(ORDER):
        y = SEALS_AT[1] + (i - (len(ORDER) - 1) / 2) * SPACING * size
        z = SEAL_Z * size
        face_x = SEALS_AT[0]                         # the panel's front face, where the seal's back sits
        sink.box(V.PIECE_SEAL, face_x + PANEL_T / 2, y, z, PANEL_T, panel, panel, finish=V.STONE, meta=meta,
                 flags=V.LOCKED)
        SL.seal(sink, (face_x, y, z), SEAL_FACING, key, accent=V.accent_metal(key))
