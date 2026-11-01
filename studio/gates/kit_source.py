#!/usr/bin/env python3
"""Kit's source text, the one place the offline tests, drivers, tools and generators read it from.

KIT_MODULES is the ordered list of Kit's source files (repo-relative paths); the first is the module the place
requires as Kit. Today it is just studio/build/Kit.luau.

- kit_chunk(repo, ref): one self-contained Luau chunk that evaluates to Kit, as requiring Kit does, under the
  shims the tests already load it with (a `require` that serves Plan, the Roblox stand-ins). Today it is Kit.luau's
  text unchanged. When Kit gains sibling modules, this function inlines them into that one chunk (each sibling's
  text where the entry module requires it), so every consumer keeps passing one Kit source and none of them changes.
- kit_text(repo, ref): every Kit source's text, concatenated in KIT_MODULES order, for the generators and checks
  that read Kit's values by regex. Today it is Kit.luau's text.
- kit_files(repo, ref): (path, text) per Kit source, for checks that report a file and line.

Text is read as bytes and decoded as UTF-8, so a consumer gets exactly the file's bytes. `repo` is the checkout to
read (default this one); `ref`, when given, reads each file at that git revision (`git show REF:PATH` in `repo`)
instead of the working tree, and a revision git can't show raises KitSourceError.

As a command, from the repo root, `python3 studio/gates/kit_source.py` writes kit_chunk() to stdout with no added
newline; `--text` writes kit_text() instead, and `--ref GITREF` reads from git (for example the base Kit at
origin/main). Test headers pass it as an argument in place of the Kit file's text:
"$(python3 studio/gates/kit_source.py)".
"""
import argparse
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
KIT_MODULES = ("studio/build/Kit.luau",)
ENCODING = "utf-8"


class KitSourceError(Exception):
    """A Kit source git could not show at the requested revision."""


def _read(path, repo, ref):
    if ref is None:
        with open(os.path.join(repo, path), "rb") as f:
            return f.read().decode(ENCODING)
    result = subprocess.run(["git", "show", "%s:%s" % (ref, path)], cwd=repo, capture_output=True)
    if result.returncode != 0:
        reason = result.stderr.decode(ENCODING, "replace").strip()
        raise KitSourceError("git show %s:%s failed: %s" % (ref, path, reason))
    return result.stdout.decode(ENCODING)


def kit_files(repo=REPO, ref=None):
    """[(path, text)] for every Kit source, in KIT_MODULES order."""
    return [(path, _read(path, repo, ref)) for path in KIT_MODULES]


def kit_chunk(repo=REPO, ref=None):
    """One Luau chunk that evaluates to Kit (see the module docstring)."""
    files = kit_files(repo, ref)
    if len(files) != 1:
        raise KitSourceError("kit_chunk inlines no sibling modules yet; KIT_MODULES lists %d" % len(files))
    return files[0][1]


def kit_text(repo=REPO, ref=None):
    """Every Kit source's text, concatenated in KIT_MODULES order."""
    return "".join(text for _, text in kit_files(repo, ref))


def main():
    ap = argparse.ArgumentParser(description="Write Kit's source to stdout (see the module docstring).")
    ap.add_argument("--text", action="store_true", help="every Kit source concatenated, instead of the Kit chunk")
    ap.add_argument("--ref", metavar="GITREF", help="read Kit at this git revision instead of the working tree")
    args = ap.parse_args()
    try:
        out = kit_text(ref=args.ref) if args.text else kit_chunk(ref=args.ref)
    except KitSourceError as e:
        print("kit_source.py: %s" % e, file=sys.stderr)
        return 1
    sys.stdout.buffer.write(out.encode(ENCODING))
    return 0


if __name__ == "__main__":
    sys.exit(main())
