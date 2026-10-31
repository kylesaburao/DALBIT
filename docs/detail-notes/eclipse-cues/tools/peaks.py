"""Rank each mapped ECLIPSE track's drops by their post-drop level, for the cue maps' peak flags.

Run from the repo root:
    python3 docs/detail-notes/eclipse-cues/tools/peaks.py
For every cues.md section with a high-confidence string and a loudness log (<key>.csv beside cues.md), it reads the
string's drop entries (a "peak" flag already on one is ignored) and prints them ranked by the post-drop level: the mean
rms over pick.py's window after the drop (WIN: from its guard to its far end), the same measure as the after half of
pick.py's jump. The candidates are the highest drop and any other whose level is within MARGIN of it (at most
Kit.ClubLife.CuePeaks in all; a drop inside the margin past that cap is marked "over the cap", and the margin then needs
a second look). The map's first drop is marked "first": check it is not the intro's (the kick's first entry). The tool
only ranks: the musical check (the track's main drop, not an intro hit) is by hand, and each peak's note in cues.md
says why it was chosen.
"""
import os
import re

from pick import BIN, KIT, QUIET, WIN, bins

HERE = os.path.dirname(os.path.abspath(__file__))
FOLDER = os.path.join(HERE, "..")
MARGIN = 0.02   # a second drop is a candidate when its level is at least (1 - MARGIN) of the highest's
PEAKS = int(re.search(r"\nKit\.ClubLife\.CuePeaks = (\d+)", open(KIT).read()).group(1))


def level(r, t):
    """the mean rms over the window WIN after t, at least QUIET (as pick.py reads a window)"""
    a, b = int(round((t + WIN[0]) / BIN)), int(round((t + WIN[1]) / BIN))
    return max(QUIET, sum(r[a:b]) / max(1, b - a))


def main():
    md = open(os.path.join(FOLDER, "cues.md")).read()
    for key, high in re.findall(r"\n### (\w+)\n.*?High confidence only \(no builds\): `\"([^\"]*)\"`", md, re.S):
        path = os.path.join(FOLDER, key + ".csv")
        if not os.path.exists(path):
            continue
        r = bins(path)
        drops = [float(e.split()[0]) for e in high.split(",") if e.split()[1:2] == ["drop"]]
        ranked = sorted(((level(r, t), t) for t in drops), reverse=True)
        top = ranked[0][0]
        print("%s: %d drops" % (key, len(drops)))
        for i, (v, t) in enumerate(ranked):
            near = v >= (1 - MARGIN) * top
            mark = ("candidate" if i < PEAKS else "over the cap") if near else ""
            print("  %7.2f  %.4f  %5.1f%%  %s%s" % (t, v, 100 * v / top, mark, "  first" if t == min(drops) else ""))


if __name__ == "__main__":
    main()
