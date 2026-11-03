"""Pick a track's ECLIPSE cues from its loudness log, in cues.md's section format.

Run from the repo root:
    python3 docs/detail-notes/eclipse-cues/tools/pick.py docs/detail-notes/eclipse-cues/<key>.csv \
        [--title "Store name"] [--length <TimeLength>]
Input: a log written by log_tracks.client.luau, read by its header's column names: t (the player's TimePosition) and
rms are used, the rest (peak, wall, and in the band logs bass, mid and high) are not. The key is the CSV's file name.
--title and --length (the AudioPlayer's TimeLength, which the logger prints) fill the section's second line. Output
(stdout): the track's cues.md section: its heading, the "All" and "High confidence only (no builds)" strings and the
table. Paste it into cues.md, then check every row by the timeline views and the ear check before its high string goes
into Kit (docs/ops/adding-music.md).

The method is cues.md's "How it was measured" and "Kinds and confidence": the levels binned to BIN seconds; a step
where the median peak-hold over a window WIN after the point differs by STEP or more from the window before; a drop
at the first sample at or above the midpoint of the two levels (the first loud kick), a break at the first sample
after the last one (nothing at or above the midpoint for BREAK_CLEAR); a drop and a break closer than BURST_MAX are a
burst; a build where the rms's quiet floor rises and stays up until the drop (always low confidence); a drop or break
is high confidence when its peak-hold or its mean rms changes by HIGH_UP (HIGH_DOWN for a break) or more, a burst when
its mean rms rises by BURST_HIGH. Hand checks and hand moves are not in it.
Silence: a log reads rms 0 where the track is silent (before its first sound and at the end of a fade): the logger
writes four decimals, so 0 is any level under its last digit. A window's level is read as at least QUIET, Kit's
CLUB_QUIET (the level under which the rig reads no music, the same as the logger's last digit), so a step into or out
of silence has a finite size.
"""
import argparse
import csv
import math
import os
import re
import statistics

BIN = 0.05                 # s: the levels' bins, and the cue times' resolution
HOLD = 5                   # bins either side in the peak-hold (the loud kick hits)
WIN = (0.6, 2.6)           # s: the step windows, from the guard to the far end, either side of the point
STEP = 1.3                 # the peak-hold ratio that marks a step
SEARCH = (1.2, 2.5)        # s: the refinement's search before and after the step's point
BREAK_CLEAR = 1.0          # s: no loud sample this long after a break
SAME_KIND = 1.0            # s: a second step of the same kind this close is the same one
BURST_MAX = 3.0            # s: a drop and a break this close are one burst
FLOOR_HOLD = 5             # bins either side in the quiet-floor envelope (a build's riser)
BUILD_LOOK = 6.0           # s: how far before a drop or burst a build is looked for
BUILD_MIN = 0.9            # s: the least lead of a build before its drop
HIGH_UP, HIGH_DOWN, BURST_HIGH = 1.6, 0.62, 1.8
KIT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../../studio/build/Kit.luau")
QUIET = float(re.search(r"\n\s*CLUB_QUIET\s*=\s*([\d.]+)", open(KIT).read()).group(1))


def bins(path):
    """the rms binned to BIN (mean of the samples in a bin; an empty bin repeats the last)"""
    rows = [(float(r["t"]), float(r["rms"])) for r in csv.DictReader(open(path))]
    n = int(rows[-1][0] / BIN) + 1
    acc = [[] for _ in range(n)]
    for t, v in rows:
        acc[int(t / BIN)].append(v)
    out = []
    for a in acc:
        out.append(sum(a) / len(a) if a else out[-1])
    return out


