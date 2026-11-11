#!/usr/bin/env python3
"""The shared tower kit's band (brief 60 items 9 and 14; docs/detail-notes/60-towers/kit.md "Pieces" 5): the stone
fascia with curved eave corners round a block at a band height. Pure Python 3, stdlib plus the kit modules; writes
through a seoul_towerkit_sink.Sink (piece PIECE_BAND).

Units: plan studs; z is above the street. `outline` is counter-clockwise.

What it builds (owner: the band's implementer; body not implemented yet)
- the fascia: BAND_H tall from z, BAND_PROUD proud, finish BAND, following seoul_towerkit_eave.eave_ring with the band
  preset (BAND_LIFT over BAND_LIFT_RUN, BAND_TIP, EAVE_SEGS);
- the band's recessed brass line (BAND_LINE, BAND_LINE_H tall, BAND_LINE_SET deep);
- the bronze edge on the lifted top (BRONZE, EDGE_BRONZE_H by EDGE_BRONZE_D);
- the warm Glow line under it (GLOW, GLOW_LINE_W by GLOW_LINE_T), steady;
- the cool-white eave line is returned, not built: the show builds it (seoul_towerkit_show).

API
    band(sink, outline, z) -> BandOut
    BandOut(corners, eave_line): corners, the lifted top-outer point at each outline vertex in outline order;
        eave_line, the closed polyline of the band's top-outer points round the ring (counter-clockwise, its first
        point repeated last) along which the cool-white show line runs.

The suite: python3 studio/context/tests/seoul_towerkit_band_test.py (with the body)
"""
from __future__ import annotations

import sys
from dataclasses import dataclass
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402


@dataclass(frozen=True)
class BandOut:
    corners: list[F.Point3]
    eave_line: list[F.Point3]


def band(sink: SK.Sink, outline: F.Outline, z: float) -> BandOut:
    """The band round outline at z (module docstring). Not implemented yet."""
    raise NotImplementedError("seoul_towerkit_band.band: not implemented yet")
