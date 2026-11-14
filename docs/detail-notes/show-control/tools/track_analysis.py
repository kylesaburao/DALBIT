#!/usr/bin/env python3
"""Derives each show venue's track analysis from its band log and writes studio/club/client/Show/TrackData.luau.

Run from the repo root in Python's isolated mode, giving the folder of band logs (one <key>.csv per Kit.Sound.Assets
key, written by docs/detail-notes/eclipse-cues/tools/recv.py from the band logger). The committed TrackData comes
from the committed logs in docs/detail-notes/eclipse-cues/bands, by exactly this command:

    python3 -I docs/detail-notes/show-control/tools/track_analysis.py docs/detail-notes/eclipse-cues/bands

Its Rust port, tools/rs/trackanalysis, writes the same files and report byte for byte and is the one to run by hand:

    cargo run -q --release --manifest-path tools/rs/Cargo.toml -p trackanalysis -- docs/detail-notes/eclipse-cues/bands

The hall's logs are kept outside the repo (about 7 MB): they are re-logged by the band logger with its KEYS set to
the hall's Dj keys (hallkeys.luau lists them), received by recv.py into a folder of <key>.csv files, and this runs as

    python3 -I docs/detail-notes/show-control/tools/track_analysis.py docs/detail-notes/eclipse-cues/bands <hall log folder>

A second folder argument adds the hall's Dj zone tracks (Kit.Sound.Playlists.Dj and Kit.Sound.Party.Dj, listed by
studio/club/tests/show/hallkeys.luau) and writes studio/club/client/HallTrackData.luau (beside Show/, since the saved show data hashes every file in Show/), in TrackData's shape,
with an entry for each of them that has a log in that folder. With no log there, no file is written. TrackData.luau
is the same with or without it.

TrackData's header records the folder and command of the run that wrote it.

Standard library only. Inputs read from the repo (found from this file's place, not the working directory):
studio/build/Kit.luau (Kit.ClubLife.B2B.TempoRange, PhraseBeats, BarBeats, CLUB_QUIET,
Kit.ClubLife.Tempo and Kit.ClubLife.Cues), studio/club/client/Show/ShowNames.luau (the label, curve and reason
names), studio/club/client/Show/TrackCodec.luau (the codec's alphabet and widths) and the cue picker's step ratio
(docs/detail-notes/eclipse-cues/tools/pick.py's STEP), and the show venues' track keys: every Kit.ShowVenues
entry's club set (Kit.Sound.Playlists[Lists.Club]) and hard set (Kit.Sound.Party[Lists.Hard]), ECLIPSE's first, each
key once (studio/club/client/VenueLists.luau's order), from Kit evaluated as the place evaluates it (VENUE_KEYS,
studio/club/tests/show/venuekeys.luau, run by studio/gates/luau_bundle.py; needs `luau` on PATH), since a list can be
built in code. Outputs: TrackData.luau, with an analysis for every listed key that has a log in the folder, and, on
stdout, the comparison report against Kit.ClubLife.Tempo (where a track has one) and the cue maps. Two runs on the
same logs write byte-identical files.

A log's rows are `t,rms,peak,bass,mid,high,wall` (t the player's TimePosition, the levels AudioAnalyzer's; an empty band
field is unknown). Lines that aren't seven fields of numbers (a header, a header missing, a torn line) are skipped;
rows are deduplicated by their text (a re-logged batch appends) and sorted by t, so out-of-order batches read in
order; a span with no rows is a gap, never zero.

The method, one step per function below:
- band lag: the spectrum's window is longer than the rms's audio block, so the bands trail the rms; the lag is the
  cross-correlation peak of the bass and rms onset envelopes within LAG_MAX, and band rows are moved earlier by it;
- onset envelope: per GRID cell the mean level, holes up to HOLE_MAX interpolated, then the positive difference of
  log10(level + CLUB_QUIET) (the logger's last digit, so silence has a finite log), less its mean;
- tempo: the bass onset envelope's autocorrelation (the rms's where the bass is missing), each candidate beat inside
  TempoRange scored as the mean autocorrelation at its first PhraseBeats multiples (or as many as fit in half the
  track), as tools/tempo.py does; the best is the beat;
- tempo drift: the best period and phase of each phrase-long window (hop half a phrase) within TEMPO_SWING of the beat,
  median-filtered over LOCAL_MEDIAN windows and integrated into a drifting grid; the track is held at the constant
  autocorrelation tempo unless that grid strays past DRIFT_CLEAR from a straight line and its comb on the rms onsets
  (at its own best phase) beats the constant grid's by DRIFT_GAIN;
- beat phase: the comb of the rms onset envelope (the rms is block-accurate) over the whole track, PHASE_STEP apart;
- downbeats: every BarBeats beats, the bar phase the one whose beats carry the largest bass energy change (the mean
  bass dB of the beats after each beat against the beats before, over each scale of CHANGE_BEATS): bass enters and
  leaves on bar lines;
- sections: the rms level per bar in dB; a boundary where the mean of the NOVELTY_BARS bars after a bar line differs
  from the mean before by the picker's step or more, the strongest first, no two closer than MIN_SECTION_BARS;
- phrases: every PhraseBeats beats, aligned to the strongest boundary;
- labels: high sections (within HIGH_MARGIN_DB of the loudest, and at least DROP_MIN_ENERGY of rms energy) entered by a step up are
  drops; sections BREAK_MARGIN_DB or more under the loudest are breakdowns, or an intro before the first drop and an
  outro after the last; a breakdown that rises by the picker's step into a drop is a build; any other section is main;
  a section mostly in gaps is unknown. TrackData's add then gives a track with no drop its loudest section (by
  section energy) as the drop (Show/DropFallback, brief 42 answer 143), so this script's report still shows the
  detected labels;
- energy: absolute, never stretched per track (I08): energy = clip((dB - (CEIL - SPAN)) / SPAN, 0, 1) of the level in
  dBFS, with one fixed ceiling per curve (CEIL_DB) and one span (ENERGY_SPAN_DB) for every track, so silence is 0, a
  quiet track stays low and only a level near the ceiling reads 1;
- musical energy (the energy curve and every Section.energy): the drive of the beat, the bass (the rms where the bass
  is missing) on the energy scale above, times PULSE_FLOOR + (1 - PULSE_FLOOR) * pulse, where pulse is the band's
  modulation depth over one beat around the bin ((p90 - p10) / p90 of its GRID levels): a kick on every beat keeps all
  of the bass's energy, a held bass note keeps PULSE_FLOOR of it, and silence is 0 whatever its pulse. A section's
  energy is the mean of the curve's known bins in it;
- curves: rms, bass, mid and high, the measured mean level per HOP bin mapped to energy, and energy as above, on the
  same bins; a bin with no rows is a gap, its value
  interpolated between the known bins either side (held at the ends) as a placeholder and its span listed in the
  curve's gaps, which are the record of what is unknown; a curve under CURVE_MIN_COVERAGE known is missing;
- confidence: a section's is its known share times its clarity (its weaker edge step against two picker steps, and its
  label's margin); the track's is the share of phrase windows whose local beat agrees with the knots within PHASE_TOL
  beats, times the rms's known share.
"""
from __future__ import annotations