def pick(r):
    n = len(r)
    hold = [max(r[max(0, i - HOLD):i + HOLD + 1]) for i in range(n)]
    floor = [min(r[max(0, i - FLOOR_HOLD):i + FLOOR_HOLD + 1]) for i in range(n)]

    def idx(t):
        return min(n, max(0, int(round(t / BIN))))

    def med(a, b, arr):
        a, b = idx(a), idx(b)
        return max(QUIET, statistics.median(arr[a:b])) if b > a else None

    def mean(a, b):
        a, b = idx(a), idx(b)
        return max(QUIET, sum(r[a:b]) / max(1, b - a))

    w0, w1 = WIN
    steps, t = [], w1 + 0.1
    while t < n * BIN - w1 - 0.1:
        p, q = med(t - w1, t - w0, hold), med(t + w0, t + w1, hold)
        steps.append((t, math.log(q / p), p, q))
        t += BIN
    raw = []
    for sign, kind in ((1, "drop"), (-1, "break")):
        k = 0
        while k < len(steps):
            if sign * steps[k][1] <= math.log(STEP):
                k += 1
                continue
            j = k
            while j < len(steps) and sign * steps[j][1] > math.log(STEP):
                j += 1
            tb, _, p, q = max(steps[k:j], key=lambda z: sign * z[1])
            mid = (p + q) / 2
            i, end = int((tb - SEARCH[0]) / BIN), int((tb + SEARCH[1]) / BIN)
            clear = int(BREAK_CLEAR / BIN)
            if kind == "drop":
                while i < end and r[i] < mid:
                    i += 1
                te = i * BIN
            else:
                while i < end and max(r[i + 1:i + 1 + clear]) >= mid:
                    i += 1
                te = (i + 1) * BIN
            raw.append([te, kind, q / p, mean(tb + w0, tb + w1) / mean(tb - w1, tb - w0)])
            k = j
    raw.sort()
    ev = []
    for e in raw:
        if not (ev and ev[-1][1] == e[1] and abs(ev[-1][0] - e[0]) < SAME_KIND):
            ev.append(e)
    out, i = [], 0
    while i < len(ev):
        e = ev[i]
        if e[1] == "drop" and i + 1 < len(ev) and ev[i + 1][1] == "break" and ev[i + 1][0] - e[0] < BURST_MAX:
            out.append([e[0], "burst", e[2], e[3], "%.1f s loud block" % (ev[i + 1][0] - e[0])])
            i += 2
        else:
            out.append(e + [""])
            i += 1
    builds = []
    for k, e in enumerate(out):
        if e[1] not in ("drop", "burst"):
            continue
        prev = max([x[0] for x in out[:k] if x[1] == "break"] or [0])
        lo = max(prev + w0, e[0] - BUILD_LOOK)
        base = med(lo, lo + 1.0, floor) if e[0] - lo > 1.5 else None
        if base is None:
            continue
        for j in range(int(lo / BIN), int(e[0] / BIN)):
            if floor[j] > max(1.6 * base, base + 0.03) and all(
                    floor[x] > max(1.3 * base, base + 0.02) for x in range(j, int(e[0] / BIN) - 3)):
                if e[0] - j * BIN >= BUILD_MIN:
                    builds.append([j * BIN, "build", 0, 0, "riser %.1f s before the %s" % (e[0] - j * BIN, e[1])])
                break
    rows = []
    for te, kind, held, meanr, note in sorted(out + builds, key=lambda z: z[0]):
        if kind == "drop":
            high = held >= HIGH_UP or meanr >= HIGH_UP
        elif kind == "break":
            high = held <= HIGH_DOWN or meanr <= HIGH_DOWN
        elif kind == "burst":
            high = meanr >= BURST_HIGH
        else:
            high = False
        rows.append((te, kind, "high" if high else "low", "" if kind == "build" else "x%.2f" % meanr, note))
    return rows


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("csv")
    ap.add_argument("--title", default="<store name>")
    ap.add_argument("--length", default="<TimeLength>")
    a = ap.parse_args()
    key = os.path.splitext(os.path.basename(a.csv))[0]
    rows = pick(bins(a.csv))
    every = ", ".join("%.2f %s" % (t, k) for t, k, *_ in rows)
    high = ", ".join("%.2f %s" % (t, k) for t, k, c, *_ in rows if c == "high" and k != "build")
    print("### %s\n\n%s (%s, length %s s)\n" % (key, a.title, key, a.length))
    print('All: `"%s"`\n\nHigh confidence only (no builds): `"%s"`\n' % (every, high))
    print("| time | kind | confidence | jump | note |\n|---|---|---|---|---|")
    for t, k, c, j, note in rows:
        print("| %.2f | %s | %s | %s | %s |" % (t, k, c, j, note))


if __name__ == "__main__":
    main()
