#!/usr/bin/env python3
"""Offline check that every screen text goes through the one text helper (studio/player/client/HudText.luau).

Every screen UI client (studio/*/client/*.luau and studio/first/*.luau) makes its TextLabels, TextButtons and
TextBoxes with HudText.new and sets their words, font, colour and transparency only through HudText, which sets every
word in Kit.Display.LabelFont, in capitals unless the text is marked with one of HudText.Keep's reasons, and in one of
Kit.Display's text roles. So a Kit string reaches a screen label only through HudText.text or HudText.new's text, in
capitals. This fails on, outside HudText.luau:
  - Instance.new of a TextLabel, TextButton or TextBox;
  - a set of Text, Font, FontFace, TextColor3, TextTransparency, TextStrokeColor3, TextStrokeTransparency,
    PlaceholderText or PlaceholderColor3 (an assignment, or a key of a tween's goal table);
  - Enum.Font, or a read of Kit.Display's dot font ("Font"): no screen text in any other face;
  - a UIStroke that could draw round text: every file makes no more UIStrokes than it sets ApplyStrokeMode.Border,
    and none sets ApplyStrokeMode.Contextual;
  - a keep that isn't HudText.Keep.Typed or HudText.Keep.Track (or a helper's own `keep` parameter passed on).
The 3D displays (the lifts' landing and car displays, SurfaceGuis that LiftClient drives) are not screen UI: a line
that touches them carries the marker comment "-- 3D display" and is skipped, and the marker is allowed only in the
files of SURFACE_FILES (which drive SurfaceGuis). A client in PENDING (its owner converting it) is reported, not
failed. Run from the repo root:
    python3 studio/gates/tests/screen_text_test.py
"""
import glob
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
HELPER = os.path.join("studio", "player", "client", "HudText.luau")
MARKER = "-- 3D display"
SURFACE_FILES = {os.path.join("studio", "lifts", "client", "LiftClient.client.luau")}
# Clients whose owner is converting them to HudText: their findings print as PENDING with the owner, and don't fail.
# Each comes off this list the moment its owner's conversion lands.
PENDING = {
    os.path.join("studio", "player", "client", "PhotoCamera.client.luau"): "b2 (photo mode) adopts HudText",
}

TEXT_CLASS = re.compile(r'Instance\.new\(\s*"(TextLabel|TextButton|TextBox)"\s*\)')
PROPERTY = re.compile(
    r"(?<![\w.])(?:[\w\]\)]+\.)?(Text|Font|FontFace|TextColor3|TextTransparency|TextStrokeColor3|"
    r"TextStrokeTransparency|PlaceholderText|PlaceholderColor3)\s*=(?!=)")
DOT_FONT = re.compile(r'Enum\.Font\b|\(\s*"Font"\s*\)')
KEEP = re.compile(r"\bkeep\s*=(?!=)\s*([^,}\n]+)")
# a keep is one of HudText.Keep's reasons, or `keep` itself: a helper's parameter passed on (HudText.new asserts its
# value is one of the reasons when it is made)
KEEP_OK = {"HudText.Keep.Typed", "HudText.Keep.Track", "keep"}


def code_of(line):
    """The line without its comment (a "--" outside a string)."""
    quote = None
    i = 0
    while i < len(line):
        c = line[i]
        if quote:
            if c == "\\":
                i += 1
            elif c == quote:
                quote = None
        elif c in "\"'":
            quote = c
        elif line.startswith("--", i):
            return line[:i]
        i += 1
    return line


def check(path, rel, failures):
    with open(path, encoding="utf-8") as f:
        lines = f.read().split("\n")
    strokes = borders = 0
    marked = 0
    for n, line in enumerate(lines, 1):
        if MARKER in line:
            marked += 1
            if rel not in SURFACE_FILES:
                failures.append("%s:%d: the 3D display marker outside the SurfaceGui files" % (rel, n))
            continue
        code = code_of(line)
        where = "%s:%d: " % (rel, n)
        if TEXT_CLASS.search(code):
            failures.append(where + "a text instance made outside HudText.new")
        for m in PROPERTY.finditer(code):
            failures.append(where + "%s set outside HudText" % m.group(1))
        if DOT_FONT.search(code):
            failures.append(where + "a face other than LabelFont")
        for m in KEEP.finditer(code):
            if m.group(1).strip() not in KEEP_OK:
                failures.append(where + "keep is not one of HudText.Keep's reasons: " + m.group(1).strip())
        strokes += len(re.findall(r'Instance\.new\(\s*"UIStroke"\s*\)', code))
        borders += len(re.findall(r"ApplyStrokeMode\.Border", code))
        if "ApplyStrokeMode.Contextual" in code:
            failures.append(where + "a contextual UIStroke (it would draw round text)")
    if strokes > borders:
        failures.append("%s: %d UIStrokes but %d ApplyStrokeMode.Border sets" % (rel, strokes, borders))
    return marked


def main():
    os.chdir(REPO)
    paths = sorted(glob.glob(os.path.join("studio", "*", "client", "*.luau"))
                   + glob.glob(os.path.join("studio", "first", "*.luau")))
    failures = []
    pending = []
    marked = 0
    for rel in paths:
        if rel == HELPER:
            continue
        found = []
        marked += check(os.path.join(REPO, rel), rel, found)
        (pending if rel in PENDING else failures).extend(found)
    for rel, owner in PENDING.items():
        count = sum(1 for line in pending if line.startswith(rel))
        print("PENDING  %s: %d findings, %s" % (rel, count, owner))
    for line in failures:
        print("FAIL  " + line)
    print("%d files checked, %d 3D display lines skipped, %d failures" % (len(paths) - 1, marked, len(failures)))
    if failures:
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
