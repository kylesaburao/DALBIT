#!/usr/bin/env python3
"""Offline check that every ProximityPrompt's words are upper case (brief 22 item 39, the user: screen text is UPPER CASE,
and a prompt's ActionText and ObjectText show on screen).

A prompt's words live in Kit (kit_source.KIT_MODULES), under a key ending in ActionText, ObjectText or PromptText, and the
script that makes the prompt reads them. This fails on:
  - a Kit key ending in ActionText, ObjectText or PromptText whose string is not upper case;
  - outside Kit, an ActionText or ObjectText set to a string literal that is not upper case.
A site whose owner is changing it is in PENDING (path -> the owner and what is to change): its findings print as
PENDING and don't fail; it comes off the list the moment its change lands. A site in COVERED (path -> the script that
sets its words from Kit at run start, so the built literal never shows) prints as COVERED and doesn't fail while that
script exists. Run from the repo root:
    python3 studio/gates/tests/prompt_text_test.py
"""
import glob
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
sys.path.insert(0, os.path.dirname(HERE))
import kit_source  # noqa: E402

KIT = tuple(os.path.normpath(p) for p in kit_source.KIT_MODULES)
# Sites outside this branch's owner's files, each passed to its owner (brief 22 item 39).
PENDING = {
}

KIT_WORD = re.compile(r'\b(\w*(?:ActionText|ObjectText|PromptText))\s*=\s*"([^"]*)"')
LITERAL = re.compile(r'\.(ActionText|ObjectText)\s*=\s*"([^"]*)"')
# Build sites whose live words a served script sets at run start, without a rebuild (the director, item 39)
COVERED = {
    os.path.join("studio", "build", "Build", "Walls.luau"):
        os.path.join("studio", "services", "ServerScriptService", "DoorWords.server.luau"),
}
WAYS = re.compile(r"\.ObjectText\s*=\s*L\.Ways\[")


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


def main():
    os.chdir(REPO)
    failures, pending, covered, words = [], [], [], 0
    for kit, kit_text in kit_source.kit_files(REPO):
        for n, line in enumerate(kit_text.split("\n"), 1):
            for key, text in KIT_WORD.findall(code_of(line)):
                words += 1
                if text != text.upper():
                    failures.append(f"{kit}:{n}: {key} = \"{text}\" is not upper case")
    paths = sorted(p for p in glob.glob(os.path.join("studio", "**", "*.luau"), recursive=True)
                   if p not in KIT and os.sep + "tests" + os.sep not in p and ".kitcheck" not in p)
    for path in paths:
        with open(path, encoding="utf-8") as f:
            for n, line in enumerate(f, 1):
                code = code_of(line)
                found = [f"{prop} = \"{text}\" is not upper case" for prop, text in LITERAL.findall(code)
                         if text != text.upper()]
                if WAYS.search(code):
                    found.append("ObjectText = L.Ways[...] (Kit.Lifts.Ways' mixed-case way names)")
                for what in found:
                    entry = f"{path}:{n}: {what}"
                    if path in COVERED and os.path.exists(COVERED[path]):
                        covered.append(f"{entry} [set at run start by {COVERED[path]}]")
                    elif path in PENDING:
                        pending.append(f"{entry} [{PENDING[path]}]")
                    else:
                        failures.append(entry)
    for p in pending:
        print("PENDING " + p)
    for c in covered:
        print("COVERED " + c)
    for f in failures:
        print("FAIL    " + f)
    print(f"{words} Kit prompt words, {len(paths)} files checked, {len(pending)} pending, {len(covered)} covered, {len(failures)} failures")
    if failures:
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
