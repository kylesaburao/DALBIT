#!/usr/bin/env python3
"""Writes the show core's golden vectors: Luau fixture modules computed by the archive's Python reference (`psc`).

The archive (docs/detail-notes/show-control/archive) is downloaded data, so its Python never runs from inside it.
Copy its `reference/` folder somewhere else first, then run this script with Python's isolated mode, giving the
copy's path:

    python3 -I docs/detail-notes/show-control/tools/goldens.py <path to the copy of reference/>

It imports `psc` from that path and writes one `--!strict` ModuleScript per reference module into
studio/club/tests/show/fixtures/ (found from this file's place in the repo, not the working directory). Each returns
one frozen table of plain data: every input needed to replay a case beside the reference's output. Keys are the Luau
ports' camelCase names; each fixture's header names the Python function each array came from. Numbers are printed
with `repr` (the shortest text that reads back as the same double), and a non-finite number, a missing value or a
row whose keys differ from its siblings' stops the run, so a fixture never holds NaN, inf or nil. The output is
deterministic: two runs write byte-identical files.
"""
from __future__ import annotations

import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
OUT_DIR = os.path.join(REPO, "studio", "club", "tests", "show", "fixtures")
GENERATOR = "docs/detail-notes/show-control/tools/goldens.py"
# Data, not code, so it is read from the archive in place.
HASH_VECTORS = os.path.join(REPO, "docs", "detail-notes", "show-control", "archive", "examples",
                            "hash-golden-vectors.json")
COLUMN_WIDTH = 120  # stylua.toml column_width
TAB_WIDTH = 4  # stylua.toml indent_width, the width StyLua counts a tab as
TAU = 2 * math.pi
U32 = 2**32

if len(sys.argv) != 2:
    sys.exit("usage: python3 -I " + GENERATOR + " <path to a copy of the archive's reference/ folder>")
REF = os.path.abspath(sys.argv[1])
if os.path.commonpath([REF, REPO]) == REPO:
    sys.exit("run the reference from a copy outside the repo, not from the archive itself")
sys.path.insert(0, REF)

from psc import clock, compositor, geometry, motion, patterns, planner, topology  # noqa: E402


# ---------------------------------------------------------------- Luau emitter


class Row(dict):
    """A table emitted as a record (`{ key = value }`); plain dicts are records too. Lists are arrays."""


IDENT_OK = set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_")


def lua_string(s: str) -> str:
    out = ['"']
    for byte in s.encode("utf-8"):
        ch = chr(byte)
        if ch == "\\":
            out.append("\\\\")
        elif ch == '"':
            out.append('\\"')
        elif 0x20 <= byte < 0x7F:
            out.append(ch)
        else:
            out.append("\\x%02X" % byte)  # every other byte escaped, so the UTF-8 bytes are exact
    out.append('"')
    return "".join(out)


def lua_number(x) -> str:
    if isinstance(x, bool):
        raise TypeError("bool is not a number")
    if isinstance(x, int):
        return str(x)
    if not math.isfinite(x):
        raise ValueError("non-finite number in a fixture")
    return repr(float(x))


def inline(v) -> str:
    if v is None:
        raise ValueError("nil in a fixture")
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return lua_number(v)
    if isinstance(v, str):
        return lua_string(v)
    if isinstance(v, (list, tuple)):
        if not v:
            return "{}"
        return "{ " + ", ".join(inline(x) for x in v) + " }"
    if isinstance(v, dict):
        return "{ " + ", ".join(key(k) + " = " + inline(x) for k, x in v.items()) + " }"
    raise TypeError("unsupported fixture value %r" % (v,))


def key(k: str) -> str:
    if not k or not set(k) <= IDENT_OK or k[0].isdigit():
        raise ValueError("fixture keys are identifiers: %r" % (k,))
    return k


def check_rows(v) -> None:
    if isinstance(v, (list, tuple)):
        shapes = {tuple(x.keys()) for x in v if isinstance(x, dict)}
        if len(shapes) > 1:
            raise ValueError("rows of one array differ in keys: %r" % (sorted(shapes),))
        for x in v:
            check_rows(x)
    elif isinstance(v, dict):
        for x in v.values():
            check_rows(x)


def emit(v, depth: int, prefix: str, suffix: str) -> list[str]:
    """Lines for `prefix .. v .. suffix` at `depth` tabs: one line when it fits the column width, else expanded."""
    pad = "\t" * depth
    one = pad + prefix + inline(v) + suffix
    if depth * TAB_WIDTH + len(one) - depth <= COLUMN_WIDTH or not isinstance(v, (list, tuple, dict)) or not v:
        return [one]
    lines = [pad + prefix + "{"]
    items = v.items() if isinstance(v, dict) else ((None, x) for x in v)
    for k, x in items:
        lines.extend(emit(x, depth + 1, "" if k is None else key(k) + " = ", ","))
    lines.append(pad + "}" + suffix)
    return lines


