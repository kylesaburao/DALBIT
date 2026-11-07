#!/usr/bin/env python3
"""Runs an offline Luau test with module sources handed in as its `...`, without putting them on the command line.

    python3 studio/gates/luau_bundle.py <test.luau> <source>...

A test reads its sources as `local planSrc, kitSrc = ...`. Passed as `luau <test> -a "$(cat ...)"`, their total passes
the OS argument limit (macOS ARG_MAX) once Kit grows, so this runner hands the test the same strings,
in the same order: it wraps the test as `return (function(...) <test> end)(<each source as a Luau long string>)` in a
bundle file and runs luau on it with luau_flags(): LUAU_FLAGS (optimization level 2 and native code) by default, or
PLAIN_FLAGS (the plain interpreter) when the environment variable PLAIN_ENV is set to anything but empty, for the final
numerics generation and proofs of a delivery. Numerics generation takes its flags from here too. The wrapper opens on the
test's first line, so line numbers in errors are the test's own. Each <source> is one of:
- a path (repo-relative or absolute): the file's text;
- `kit`: kit_source.kit_chunk(), the text `python3 studio/gates/kit_source.py` writes;
- `git:<ref>:<path>`: the file at that git revision (`git show <ref>:<path>`);
- `ls:<dir>`: the names in that folder other than dot files, one per line (as `ls <dir>`, but in code-point order).
Every source loses its trailing newlines, as `"$(...)"` strips them, so a test gets byte-for-byte the string the
command-line form gave it.

The bundle sits in a temporary folder outside the repo (removed on exit; nothing is ever written under a Rojo-watched
path), in a private tree of the repo's top folder the test is under (studio/), in place of the test at its own
repo-relative path. So the test's relative string requires (`../client/X`, `../../../../player/client/Y`, a sibling in
tests/) resolve to the same modules as in the repo. The tree has the content a full copy has: every file, tracked or
not, with each symlink replaced by a copy of its target, since luau's require resolves no symlink. Each run gets its
own tree and may write anywhere in it. It is an APFS copy-on-write clone (clonefile(2) on the folder), so it shares
disk blocks with the repo until written; where a clone isn't possible (another volume, not APFS, not macOS) mirror()
warns on stderr and makes the full copy, which has the same content.
luau's output streams through unchanged and the runner exits with luau's status, so run_suites.py reads the
same PASS and FAIL lines.
"""
import ctypes
import os
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "tests"))
import kit_source  # noqa: E402
from build_mock_test import long_string  # noqa: E402

LUAU = "luau"
LUAU_FLAGS = ("-O2", "--codegen")
PLAIN_FLAGS = ()
PLAIN_ENV = "MOONLIGHT_LUAU_PLAIN"
PLAIN_ON = "1"
MODE_NATIVE = "native"
MODE_PLAIN = "plain"
GIT = "git"
ENCODING = "utf-8"
KIT_TOKEN = "kit"
GIT_PREFIX = "git:"
LS_PREFIX = "ls:"
GIT_SEPARATOR = ":"
DOT = "."
NEWLINE = "\n"
TEMP_PREFIX = "luau_bundle-"
WRAP_OPEN = "return (function(...) "
WRAP_CLOSE = "\nend)(\n"
WRAP_END = "\n)\n"
ARG_JOIN = ",\n"
USAGE = "usage: python3 studio/gates/luau_bundle.py <test.luau> <source>... (a path, kit, git:<ref>:<path> or ls:<dir>)"
EXIT_USAGE = 2
CLONE_PLATFORM = "darwin"
CLONE_LIBRARY = "/usr/lib/libSystem.B.dylib"
CLONE_FLAGS = 0  # clonefile(2): no options, so a symlinked source is followed as copytree follows it
FALLBACK_NOTE = "luau_bundle.py: no clone of %s (%s), making a full copy"


class SourceError(Exception):
    """A source the runner could not read."""


def is_plain():
    return os.environ.get(PLAIN_ENV, "") != ""


def use_plain():
    """Makes this process's luau runs, and those of its children, plain."""
    os.environ[PLAIN_ENV] = PLAIN_ON


def luau_flags():
    return PLAIN_FLAGS if is_plain() else LUAU_FLAGS


def luau_mode():
    return MODE_PLAIN if is_plain() else MODE_NATIVE


def repo_path(path):
    return path if os.path.isabs(path) else os.path.join(REPO, path)


def read_file(path):
    with open(repo_path(path), "rb") as f:
        return f.read().decode(ENCODING)


