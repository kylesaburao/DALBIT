#!/usr/bin/env python3
"""Registers show venues' songs (brief 41 item 17, brief 42, docs/ops/adding-music.md): receives the band logger's
logs, keeps each complete one in the committed logs folder and regenerates Show/TrackData from it.

Run from the repo root in Python's isolated mode (standard library only), before the relay starts in TestPlace2:

    python3 -I docs/detail-notes/show-control/tools/register_songs.py [--port N] [--dry-run]

1. It prints the keys the logger logs by default: every key on every show venue's lists (each Kit.ShowVenues entry's
   club set and hard set, ECLIPSE's first, each key once: track_analysis.py's venue_keys, VenueLists' order) with no
   analysis in TrackData.luau, in that order, and how many groups of the logger's three that makes. With --dry-run it
   stops there.
2. It runs eclipse-cues/tools/recv.py into a new scratch folder outside the repo, until the logger's summary
   (DONE_FILE, log_tracks.client.luau's) lands. Then run the relay and the logger in TestPlace2 (adding-music.md);
   recv.py ends on its own once the logger has posted its summary, so this command waits for it in the foreground.
3. Each key the summary names with no lost batch has its <key>.csv copied into LOGS (replacing an earlier log of that
   key). A key with lost batches after the logger's re-logs, one that never loaded, or one whose file didn't arrive is
   left out with a WARN, keeps its earlier log if it had one, and is selected again by the next run.
4. It runs the Rust trackanalysis crate on LOGS and HALL_LOGS, which writes TrackData for every listed key that has a
   log (the existing tracks' output byte-identical while their logs don't change) and HallTrackData for the hall's,
   and prints the checks to run after it.
--port is recv.py's (default its PORT); a different one must also be set as the relay's PORT. The scratch folder is
kept and its path printed, so a lost log can be looked at.
"""
from __future__ import annotations

import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
sys.path.insert(0, HERE)  # isolated mode leaves the script's folder off sys.path
import track_analysis  # noqa: E402

TOOL = "docs/detail-notes/show-control/tools/register_songs.py"
RECV = os.path.join(REPO, "docs", "detail-notes", "eclipse-cues", "tools", "recv.py")
LOGS = os.path.join(REPO, "docs", "detail-notes", "eclipse-cues", "bands")  # the committed band logs
HALL_LOGS = os.path.join(REPO, "docs", "detail-notes", "eclipse-cues", "hall-bands")  # the hall's committed band logs
DONE_FILE = "ALL-DONE.txt"  # log_tracks.client.luau's DONE_FILE
LOG_SUFFIX = ".csv"  # log_tracks.client.luau's FILE_SUFFIX
GROUP_SIZE = 3  # log_tracks.client.luau's GROUP_SIZE, for the printed group count
SCRATCH_PREFIX = "register_songs-"
TRACK_KEY = re.compile(r'^\tkey = "(\w+)",$', re.MULTILINE)  # a track's key line in TrackData.luau
SUMMARY_LINE = re.compile(r"^(\w+) (-?\d+)$")  # the summary's "<key> <lost>"
CHECKS = (
    "python3 studio/gates/luau_bundle.py studio/club/tests/show/trackdata.luau kit studio/npc/tests/kit.luau",
    "luau studio/club/tests/show/trackcodec.luau",
    "stylua --check studio/club/client/Show/TrackData.luau",
    "stylua --check studio/club/client/HallTrackData.luau",
)


def data_keys() -> set:
    """the keys TrackData.luau has an analysis for"""
    return set(TRACK_KEY.findall(track_analysis.read(track_analysis.OUT_PATH)))


def default_keys(listed: list, have: set) -> list:
    """the listed keys without data, in list order: the logger's default KEYS"""
    return [k for k in listed if k not in have]


def read_summary(path: str) -> dict:
    """key -> lost batches, from the logger's summary"""
    lost = {}
    for line in track_analysis.read(path).splitlines():
        m = SUMMARY_LINE.match(line.strip())
        if m is None:
            print("WARN %s: summary line %r doesn't read" % (TOOL, line))
            continue
        lost[m.group(1)] = int(m.group(2))
    return lost


def keep_logs(scratch: str, lost: dict) -> list:
    """copies each complete log into LOGS; returns the keys copied"""
    kept = []
    for key, n in lost.items():
        src = os.path.join(scratch, key + LOG_SUFFIX)
        if n != 0:
            reason = "never loaded" if n < 0 else "%d lost batches after its re-logs" % n
            print("WARN %s: %s, so its log is not kept; log it again" % (key, reason))
        elif not os.path.exists(src):
            print("WARN %s: no %s arrived, so it has no new log; log it again" % (key, src))
        else:
            shutil.copyfile(src, os.path.join(LOGS, key + LOG_SUFFIX))
            kept.append(key)
    return kept


def main() -> None:
    parser = argparse.ArgumentParser(prog=TOOL, description="register show venues' songs: logs in, TrackData out")
    parser.add_argument("--port", type=int, default=None, help="recv.py's port (the relay's PORT)")
    parser.add_argument("--dry-run", action="store_true", help="print the default keys and stop")
    args = parser.parse_args()
    listed = track_analysis.kit_values()["keys"]
    keys = default_keys(listed, data_keys())
    groups = -(-len(keys) // GROUP_SIZE)
    print("listed %d, without data %d (%d groups of up to %d): %s" % (len(listed), len(keys), groups, GROUP_SIZE,
                                                                     " ".join(keys) or "nothing to log"), flush=True)
    if args.dry_run:
        print("DONE")
        return
    scratch = tempfile.mkdtemp(prefix=SCRATCH_PREFIX)
    print("receiving into %s until the logger's summary %s; run the relay, then the logger" % (scratch, DONE_FILE),
          flush=True)
    recv = [sys.executable, "-I", RECV, scratch] + ([str(args.port)] if args.port is not None else [])
    subprocess.run(recv + ["--until", DONE_FILE], check=True)
    kept = keep_logs(scratch, read_summary(os.path.join(scratch, DONE_FILE)))
    print("kept %d logs in %s: %s" % (len(kept), os.path.relpath(LOGS, REPO), " ".join(kept) or "none"),
          flush=True)
    subprocess.run(["cargo", "run", "-q", "--release", "--manifest-path", "tools/rs/Cargo.toml", "-p", "trackanalysis",
                    "--", LOGS, HALL_LOGS], check=True, cwd=REPO)
    print("then check, from the repo root:\n    " + "\n    ".join(CHECKS))
    print("DONE")


if __name__ == "__main__":
    main()