def write_fixture(name: str, header: list[str], data: dict) -> str:
    check_rows(data)
    lines = ["--!strict", "-- Generated by " + GENERATOR + "; never hand-edited."]
    lines += [("-- " + h).rstrip() for h in header]
    lines += emit(data, 0, "local data = ", "")
    lines += ["", "return table.freeze(data)", ""]
    text = "\n".join(lines)
    path = os.path.join(OUT_DIR, name)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    return path


def vec(v) -> list:
    return [float(x) for x in v]


# ---------------------------------------------------------------- clock


def clock_fixture() -> dict:
    maps = []
    map_cases = [
        ("irregular", (0.0, 0.5, 1.1, 1.8, 2.2, 3.05), 0.0),
        ("firstBeat8", (0.0, 0.5, 1.1, 1.8, 2.2), 8.0),
        ("twoKnotsFirstBeat4", (1.0, 2.0), 4.0),
        ("negativeFirstBeat", (10.25, 10.75, 11.4, 11.9), -2.5),
        # time_at(last beat) is times[-2] + 1.0 * (times[-1] - times[-2]): 0.22000000000000003 here, not times[-1].
        ("lastKnotRounding", (0.0, 0.08, 0.22), 0.0),
    ]
    for name, times, first in map_cases:
        bm = clock.BeatMap(times, first)
        n = len(times)
        mids = [(a + b) / 2 for a, b in zip(times, times[1:])]
        quarter = [a + (b - a) * 0.25 for a, b in zip(times, times[1:])]
        sample_times = [times[0] - 5.0, times[0] - 1e-9, *times, *mids, *quarter, times[-1] + 1e-9, times[-1] + 7.5]
        last = first + n - 1
        beats = [first - 3.0, first - 1e-9, *[first + i for i in range(n)], *[first + i + 0.5 for i in range(n - 1)],
                 *[first + i + 0.125 for i in range(n - 1)], last + 1e-9, last + 4.0]
        maps.append({
            "name": name,
            "times": vec(times),
            "firstBeat": float(first),
            "beatAt": [{"time": t, "beat": bm.beat_at(t)} for t in sample_times],
            "timeAt": [{"beat": b, "time": bm.time_at(b)} for b in beats],
        })

    transports = []
    for t in [
        clock.Transport(1, 2, 100.0, 20.0, 2.0),
        clock.Transport(1, 3, 100.0, 20.0, 2.0, True),
        clock.Transport(4, 0, 5000.125, 0.0, 1.0),
        clock.Transport(2, 7, 37.5, 61.25, 0.85),
    ]:
        times = [t.server_anchor - 3.0, t.server_anchor, t.server_anchor + 0.016, t.server_anchor + 3.0,
                 t.server_anchor + 123.456]
        transports.append({
            "epoch": t.epoch, "revision": t.revision, "serverAnchor": t.server_anchor, "songAnchor": t.song_anchor,
            "rate": t.rate, "paused": t.paused,
            "samples": [{"serverTime": s, "position": t.position(s)} for s in times],
        })

    def run_cursor(name, events, steps):
        cursor = clock.EventCursor([clock.Event(i, tm, ml) for i, tm, ml in events])
        out = []
        for op, epoch, position, disc in steps:
            if op == "reset":
                cursor.reset(epoch, position)
                ids = []
            else:
                ids = [e.id for e in cursor.advance(epoch, position, disc)]
            out.append({"op": op, "epoch": epoch, "position": float(position), "discontinuity": disc, "ids": ids})
        return {"name": name, "events": [{"id": i, "time": float(tm), "maxLate": float(ml)} for i, tm, ml in events],
                "steps": out}

    # Event input order is deliberately not sorted: the cursor sorts by (time, id).
    show = [("e", 3.0, 0.5), ("c", 1.0, 0.1), ("b", 1.0, 0.1), ("zero", 0.0, 0.1), ("d", 2.0, 0.1),
            ("edge", 3.5, 0.1), ("f", 5.0, 0.0)]
    cursors = [
        run_cursor("play", show, [
            ("advance", 1, 0.5, False),     # fresh cursor: a join, fires nothing
            ("reset", 1, -1e-6, False),     # the explicit start reset that lets t=0 fire
            ("advance", 1, 0.0, False),     # zero fires
            ("advance", 1, 0.0, False),     # paused: same position, nothing again
            ("advance", 1, 0.5, False),
            ("advance", 1, 1.0, False),     # b and c, same time, in id order
            ("advance", 1, 1.0, False),
            ("advance", 1, 2.05, False),    # d late by 0.05 <= maxLate
            ("advance", 1, 0.5, False),     # backward seek: resets, fires nothing, clears dedup
            ("advance", 1, 1.0, False),     # b and c fire again: the seek cleared what they had fired
            ("advance", 1, 1.5, False),
            ("advance", 1, 2.5, False),     # d crossed again but 0.5 late: consumed, not fired
            ("advance", 1, 2.6, False),
            ("advance", 1, 3.2, False),     # e late by 0.2 <= 0.5
            ("advance", 1, 3.6, False),     # edge: 3.6 - 3.5 is 0.1 plus an ulp, inside the 1e-12 slack
            ("advance", 1, 5.0, False),     # f with maxLate 0, exactly on time
            ("advance", 2, 0.5, False),     # new epoch: reset, nothing
            ("advance", 2, 1.0, False),     # b and c again in the new epoch
            ("advance", 2, 1.0, True),      # discontinuity at the same position: reset, nothing
            ("advance", 2, 3.0, True),      # a seek forward over d and e: nothing
            ("advance", 2, 9.0, False),     # a stall past every maxLate: f is 4 late, nothing fires
            ("advance", 2, 9.0, False),
        ]),
        run_cursor("previousIsExclusive", [("a", 1.0, 0.1), ("b", 2.0, 0.1)], [
            ("reset", 1, 1.0, False),       # the interval is (previous, position]: a at previous never fires
            ("advance", 1, 2.0, False),     # b exactly at position fires
            ("advance", 1, 2.0, False),
        ]),
        run_cursor("epochRestart", [("a", 1.0, 0.1)], [
            ("reset", 1, 0.0, False), ("advance", 1, 1.0, False),
            ("reset", 2, 0.0, False), ("advance", 2, 1.0, False),
            ("advance", 1, 1.05, False),    # back to epoch 1 is a new epoch for the cursor: reset, nothing
            ("advance", 1, 1.08, False),
        ]),
        run_cursor("lateSuppressed", [("a", 1.0, 0.1)], [
            ("reset", 1, 0.0, False), ("advance", 1, 1.5, False), ("advance", 1, 1.6, False),
        ]),
    ]
    return {"beatMaps": maps, "transports": transports, "cursors": cursors}