def git_show(spec):
    ref, sep, path = spec.partition(GIT_SEPARATOR)
    if sep == "" or ref == "" or path == "":
        raise SourceError("%s%s is not %s<ref>:<path>" % (GIT_PREFIX, spec, GIT_PREFIX))
    result = subprocess.run([GIT, "show", "%s:%s" % (ref, path)], cwd=REPO, capture_output=True)
    if result.returncode != 0:
        reason = result.stderr.decode(ENCODING, "replace").strip()
        raise SourceError("git show %s:%s failed: %s" % (ref, path, reason))
    return result.stdout.decode(ENCODING)


def list_names(folder):
    return NEWLINE.join(sorted(n for n in os.listdir(repo_path(folder)) if not n.startswith(DOT)))


def source_text(source):
    """The string a source stands for, without trailing newlines (as `"$(...)"` gives it)."""
    if source == KIT_TOKEN:
        text = kit_source.kit_chunk()
    elif source.startswith(GIT_PREFIX):
        text = git_show(source[len(GIT_PREFIX):])
    elif source.startswith(LS_PREFIX):
        text = list_names(source[len(LS_PREFIX):])
    else:
        try:
            text = read_file(source)
        except OSError as e:
            raise SourceError("cannot read %s: %s" % (source, e))
    return text.rstrip(NEWLINE)


def replace_links(source, target):
    """Replaces every symlink under the clone `target` with a copy of what the same path in `source` resolves to, as
    copytree would have copied it. One scandir pass over the clone finds them all, tracked or not."""
    pending = [target]
    while pending:
        with os.scandir(pending.pop()) as entries:
            for entry in entries:
                if entry.is_symlink():
                    origin = os.path.join(source, os.path.relpath(entry.path, target))
                    os.unlink(entry.path)
                    if os.path.isdir(origin):
                        shutil.copytree(origin, entry.path)
                    else:
                        shutil.copy2(origin, entry.path)
                elif entry.is_dir(follow_symlinks=False):
                    pending.append(entry.path)


def clone_tree(source, target):
    """Makes `target` a copy-on-write clone of the folder `source`, its symlinks replaced by copies. Returns None, or
    the reason there is no clone (and then nothing at `target` that this call made)."""
    if sys.platform != CLONE_PLATFORM:
        return "platform %s" % sys.platform
    if os.path.lexists(target):
        return "%s exists" % target
    try:
        clonefile = ctypes.CDLL(CLONE_LIBRARY, use_errno=True).clonefile
    except (OSError, AttributeError) as e:
        return str(e)
    clonefile.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_uint32]
    clonefile.restype = ctypes.c_int
    reason = None
    if clonefile(os.fsencode(source), os.fsencode(target), CLONE_FLAGS) != 0:
        reason = os.strerror(ctypes.get_errno())
    else:
        try:
            replace_links(source, target)
        except OSError as e:
            reason = str(e)
    if reason is not None:
        shutil.rmtree(target, ignore_errors=True)
    return reason


def mirror(root, test_rel):
    """A private tree under root of the repo folder the test sits in at the top (studio/), symlinks replaced by copies,
    since luau's require resolves no symlink; returns the bundle's path, the test's own path in the tree."""
    top = os.path.normpath(test_rel).split(os.sep)[0]
    source = os.path.join(REPO, top)
    target = os.path.join(root, top)
    reason = clone_tree(source, target)
    if reason is not None:
        print(FALLBACK_NOTE % (source, reason), file=sys.stderr)
        shutil.copytree(source, target)
    return os.path.join(root, test_rel)


def bundle_text(test_text, sources):
    args = ARG_JOIN.join(long_string(source_text(s)) for s in sources)
    return WRAP_OPEN + test_text + WRAP_CLOSE + args + WRAP_END


def run(test, sources):
    test_abs = os.path.realpath(repo_path(test))
    test_rel = os.path.relpath(test_abs, REPO)
    if test_rel.startswith(os.pardir):
        raise SourceError("%s is not inside the repo %s" % (test, REPO))
    text = bundle_text(read_file(test_abs), sources)
    root = tempfile.mkdtemp(prefix=TEMP_PREFIX)
    try:
        bundle = mirror(root, test_rel)
        with open(bundle, "w", encoding=ENCODING) as f:
            f.write(text)
        return subprocess.run([LUAU, *luau_flags(), bundle]).returncode
    finally:
        shutil.rmtree(root)


def main(argv):
    if len(argv) < 1:
        print(USAGE, file=sys.stderr)
        return EXIT_USAGE
    try:
        return run(argv[0], argv[1:])
    except (SourceError, kit_source.KitSourceError) as e:
        print("luau_bundle.py: %s" % e, file=sys.stderr)
        return EXIT_USAGE


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