import cmath
import math
import os
import re
import subprocess
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
GENERATOR = "docs/detail-notes/show-control/tools/track_analysis.py"
KIT_PATH = os.path.join(REPO, "studio", "build", "Kit.luau")
NAMES_PATH = os.path.join(REPO, "studio", "club", "client", "Show", "ShowNames.luau")
CODEC_PATH = os.path.join(REPO, "studio", "club", "client", "Show", "TrackCodec.luau")
PICK_PATH = os.path.join(REPO, "docs", "detail-notes", "eclipse-cues", "tools", "pick.py")
OUT_PATH = os.path.join(REPO, "studio", "club", "client", "Show", "TrackData.luau")
BUNDLE_PATH = os.path.join(REPO, "studio", "gates", "luau_bundle.py")
# the venue key printer and its luau_bundle.py sources (its header's): Kit's chunk and the Roblox stubs' host
VENUE_KEYS = ("studio/club/tests/show/venuekeys.luau", "kit", "studio/npc/tests/kit.luau")
# the hall's Dj zone tracks (hallkeys.luau, run the same way); their analyses go to HALL_OUT_PATH
HALL_KEYS = ("studio/club/tests/show/hallkeys.luau", "kit", "studio/npc/tests/kit.luau")
HALL_OUT_PATH = os.path.join(REPO, "studio", "club", "client", "HallTrackData.luau")
# HallTrackData's header names the logs by this, since their folder is outside the repo and its name carries no meaning
HALL_SOURCE = "the hall's band logs (kept outside the repo; re-logged by the band logger with KEYS set to the hall's Dj keys)"
VENUE_KEY_PREFIX = "key "  # venuekeys.luau's KEY_PREFIX: one line per key

COLUMN_WIDTH = 120  # stylua.toml column_width
TAB_WIDTH = 4  # stylua.toml indent_width, the width StyLua counts a tab as
SECONDS = 60  # seconds a minute, for BPM
DB = 20  # decibels per decade of an amplitude level

# ---------------------------------------------------------------- the method's constants

COLUMNS = ("t", "rms", "peak", "bass", "mid", "high", "wall")  # the band logger's row
GRID = 0.01  # s: the onset envelope's cell, about one audio block (10.7 ms) of the logger's levels
HOLE_MAX = 0.05  # s: a missing span up to this is the block spacing's jitter, interpolated; longer is a gap
LAG_MAX = 0.1  # s: the furthest the bands may trail the rms (the spectrum's window is a few blocks long)
TEMPO_STEP = 0.00005  # s: the candidate beats' spacing, about 0.01 BPM at 120 (tools/tempo.py's STEP)
TEMPO_SWING = 0.02  # share: a phrase's local beat is searched this far either side of the track's beat; the logged
#                     tracks that speed up do so by about 1% over the track
LOCAL_STEP = 0.0005  # share: the local beat's candidate spacing, about 0.06 BPM at 120
LOCAL_CONTRAST = 2.0  # a window's best comb against its candidates' mean: under it the window has no steady kick
LOCAL_MEDIAN = 5  # windows in the local beat's median filter, so one window locked to an off-beat doesn't bend it
SMOOTH_CELLS = 2  # cells either side of the comb's triangular smoothing, so a tooth tolerates a block's jitter
DRIFT_CLEAR = 0.05  # s: the integrated grid's largest distance from a straight line past which the tempo clearly
#                     changes (a flash this far off the beat reads late); under it the tempo is held constant
DRIFT_GAIN = 0.03  # share: the drifting knots replace the constant ones only when their comb on the rms onsets is
#                    this much stronger, so a noisy local period never bends a steady track (on a steady track the
#                    drifting comb scores no better than the constant one)
PHASE_STEP = 0.001  # s: the beat phase's candidate spacing
PHASE_TOL = 0.125  # beats: a window whose local beat lies within this of a knot agrees with the knots
CHANGE_BEATS = (2, 4)  # beats either side of a beat in the bar phase's bass energy change: half a bar catches a
#                        bass line's step, a bar a section's
NOVELTY_BARS = 2  # bars either side of a bar line in the section novelty
MIN_SECTION_BARS = 2  # bars: a shorter step is a fill, not a section
HIGH_MARGIN_STEPS = 2  # picker steps under the loudest section that still read as high (a drop)
BREAK_MARGIN_STEPS = 3  # picker steps under the loudest section from which a section reads as a breakdown
DROP_MIN_ENERGY = 0.5  # the rms curve's energy: a quiet track's loudest section is no drop
MIN_COVERAGE = 0.5  # share: a section, curve or band with less known is unknown or missing
HOP = 0.25  # s: the curves' hop
ENERGY_SPAN_DB = 24  # dB from energy 0 to 1: a drop sits about 12 dB over its breakdown in the logged tracks, so the
#                      two read about half the scale apart
# dBFS at energy 1 per curve, fixed for every track: rms and bass are full-scale levels, near the loudest drops' peak
# level; mid and high are fractions of the spectrum that sit lower in a dance mix (about 8 and 14 dB under the bass in
# the logged tracks' loud sections), so each band has its own ceiling, the same for every track
CEIL_DB = {"rms": -6.0, "bass": -6.0, "mid": -14.0, "high": -20.0}
UNITS = "energy"  # the curves' units: the energy scale above
PULSE_HIGH, PULSE_LOW = 0.9, 0.1  # the quantiles of a beat's drive levels whose spread is its pulse (robust to one
#                                   stray block)
PULSE_FLOOR = 0.5  # the share of the drive band's energy a beatless stretch keeps: a held bass reads half as driven
#                    as the same level on a kick
MATCH_WINDOW = 4.0  # s: a cue map entry further than this from every derived boundary of its kind is unmatched
TRACK_REVISION_BITS = 0xFFFFFFFF  # a revision is the CRC-32 of the track's emitted analysis


def read(path: str) -> str:
    with open(path, encoding="utf-8") as f:
        return f.read()


def block(text: str, opener: str) -> str:
    """the text from opener to the next line that closes a table at the start of a line"""
    at = text.index(opener)
    return text[at:text.index("\n}", at)]


def printed_keys(printer: tuple) -> list:
    """the keys a Luau key printer (venuekeys.luau, hallkeys.luau) prints from Kit evaluated as the place evaluates it"""
    run = subprocess.run([sys.executable, "-I", BUNDLE_PATH, *printer], cwd=REPO, capture_output=True, text=True)
    if run.returncode != 0:
        sys.exit("track_analysis.py: %s failed: %s" % (printer[0], (run.stderr or run.stdout).strip()))
    keys = [line[len(VENUE_KEY_PREFIX):] for line in run.stdout.splitlines() if line.startswith(VENUE_KEY_PREFIX)]
    if not keys:
        sys.exit("track_analysis.py: %s listed no keys" % printer[0])
    return keys


def venue_keys() -> list:
    """every show venue's track keys in VenueLists' order, from Kit evaluated by venuekeys.luau"""
    return printed_keys(VENUE_KEYS)