# ---------------------------------------------------------------- hash


def hash_fixture() -> dict:
    with open(HASH_VECTORS, encoding="utf-8") as f:
        doc = json.load(f)
    rows = []
    for v in doc["vectors"]:
        fields = v["fields"]
        if clock.keyed_u32(*fields) != v["u32"] or v["u32"] / U32 != v["unit"] or clock.keyed_unit(*fields) != v["unit"]:
            raise ValueError("hash-golden-vectors.json row disagrees with keyed_u32: %r" % (fields,))
        rows.append({"fields": fields, "u32": v["u32"], "unit": v["unit"]})
    mixed_inputs = [
        ("a", 1),
        ("fixture", 0),
        ("fixture", 999),
        ("head-7", -7),
        ("head-7", 6),
        ("head-7", 7),
        ("noise", -1, 4294967295),
        ("big", 10**15),
        ("big", 2**53),
        ("track-1", "cue-0001", 42),
        (0,),
        ("", 0, ""),
    ]
    mixed = []
    for parts in mixed_inputs:
        u = clock.keyed_u32(*parts)
        text = [str(p) for p in parts]
        if clock.keyed_u32(*text) != u:
            raise ValueError("canonical text changes the hash: %r" % (parts,))
        mixed.append({"fields": text, "intField": [isinstance(p, int) for p in parts], "u32": u,
                      "unit": clock.keyed_unit(*parts)})
    return {"algorithm": doc["algorithm"], "vectors": rows, "mixed": mixed}


# ---------------------------------------------------------------- geometry


