#!/usr/bin/env python3
"""Offline check that every screen text goes through the one text helper (studio/player/client/HudText.luau).

Every screen UI client (studio/*/client/*.luau and studio/first/*.luau) makes its TextLabels, TextButtons and
TextBoxes with HudText.new and sets their words, font, colour, transparency, size and line height only through
HudText, which sets every
word in Kit.Display's HUD face (HudFont at HudFontWeight), in capitals unless the text is marked with one of HudText.Keep's reasons, and in one of
Kit.Display's text roles. So a Kit string reaches a screen label only through HudText.text or HudText.new's text, in
capitals. This fails on, outside HudText.luau:
  - Instance.new of a TextLabel, TextButton or TextBox;
  - a set of Text, Font, FontFace, TextColor3, TextTransparency, TextSize, LineHeight, TextStrokeColor3,
    TextStrokeTransparency, PlaceholderText or PlaceholderColor3 (an assignment, or a key of a tween's goal table);
  - Enum.Font: no screen text in any face but Kit.Display's HudFont (an in-world SurfaceGui text drawn through
    HudText takes LabelFont by HudText.Face.World, never by a face of its own);
  - a UIStroke that could draw round text: every file makes no more UIStrokes than it sets ApplyStrokeMode.Border,
    and none sets ApplyStrokeMode.Contextual;
  - a keep in a HudText call's arguments that isn't HudText.Keep.Typed or HudText.Keep.Track (or a helper's own
    `keep` parameter passed on); a `keep` anywhere else is not HudText's and is not read.
The 3D displays (the lifts' landing and car displays, SurfaceGuis that LiftClient drives) are not screen UI: a line
that touches them carries the marker comment "-- 3D display" and is skipped, and the marker is allowed only in the
files of SURFACE_FILES (which drive SurfaceGuis). A client in PENDING (its owner converting it) is reported, not
failed. HudText.luau itself must read its faces from Kit.Display by name (HudLook.Name.HudFont, and LabelFont only for
its World face) with no Enum.Font and no font asset written out. Run from the repo root:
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
PENDING = {}

TEXT_CLASS = re.compile(r'Instance\.new\(\s*"(TextLabel|TextButton|TextBox)"\s*\)')
PROPERTY = re.compile(
    r"(?<![\w.])(?:[\w\]\)]+\.)?(Text|Font|FontFace|TextColor3|TextTransparency|TextSize|LineHeight|TextStrokeColor3|"
    r"TextStrokeTransparency|PlaceholderText|PlaceholderColor3)\s*=(?!=)")
ENUM_FONT = re.compile(r"Enum\.Font\b")
KEEP = re.compile(r"(?<![\w.:])keep\s*=(?!=)\s*([^,}\n]+)")
HUDTEXT_CALL = re.compile(r"\bHudText\.\w+\s*\(")
# a keep is one of HudText.Keep's reasons, or `keep` itself: a helper's parameter passed on (HudText.new asserts its
# value is one of the reasons when it is made)
KEEP_OK = {"HudText.Keep.Typed", "HudText.Keep.Track", "keep"}
# HudText's faces: the HUD face read by name from Kit.Display (through HudLook), never written out
FACE_READ = "HudLook.Name.HudFont"
FACE_LITERAL = re.compile(r"Enum\.Font\b|rbxasset://fonts")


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


def call_spans(code):
    """(start, end) of each HudText call's arguments in code, from its "(" to the matching ")", skipping strings."""
    spans = []
    for m in HUDTEXT_CALL.finditer(code):
        depth, quote, i = 0, None, m.end() - 1
        while i < len(code):
            c = code[i]
            if quote:
                if c == "\\":
                    i += 1
                elif c == quote:
                    quote = None
            elif c in "\"'":
                quote = c
            elif c == "(":
                depth += 1
            elif c == ")":
                depth -= 1
                if depth == 0:
                    break
            i += 1
        spans.append((m.end(), i))
    return spans


def check(path, rel, failures):
    with open(path, encoding="utf-8") as f:
        lines = f.read().split("\n")
    strokes = borders = 0
    marked = 0
    codes = []
    for n, line in enumerate(lines, 1):
        if MARKER in line:
            marked += 1
            if rel not in SURFACE_FILES:
                failures.append("%s:%d: the 3D display marker outside the SurfaceGui files" % (rel, n))
            codes.append("")
            continue
        code = code_of(line)
        codes.append(code)
        where = "%s:%d: " % (rel, n)
        if TEXT_CLASS.search(code):
            failures.append(where + "a text instance made outside HudText.new")
        for m in PROPERTY.finditer(code):
            failures.append(where + "%s set outside HudText" % m.group(1))
        if ENUM_FONT.search(code):
            failures.append(where + "a face other than Kit.Display's HudFont (through HudText)")
        strokes += len(re.findall(r'Instance\.new\(\s*"UIStroke"\s*\)', code))
        borders += len(re.findall(r"ApplyStrokeMode\.Border", code))
        if "ApplyStrokeMode.Contextual" in code:
            failures.append(where + "a contextual UIStroke (it would draw round text)")
    text = "\n".join(codes)
    for start, end in call_spans(text):
        for m in KEEP.finditer(text, start, end):
            if m.group(1).strip() not in KEEP_OK:
                n = text.count("\n", 0, m.start()) + 1
                failures.append("%s:%d: keep is not one of HudText.Keep's reasons: %s" % (rel, n, m.group(1).strip()))
    if strokes > borders:
        failures.append("%s: %d UIStrokes but %d ApplyStrokeMode.Border sets" % (rel, strokes, borders))
    return marked


def check_helper(failures):
    """HudText.luau reads its HUD face from Kit.Display by name and writes no face out."""
    with open(os.path.join(REPO, HELPER), encoding="utf-8") as f:
        codes = [code_of(line) for line in f.read().split("\n")]
    if not any(FACE_READ in code for code in codes):
        failures.append("%s: the HUD face is not read as %s" % (HELPER, FACE_READ))
    for n, code in enumerate(codes, 1):
        if FACE_LITERAL.search(code):
            failures.append("%s:%d: a face written out instead of read from Kit.Display" % (HELPER, n))


def main():
    os.chdir(REPO)
    paths = sorted(glob.glob(os.path.join("studio", "*", "client", "*.luau"))
                   + glob.glob(os.path.join("studio", "first", "*.luau"))
                   + glob.glob(os.path.join("studio", "services", "*", "*", "*.client.luau")))
    failures = []
    check_helper(failures)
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