def hall_keys() -> list:
    """the hall's Dj zone track keys (its playlist, then its party list), from Kit evaluated by hallkeys.luau"""
    return printed_keys(HALL_KEYS)


def kit_values() -> dict:
    kit = read(KIT_PATH)
    lo, hi = map(float, re.search(r"\n\s*TempoRange = \{ ([\d.]+), ([\d.]+) \}", kit).groups())
    return {
        "tempoRange": (lo, hi),
        "phraseBeats": int(re.search(r"\n\s*PhraseBeats = (\d+)", kit).group(1)),
        "barBeats": int(re.search(r"\n\s*BarBeats = (\d+)", kit).group(1)),
        "quiet": float(re.search(r"\n\s*CLUB_QUIET\s*=\s*([\d.]+)", kit).group(1)),
        "keys": venue_keys(),
        "tempo": {k: float(v) for k, v in re.findall(r"\n\t(\w+) = ([\d.]+),", block(kit, "Kit.ClubLife.Tempo = {"))},
        "cues": dict(re.findall(r'\n\t(\w+) = "([^"]*)"', block(kit, "Kit.ClubLife.Cues = {"))),
    }


def names(table: str) -> dict:
    """value -> PascalCase field of one of ShowNames' constant tables (its `local TABLE: ... = { ... }` block)"""
    text = read(NAMES_PATH)
    at = text.index("local " + table + ":")
    body = text[at:text.index("ShowNames.", at)]
    return {v: k for k, v in re.findall(r'(\w+) = "(\w+)"', body)}


def codec_values() -> dict:
    text = read(CODEC_PATH)
    return {
        "alphabet": re.search(r'\nlocal ALPHABET = "([^"]+)"', text).group(1),
        "levelDigits": int(re.search(r"\nlocal LEVEL_DIGITS = (\d+)", text).group(1)),
        "timeDigits": int(re.search(r"\nlocal TIME_DIGITS = (\d+)", text).group(1)),
        "timeUnit": float(re.search(r"\nlocal TIME_UNIT = ([\de.-]+)", text).group(1)),
    }


STEP_DB = DB * math.log10(float(re.search(r"\nSTEP = ([\d.]+)", read(PICK_PATH)).group(1)))
HIGH_MARGIN_DB = HIGH_MARGIN_STEPS * STEP_DB
BREAK_MARGIN_DB = BREAK_MARGIN_STEPS * STEP_DB

# ---------------------------------------------------------------- the log


def load_log(path: str) -> tuple:
    """the rows as (t, {column: level or None}), deduplicated by text and sorted by t; and how many lines were skipped
    (headers, torn lines, repeats)"""
    seen = set()
    rows = []
    skipped = 0
    with open(path, encoding="utf-8") as f:
        for line in f:
            text = line.strip()
            fields = text.split(",")
            if len(fields) != len(COLUMNS) or text in seen:
                skipped += 1
                continue
            try:
                values = [None if x == "" else float(x) for x in fields]
            except ValueError:
                skipped += 1
                continue
            if values[0] is None or values[1] is None:
                skipped += 1
                continue
            seen.add(text)
            rows.append((values[0], dict(zip(COLUMNS[1:6], values[1:6]))))
    rows.sort(key=lambda r: r[0])
    return rows, skipped


def shifted(rows: list, column: str, lag: float) -> list:
    """(t, level) of one column's known rows, a band moved earlier by the band lag"""
    return [(t - lag, v[column]) for t, v in rows if v[column] is not None]


def coverage(points: list, duration: float, hop: float) -> float:
    n = max(1, math.ceil(duration / hop))
    return len({int(t / hop) for t, _ in points if 0 <= t < n * hop}) / n


# ---------------------------------------------------------------- envelopes and the FFT


def grid(points: list, duration: float) -> list:
    """the mean level per GRID cell, holes up to HOLE_MAX interpolated, None in a gap"""
    n = int(duration / GRID) + 1
    total, count = [0.0] * n, [0] * n
    for t, v in points:
        i = int(t / GRID)
        if 0 <= i < n:
            total[i] += v
            count[i] += 1
    out = [total[i] / count[i] if count[i] else None for i in range(n)]
    hole = int(HOLE_MAX / GRID)
    last = None
    i = 0
    while i < n:
        if out[i] is not None:
            last = i
            i += 1
            continue
        j = i
        while j < n and out[j] is None:
            j += 1
        if last is not None and j < n and j - i <= hole:
            for k in range(i, j):
                out[k] = out[last] + (out[j] - out[last]) * (k - last) / (j - last)
        i = j
    return out


def onset(levels: list, quiet: float) -> tuple:
    """the demeaned positive log-level difference per cell, and which cells are known"""
    logs = [None if v is None else math.log10(v + quiet) for v in levels]
    n = len(logs)
    valid = [i > 0 and logs[i] is not None and logs[i - 1] is not None for i in range(n)]
    raw = [max(0.0, logs[i] - logs[i - 1]) if valid[i] else 0.0 for i in range(n)]
    known = [raw[i] for i in range(n) if valid[i]]
    mean = sum(known) / len(known) if known else 0.0
    return [raw[i] - mean if valid[i] else 0.0 for i in range(n)], valid


def fft(values: list) -> list:
    """iterative radix-2 FFT, forward and unnormalised"""
    n = len(values)
    out = [complex(x) for x in values]
    j = 0
    for i in range(1, n):
        bit = n >> 1
        while j & bit:
            j ^= bit
            bit >>= 1
        j ^= bit
        if i < j:
            out[i], out[j] = out[j], out[i]
    length = 2
    while length <= n:
        half = length // 2
        twiddles = [cmath.exp(-2j * math.pi * k / length) for k in range(half)]
        for start in range(0, n, length):
            for k in range(half):
                even = out[start + k]
                odd = twiddles[k] * out[start + k + half]
                out[start + k] = even + odd
                out[start + k + half] = even - odd
        length *= 2
    return out


def autocorrelation(values: list) -> list:
    """the autocorrelation at every lag, normalised to 1 at lag 0"""
    n = len(values)
    size = 1
    while size < 2 * n:
        size *= 2
    power = [abs(z) ** 2 for z in fft(values + [0.0] * (size - n))]
    back = fft([complex(p) for p in power])  # the power spectrum is real and even, so its forward FFT is the inverse
    ac = [z.real for z in back[:n]]
    return [x / ac[0] for x in ac] if ac[0] > 0 else [0.0] * n


def at(values: list, x: float) -> float:
    i = int(x)
    if i + 1 >= len(values):
        return values[-1]
    return values[i] + (values[i + 1] - values[i]) * (x - i)


def smoothed(env: list, valid: list) -> list:
    """the positive envelope under a triangular window of SMOOTH_CELLS either side"""
    n = len(env)
    pos = [max(env[i], 0.0) if valid[i] else 0.0 for i in range(n)]
    weights = [SMOOTH_CELLS + 1 - abs(k) for k in range(-SMOOTH_CELLS, SMOOTH_CELLS + 1)]
    total = sum(weights)
    out = [0.0] * n
    for i in range(SMOOTH_CELLS, n - SMOOTH_CELLS):
        out[i] = sum(pos[i + k] * weights[k + SMOOTH_CELLS] for k in range(-SMOOTH_CELLS, SMOOTH_CELLS + 1)) / total
    return out


