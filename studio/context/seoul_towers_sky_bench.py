#!/usr/bin/env python3
"""The Sky Garden's bench as the towers build it (brief 42, s4; answer 107): granite legs, oak slats and a Seat per
SEAT_PITCH, placed on a floor's face. The terrace on the collar's top seats its benches with it (seoul_towers_terrace,
through seoul_towers_sky's re-export); the sky floors are empty shells (brief 60's later answers).

    bench_frame(fl, face, along, d, radial) -> (centre, length axis, the way the sitters face): along the face facing
        out, or (radial) out from it, facing away from the face's middle; fl any object with z and faces()
    bench(rows, fl, face, along, d, radial, kw) -> [Seat parts]
The suite: python3 studio/context/tests/seoul_towers_terrace_test.py
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
from seoul_towers_sky_values import (  # noqa: E402
    BENCH, FIN_INVISIBLE, FIN_OAK, FIN_STONE, N, S, SEAT, SEAT_PITCH, SEAT_T, SEAT_Z)
from seoul_towers_sky_geom import _add, box_at, facing  # noqa: E402


def bench_frame(fl, face, along, d, radial):
    """A bench's centre, its length axis and the way its sitters face: along the face facing out (the view), or
    (radial) out from the face, facing away from the face's middle."""
    n, c, t, _ = fl.faces()[face]
    if not radial:
        return _add(_add(c, t, along), n, d + BENCH["d"] / 2), t, n
    side = 1.0 if along >= 0 else -1.0
    return _add(_add(c, t, along), n, d + BENCH["len"] / 2), n, (t[0] * side, t[1] * side)


def bench(rows, fl, face, along, d, radial, kw):
    """The garden's bench (granite legs, oak slats, Seats at SEAT_Z), as bench_frame places it."""
    o, a, f = bench_frame(fl, face, along, d, radial)
    zs = fl.z + SEAT_Z
    body = dict(kw, flags=S)
    L, legw = BENCH["len"], BENCH["leg"]
    for x in (-L / 2 + legw, L / 2 - legw):
        rows.name(box_at(rows, _add(o, a, x), a, legw, BENCH["d"], fl.z, zs - SEAT_T, finish=FIN_STONE, **body),
                  N["bench_leg"])
    w = (BENCH["d"] - (BENCH["slats"] - 1) * BENCH["slat_gap"]) / BENCH["slats"]
    for k in range(BENCH["slats"]):
        dd = -BENCH["d"] / 2 + w / 2 + k * (w + BENCH["slat_gap"])
        rows.name(box_at(rows, _add(o, f, dd), a, L, w, zs - SEAT_T, zs, finish=FIN_OAK, **body), N["bench_slat"])
    m = int(L // SEAT_PITCH)
    step = L / m
    seats = []
    for k in range(m):
        p = _add(o, a, -L / 2 + (k + 0.5) * step)
        seat = facing(rows, p, f, step, BENCH["d"], zs - SEAT_T, zs, finish=FIN_INVISIBLE,
                      flags=SEAT + SR.FLAG_NO_SHADOW, **kw)
        rows.name(seat, N["seat"])
        seats.append(seat)
    return seats