def geometry_fixture() -> dict:
    pans = [0.0, 0.5, -1.25, math.pi / 2, math.pi, -math.pi, 3.5, -7.0]
    tilts = [0.0, 0.3, -0.8, math.pi / 2, -math.pi / 2, 1.2]
    directions = [{"pan": p, "tilt": t, "direction": vec(geometry.direction(p, t))} for p in pans for t in tilts]

    full = (-3 * math.pi, 3 * math.pi)
    half = (-math.pi, math.pi)
    cases = [
        ("forward", (0.0, 0.0, -1.0), (0.0, 0.0), (-2.0, 2.0), (-1.0, 1.0)),
        ("nonUnitTarget", (3.0, 4.0, -12.0), (0.0, 0.0), (-2.0, 2.0), (-1.0, 1.0)),
        ("nearestWrap", geometry.direction(-3.1, 0.0), (3.1, 0.0), (-7.0, 7.0), (-1.0, 1.0)),
        ("wrapFromNegative", geometry.direction(3.1, 0.2), (-3.1, 0.0), full, (-1.0, 1.0)),
        ("broadPanFarPrevious", geometry.direction(0.4, -0.3), (8.5, 0.0), full, half),
        ("flipBranch", geometry.direction(2.8, 0.5), (0.0, 0.0), (-1.0, 1.0), (-math.pi, math.pi)),
        ("flipVsDirect", geometry.direction(1.0, 1.0), (4.0, 2.0), (-5.0, 5.0), (-3.0, 3.0)),
        ("behindTie", (0.0, 0.0, 1.0), (0.0, 0.0), (-4.0, 4.0), (-1.0, 1.0)),
        ("verticalUp", (0.0, 1.0, 0.0), (1.2, 0.0), (-2.0, 2.0), (-2.0, 2.0)),
        ("verticalDown", (0.0, -5.0, 0.0), (-0.7, 0.4), (-2.0, 2.0), (-2.0, 2.0)),
        ("verticalPreviousClipped", (0.0, 1.0, 0.0), (3.0, 0.0), (-2.0, 2.0), (-2.0, 2.0)),
        ("nearVertical", (1e-11, 1.0, 0.0), (0.25, 0.0), (-2.0, 2.0), (-2.0, 2.0)),
        ("justOffVertical", (1e-9, 1.0, 0.0), (0.25, 0.0), (-2.0, 2.0), (-2.0, 2.0)),
        ("verticalTiltWraps", (0.0, 1.0, 0.0), (0.0, -4.5), (-1.0, 1.0), (-8.0, 8.0)),
        ("unreachable", (1.0, 0.0, 0.0), (0.0, 0.0), (-0.1, 0.1), (-0.1, 0.1)),
        ("unreachableVertical", (0.0, 1.0, 0.0), (0.0, 0.0), (-1.0, 1.0), (-1.0, 1.0)),
        ("limitEdge", geometry.direction(1.0, 0.0), (0.0, 0.0), (-1.0, 1.0), (0.0, 0.0)),
    ]
    rows = []

    def aim_row(name, target, previous, pan_limits, tilt_limits):
        q = geometry.inverse_aim(target, previous, pan_limits, tilt_limits)
        return {"name": name, "target": vec(target), "previous": vec(previous), "panLimits": vec(pan_limits),
                "tiltLimits": vec(tilt_limits), "reachable": q is not None,
                "pan": 0.0 if q is None else q[0], "tilt": 0.0 if q is None else q[1]}

    for case in cases:
        rows.append(aim_row(*case))
    # Forward then inverse over a broad range, as the reference's own roundtrip test does (fixed samples here).
    for i in range(24):
        p = -4.0 + 8.0 * ((i * 0.618033988749895) % 1.0)
        t = -1.5 + 3.0 * ((i * 0.414213562373095 + 0.1) % 1.0)
        rows.append(aim_row("roundtrip%02d" % i, geometry.direction(p, t), (0.0, 0.0), full, half))

    reflections = []
    for point, plane, normal in [
        ((2.0, 3.0, 4.0), (0.0, 0.0, 0.0), (1.0, 0.0, 0.0)),
        ((2.0, 3.0, 4.0), (1.0, 0.0, 0.0), (-3.0, 0.0, 0.0)),
        ((0.0, 3.0, -2.0), (0.0, 0.0, 0.0), (0.0, 0.0, 1.0)),
        ((1.5, -2.0, 0.25), (0.5, 0.5, 0.5), (1.0, 1.0, 0.0)),
        ((0.0, 0.0, 0.0), (0.0, 0.0, 0.0), (0.0, 1.0, 0.0)),
    ]:
        reflections.append({"point": vec(point), "planePoint": vec(plane), "normal": vec(normal),
                            "reflected": vec(geometry.reflect(point, plane, normal))})
    return {"directions": directions, "inverseAim": rows, "reflect": reflections}


# ---------------------------------------------------------------- motion