def band_lag(rms_env: list, bass_env: list) -> float:
    """the lag (s) at which the bass onset envelope best matches the rms's"""
    n = min(len(rms_env), len(bass_env))
    best, lag = None, 0
    for k in range(int(LAG_MAX / GRID) + 1):
        score = sum(rms_env[i] * bass_env[i + k] for i in range(n - k))
        if best is None or score > best:
            best, lag = score, k
    return lag * GRID


# ---------------------------------------------------------------- beats


def tempo(env: list, duration: float, kit: dict) -> tuple:
    """the beat (s) by the autocorrelation comb, and its score's standing over the candidates (z)"""
    ac = autocorrelation(env)
    lo, hi = kit["tempoRange"]
    scores = []
    period = SECONDS / hi
    while period < SECONDS / lo:
        k = max(1, min(kit["phraseBeats"], int(duration / 2 / period)))
        scores.append((sum(at(ac, m * period / GRID) for m in range(1, k + 1)) / k, period))
        period += TEMPO_STEP
    best = max(scores)
    mean = sum(s for s, _ in scores) / len(scores)
    spread = math.sqrt(sum((s - mean) ** 2 for s, _ in scores) / len(scores))
    return best[1], (best[0] - mean) / spread if spread > 0 else 0.0


def comb(sm: list, valid: list, period: float, start: float, end: float, phase: float) -> tuple:
    total, teeth = 0.0, 0
    t = phase
    while t < end:
        i = int(t / GRID + 0.5)
        if t >= start and i < len(sm) and valid[i]:
            total += sm[i]
            teeth += 1
        t += period
    return total, teeth


def local_beats(sm: list, valid: list, period: float, kit: dict) -> list:
    """per phrase-long window: (centre, local period, phase, steady) by the best comb within TEMPO_SWING"""
    beats = kit["phraseBeats"]
    span = beats * period
    duration = len(sm) * GRID
    swing = int(round(TEMPO_SWING / LOCAL_STEP))
    out = []
    start = 0.0
    while start + span <= duration:
        best, scores = None, []
        for j in range(-swing, swing + 1):
            q = period * (1 + j * LOCAL_STEP)
            for b in range(int(round(q / GRID))):
                total, teeth = comb(sm, valid, q, start, start + span, start + b * GRID)
                if teeth < beats // 2:
                    continue
                scores.append(total / teeth)
                if best is None or total / teeth > best[0]:
                    best = (total / teeth, q, start + b * GRID)
        if best is not None:
            mean = sum(scores) / len(scores)
            out.append((start + span / 2, best[1], best[2], best[0] >= LOCAL_CONTRAST * mean))
        start += span / 2
    return out


