#!/usr/bin/env python3
"""Kit's source text, the one place the offline tests, drivers, tools and generators read it from.

KIT_MODULES is the ordered list of Kit's source files (repo-relative paths); the first is the module the place
requires as Kit (studio/build/Kit.luau), and each one after it is a sibling module Kit requires and re-exports, at
the path that holds its source (Kit.Palette's values: studio/services/ReplicatedStorage/DalbitShared/KitPalette.luau,
beside the clients' copy of Kit; studio/build/KitPalette.luau is only the server's forwarder to it, never read here).
A sibling counts only where the entry module's text requires it as `require(script.Parent.<Name>)`, its file name
without .luau, so a revision from before a sibling existed still reads as its one Kit file.

- kit_chunk(repo, ref): one self-contained Luau chunk that evaluates to Kit, as requiring Kit does, under the
  shims the tests already load it with (a `require` that serves Plan, the Roblox stand-ins): the entry module's text
  with each required sibling inlined where Kit requires it, as `(function()`, the sibling's text and `end)()` on lines
  of their own. A line number in an error after an inlined sibling is the entry module's line plus the sibling's line
  count plus one.
- kit_text(repo, ref): every Kit source's text, concatenated in KIT_MODULES order, for the generators and checks
  that read Kit's values by regex.
- kit_files(repo, ref): (path, text) per Kit source, for checks that report a file and line.

Text is read as bytes and decoded as UTF-8, so a consumer gets exactly the file's bytes. `repo` is the checkout to
read (default this one); `ref`, when given, reads each file at that git revision (`git show REF:PATH` in `repo`)
instead of the working tree, and a revision git can't show raises KitSourceError. A path that is a symlink at that
revision is read through its target, as the working tree's open() does, so a revision where the DalbitShared
KitPalette was a link to studio/build/KitPalette.luau reads the values from there.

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
with open(os.path.join(HERE, "kit_modules.txt"), "rb") as f:  # Kit's source files, one repo path a line, entry first
    KIT_MODULES = tuple(f.read().decode("utf-8").split())
REQUIRE_FORM = "require(script.Parent.%s)"
INLINE_FORM = "(function()\n%s\nend)()"
LUAU_EXT = ".luau"
ENCODING = "utf-8"
SYMLINK_MODE = "120000"   # git's tree-entry mode for a symlink, whose blob is the link's target path
SYMLINK_HOPS = 8          # links followed per read before it counts as a loop


class KitSourceError(Exception):
    """A Kit source git could not show at the requested revision."""


def _git(repo, args, what):
    result = subprocess.run(["git", *args], cwd=repo, capture_output=True)
    if result.returncode != 0:
        reason = result.stderr.decode(ENCODING, "replace").strip()
        raise KitSourceError("%s failed: %s" % (what, reason))
    return result.stdout.decode(ENCODING)


def _read(path, repo, ref):
    if ref is None:
        with open(os.path.join(repo, path), "rb") as f:
            return f.read().decode(ENCODING)
    for _ in range(SYMLINK_HOPS):
        entry = _git(repo, ["ls-tree", ref, "--", path], "git ls-tree %s %s" % (ref, path)).split()
        text = _git(repo, ["show", "%s:%s" % (ref, path)], "git show %s:%s" % (ref, path))
        if not entry or entry[0] != SYMLINK_MODE:
            return text
        path = os.path.normpath(os.path.join(os.path.dirname(path), text.strip())).replace(os.sep, "/")
    raise KitSourceError("%s at %s: more than %d symlinks" % (path, ref, SYMLINK_HOPS))


def require_text(path):
    """The expression the entry module requires the sibling at path with."""
    name = os.path.basename(path)
    if name.endswith(LUAU_EXT):
        name = name[: -len(LUAU_EXT)]
    return REQUIRE_FORM % name


def kit_files(repo=REPO, ref=None):
    """[(path, text)] for every Kit source, in KIT_MODULES order: the entry module, then each sibling it requires."""
    entry = KIT_MODULES[0]
    entry_text = _read(entry, repo, ref)
    files = [(entry, entry_text)]
    for path in KIT_MODULES[1:]:
        if require_text(path) in entry_text:
            files.append((path, _read(path, repo, ref)))
    return files


def kit_chunk(repo=REPO, ref=None):
    """One Luau chunk that evaluates to Kit (see the module docstring)."""
    files = kit_files(repo, ref)
    chunk = files[0][1]
    for path, text in files[1:]:
        expr = require_text(path)
        if chunk.count(expr) != 1:
            raise KitSourceError("%s requires %s %d times; kit_chunk inlines one" % (files[0][0], expr, chunk.count(expr)))
        chunk = chunk.replace(expr, INLINE_FORM % text.rstrip("\n"))
    return chunk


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
