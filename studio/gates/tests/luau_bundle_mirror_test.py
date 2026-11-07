#!/usr/bin/env python3
"""Offline test of luau_bundle.mirror, the private tree each bundled suite runs in, and of its flags. Run from the repo
root:
    python3 studio/gates/tests/luau_bundle_mirror_test.py

It catches a mirror whose content differs from a full copy (a file missing, untracked or ignored files dropped, a mode
lost), a symlink left in the tree (luau's require resolves none, so a shared module stops resolving), a link resolved
against the tree instead of the repo (one pointing outside the top folder), a write in one tree reaching the repo or
another tree (a tree that shares files rather than copy-on-write blocks), a clone that silently stopped working, and a
fallback that fails or leaves a partial tree behind.
"""
import errno
import hashlib
import os
import shutil
import stat
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import luau_bundle  # noqa: E402

TEMP_PREFIX = "luau_bundle_mirror_test-"
TOP = "studio"
REAL_TEST = "studio/gates/tests/luau_bundle_mirror_test.py"
REAL_LINK = "studio/services/ReplicatedStorage/DalbitShared/Kit.luau"
REAL_LINK_TARGET = "studio/build/Kit.luau"
BYTECODE_DIR = "__pycache__"  # Python writes these into the repo while suites run in parallel, so two reads can differ
WRITTEN = b"\nwritten by the test\n"
EXECUTABLE = 0o755

FAKE_TEST = "studio/a/tests/t.luau"
FAKE_FILES = {
    FAKE_TEST: b"original test\n",
    "studio/a/module.luau": b"return 1\n",
    "studio/build/Kit.luau": b"return {}\n",
    "studio/build/run.sh": b"#!/bin/sh\n",
    "studio/data/one.txt": b"one\n",
    "studio/empty_after/.gitkeep": b"",
    "outside/far.luau": b"return 2\n",
}
FAKE_LINKS = {
    "studio/shared/Kit.luau": "../build/Kit.luau",
    "studio/shared/Chain.luau": "Kit.luau",
    "studio/shared/data": "../data",
    "studio/shared/Far.luau": "../../outside/far.luau",
}
FAKE_LINKED_DIR_FILE = "studio/shared/data/one.txt"
FAKE_EXECUTABLE = "studio/build/run.sh"


def snapshot(top, skip=()):
    """Every entry under `top` by relative path: its kind and mode, and a file's sha256. Links count as their own kind."""
    found = {}
    for folder, dirs, files in os.walk(top):
        dirs[:] = [d for d in dirs if d not in skip]
        for name in dirs + files:
            path = os.path.join(folder, name)
            info = os.lstat(path)
            digest = None
            if stat.S_ISREG(info.st_mode):
                with open(path, "rb") as f:
                    digest = hashlib.sha256(f.read()).hexdigest()
            found[os.path.relpath(path, top)] = (stat.S_IFMT(info.st_mode), stat.S_IMODE(info.st_mode), digest)
    return found


def links_in(top):
    return [rel for rel, entry in snapshot(top).items() if entry[0] == stat.S_IFLNK]


def read(path):
    with open(path, "rb") as f:
        return f.read()


def append(path):
    with open(path, "ab") as f:
        f.write(WRITTEN)