def median(values: list) -> float:
    s = sorted(values)
    return s[len(s) // 2]


def period_at(curve: list, t: float) -> float:
    """the local period at t, linear between the windows' centres and held at the ends"""
    if t <= curve[0][0]:
        return curve[0][1]
    for (a, p), (b, q) in zip(curve, curve[1:]):
        if t <= b:
            return p + (q - p) * (t - a) / (b - a)
    return curve[-1][1]


def grid_shapes(windows: list, period: float, duration: float) -> tuple:
    """beat offsets from the first knot: the constant beat's, and the integrated local period's when it drifts past
    DRIFT_CLEAR from a straight line (else None)"""
    steady = [(c, p) for c, p, _, ok in windows if ok]
    count = int(duration / period) + 2
    constant = [i * period for i in range(count)]
    if len(steady) < LOCAL_MEDIAN:
        return constant, None
    filtered = []
    for i in range(len(steady)):
        lo, hi = max(0, i - LOCAL_MEDIAN // 2), min(len(steady), i + LOCAL_MEDIAN // 2 + 1)
        filtered.append((steady[i][0], median([p for _, p in steady[lo:hi]])))
    warped = [0.0]
    while warped[-1] <= duration:
        warped.append(warped[-1] + period_at(filtered, warped[-1]))
    n = len(warped)
    mx = (n - 1) / 2
    my = sum(warped) / n
    slope = sum((i - mx) * (y - my) for i, y in enumerate(warped)) / sum((i - mx) ** 2 for i in range(n))
    residual = max(abs(y - (my + slope * (i - mx))) for i, y in enumerate(warped))
    if residual <= DRIFT_CLEAR:
        return constant, None
    return constant, warped


def beat_knots(sm: list, valid: list, shape: list, period: float, duration: float) -> list:
    """the knots: the shape shifted by the phase whose comb on the rms onsets is strongest, inside the track"""
    best = None
    steps = int(period / PHASE_STEP)
    for k in range(steps):
        phase = k * PHASE_STEP
        total = 0.0
        for g in shape:
            i = int((g + phase) / GRID + 0.5)
            if i < len(sm) and valid[i]:
                total += sm[i]
        if best is None or total > best[0]:
            best = (total, phase)
    knots = [g + best[1] for g in shape if g + best[1] <= duration]
    return knots, best[0] / max(1, len(knots))


def knot_index(knots: list, t: float) -> float:
    """the fractional beat index of time t (held at the ends)"""
    if t <= knots[0]:
        return 0.0
    for i in range(len(knots) - 1):
        if t < knots[i + 1]:
            return i + (t - knots[i]) / (knots[i + 1] - knots[i])
    return float(len(knots) - 1)


def beat_agreement(windows: list, knots: list) -> float:
    """the share of windows whose local beat sits within PHASE_TOL beats of a knot (a window without a steady kick
    counts as not agreeing)"""
    if not windows:
        return 0.0
    agree = 0
    for _, _, phase, ok in windows:
        x = knot_index(knots, phase)
        if ok and abs(x - round(x)) <= PHASE_TOL:
            agree += 1
    return agree / len(windows)


# ---------------------------------------------------------------- per-beat levels, bars and sections


def mean_db(points: list, a: float, b: float, quiet: float):
    """the mean level of the points in [a, b) in dBFS, None when there are none"""
    vs = [v for t, v in points if a <= t < b]
    if not vs:
        return None
    return DB * math.log10(max(sum(vs) / len(vs), quiet))


def spans(points: list, edges: list, quiet: float) -> list:
    """the mean dB of each span [edges[i], edges[i + 1]), by one pass over the sorted points"""
    out = []
    j = 0
    for a, b in zip(edges, edges[1:]):
        while j < len(points) and points[j][0] < a:
            j += 1
        k = j
        total, n = 0.0, 0
        while k < len(points) and points[k][0] < b:
            total += points[k][1]
            n += 1
            k += 1
        out.append(DB * math.log10(max(total / n, quiet)) if n else None)
    return out


def mean_known(values: list):
    known = [v for v in values if v is not None]
    return sum(known) / len(known) if known else None


def bar_phase(knots: list, bass: list, kit: dict, quiet: float) -> tuple:
    """the bar phase (0 to BarBeats - 1) with the largest bass energy change, and its margin over the mean: per scale
    of CHANGE_BEATS, each beat's change (the mean bass dB of the beats after it against the beats before) summed per
    residue and made a share of that scale's total, the shares summed over the scales"""
    per_beat = spans(bass, knots, quiet)
    bars = kit["barBeats"]
    scores = [0.0] * bars
    for scale in CHANGE_BEATS:
        sums = [0.0] * bars
        for n in range(scale, len(per_beat) - scale):
            after = mean_known(per_beat[n:n + scale])
            before = mean_known(per_beat[n - scale:n])
            if after is not None and before is not None:
                sums[n % bars] += abs(after - before)
        total = sum(sums)
        for r in range(bars):
            scores[r] += sums[r] / total if total > 0 else 0.0
    best = max(range(bars), key=lambda r: scores[r])
    mean = sum(scores) / bars
    return best, (scores[best] - mean) / scores[best] if scores[best] > 0 else 0.0


def boundaries(bar_db: list) -> list:
    """(bar index, step dB) of each section boundary, the strongest first, no two closer than MIN_SECTION_BARS"""
    candidates = []
    for k in range(1, len(bar_db)):
        after = mean_known(bar_db[k:k + NOVELTY_BARS])
        before = mean_known(bar_db[max(0, k - NOVELTY_BARS):k])
        if after is not None and before is not None and abs(after - before) >= STEP_DB:
            candidates.append((abs(after - before), k, after - before))
    chosen = []
    for _, k, step in sorted(candidates, reverse=True):
        if all(abs(k - j) >= MIN_SECTION_BARS for j, _ in chosen) and k >= MIN_SECTION_BARS - 1:
            chosen.append((k, step))
    return chosen


def energy_of(level_db, curve: str) -> float:
    span_floor = CEIL_DB[curve] - ENERGY_SPAN_DB
    return min(max((level_db - span_floor) / ENERGY_SPAN_DB, 0.0), 1.0)


def known_share(points: list, a: float, b: float) -> float:
    if b <= a:
        return 0.0
    cells = {int(t / HOP) for t, _ in points if a <= t < b}
    return min(1.0, len(cells) / max(1, math.ceil((b - a) / HOP)))


def label_sections(sections: list, labels: dict) -> None:
    """sets each section's label from its level against the loudest, in place"""
    known = [s for s in sections if s["db"] is not None]
    if not known:
        for s in sections:
            s["label"] = labels["unknown"]
        return
    loud = max(s["db"] for s in known)
    for i, s in enumerate(sections):
        if s["db"] is None or s["share"] < MIN_COVERAGE:
            s["kind"] = "unknown"
        elif s["db"] >= loud - HIGH_MARGIN_DB and s["loud"] >= DROP_MIN_ENERGY:
            s["kind"] = "high"
        elif s["db"] <= loud - BREAK_MARGIN_DB:
            s["kind"] = "low"
        else:
            s["kind"] = "mid"
    highs = [i for i, s in enumerate(sections) if s["kind"] == "high"]
    for i, s in enumerate(sections):
        prev = sections[i - 1] if i > 0 else None
        nxt = sections[i + 1] if i + 1 < len(sections) else None
        if s["kind"] == "unknown":
            s["label"] = labels["unknown"]
        elif s["kind"] == "high":
            entered = prev is not None and prev["db"] is not None and s["db"] - prev["db"] >= STEP_DB
            s["label"] = labels["drop"] if entered else labels["main"]
        elif s["kind"] == "low":
            if not highs or i < highs[0]:
                s["label"] = labels["intro"]
            elif i > highs[-1]:
                s["label"] = labels["outro"]
            else:
                s["label"] = labels["breakdown"]
            rises = s["rise"] is not None and s["rise"] >= STEP_DB
            if rises and nxt is not None and nxt["kind"] == "high" and highs and i < highs[-1]:
                s["label"] = labels["build"]
        else:
            s["label"] = labels["main"]
        s["labelMargin"] = 1.0
        if s["kind"] in ("high", "low", "mid"):
            edges = [loud - HIGH_MARGIN_DB, loud - BREAK_MARGIN_DB]
            s["labelMargin"] = min(1.0, min(abs(s["db"] - e) for e in edges) / STEP_DB)


def sections_of(knots: list, rms: list, loud_bins: list, energy_bins: list, downbeat: int, kit: dict, quiet: float,
                labels: dict):
    """the sections over beats [0, last knot) and the beat of the strongest boundary"""
    last = len(knots) - 1
    bar = kit["barBeats"]
    edges = [0] + [b for b in range(downbeat, last, bar) if b > 0] + [last]
    bar_db = spans(rms, [knots[b] for b in edges], quiet)
    found = boundaries(bar_db)
    cut = sorted(k for k, _ in found)
    step_at = {k: step for k, step in found}
    beat_edges = [0] + [edges[k] for k in cut] + [last]
    sections = []
    for i, (a, b) in enumerate(zip(beat_edges, beat_edges[1:])):
        ta, tb = knots[a], knots[b]
        bins = [e for t, e in energy_bins if ta <= t < tb and e is not None]
        louds = [e for t, e in loud_bins if ta <= t < tb and e is not None]
        level = mean_db(rms, ta, tb, quiet)
        first_bars = [edges.index(a), edges.index(b)]
        inner = bar_db[first_bars[0]:first_bars[1]]
        rise = None
        if len(inner) >= MIN_SECTION_BARS and inner[0] is not None and inner[-1] is not None:
            rise = inner[-1] - inner[0]
        left = abs(step_at[cut[i - 1]]) if i > 0 else 2 * STEP_DB
        right = abs(step_at[cut[i]]) if i < len(cut) else 2 * STEP_DB
        sections.append({
            "start": a, "end": b, "db": level, "rise": rise,
            "energy": sum(bins) / len(bins) if bins else None,
            "loud": sum(louds) / len(louds) if louds else 0.0,
            "share": known_share(rms, ta, tb),
            "clarity": min(1.0, min(left, right) / (2 * STEP_DB)),
        })
    label_sections(sections, labels)
    for s in sections:
        s["confidence"] = round(s["share"] * min(s["clarity"], s["labelMargin"]), 3)
        if s["share"] < MIN_COVERAGE:
            s["energy"] = None
    strongest = edges[max(found, key=lambda f: abs(f[1]))[0]] if found else downbeat
    return sections, strongest


# ---------------------------------------------------------------- curves


def binned(points: list, duration: float, name: str, quiet: float) -> list:
    """one measured curve's energy per HOP bin, None where the bin has no rows"""
    n = math.ceil(duration / HOP)
    total, count = [0.0] * n, [0] * n
    for t, v in points:
        i = int(t / HOP)
        if 0 <= i < n:
            total[i] += v
            count[i] += 1
    return [energy_of(DB * math.log10(max(total[i] / count[i], quiet)), name) if count[i] else None
            for i in range(n)]


def pulse_depth(levels: list, period: float, bins: int, quiet: float) -> list:
    """per HOP bin, the drive band's modulation depth over one beat centred on it: (p90 - p10) / p90 of its GRID
    levels, in [0, 1] (a kick on every beat swings it near 1, a held bass note barely moves it); None with under half
    the beat known"""
    half = int(period / GRID / 2)
    out = []
    for i in range(bins):
        centre = int((i + 0.5) * HOP / GRID)
        window = sorted(v for v in levels[max(0, centre - half):centre + half] if v is not None)
        if len(window) < half:
            out.append(None)
            continue
        hi = window[int(len(window) * PULSE_HIGH)]
        lo = window[int(len(window) * PULSE_LOW)]
        out.append((hi - lo) / hi if hi > quiet else 0.0)
    return out


def drive_energy(drive: list, depth: list) -> list:
    """the musical energy per bin: the drive band's energy, scaled from PULSE_FLOOR of it with no beat to all of it
    with a full pulse; None where either is unknown"""
    return [None if e is None or d is None else e * (PULSE_FLOOR + (1 - PULSE_FLOOR) * d)
            for e, d in zip(drive, depth)]


def filled(values: list):
    """(values, gaps) of a binned curve, each gap's bins interpolated between the known bins either side (held at the
    ends) as a placeholder; None when under MIN_COVERAGE is known"""
    values = list(values)
    n = len(values)
    known = [i for i in range(n) if values[i] is not None]
    if len(known) < MIN_COVERAGE * n:
        return None
    gaps = []
    i = 0
    while i < n:
        if values[i] is not None:
            i += 1
            continue
        j = i
        while j < n and values[j] is None:
            j += 1
        gaps.append((i * HOP, j * HOP))
        lo = values[i - 1] if i > 0 else values[j]
        hi = values[j] if j < n else lo
        for k in range(i, j):
            values[k] = lo + (hi - lo) * (k - i + 1) / (j - i + 1)
        i = j
    return values, gaps


# ---------------------------------------------------------------- one track


def analyse(key: str, rows: list, kit: dict, labels: dict, reasons: dict, curve_names: list, energy_name: str) -> dict:
    quiet = kit["quiet"]
    duration = rows[-1][0]
    rms = shifted(rows, "rms", 0.0)
    rms_env, rms_valid = onset(grid(rms, duration), quiet)
    bass_raw = shifted(rows, "bass", 0.0)
    has_bass = coverage(bass_raw, duration, HOP) >= MIN_COVERAGE
    lag = band_lag(rms_env, onset(grid(bass_raw, duration), quiet)[0]) if has_bass else 0.0
    bands = {name: shifted(rows, name, lag) for name in curve_names if name not in ("rms", energy_name)}
    bands["rms"] = rms
    if has_bass:
        env, valid = onset(grid(bands["bass"], duration), quiet)
    else:
        env, valid = rms_env, rms_valid
    period, z = tempo(env, duration, kit)
    windows = local_beats(smoothed(env, valid), valid, period, kit)
    constant, warped = grid_shapes(windows, period, duration)
    rms_sm = smoothed(rms_env, rms_valid)
    knots, score = beat_knots(rms_sm, rms_valid, constant, period, duration)
    drift_gain = None
    if warped is not None:
        warped_knots, warped_score = beat_knots(rms_sm, rms_valid, warped, period, duration)
        drift_gain = warped_score / score - 1 if score > 0 else 0.0
        if drift_gain >= DRIFT_GAIN:
            knots = warped_knots
    drifts = drift_gain is not None and drift_gain >= DRIFT_GAIN
    downbeat, bar_margin = bar_phase(knots, bands["bass"] if has_bass else rms, kit, quiet)
    measured = {name: binned(bands[name], duration, name, quiet) for name in curve_names if name != energy_name}
    drive_name = "bass" if has_bass else "rms"
    depth = pulse_depth(grid(bands[drive_name], duration), period, len(measured[drive_name]), quiet)
    binned_curves = dict(measured)
    binned_curves[energy_name] = drive_energy(measured[drive_name], depth)
    loud_bins = [(i * HOP, v) for i, v in enumerate(measured["rms"])]
    energy_bins = [(i * HOP, v) for i, v in enumerate(binned_curves[energy_name])]
    sections, strongest = sections_of(knots, rms, loud_bins, energy_bins, downbeat, kit, quiet, labels)
    phrase = strongest % kit["phraseBeats"]
    curves, missing = {}, {}
    for name in curve_names:
        c = filled(binned_curves[name])
        if c is None:
            missing[name] = reasons["unknown"]
        else:
            curves[name] = c
    agreement = beat_agreement(windows, knots)
    return {
        "key": key, "duration": duration, "knots": knots, "period": period, "z": z, "drifts": drifts, "driftGain": drift_gain, "lag": lag,
        "tempoSource": "bass" if has_bass else "rms", "downbeat": downbeat, "barMargin": bar_margin,
        "phrase": phrase, "sections": sections, "curves": curves, "missing": missing,
        "confidence": round(agreement * coverage(rms, duration, HOP), 3), "agreement": agreement,
        "rmsShare": coverage(rms, duration, HOP),
    }


# ---------------------------------------------------------------- the Luau file


def digits(value: int, width: int, alphabet: str) -> str:
    base = len(alphabet)
    if not 0 <= value < base ** width:
        raise ValueError("value %d doesn't fit %d digits" % (value, width))
    out = []
    for _ in range(width):
        out.append(alphabet[value % base])
        value //= base
    return "".join(reversed(out))


def encode_levels(values: list, codec: dict) -> str:
    top = len(codec["alphabet"]) ** codec["levelDigits"] - 1
    return "".join(digits(int(round(v * top)), codec["levelDigits"], codec["alphabet"]) for v in values)


def encode_times(times: list, codec: dict) -> tuple:
    unit = codec["timeUnit"]
    first = round(times[0] / unit)
    units = [round(t / unit) - first for t in times]
    deltas = [b - a for a, b in zip(units, units[1:])]
    if min(deltas) < 1:
        raise ValueError("knots don't strictly increase at the codec's unit")
    return round(first * unit, 5), "".join(digits(d, codec["timeDigits"], codec["alphabet"]) for d in deltas)


def number(x: float) -> str:
    if isinstance(x, int):
        return str(x)
    if not math.isfinite(x):
        raise ValueError("non-finite number")
    text = repr(round(x, 3))
    return text[:-2] if text.endswith(".0") else text


def width(depth: int, text: str) -> int:
    return depth * TAB_WIDTH + len(text)


def call(depth: int, prefix: str, fn: str, args: list, suffix: str) -> list:
    """`prefix fn(args) suffix` on one line when it fits the column width, else one argument a line"""
    pad = "\t" * depth
    one = prefix + fn + "(" + ", ".join(args) + ")" + suffix
    if width(depth, one) <= COLUMN_WIDTH:
        return [pad + one]
    return [pad + prefix + fn + "("] + ["\t" * (depth + 1) + a + "," for a in args[:-1]] + \
        ["\t" * (depth + 1) + args[-1], pad + ")" + suffix]


def items(depth: int, prefix: str, values: list, suffix: str) -> list:
    """`prefix { values } suffix` on one line when it fits, else one value a line"""
    pad = "\t" * depth
    one = prefix + ("{ " + ", ".join(values) + " }" if values else "{}") + suffix
    if width(depth, one) <= COLUMN_WIDTH:
        return [pad + one]
    return [pad + prefix + "{"] + ["\t" * (depth + 1) + v + "," for v in values] + [pad + "}" + suffix]


def track_lines(a: dict, codec: dict, kit: dict, label_field: dict, reason_field: dict) -> list:
    last = len(a["knots"]) - 1
    first, encoded = encode_times(a["knots"], codec)
    body = ['\tkey = "%s",' % a["key"], "\trevision = REVISION,", "\tduration = %s," % number(a["duration"])]
    body += call(1, "beats = ", "TrackCodec.decodeTimes", [number(first), '"%s"' % encoded], ",")
    body += ["\tfirstBeat = 0,"]
    body += ["\tdownbeats = TrackCodec.steps(%d, %d, %d)," % (a["downbeat"], kit["barBeats"], last)]
    body += ["\tphrases = TrackCodec.steps(%d, %d, %d)," % (a["phrase"], kit["phraseBeats"], last)]
    body += ["\tsections = {"]
    for s in a["sections"]:
        args = [str(s["start"]), str(s["end"]), "Label." + label_field[s["label"]],
                "nil" if s["energy"] is None else number(s["energy"]), number(s["confidence"])]
        if s["energy"] is None:
            args.append("Reason." + reason_field["unknown"])
        body += call(2, "", "section", args, ",")
    body += ["\t},", "\tcurves = {"]
    for name, (values, gaps) in a["curves"].items():
        spans_text = ["span(%s, %s)" % (number(x), number(y)) for x, y in gaps]
        gap_lines = items(3, "", spans_text, "")
        if len(gap_lines) == 1:
            body += call(2, name + " = ", "curve", ['"%s"' % encode_levels(values, codec), gap_lines[0].strip()], ",")
        else:
            body += ["\t\t%s = curve(" % name, '\t\t\t"%s",' % encode_levels(values, codec)] + gap_lines + ["\t\t),"]
    body += ["\t},"]
    missing = ["%s = Reason.%s" % (name, reason_field[r]) for name, r in a["missing"].items()]
    body += items(1, "missing = ", missing, ",")
    body += ["\tconfidence = %s," % number(a["confidence"])]
    return body


HEADER = """--!strict
-- Generated by {generator}; never hand-edited.
-- Written from the band logs in {source} by:
--     python3 -I {command}
-- Each venue track's analysis (brief 41 item 9), keyed by its Kit.Sound.Assets key: a ShowTypes.TrackAnalysis
-- derived offline from the track's band log (the levels AudioAnalyzer reads while it plays). The generator's header
-- gives the method. Read it as data: frozen, with every curve and beat list decoded once here by TrackCodec.
--   beats: the knots' song times; firstBeat 0 at the first knot. downbeats every bar and phrases every phrase, as
--     beat numbers up to the last knot. sections cover beats [0, last knot) without overlap. A track whose sections
--     have no drop has its loudest section (by section energy) read as the drop: add applies Show/DropFallback.
--   curve values: absolute, the same scale for every track, so silence is 0 and a quiet track never reads loud:
--     clip((level in dBFS - ceiling + span) / span, 0, 1), with one fixed ceiling per curve and one span. rms, bass,
--     mid and high are the measured levels on that scale. energy is the musical energy, the drive of the beat: the
--     bass's value times (floor + (1 - floor) * pulse), pulse being the bass's modulation depth over one beat, so a
--     kick keeps all of it, a held note a fixed share and silence 0. A section's energy is the mean of the energy
--     curve over its known bins.
--   curves: one value per hop seconds from start. A curve's gaps are spans the log has no data for; there the value
--     is unknown, and the number held is only a placeholder interpolated between the known values either side, so a
--     reader must check gaps before using a value. An absent curve has its reason in missing.
--   revision: the CRC-32 of the track's analysis text, so each regeneration that changes a track changes it.
-- ModuleScript at ReplicatedStorage.DalbitClub.{place}{module}. Mirror of studio/club/client/{place_path}{module}.luau.
local DropFallback = require("{requires}DropFallback")
local ShowNames = require("{requires}ShowNames")
local ShowTypes = require("{requires}ShowTypes")
local TrackCodec = require("{requires}TrackCodec")

type TrackAnalysis = ShowTypes.TrackAnalysis
type Section = ShowTypes.Section
type SectionLabel = ShowTypes.SectionLabel
type Curve = ShowTypes.Curve
type TimeSpan = ShowTypes.TimeSpan
type Reason = ShowTypes.Reason

local Label = ShowNames.SectionLabel
{reason_local}
-- the curves' hop (seconds) and units
local HOP = {hop}
local UNITS = "{units}"

local function span(startTime: number, endTime: number): TimeSpan
	return table.freeze({{ startTime = startTime, endTime = endTime }})
end

local function curve(encoded: string, gaps: {{ TimeSpan }}): Curve
	return table.freeze({{
		hop = HOP,
		start = 0,
		values = table.freeze(TrackCodec.decodeLevels(encoded)),
		units = UNITS,
		gaps = table.freeze(gaps),
	}})
end

local function section(
	startBeat: number,
	endBeat: number,
	label: SectionLabel,
	energy: number?,
	confidence: number,
	reason: Reason?
): Section
	return table.freeze({{
		startBeat = startBeat,
		endBeat = endBeat,
		label = label,
		energy = energy,
		confidence = confidence,
		reason = reason,
	}})
end

local TrackData: {{ [string]: TrackAnalysis }} = {{}}

local function add(analysis: TrackAnalysis)
	analysis.sections = DropFallback.apply(analysis.sections)
	table.freeze(analysis.beats)
	table.freeze(analysis.downbeats)
	table.freeze(analysis.phrases)
	table.freeze(analysis.sections)
	table.freeze(analysis.curves)
	table.freeze(analysis.missing)
	TrackData[analysis.key] = table.freeze(analysis)
end
"""


def write_luau(analyses: list, codec: dict, kit: dict, label_field: dict, reason_field: dict, source: str,
               out_path: str = OUT_PATH, command: str = "") -> int:
    bodies = []
    for a in analyses:
        body = track_lines(a, codec, kit, label_field, reason_field)
        revision = zlib.crc32("\n".join(body).encode("utf-8")) & TRACK_REVISION_BITS
        bodies.append([line.replace("REVISION", str(revision)) for line in body])
    # the Reason alias only when a track names a reason, so the file has no unused local
    uses_reason = any("Reason." in line for body in bodies for line in body)
    command = command or GENERATOR + " " + source
    # a file inside Show/ requires its neighbours directly; one beside Show/ goes through that folder
    in_show = os.path.dirname(os.path.abspath(out_path)) == os.path.dirname(OUT_PATH)
    parts = [HEADER.format(generator=GENERATOR, source=source, command=command,
                           place="Show." if in_show else "", place_path="Show/" if in_show else "",
                           requires="./" if in_show else "./Show/",
                           module=os.path.splitext(os.path.basename(out_path))[0], hop=number(HOP), units=UNITS,
                           reason_local="local Reason = ShowNames.Reason\n" if uses_reason else "")]
    for body in bodies:
        parts.append("\nadd({\n" + "\n".join(body) + "\n})\n")
    parts.append("\nreturn table.freeze(TrackData)\n")
    text = "".join(parts)
    with open(out_path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    return len(text.encode("utf-8"))


# ---------------------------------------------------------------- the comparison report


def derived_events(a: dict, labels: dict) -> tuple:
    """the times of the derived drops (a drop section's start) and breaks (the start of the section after one)"""
    drops, breaks = [], []
    secs = a["sections"]
    for i, s in enumerate(secs):
        if s["label"] == labels["drop"]:
            drops.append(a["knots"][s["start"]])
            if i + 1 < len(secs) and secs[i + 1]["label"] != labels["drop"]:
                breaks.append(a["knots"][secs[i + 1]["start"]])
    return drops, breaks


def fold_label(ratio: float) -> str:
    folds = {"half": 0.5, "same": 1.0, "double": 2.0}
    return min(folds, key=lambda k: abs(math.log(ratio / folds[k])))


def report(a: dict, kit: dict, labels: dict) -> None:
    key = a["key"]
    knots = a["knots"]
    bpm = SECONDS * (len(knots) - 1) / (knots[-1] - knots[0])
    kit_bpm = kit["tempo"].get(key)
    print("== %s" % key)
    print("  tempo: derived %.2f BPM (mean over the knots; autocorrelation %.2f, %s onsets, z %.1f)%s" % (
        bpm, SECONDS / a["period"], a["tempoSource"], a["z"], (", drifting knots" if a["drifts"] else ", constant") + (
        "" if a["driftGain"] is None else " (drifting comb %+.1f%%)" % (100 * a["driftGain"]))))
    if kit_bpm is not None:
        ratio = (SECONDS / a["period"]) / kit_bpm
        print("  Kit.ClubLife.Tempo %.2f: difference %+.2f BPM, fold %s" % (kit_bpm, SECONDS / a["period"] - kit_bpm,
                                                                         fold_label(ratio)))
    print("  band lag %.2f s, bar phase %d (margin %.2f), phrase offset %d, beat agreement %.2f, rms known %.2f,"
          " confidence %.2f" % (a["lag"], a["downbeat"], a["barMargin"], a["phrase"], a["agreement"], a["rmsShare"],
                                a["confidence"]))
    print("  sections: " + ", ".join("%.2f %s %s" % (knots[s["start"]], s["label"],
                                                     "-" if s["energy"] is None else "%.2f" % s["energy"])
                                     for s in a["sections"]))
    drops, breaks = derived_events(a, labels)
    entries = [e.split() for e in kit["cues"].get(key, "").split(",") if e.strip()]
    for kind, derived in (("drop", drops), ("break", breaks)):
        cue_times = [float(e[0]) for e in entries if e[1] == kind]
        rows = []
        for t in cue_times:
            near = min(derived, key=lambda d: abs(d - t)) if derived else None
            if near is None or abs(near - t) > MATCH_WINDOW:
                rows.append("%.2f unmatched" % t)
            else:
                rows.append("%.2f %+.2f" % (t, near - t))
        extra = [d for d in derived if all(abs(d - t) > MATCH_WINDOW for t in cue_times)]
        print("  cue %ss (time, derived - cue s): %s" % (kind, ", ".join(rows) or "none"))
        print("    derived %ss with no cue within %.0f s: %s" % (kind, MATCH_WINDOW,
                                                               ", ".join("%.2f" % d for d in extra) or "none"))


def curve_field_value(curve_names: list, field: str) -> str:
    """the ShowNames.Curve value of a field (Energy): the curve this generator derives rather than measures"""
    by_field = {v: k for k, v in names("CURVE").items()}
    value = by_field[field]
    assert value in curve_names
    return value


def source_name(folder: str) -> str:
    """the logs' folder as TrackData's header records it: repo-relative, or a warning that the run can't be
    reproduced from the repo"""
    if os.path.commonpath([folder, REPO]) == REPO:
        return os.path.relpath(folder, REPO)
    print("WARN the logs' folder is outside the repo, so TrackData's header can't name a reproducible source")
    return "a folder outside the repo (" + os.path.basename(folder) + ")"


def analyse_keys(keys: list, folder: str, kit: dict, label_field: dict, reason_field: dict, curve_field: dict,
                 output: str) -> list:
    """the analyses of the keys that have a log in the folder, reported; a key with no usable log is warned and left out"""
    curve_names = list(curve_field)
    labels = {v: v for v in label_field}
    reasons = {v: v for v in reason_field}
    analyses = []
    for key in keys:
        path = os.path.join(folder, key + ".csv")
        if not os.path.exists(path):
            print("WARN %s: no log %s, so %s has no analysis for it" % (key, path, output))
            continue
        rows, skipped = load_log(path)
        print("%s: %d rows, %d lines skipped (headers, torn lines, repeats)" % (key, len(rows), skipped))
        if len(rows) < 2:
            print("WARN %s: its log has no rows, so %s has no analysis for it" % (key, output))
            continue
        a = analyse(key, rows, kit, labels, reasons, curve_names, curve_field_value(curve_names, "Energy"))
        analyses.append(a)
        report(a, kit, labels)
    return analyses


def main() -> None:
    if len(sys.argv) not in (2, 3):
        sys.exit("usage: python3 -I " + GENERATOR + " <folder of band logs> [<folder of the hall's band logs>]")
    folder = os.path.abspath(sys.argv[1])
    kit = kit_values()
    codec = codec_values()
    label_field = names("SECTION_LABEL")
    reason_field = names("REASON")
    curve_field = names("CURVE")
    analyses = analyse_keys(kit["keys"], folder, kit, label_field, reason_field, curve_field, "TrackData")
    size = write_luau(analyses, codec, kit, label_field, reason_field, source_name(folder))
    print("wrote %s (%d bytes, %d tracks)" % (os.path.relpath(OUT_PATH, REPO), size, len(analyses)))
    if len(sys.argv) == 3:
        write_hall(os.path.abspath(sys.argv[2]), kit, codec, label_field, reason_field, curve_field)
    print("DONE")


def write_hall(folder: str, kit: dict, codec: dict, label_field: dict, reason_field: dict, curve_field: dict) -> None:
    """HallTrackData from the hall's logs: an entry for each hall track that has a log; with none, no file is written
    (a stale file is never left to pass for the logs' result)"""
    analyses = analyse_keys(hall_keys(), folder, kit, label_field, reason_field, curve_field, "HallTrackData")
    if not analyses:
        print("WARN no hall track has a log in %s, so HallTrackData.luau is not written" % folder)
        return
    size = write_luau(analyses, codec, kit, label_field, reason_field, HALL_SOURCE, HALL_OUT_PATH,
                      "%s %s <hall log folder>" % (GENERATOR, source_name(os.path.abspath(sys.argv[1]))))
    print("wrote %s (%d bytes, %d tracks)" % (os.path.relpath(HALL_OUT_PATH, REPO), size, len(analyses)))


if __name__ == "__main__":
    main()