def motion_fixture() -> dict:
    us = [-0.5, 0.0, 1e-3, 0.1, 0.25, 0.5, 0.75, 0.9, 0.999, 1.0, 1.5]
    smooth = [{"u": u, "value": motion.smooth5(u)} for u in us]

    def with_jerk(fn, a, vmax, amax, jmax):
        return {"distance" if fn is motion.minimum_duration else "amplitude": a, "vmax": vmax, "amax": amax,
                "hasJerk": jmax is not None, "jmax": 0.0 if jmax is None else jmax,
                "result": fn(a, vmax, amax, jmax)}

    durations = [with_jerk(motion.minimum_duration, d, v, a, j) for d, v, a, j in [
        (0.0, 1.0, 1.0, None),
        (0.0, 2.0, 3.0, 20.0),
        (0.01, 2.0, 3.0, 20.0),     # jerk binds on a tiny move
        (1.0, 2.0, 3.0, 20.0),
        (4.0, 2.0, 3.0, 20.0),      # velocity binds on a long move
        (-7.0, 2.0, 3.0, 20.0),     # sign ignored
        (1.0, 100.0, 0.5, None),    # acceleration binds
        (1.0, 100.0, 0.5, 1e6),
        (math.pi, 3.0, 6.0, None),
        (math.pi, 3.0, 6.0, 4.0),
    ]]
    periods = [with_jerk(motion.sinusoid_period, a, v, ac, j) for a, v, ac, j in [
        (0.0, 1.0, 1.0, None),
        (0.8, 1.0, 2.0, 8.0),
        (0.8, 1.0, 2.0, None),
        (-0.8, 1.0, 2.0, 8.0),
        (0.05, 1.0, 2.0, 0.5),      # jerk binds
        (2.0, 0.5, 100.0, None),    # velocity binds
        (2.0, 100.0, 0.5, None),    # acceleration binds
    ]]
    transitions = []
    for start, end, t0, dur in [(1.0, 4.0, 10.0, 2.0), (0.0, -2.5, 0.0, 1.3), (2.0, 2.0, 0.0, 0.0),
                                (0.0, 1.0, 0.0, motion.minimum_duration(1.0, 2.0, 3.0, 20.0))]:
        tr = motion.AxisTransition(start, end, t0, dur)
        times = [t0 - 1.0, t0, t0 + dur * 0.1, t0 + dur * 0.5, t0 + dur * 0.8, t0 + dur, t0 + dur + 1.0]
        samples = []
        for t in times:
            p, v, a, j = tr.sample(t)
            samples.append({"time": t, "position": p, "velocity": v, "acceleration": a, "jerk": j})
        transitions.append({"start": start, "finish": end, "startTime": t0, "duration": dur, "samples": samples})
    return {"smooth5": smooth, "minimumDuration": durations, "sinusoidPeriod": periods, "axisTransition": transitions}


# ---------------------------------------------------------------- patterns


def patterns_fixture() -> dict:
    phases = [0.0, 0.125, 0.2, 0.5, 0.75, 1.2, -0.3]
    orbits = []
    for center, radii, height in [((0.0, 0.0, 0.0), (2.0, 3.0), 0.0), ((10.0, 4.0, -6.0), (5.0, 1.5), 2.5)]:
        for ph in phases:
            orbits.append({"center": vec(center), "radii": vec(radii), "phase": ph, "height": height,
                           "position": vec(patterns.orbit(center, radii, ph, height))})
    eights = []
    for center, radii in [((0.0, 0.0, 0.0), (2.0, 3.0)), ((1.0, 7.0, -2.0), (4.0, 0.5))]:
        for ph in phases:
            eights.append({"center": vec(center), "radii": vec(radii), "phase": ph,
                           "position": vec(patterns.figure_eight(center, radii, ph))})
    waves = []
    for coord, beat, period, cycles in [(0.25, 1.0, 4.0, 1.0), (0.0, 0.0, 4.0, 1.0), (0.1, 2.5, 4.0, 1.0),
                                        (0.6, 7.25, 2.0, 2.0), (-0.4, -3.0, 8.0, 0.5), (1.0, 13.0, 16.0, 3.0)]:
        waves.append({"coordinate": coord, "beat": beat, "period": period, "cycles": cycles,
                      "value": patterns.traveling_wave(coord, beat, period, cycles)})
    pulses = []
    for every, width, phase, base, peak in [(1.0, 0.4, 0.0, 0.2, 0.8), (1.0, 1.0, 0.0, 0.0, 1.0),
                                            (2.0, 0.5, 0.25, 0.0, 1.0), (0.5, 0.5, 0.1, 0.3, 0.3)]:
        beats = [-1.3, -0.5, 0.0, 0.1, 0.2, 0.25, 0.4, 0.5, 0.75, 1.0, 1.95, 2.25, 2.75, 7.6]
        for beat in beats:
            pulses.append({"beat": beat, "every": every, "width": width, "phase": phase, "base": base, "peak": peak,
                           "value": patterns.pulse(beat, every, width, phase, base, peak)})
    noise = []
    for key_, interval in [("head-7", 2.0), ("fixture-00042", 0.5)]:
        for t in [-3.3, -2.0, -0.25, -0.0, 0.0, 0.5, 1.0, 1.999, 2.0, 13.6, 55.0]:
            index = math.floor(t / interval)
            noise.append({"key": key_, "time": t, "interval": interval, "index": index,
                          "value": patterns.smooth_noise(key_, t, interval)})
    return {"orbit": orbits, "figureEight": eights, "travelingWave": waves, "pulse": pulses, "smoothNoise": noise}


# ---------------------------------------------------------------- topology


