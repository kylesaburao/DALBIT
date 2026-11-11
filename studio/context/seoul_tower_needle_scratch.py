#!/usr/bin/env python3
"""NEEDLE's scratch build (brief 60): the body of seoul_tower_needle.scratch, which the shared scratch harness
(seoul_scratch.py "seoul_tower_needle:scratch") runs. Pure Python 3, stdlib plus the kit's modules.

SKIP_STUBS (scratch builds only, never the section): while a kit piece NEEDLE calls is still a stub, the build would
stop at it. With SKIP_STUBS set, each piece call that raises NotImplementedError (a stub's body), TypeError (a
signature the kit hasn't taken yet) or ValueError (a piece refusing an input it is ruled to take, as the collar's eave
on its wrapped, non-convex outline), builds nothing for that call and
gives a stand-in result (the piece's own empty Out type), and a NOTE names the piece and the error once; every other piece builds as usual. The pieces
are patched for this build only and restored after it, so add() and the section never see a stand-in.

API
    SKIP_STUBS: bool
    run(ctx, writer, build) -> (NeedleOut, Sink): build(ctx, sink) (seoul_tower_needle.build) on a Sink round writer,
        the stubs skipped when SKIP_STUBS; prints the placed centre, the show lines it returns (the Towers core
        publishes them; a scratch build doesn't) and the parts per piece (Sink.counts())
"""
from __future__ import annotations

import sys
from pathlib import Path
from typing import Any, Callable, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_tower_needle_spec as S  # noqa: E402
import seoul_towerkit_bracket as BR  # noqa: E402
import seoul_towerkit_cap as CAP  # noqa: E402
import seoul_towerkit_collar as COL  # noqa: E402
import seoul_towerkit_crown as CR  # noqa: E402
import seoul_towerkit_fin as FIN  # noqa: E402
import seoul_towerkit_roofstone as RS  # noqa: E402
import seoul_towerkit_seal as SEAL  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towerkit_skin as SKN  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

SKIP_STUBS = True
SCRATCH_PARENT = 0             # the Sink's parent model in a scratch build: the section's own model
NOTE_SKIP = "NOTE seoul_tower_needle_scratch: %s.%s skipped in this scratch build (%s: %s)"
NOTE_CENTRE = "NOTE seoul_tower_needle_scratch: NEEDLE placed at (%.2f, %.2f), bearing %.2f"
NOTE_LINES = "NOTE seoul_tower_needle_scratch: %d eave and %d chamfer show lines returned, not built here (the core's)"
NOTE_COUNTS = "NOTE seoul_tower_needle_scratch: parts by piece %s, %d in all"
SKIPPED = (NotImplementedError, TypeError, ValueError)


def _nothing(*_: Any, **__: Any) -> list:
    return []


def _no_roof_stone(*_: Any, **__: Any) -> RS.RoofStoneOut:
    return RS.RoofStoneOut((), 0.0, (), [])


def _no_tier(sink: Any, centre: Any, w: float, z0: float, z1: float, **_: Any) -> CR.TierOut:
    return CR.TierOut((), z1 + KV.ROOF_STONE_T, (), [])


def _bare_collar(sink: Any, outline: Any, z0: float, z1: float, **_: Any) -> COL.CollarOut:
    return COL.CollarOut([], outline, [])


STANDINS: Tuple[Tuple[Any, str, Callable[..., Any]], ...] = (
    (SKN, "skin", _nothing), (BR, "brackets", _nothing), (FIN, "fin", _nothing), (RS, "roof_stone", _no_roof_stone),
    (CR, "tier", _no_tier), (CR, "finial", _nothing), (CAP, "cap", _nothing), (COL, "collar", _bare_collar),
    (SEAL, "seal", _nothing),
)


def _tolerant(module: Any, name: str, real: Callable[..., Any], standin: Callable[..., Any],
              noted: set) -> Callable[..., Any]:
    def call(*args: Any, **kw: Any) -> Any:
        try:
            return real(*args, **kw)
        except SKIPPED as err:
            if name not in noted:
                noted.add(name)
                print(NOTE_SKIP % (module.__name__, name, type(err).__name__, err))
            return standin(*args, **kw)
    return call


def run(ctx: Any, writer: Any, build: Callable[..., Any]) -> Tuple[Any, SK.Sink]:
    sink = SK.Sink(writer, TR.HouseIds(), SCRATCH_PARENT, S.TOWER_KEY, SR.STREAM_PERSISTENT)
    saved = [(module, name, getattr(module, name)) for module, name, _ in STANDINS]
    noted: set = set()
    try:
        if SKIP_STUBS:
            for (module, name, standin), (_, _, real) in zip(STANDINS, saved):
                setattr(module, name, _tolerant(module, name, real, standin, noted))
        out = build(ctx, sink)
    finally:
        for module, name, real in saved:
            setattr(module, name, real)
    counts = sink.counts()
    print(NOTE_CENTRE % (out.centre[0], out.centre[1], out.bearing))
    print(NOTE_LINES % (len(out.eave_lines), len(out.chamfer_lines)))
    print(NOTE_COUNTS % (counts, sum(counts.values())))
    return out, sink
