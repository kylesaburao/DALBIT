"""Measure each mapped ECLIPSE track's tempo from its loudness log's kick period, for Kit.ClubLife.Tempo.

Run from the repo root:
    python3 docs/detail-notes/eclipse-cues/tools/tempo.py [key ...]
For every cues.md section with a high-confidence string and a loudness log (<key>.csv beside cues.md), or only the keys
given. The loud sections: each drop of the high-confidence string (the track's cue map), to the next break or drop of
the section's "All" string (any confidence, so a low-confidence breakdown ends it), or the log's end. Each section's
beat is the method cues.md's "Placed bursts" gives for Acid Wasteland: the rms on a GRID-second grid (the mean of the
rows in a cell, an empty cell interpolated), less its mean; its autocorrelation summed at the first PhraseBeats
(Kit.ClubLife.B2B) multiples of a candidate beat, or as many as fit in half the section (so every lag keeps half the
section overlapping); the candidates every STEP seconds over the beats of Kit.ClubLife.B2B.TempoRange; the best sum is
the beat. The fold check: the rms folded on that beat, over the whole section and over each quarter of it; each
quarter's fold is laid on the whole's at its best circular shift, and the spread of the four shifts (seconds) is the
drift over the section (0 when the beat holds; half a beat when one quarter's loudest hit is the off-beat, a pattern
change rather than a drift). A section under MIN_BEATS beats at the range's fastest is skipped, except the main one.
The main section (marked *) is the top peak's: of the string's peak drops ("t drop peak"), the one with the highest
post-drop level (peaks.py's), or the highest drop when none is flagged. Its BPM, to two decimals, is the track's
Kit.ClubLife.Tempo entry.
"""
import os
import re
import sys

import numpy as np

from peaks import level
from pick import bins

HERE = os.path.dirname(os.path.abspath(__file__))
FOLDER = os.path.join(HERE, "..")
KIT = open(os.path.join(HERE, "../../../../studio/build/Kit.luau")).read()
LO, HI = map(float, re.search(r"\n\s*TempoRange = \{ ([\d.]+), ([\d.]+) \}", KIT).groups())
BEATS = int(re.search(r"\n\s*PhraseBeats = (\d+)", KIT).group(1))
GRID = 0.005        # s: the rms grid (under half the logger's audio block, about 10.7 ms)
STEP = 0.00005      # s: the candidate beats' spacing: 60 * STEP / beat^2 BPM, about 0.01 BPM at 120 and 0.02 at 150,
                    # so the two decimals are the nearest candidate's, at or under the sections' own spread
MIN_BEATS = 16      # the shortest section measured besides the main one, in beats at the range's fastest
FOLD_BINS = 40      # phase bins of a fold
SECONDS = 60        # seconds a minute, for BPM


def grid(path):
    """the rms on the GRID: (times, levels)"""
    data = np.genfromtxt(path, delimiter=",", names=True)
    t, v = data["t"], data["rms"]
    n = int(t[-1] / GRID) + 1
    idx = (t / GRID).astype(int)
    total = np.bincount(idx, v, n)
    count = np.bincount(idx, None, n)
    full = count > 0
    x = np.arange(n) * GRID
    return x, np.interp(x, x[full], total[full] / count[full])


def beat(x, v, a, b):
    """the section [a, b)'s beat (seconds) and its fold check's drift (seconds)"""
    s = v[(x >= a) & (x < b)]
    s = s - s.mean()
    n = len(s)
    f = np.fft.rfft(s, 2 * n)
    ac = np.fft.irfft(f * np.conj(f))[:n]
    ac /= ac[0]
    lags = np.arange(n) * GRID
    best = None
    for p in np.arange(SECONDS / HI, SECONDS / LO, STEP):
        k = min(BEATS, int((b - a) / 2 / p))
        score = np.interp(p * np.arange(1, k + 1), lags, ac).sum() / k
        if best is None or score > best[0]:
            best = (score, p)
    p = best[1]

    def fold(m):
        ph = np.floor((x[m] % p) / p * FOLD_BINS).astype(int)
        f = np.bincount(ph, v[m], FOLD_BINS) / np.maximum(1, np.bincount(ph, None, FOLD_BINS))
        return f - f.mean()

    whole = fold((x >= a) & (x < b))
    q = (b - a) / 4
    shifts = []
    for i in range(4):
        f = fold((x >= a + i * q) & (x < a + (i + 1) * q))
        # the circular shift (in bins, centred on 0) that best lays this quarter's fold on the whole section's
        s = int(np.argmax([np.dot(f, np.roll(whole, k)) for k in range(FOLD_BINS)]))
        shifts.append(((s + FOLD_BINS // 2) % FOLD_BINS - FOLD_BINS // 2) * p / FOLD_BINS)
    return p, max(shifts) - min(shifts)


def main():
    md = open(os.path.join(FOLDER, "cues.md")).read()
    only = set(sys.argv[1:])
    for key, high in re.findall(r"\n### (\w+)\n.*?High confidence only \(no builds\): `\"([^\"]*)\"`", md, re.S):
        path = os.path.join(FOLDER, key + ".csv")
        if (only and key not in only) or not os.path.exists(path):
            continue
        x, v = grid(path)
        r = bins(path)
        drops = {float(e.split()[0]): e.split()[2:] == ["peak"] for e in high.split(",") if e.split()[1] == "drop"}
        every = re.search(r"\n### %s\n.*?All: `\"([^\"]*)\"`" % key, md, re.S).group(1)
        bounds = sorted(float(e.split()[0]) for e in every.split(",") if e.split()[1] in ("break", "drop"))
        pool = [t for t, peak in drops.items() if peak] or list(drops)
        top = max(pool, key=lambda t: level(r, t))
        print(key)
        for t, peak in sorted(drops.items()):
            end = next((u for u in bounds if u > t), x[-1])
            if t != top and end - t < MIN_BEATS * SECONDS / HI:
                continue
            p, drift = beat(x, v, t, end)
            print("  %s %7.2f to %7.2f (%5.1f s)%s  beat %.4f s  %7.2f BPM  fold drift %.3f s" % (
                "*" if t == top else " ", t, end, end - t, " peak" if peak else "     ", p, SECONDS / p, drift))


if __name__ == "__main__":
    main()