def topology_fixture() -> dict:
    S = topology.Site
    cases = [
        ("zero", [], {}),
        ("one", [S("a", (0, 3, 0))], {}),
        ("even", [S("L1", (-2, 3, 0)), S("R1", (2, 3, 0)), S("L2", (-5, 4, 1)), S("R2", (5, 4, 1))], {}),
        ("odd", [S("a", (-2, 3, 0)), S("b", (2, 3, 0)), S("c", (0, 3, 0))], {}),
        ("oddFive", [S("h1", (-6, 5, -1)), S("h2", (-3, 5, 0)), S("h3", (0, 5, 0.5)), S("h4", (3, 5, 0)),
                     S("h5", (6, 5, -1))], {}),
        ("asymmetric", [S("a", (-2, 3, 0)), S("b", (2, 3, 0.2)), S("c", (3, 3, 8))], {}),
        ("missingPartners", [S("l1", (-1, 2, 0)), S("l2", (-4, 2, 3)), S("l3", (-7, 2, -3)), S("r1", (4.2, 2, 3))],
         {}),
        ("incompatible", [S("a", (-2, 3, 0), "head"), S("b", (2, 3, 0), "fixed")], {}),
        ("distanceCutoff", [S("a", (-2, 3, 0)), S("b", (2, 3, 10))], {}),
        ("exactlyAtCutoff", [S("a", (-2, 3, 0)), S("b", (2, 3, 2))], {}),
        ("rotatedPlane", [S("a", (0, 3, -2)), S("b", (0, 3, 2))], {"normal": (0, 0, 1)}),
        ("offsetPlane", [S("a", (8, 1, 0)), S("b", (12, 1, 0.5)), S("c", (10, 1, 4))], {"plane_point": (10, 0, 0)}),
        ("centerTolerance", [S("a", (-1e-6, 3, 0)), S("b", (2e-5, 3, 0)), S("c", (-2, 3, 0))], {}),
        ("nearestNotFirst", [S("a", (-1, 0, 0)), S("b", (-1.5, 0, 0)), S("x", (1.4, 0, 0)), S("y", (1.05, 0, 0))],
         {}),
        # Two optimal matchings of equal cost: the answer comes from the reference Hungarian's iteration order.
        ("tieAmbiguous", [S("a", (-1, 0, 0.5)), S("b", (-1, 0, -0.5)), S("x", (1, 0, 0)), S("y", (1, 0, 0))], {}),
    ]
    rows = []
    for name, sites, opts in cases:
        plane = opts.get("plane_point", (0, 0, 0))
        normal = opts.get("normal", (1, 0, 0))
        pairs, solo = topology.mirror_pairs(sites, plane, normal)
        rev_pairs, rev_solo = topology.mirror_pairs(list(reversed(sites)), plane, normal)
        rows.append({
            "name": name,
            "sites": [{"id": s.id, "position": vec(s.position), "compatibility": s.compatibility} for s in sites],
            "planePoint": vec(plane), "normal": vec(normal), "centerTolerance": 1e-5, "maximumMismatch": 2.0,
            "orderIndependent": (pairs, solo) == (rev_pairs, rev_solo),
            "pairs": [list(p) for p in pairs], "solo": solo,
        })
    return {"mirrorPairs": rows}


# ---------------------------------------------------------------- compositor


def compositor_fixture() -> dict:
    L = compositor.Layer
    cases = [
        ("noLayers", 0.4, [], 1.0, 1.0),
        ("replace", 0.3, [L("staff", 10, "replace", 0.6)], 1.0, 1.0),
        ("multiply", 0.5, [L("dim", 1, "multiply", 0.5)], 1.0, 1.0),
        ("add", 0.2, [L("boost", 1, "add", 0.25)], 1.0, 1.0),
        ("cap", 0.9, [L("limit", 1, "cap", 0.5)], 1.0, 1.0),
        ("addThenMultiply", 0.2, [L("a", 1, "add", 0.2), L("b", 2, "multiply", 2)], 1.0, 1.0),
        ("multiplyThenAdd", 0.2, [L("b", 2, "add", 0.2), L("a", 1, "multiply", 2)], 1.0, 1.0),
        ("tieById", 0.2, [L("b", 1, "multiply", 2), L("a", 1, "add", 0.2)], 1.0, 1.0),
        ("tieUppercaseFirst", 0.2, [L("a", 1, "multiply", 2), L("B", 1, "add", 0.2)], 1.0, 1.0),
        ("hardCapSurvivesOverride", 0.3, [L("staff", 10, "replace", 1)], 1.0, 0.2),
        ("capSurvivesLaterReplace", 0.3, [L("blackout", 5, "cap", 0), L("staff", 10, "replace", 1)], 1.0, 1.0),
        ("lowestCapWins", 0.8, [L("c1", 1, "cap", 0.6), L("c2", 2, "cap", 0.7)], 0.65, 1.0),
        ("clampAboveOne", 0.9, [L("x", 1, "add", 0.5)], 1.0, 1.0),
        ("hardMaxAboveOne", 0.9, [L("x", 1, "add", 0.5)], 1.5, 2.0),
        ("negativePriority", 0.5, [L("late", 3, "replace", 0.1), L("early", -2, "replace", 0.9)], 1.0, 1.0),
        ("zeroBase", 0.0, [L("m", 1, "multiply", 5), L("n", 2, "add", 0.125)], 1.0, 0.75),
        ("replaceThenMultiply", 0.4, [L("r", 1, "replace", 0.8), L("m", 2, "multiply", 0.5)], 1.0, 1.0),
    ]
    rows = []
    for name, base, layers, hard, acc in cases:
        rows.append({
            "name": name, "base": base, "hardMax": hard, "accessibilityMax": acc,
            "layers": [{"id": l.id, "priority": l.priority, "operation": l.operation, "value": float(l.value)}
                       for l in layers],
            "result": float(compositor.compose_scalar(base, layers, hard, acc)),
        })
    return {"composeScalar": rows}