def make_fake_repo(repo):
    for rel, content in FAKE_FILES.items():
        path = os.path.join(repo, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(content)
    os.chmod(os.path.join(repo, FAKE_EXECUTABLE), EXECUTABLE)
    for rel, destination in FAKE_LINKS.items():
        path = os.path.join(repo, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        os.symlink(destination, path)


def expect_equal(failures, label, got, want):
    if got != want:
        different = sorted(k for k in set(got) | set(want) if got.get(k) != want.get(k))
        failures.append("%s: differs from copytree at %s" % (label, different[:10]))


def expect(failures, ok, message):
    if not ok:
        failures.append(message)


def check_fake_tree(work, failures):
    repo = os.path.join(work, "repo")
    make_fake_repo(repo)
    luau_bundle.REPO = repo
    reference = os.path.join(work, "reference", TOP)
    shutil.copytree(os.path.join(repo, TOP), reference)
    want = snapshot(reference)
    repo_before = snapshot(repo)

    first, second = os.path.join(work, "first"), os.path.join(work, "second")
    os.mkdir(first)
    os.mkdir(second)
    bundle = luau_bundle.mirror(first, FAKE_TEST)
    luau_bundle.mirror(second, FAKE_TEST)
    expect(failures, bundle == os.path.join(first, FAKE_TEST), "fake: mirror returned %s" % bundle)
    expect_equal(failures, "fake", snapshot(os.path.join(first, TOP)), want)
    expect(failures, links_in(os.path.join(first, TOP)) == [], "fake: symlinks left in the tree")

    second_before = snapshot(second)
    for rel in (FAKE_TEST, "studio/shared/Kit.luau", "studio/shared/Far.luau", FAKE_LINKED_DIR_FILE):
        append(os.path.join(first, rel))
    with open(os.path.join(first, "studio/a/new.luau"), "wb") as f:
        f.write(WRITTEN)
    expect(failures, snapshot(repo) == repo_before, "fake: a write in a tree reached the repo")
    expect(failures, snapshot(second) == second_before, "fake: a write in a tree reached another tree")
    expect(failures, read(os.path.join(first, "studio/build/Kit.luau")) == FAKE_FILES["studio/build/Kit.luau"],
           "fake: a write to a replaced link reached its target in the same tree")


def check_fallbacks(work, failures):
    """A clone that can't be made and one that fails partway both end in the full copy, with nothing left in its way."""
    want = snapshot(os.path.join(work, "reference", TOP))
    no_clone = os.path.join(work, "no_clone")
    os.mkdir(no_clone)
    clone_tree = luau_bundle.clone_tree
    luau_bundle.clone_tree = lambda source, target: "the test refuses"
    try:
        luau_bundle.mirror(no_clone, FAKE_TEST)
    finally:
        luau_bundle.clone_tree = clone_tree
    expect_equal(failures, "no clone", snapshot(os.path.join(no_clone, TOP)), want)

    partway = os.path.join(work, "partway")
    os.mkdir(partway)
    replace_links = luau_bundle.replace_links

    def refuse(source, target):
        raise OSError(errno.EIO, "the test refuses")

    luau_bundle.replace_links = refuse
    try:
        luau_bundle.mirror(partway, FAKE_TEST)
    finally:
        luau_bundle.replace_links = replace_links
    expect_equal(failures, "failed partway", snapshot(os.path.join(partway, TOP)), want)


def check_clone_works(work, repo, failures):
    """On this repo's own volume the clone is what runs, so the suites aren't quietly back on the full copy."""
    if sys.platform != luau_bundle.CLONE_PLATFORM or os.stat(work).st_dev != os.stat(repo).st_dev:
        return
    reason = luau_bundle.clone_tree(os.path.join(repo, TOP), os.path.join(work, "cloned"))
    expect(failures, reason is None or reason == os.strerror(errno.ENOTSUP), "real: no clone: %s" % reason)


def check_real_tree(work, repo, failures):
    luau_bundle.REPO = repo
    reference = os.path.join(work, "real_reference", TOP)
    shutil.copytree(os.path.join(repo, TOP), reference)
    first, second = os.path.join(work, "real_first"), os.path.join(work, "real_second")
    os.mkdir(first)
    os.mkdir(second)
    bundle = luau_bundle.mirror(first, REAL_TEST)
    luau_bundle.mirror(second, REAL_TEST)
    skip = (BYTECODE_DIR,)
    expect_equal(failures, "real", snapshot(os.path.join(first, TOP), skip), snapshot(reference, skip))
    expect(failures, links_in(os.path.join(first, TOP)) == [], "real: symlinks left in the tree")

    repo_test, repo_link = read(os.path.join(repo, REAL_TEST)), read(os.path.join(repo, REAL_LINK_TARGET))
    append(bundle)
    append(os.path.join(first, REAL_LINK))
    expect(failures, read(os.path.join(repo, REAL_TEST)) == repo_test, "real: a write in a tree reached the repo")
    expect(failures, read(os.path.join(repo, REAL_LINK_TARGET)) == repo_link, "real: a link write reached the repo")
    expect(failures, read(os.path.join(second, REAL_TEST)) == repo_test, "real: a write reached another tree")
    expect(failures, read(os.path.join(second, REAL_LINK)) == repo_link, "real: a link write reached another tree")


def check_flags(failures):
    """Catches the default losing native code or the plain switch not reaching the flags."""
    saved = os.environ.pop(luau_bundle.PLAIN_ENV, None)
    try:
        expect(failures, luau_bundle.luau_flags() == luau_bundle.LUAU_FLAGS, "flags: the default is not LUAU_FLAGS")
        expect(failures, luau_bundle.luau_mode() == luau_bundle.MODE_NATIVE, "flags: the default mode is not native")
        os.environ[luau_bundle.PLAIN_ENV] = ""
        expect(failures, luau_bundle.luau_flags() == luau_bundle.LUAU_FLAGS, "flags: an empty switch turned plain on")
        luau_bundle.use_plain()
        expect(failures, luau_bundle.luau_flags() == luau_bundle.PLAIN_FLAGS, "flags: the switch did not turn plain on")
        expect(failures, luau_bundle.luau_mode() == luau_bundle.MODE_PLAIN, "flags: the switched mode is not plain")
    finally:
        os.environ.pop(luau_bundle.PLAIN_ENV, None)
        if saved is not None:
            os.environ[luau_bundle.PLAIN_ENV] = saved


def main():
    repo = luau_bundle.REPO
    failures = []
    work = tempfile.mkdtemp(prefix=TEMP_PREFIX)
    try:
        check_fake_tree(work, failures)
        check_fallbacks(work, failures)
        check_real_tree(work, repo, failures)
        check_clone_works(work, repo, failures)
        check_flags(failures)
    finally:
        shutil.rmtree(work)
    for failure in failures:
        print("FAIL %s" % failure)
    if failures:
        return 1
    print("PASS luau_bundle mirror")
    return 0


if __name__ == "__main__":
    sys.exit(main())