# ---------------------------------------------------------------- planner


def planner_fixture() -> dict:
    Sc = planner.Scene
    cases = [
        ("sequence", [{"energy": 0.2, "fluidity": 0.9}, {"energy": 0.9, "fluidity": 0.1}],
         [Sc("soft", 0.2, 0.9), Sc("hard", 0.9, 0.1)], {}, 1, 2, 0.15),
        ("rareBudget", [{"energy": 1.0, "fluidity": 0.0}] * 6, [Sc("rare", 1.0, 0.0, True), Sc("normal", 0.9, 0.1)],
         {}, 1, 10, 0.15),
        ("transitions", [{"energy": 0.0}, {"energy": 1.0}, {"energy": 0.5, "fluidity": 0.2}, {}],
         [Sc("a", 0.0, 0.5), Sc("b", 1.0, 0.5), Sc("c", 0.5, 0.3)],
         {("a", "b"): None, ("", "b"): 0.4, ("b", "c"): 0.05, ("c", "a"): 0.3}, 1, 2, 0.15),
        ("repeatCap", [{"energy": 0.5, "fluidity": 0.5}] * 5, [Sc("only", 0.5, 0.5), Sc("other", 0.6, 0.6)],
         {}, 1, 2, 0.15),
        ("identicalScenesTie", [{"energy": 0.4}, {"energy": 0.6}], [Sc("y", 0.5, 0.5), Sc("x", 0.5, 0.5)],
         {}, 1, 2, 0.0),
        ("infeasible", [{}, {}], [Sc("a", 0.5, 0.5)], {}, 1, 1, 0.15),
    ]
    rows = []
    for name, features, scenes, costs, rare_budget, max_repeat, penalty in cases:
        try:
            path, score = planner.plan_scenes(features, scenes, costs, rare_budget, max_repeat, penalty)
            feasible = True
        except ValueError:
            path, score, feasible = [], 0.0, False
        # A feature table always lists both keys; `has*` says whether the reference saw the key (else 0.5).
        feats = [{"hasEnergy": "energy" in f, "energy": float(f.get("energy", 0.0)),
                  "hasFluidity": "fluidity" in f, "fluidity": float(f.get("fluidity", 0.0))} for f in features]
        rows.append({
            "name": name, "features": feats,
            "scenes": [{"id": s.id, "energy": s.energy, "fluidity": s.fluidity, "rare": s.rare} for s in scenes],
            "transitionCosts": [{"from": a, "to": b, "forbidden": c is None, "cost": 0.0 if c is None else c}
                                for (a, b), c in costs.items()],
            "rareBudget": rare_budget, "maxRepeat": max_repeat, "repetitionPenalty": penalty,
            "feasible": feasible, "path": path, "score": score,
        })
    return {"planScenes": rows}


# ---------------------------------------------------------------- headers and main

FIXTURES = [
    ("clock.luau", clock_fixture, [
        "Golden vectors for the clock port (psc/clock.py). Arrays and the Python each came from:",
        "  beatMaps[i]: BeatMap(times: tuple[float, ...], first_beat: float); beatAt rows are",
        "    BeatMap.beat_at(time) -> beat, timeAt rows are BeatMap.time_at(beat) -> time.",
        "  transports[i]: Transport(epoch, revision, server_anchor, song_anchor, rate, paused); samples are",
        "    Transport.position(server_time) -> position.",
        "  cursors[i]: EventCursor([Event(id, time, max_late), ...]) built from `events` in the order listed (the",
        "    cursor sorts them by (time, id)), then each step in order: op \"reset\" is EventCursor.reset(epoch,",
        "    position) (ids empty); op \"advance\" is EventCursor.advance(epoch, position, discontinuity) -> the ids",
        "    of the events it returns, in order.",
    ]),
    ("hash.luau", hash_fixture, [
        "Golden vectors for KeyedRandom (psc/clock.py keyed_u32 and keyed_unit, FNV-1a over UTF-8 fields with a",
        "4-byte big-endian length prefix). vectors: every row of archive examples/hash-golden-vectors.json, checked",
        "against keyed_u32(*fields) -> u32 and keyed_unit(*fields) -> unit (u32 / 2^32) when generated.",
        "mixed: keyed_u32(*parts) and keyed_unit(*parts) on parts that mix str and int. The Luau port takes strings",
        "only, so `fields` holds each part as Python's str(part), its canonical decimal text, and intField says which",
        "parts were ints. Luau's tostring gives the same digits for integers below 1e21 (the 10^15 and 2^53 rows),",
        "but prints a negative zero as \"-0\" where Python's int prints \"0\": smoothNoise's time = -0.0 row in",
        "patterns.luau hashes index 0. Strings use \\xNN escapes for every non-ASCII byte.",
    ]),
    ("geometry.luau", geometry_fixture, [
        "Golden vectors for the aim port (psc/geometry.py; +Y up, neutral optical direction -Z, radians).",
        "  directions: direction(pan, tilt) -> {x, y, z}.",
        "  inverseAim: inverse_aim(target_direction, previous, pan_limits, tilt_limits) -> (pan, tilt) or None.",
        "    previous is {pan, tilt}; limits are {lo, hi}. reachable = false is the None return (pan and tilt are",
        "    then 0 and carry nothing). roundtripNN rows aim at direction(p, t) over pan (-3pi, 3pi), tilt (-pi, pi).",
        "  reflect: reflect(point, plane_point, normal) -> reflected point.",
        "The reference has no mount or world-to-local transform: inverse_aim takes directions already in the mount's",
        "optical frame.",
    ]),
    ("motion.luau", motion_fixture, [
        "Golden vectors for the motion port (psc/motion.py).",
        "  smooth5: smooth5(u) -> value (u clamped to [0, 1]).",
        "  minimumDuration: minimum_duration(distance, vmax, amax, jmax) -> result; hasJerk = false is jmax=None",
        "    (jmax then 0 and unused).",
        "  sinusoidPeriod: sinusoid_period(amplitude, vmax, amax, jmax) -> result, the same jmax convention.",
        "  axisTransition: AxisTransition(start, end = finish, start_time, duration); samples are",
        "    AxisTransition.sample(time) -> (position, velocity, acceleration, jerk). At exactly start_time and",
        "    start_time + duration the jerk is the one-sided value, not 0.",
        "The reference has no triangular or trapezoidal minimum-time profile; the quintic bounds are all it has.",
    ]),
    ("patterns.luau", patterns_fixture, [
        "Golden vectors for the pattern port (psc/patterns.py).",
        "  orbit: orbit(center, radii, phase, height) -> position.",
        "  figureEight: figure_eight(center, radii, phase) -> position.",
        "  travelingWave: traveling_wave(coordinate, beat, period, cycles) -> value.",
        "  pulse: pulse(beat, every, width, phase, base, peak) -> value.",
        "  smoothNoise: smooth_noise(key, time, interval) -> value; index is floor(time / interval), the integer",
        "    keyed_unit(key, index) and keyed_unit(key, index + 1) hash as decimal text.",
    ]),
    ("topology.luau", topology_fixture, [
        "Golden vectors for the mirror pairing (psc/topology.py).",
        "  mirrorPairs: mirror_pairs([Site(id, position, compatibility), ...], plane_point, normal,",
        "    center_tolerance, maximum_mismatch) -> (pairs, solo): pairs are {left id, right id} sorted, solo ids",
        "    sorted. orderIndependent says the reversed site list gave the same answer.",
        "tieAmbiguous has two matchings of equal cost; its answer is the reference Hungarian's choice, so a port with",
        "another optimal matcher may differ there and only there.",
    ]),
    ("compositor.luau", compositor_fixture, [
        "Golden vectors for the scalar compositor (psc/compositor.py).",
        "  composeScalar: compose_scalar(base, [Layer(id, priority, operation, value), ...], hard_max,",
        "    accessibility_max) -> result. Layers apply in (priority, id) order, ids compared by code point.",
    ]),
    ("planner.luau", planner_fixture, [
        "Golden vectors for the scene planner (psc/planner.py).",
        "  planScenes: plan_scenes(features, [Scene(id, energy, fluidity, rare), ...], transition_costs, rare_budget,",
        "    max_repeat, repetition_penalty) -> (path, score). A feature row's key is absent from the Python dict",
        "    when has* is false (scene_score then uses 0.5). transitionCosts rows are dict entries (from, to): cost;",
        "    forbidden = true is an explicit None (cost then 0 and unused); from \"\" is the first phrase. feasible =",
        "    false is the ValueError the reference raises when no sequence fits (path empty, score 0).",
    ]),
]


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    for name, build, header in FIXTURES:
        path = write_fixture(name, header, build())
        print("wrote", os.path.relpath(path, REPO))


main()
