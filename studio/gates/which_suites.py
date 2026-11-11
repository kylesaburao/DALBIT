#!/usr/bin/env python3
"""Lists the suites to run for a diff, so "the suites that read what changed" isn't guesswork. It's a suggestion that errs
toward running more, never a gate; it reads text only, and runs no luau and no suite. From the repo root:
    python3 studio/gates/which_suites.py [<base-ref>]
    python3 studio/gates/which_suites.py --files a b c

The default base is the merge-base with origin/main, and uncommitted and untracked files count. The first line printed is a
ready-to-paste run_suites.py line; then how many suites of the total, one short reason per suite, and the reminders the
diff calls for (numerics, ECLIPSE's two proofs, the Rust tools' check). When a change can't be attributed it prints the
plain run line, then "run the full suite" with the reason, then FULL_ONLY: the full run replaces the list, never runs on
top of it (the user, 2026-11-09, docs/BUILDER.md "Heavy runs" item 2), so that answer names no suites, only how many
read the change. When a Kit change narrows (below), the second line is the wider set with its own command.

A suite is what run_suites.discover() finds, and what it reads is, walked transitively:
- its command's source arguments (luau_bundle's paths, `kit`, `ls:<dir>`, `git:<ref>:<path>`);
- Luau requires: `require("./x")`, `require("../x")`, and any other form by its last name (`script.Parent.X`,
  `shared:WaitForChild("X")`), looked up beside the file, then by file stem across the repo;
- Python imports by stem, and repo paths in string literals and `os.path.join` calls;
- sh scripts' named paths, their `VAR=` expansions, and words naming a `.luau` in a folder they name.

Tiers, each included in the command: direct (the suite's command or test file is the changed file), closure (reads it
transitively), kit-field (below), folder (a read this can't name: a glob, a name built at run time, a `cp -R`, so anything
in that folder counts; those folders are listed but not walked).

Kit, by field: which_suites_kit.py maps a diff's Kit hunks to top-level blocks. A suite that takes Kit (the `kit` source,
kit_source.py, a Kit file, or a folder holding one) is listed when its closure's text names a changed block: `.X` or a
quoted "X" in Luau, the word X in Python and sh. A Python or sh file reads Kit by regex, so a changed key's name counts
for it too, and such a reader needs no block name. Otherwise it is listed for every hunk when: a hunk reaches no block, its
closure names no block at all, its Luau indexes Kit by a variable or iterates it, it reads a whole tree, or EVERY_KIT_FIELD
names it. The Kit loader and the stubs' host don't count as naming fields.

Kit, by key: when every changed Kit line is attributed to a key (which_suites_kit.py says how, with what they derive), the
run command's kit-field suites are only those whose closure's text names one of those keys, those in EVERY_KIT_FIELD, and
the readers of a block holding a comment-only hunk. The set above follows on the line `wider, if the field is read
generically`: a suite that iterates Kit or a table, or names only the block, reads the field by no name text can see. A hunk
that can't be attributed makes the set above the run command, with no wider line. The ECLIPSE proofs' reminders use the set
above either way.

Shared test infrastructure (FULL_SUITE_FILES) means the full suite, and so does a changed code or data file no suite is
found to read, since that can't be attributed. Other docs and assets say nothing. A changed file counts as read when any
suite reads it at any tier, whatever tier that suite is listed at: a test fixture its suite requires is read when the
suite's own test file changed too.

The Rust tools under RUST_TOOLS_PREFIX are checked by RUST_CHECK (fmt, clippy, test), never by run_suites: a path there
lists no suite and gives no full-suite reason, and a diff touching one prints a reminder to run RUST_CHECK.

--only matches any name containing its argument, so a selected name inside another suite's name would run that one too; the
output names any such extra. analyze() is the pure core: it takes a Tree and the changed files, for the offline test.

While a hold exists (hold.py, docs/BUILDER.md "Heavy runs" item 3), the run line leaves out each pick whose --only would
run a held suite or one that reaches a held suite (suite_reach: a suite whose closure reads another suite's own script
reaches it; run_suites.py refuses by the same closure), with a hold.LEFT_OUT line each; then the hold's line and the
landing verdict ("Landing during a hold", apply_hold): hold.VERDICT_WAITS when the diff touches a Kit file, Plan.luau,
studio/context/ or studio/build/, show data (the folders SHOW_GENERATOR's GENERATED_SINKS names, and the manifests in
NUMERICS_TOOLS) or a numerics input, or when the answer is the full suite and the hold holds a suite; else
hold.VERDICT_LANDS. The first line stays a ready run line. A hold file that can't be read is an error (exit
hold.UNREADABLE_EXIT).
"""
from __future__ import annotations

import argparse
import os
import re
import shlex
import subprocess
import sys
import json
from collections import namedtuple

sys.dont_write_bytecode = True  # this folder is under Rojo's watch: no __pycache__ beside the scripts
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import hold as holds  # noqa: E402
import run_suites  # noqa: E402
import which_suites_kit as kit_map  # noqa: E402
from kit_source import KIT_MODULES  # noqa: E402

REPO = run_suites.REPO
RUN_LINE = "python3 studio/gates/run_suites.py"
FULL_REASON = "run the full suite: "
FULL_SHARED = "shared test infrastructure changed: "
FULL_UNREAD = "no suite reads "
FULL_ONLY = ("run only the line above, once: the full run replaces any listed suites, so don't run a list of suites "
             "before it or as well")
FULL_COUNTS = "%d of %d suites read the change, not listed: the full run covers them (%s)"
ONLY = "--only"
UPSTREAM = "origin/main"
BASE_PLACEHOLDER = "<base>"

LUAU_EXT = ".luau"
PY_EXT = ".py"
SH_EXT = ".sh"
SCANNED_EXTS = (LUAU_EXT, PY_EXT, SH_EXT)
READABLE_EXTS = SCANNED_EXTS + (".json", ".md", ".txt", ".csv")
ATTRIBUTED_EXTS = SCANNED_EXTS + (".json", ".csv")  # a changed file of these that no suite reads can't be attributed
DOCS_PREFIX = "docs/"
DOCS_TOOLS = "/tools/"  # the one place under docs/ that holds code
MAX_SCAN_BYTES = 512 * 1024  # larger files are generated data: they count as read but aren't walked for reads
STEM_MATCHES_MAX = 6  # a stem this common across the repo says nothing: the read counts against the folder instead
SHORTEST_KEY = 3  # a changed key shorter than this (x, y) would match any Python file's word

TIER_DIRECT = "direct"
TIER_CLOSURE = "closure"
TIER_KIT = "kit-field"
TIER_FOLDER = "folder"
TIERS = (TIER_DIRECT, TIER_CLOSURE, TIER_KIT, TIER_FOLDER)

KIT_TOKEN = "kit"
LS_PREFIX = "ls:"
GIT_PREFIX = "git:"
PLAN_FILE = "studio/build/Plan.luau"
KIT_FORWARDER = "studio/build/KitPalette.luau"
KIT_SOURCE_FILE = "studio/gates/kit_source.py"
KIT_FILES = frozenset(KIT_MODULES) | {KIT_FORWARDER}
PALETTE_FILE = KIT_MODULES[1]
BUILD_MOCK_MODULE = "build_mock_test"
LONG_STRING_ONLY = re.compile(r"^\s*from\s+build_mock_test\s+import\s+long_string\s*(?:#.*)?$", re.M)
FULL_SUITE_FILES = frozenset({
    "studio/gates/luau_bundle.py",
    KIT_SOURCE_FILE,
    "studio/gates/run_suites.py",
    "studio/gates/machine_lock.py",
    "studio/gates/tests/build_mock_test.py",  # luau_bundle imports long_string from it
    "studio/npc/tests/kit.luau",
    "studio/npc/tests/kitload.luau",
    "studio/club/tests/KitShim.luau",
})
NOT_WALKED = frozenset(FULL_SUITE_FILES - {"studio/gates/tests/build_mock_test.py"}) | KIT_FILES | {PLAN_FILE}
EVERY_KIT_FIELD = frozenset({"club/tests/prepared_freshness.py"})  # checks Kit's whole text against the numerics' hash

NUMERICS_TOOLS = "docs/detail-notes/45-precomputed-shows/tools"
NUMERICS_MANIFEST = NUMERICS_TOOLS + "/numerics_manifest.json"
NUMERICS_DEPENDENCIES = "dependencies"
NUMERICS_README = "docs/detail-notes/45-precomputed-shows/README.md"
NUMERICS_INPUT_PART = "#"  # a manifest input "<path>#<part>" hashes part of its path's text
SHOW_GENERATOR = NUMERICS_TOOLS + "/generate.py"
SHOW_SINKS_LINE = re.compile(r"^GENERATED_SINKS\b.*$", re.M)  # the show data folders, as tools/land.sh reads them
SHOW_SINK_BASE = re.compile(r'"(studio/[^"]+)"')
SHOW_SINK_NAME = re.compile(r'"([A-Za-z]+)"')
SHOW_MANIFEST_SUFFIX = "manifest.json"
# The interim rule's folders (docs/BUILDER.md "Landing during a hold"): a branch touching one lands after the clear.
HOLD_BLOCKED_PREFIXES = ("studio/context/", "studio/build/")
NO_SINKS = "no GENERATED_SINKS line in " + SHOW_GENERATOR
UNREADABLE_INPUT = "%s (unreadable)"  # a hold blocker for a landing rule input that can't be read
NUMERICS_COMMAND = re.compile(r"^PYTHONDONTWRITEBYTECODE=1 python3 \S*generate_numerics\.py(?: --\S+)*$", re.M)
# Each proof with the dump that holds ECLIPSE's own entry points. eclipse_proofs.sh's other dump, flash_probe, is Hanmadang's
# and requires the stadium's modules, so it doesn't say what ECLIPSE runs.
PROOFS = (("studio/club/tests/show/eclipse_proofs.sh", "studio/club/tests/show/eclipse_dump.luau"),
          ("studio/club/tests/rave_golden.sh", "studio/club/tests/rave_golden.luau"))
STADIUM_DATA = ("studio/club/client/PreparedNumerics/Hanmadang", "studio/club/client/PreparedNumerics/Index.luau")
STADIUM_NOTE = " (skip if stadium-only: see the numerics README)"
RUST_TOOLS_PREFIX = "tools/rs/"
RUST_CHECK = RUST_TOOLS_PREFIX + "check.sh"

REPO_TOPS = "(?:studio|docs|plans|tools)"
SH_PATH = re.compile(r"(?<![\w/.-])" + REPO_TOPS + r"/[\w./$*{}+-]*")
SH_ASSIGN = re.compile(r"^\s*([A-Za-z_]\w*)=[\"']?([^\"'\n]*)[\"']?\s*$", re.M)
SH_VAR = re.compile(r"\$\{?([A-Za-z_]\w*)\}?")
SH_COMMENT = re.compile(r"^\s*#.*$", re.M)
SH_COPY_TREE = re.compile(r"\bcp\s+-R\s+\"?([^\s\"]+)")
WORD = re.compile(r"[A-Za-z_]\w*")
PY_LITERAL = re.compile(r"""["']([\w./*%{}$+-]{1,200})["']""")
PY_JOIN = re.compile(r"\bjoin\(([^()]*)\)")
PY_IMPORT = re.compile(r"^\s*(?:from\s+([\w.]+)\s+import\s+([\w, ]+)|import\s+([\w., ]+))", re.M)
PY_SAME_FOLDER = re.compile(r"\bjoin\(\s*(?:HERE|here|os\.path\.dirname\(__file__\))\s*,\s*[^\"'\s]")
PY_KIT_TOKEN = re.compile(r"""["']kit["']""")
PY_WHOLE_TREE = re.compile(r"\brecursive=True|\bos\.walk\(|\brglob\(|ls-files")
PLACEHOLDER_CHARS = re.compile(r"[%{}$*]")
AS_NAME = re.compile(r"\s+as\s+\w+")
SCOPE_ROOT_ALL = "studio"
REQUIRE = re.compile(r"\brequire\(((?:[^()]|\([^()]*\))*)\)")
REQUIRE_RELATIVE = re.compile(r"""["'](\.\.?/[^"']+)["']""")
LUAU_FIELD = re.compile(r"""[.](\w+)|["'](\w+)["']""")
LUAU_WHOLE_KIT = re.compile(r"(?<![\w.])[Kk]it\s*\[[^\"'\]]|\b(?:in|pairs\(|ipairs\()\s*[Kk]it\s*(?:\)|do\b)")
LUAU_COMMENT = re.compile(r"--.*")
PY_READS_KIT = re.compile(r"\bkit_(?:text|files|chunk)\b|\bKit\.luau\b|KIT_MODULES")
LUAU_MODULE_SUFFIXES = (".luau", ".client.luau", ".server.luau", ".lua", "/init.luau")


class Tree:
    """The files analyze() reads: a root folder and the repo-relative paths in it. A path is normalised through any
    symlink, so a file reached through DalbitShared's links counts as the file a diff names."""

    def __init__(self, root, files):
        self.root = root
        self.names = set(files)
        self.files = set()
        self.dirs = set()
        self.by_stem = {}
        self.texts = {}
        for path in files:
            self.files.add(path)
            parent = os.path.dirname(path)
            while parent != "" and parent not in self.dirs:
                self.dirs.add(parent)
                parent = os.path.dirname(parent)
            stem = os.path.basename(path).split(".")[0]
            self.by_stem.setdefault(stem, []).append(path)

    def real(self, path):
        """path through its symlinks, repo-relative, when it stays inside the root."""
        full = os.path.join(self.root, path)
        if not os.path.islink(full) and not any(os.path.islink(p) for p in _parents(full, self.root)):
            return os.path.normpath(path)
        resolved = os.path.relpath(os.path.realpath(full), os.path.realpath(self.root))
        return os.path.normpath(path) if resolved.startswith("..") else resolved

    def text(self, path):
        """The file's text, or "" when it's absent or too large to be anything but data. Kit's size is no limit: it's
        the one large file whose text is read."""
        if path in self.texts:
            return self.texts[path]
        text = ""
        full = os.path.join(self.root, path)
        try:
            if path in KIT_MODULES or os.path.getsize(full) <= MAX_SCAN_BYTES:
                with open(full, encoding="utf-8", errors="replace") as f:
                    text = f.read()
        except OSError:
            text = ""
        self.texts[path] = text
        return text

    def in_folder(self, folder, recursive):
        prefix = folder + "/"
        if recursive:
            return [p for p in self.files if p.startswith(prefix)]
        return [p for p in self.files if p.startswith(prefix) and "/" not in p[len(prefix):]]


def _parents(full, root):
    parent = os.path.dirname(full)
    while len(parent) > len(root):
        yield parent
        parent = os.path.dirname(parent)


Reads = namedtuple("Reads", "files folders kit")  # paths; {(folder, recursive)}; takes Kit by a token


class Reader:
    """Each file's own reads, memoised, and a suite's closure over them."""

    def __init__(self, tree):
        self.tree = tree
        self.memo = {}

    def reads(self, path):
        if path not in self.memo:
            self.memo[path] = self._scan(path)
        return self.memo[path]

    def _scan(self, path):
        if path in NOT_WALKED or not path.endswith(SCANNED_EXTS):
            return Reads(frozenset(), frozenset(), path == KIT_SOURCE_FILE)
        text = self.tree.text(path)
        if path.endswith(LUAU_EXT):
            return self._scan_luau(path, text)
        files, folders = set(), set()
        kit = self._scan_py(path, text, files, folders)
        if path.endswith(SH_EXT):
            self._scan_sh(path, text, files, folders)
        return Reads(frozenset(files), frozenset(folders), kit)

    def _by_stem(self, name, folder, want_ext=None):
        """The files a bare name means: beside the reader, else every one in the repo with that stem, unless that's too
        many to say anything (None then)."""
        for suffix in LUAU_MODULE_SUFFIXES:
            candidate = os.path.normpath(os.path.join(folder, name + suffix))
            if candidate in self.tree.files and want_ext is None:
                return [candidate]
        found = self.tree.by_stem.get(name, [])
        if want_ext is not None:
            found = [p for p in found if p.endswith(want_ext)]
        else:
            found = [p for p in found if p.endswith(READABLE_EXTS)]
        return found if 0 < len(found) <= STEM_MATCHES_MAX else None

    def _scan_luau(self, path, text):
        folder = os.path.dirname(path)
        files, folders = set(), set()
        for m in REQUIRE.finditer(text):
            expr = m.group(1)
            relative = REQUIRE_RELATIVE.search(expr)
            if relative is not None:
                files.add(self._relative_require(folder, relative.group(1)))
                continue
            names = WORD.findall(expr)
            found = self._by_stem(names[-1], folder) if names else None
            if found is None:
                folders.add((folder, False))
            else:
                files.update(found)
        return Reads(frozenset(self.tree.real(p) for p in files), frozenset(folders), False)

    def _relative_require(self, folder, relative):
        """The module a relative require means; its plain path when absent, so a deleted file still has its readers."""
        base = os.path.normpath(os.path.join(folder, relative))
        for suffix in (LUAU_EXT, ".lua", "/init.luau"):
            if base + suffix in self.tree.files:
                return base + suffix
        return base + LUAU_EXT

    def _add_path(self, literal, from_folder, files, folders, recursive):
        """Counts a path-like literal: a file, a folder, or the folder before a placeholder. False when it's no path."""
        if PLACEHOLDER_CHARS.search(literal):
            prefix = PLACEHOLDER_CHARS.split(literal)[0]
            if "/" not in prefix:
                return False
            folder = os.path.normpath(prefix.rsplit("/", 1)[0])
            deep = recursive or "**" in literal or "/" in literal[len(prefix):]
            for root in ("", from_folder):
                candidate = os.path.normpath(os.path.join(root, folder))
                if candidate in self.tree.dirs:
                    folders.add((candidate, deep))
                    return True
            return False
        for root in ("", from_folder):
            candidate = os.path.normpath(os.path.join(root, literal))
            if candidate in self.tree.files:
                files.add(self.tree.real(candidate))
                return True
            if candidate in self.tree.dirs and candidate != SCOPE_ROOT_ALL:
                folders.add((candidate, recursive))
                return True
        return False

    def _scan_py(self, path, text, files, folders):
        folder = os.path.dirname(path)
        deep = PY_WHOLE_TREE.search(text) is not None
        for join in PY_JOIN.finditer(text):
            parts = []
            for arg in join.group(1).split(","):
                arg = arg.strip()
                literal = PY_LITERAL.fullmatch(arg)
                if literal is not None:
                    parts.append(literal.group(1))
                elif parts:
                    break
            if parts:
                self._add_path("/".join(parts), folder, files, folders, deep)
        for literal in PY_LITERAL.findall(text):
            if "/" in literal or literal.endswith(READABLE_EXTS):
                if not self._add_path(literal, folder, files, folders, deep) and literal.endswith(READABLE_EXTS) \
                        and "/" not in literal:
                    found = self._by_stem(literal.split(".")[0], folder, os.path.splitext(literal)[1])
                    if found is not None:
                        files.update(self.tree.real(p) for p in found)
        if PY_SAME_FOLDER.search(text):
            folders.add((folder, False))
        if deep and "ls-files" in text:
            folders.add((SCOPE_ROOT_ALL, True))
        self._py_imports(path, text, files)
        return PY_KIT_TOKEN.search(text) is not None

    def _py_imports(self, path, text, files):
        long_string_only = LONG_STRING_ONLY.search(text) is not None
        for m in PY_IMPORT.finditer(text):
            modules = []
            if m.group(1) is not None:
                modules.append(m.group(1))
                modules.extend(AS_NAME.sub("", name).strip() for name in m.group(2).split(","))
            else:
                modules.extend(AS_NAME.sub("", name).strip() for name in m.group(3).split(","))
            for module in modules:
                if module == BUILD_MOCK_MODULE and long_string_only:
                    continue
                stem = module.split(".")[-1]
                found = self._by_stem(stem, os.path.dirname(path), PY_EXT)
                if found is not None and path not in found:
                    files.update(found)
        sibling = os.path.splitext(path)[0] + LUAU_EXT
        if path.endswith(PY_EXT) and sibling in self.tree.files:
            files.add(sibling)

    def _scan_sh(self, path, text, files, folders):
        folder = os.path.dirname(path)
        code = SH_COMMENT.sub("", text)
        values = {name: value.strip() for name, value in SH_ASSIGN.findall(code)}
        expanded = SH_VAR.sub(lambda m: values.get(m.group(1), m.group(0)), code)
        copied = {m.rstrip("/") for m in SH_COPY_TREE.findall(expanded)}
        named_dirs = {folder}
        for literal in SH_PATH.findall(expanded):
            literal = literal.rstrip(".")
            self._add_path(literal, "", files, folders, literal.rstrip("/") in copied)
            if os.path.normpath(literal) in self.tree.dirs:
                named_dirs.add(os.path.normpath(literal))
            elif PLACEHOLDER_CHARS.search(literal) and "/" in literal:
                named_dirs.add(os.path.normpath(PLACEHOLDER_CHARS.split(literal)[0].rsplit("/", 1)[0]))
        for word in set(WORD.findall(expanded)):
            for named in named_dirs:
                candidate = named + "/" + word + LUAU_EXT
                if candidate in self.tree.files:
                    files.add(candidate)

    def closure(self, roots):
        """(files read, folders) reached from roots, the folders' contents not walked."""
        seen, folders, stack = set(), set(), list(roots)
        while stack:
            path = stack.pop()
            if path in seen:
                continue
            seen.add(path)
            reads = self.reads(path)
            folders |= reads.folders
            stack.extend(p for p in reads.files if p not in seen)
        return seen, folders


Suite = namedtuple("Suite", "name roots folders takes_kit files reach_folders")


def build_suite(tree, reader, name, cmd):
    """A suite's roots from its command, and its closure."""
    roots, folders = set(), set()
    takes_kit = False
    try:
        tokens = shlex.split(cmd)
    except ValueError:
        tokens = cmd.split()
    for token in tokens:
        if token == KIT_TOKEN:
            takes_kit = True
        elif token.startswith(LS_PREFIX):
            folders.add((os.path.normpath(token[len(LS_PREFIX):]), False))
        else:
            path = token.split(":")[-1] if token.startswith(GIT_PREFIX) else token
            if path in tree.files:
                roots.add(tree.real(path))
    for literal in SH_PATH.findall(cmd):  # paths inside a `$(cat ...)` argument
        if literal.rstrip(".") in tree.files:
            roots.add(tree.real(literal.rstrip(".")))
    roots -= {run_suites.BUNDLE_RUNNER}
    files, reach = reader.closure(roots)
    return Suite(name, frozenset(roots), frozenset(folders), takes_kit, frozenset(files), frozenset(reach | folders))


def takes_kit(suite, reader):
    if suite.takes_kit or KIT_SOURCE_FILE in suite.files or suite.files & KIT_FILES:
        return True
    if any(reader.reads(p).kit for p in suite.files):
        return True
    return any(any(k == folder or k.startswith(folder + "/") for k in KIT_FILES) for folder, _ in suite.reach_folders)


def _luau_names(text):
    return {a or b for a, b in LUAU_FIELD.findall(text)}


class KitReaders:
    """Which block names each file's text gives, memoised."""

    def __init__(self, tree):
        self.tree = tree
        self.memo = {}
        self.suite_memo = {}

    def of_suite(self, suite):
        """(names, regex names, a reader of Kit's text, the first file reading Kit whole or None) over suite's closure."""
        if suite.name not in self.suite_memo:
            paths = set(suite.files)
            for folder, _ in suite.reach_folders:
                paths.update(self.tree.in_folder(folder, False))
            names, regex_names = set(), set()
            reads_text, whole_path = False, None
            for path in sorted(paths - NOT_WALKED):  # the loader and the stubs' host name Kit's fields for every suite
                file_names, whole, regex_reader = self.names(path)
                reads_text = reads_text or regex_reader
                names |= file_names
                if regex_reader:
                    regex_names |= file_names
                if whole and whole_path is None:
                    whole_path = path
            self.suite_memo[suite.name] = (names, regex_names, reads_text, whole_path)
        return self.suite_memo[suite.name]

    def names(self, path):
        """(names, whole, regex reader): the fields it names, whether it reads Kit whole, whether it reads Kit's text."""
        if path not in self.memo:
            text = self.tree.text(path)
            if path.endswith(LUAU_EXT):
                code = LUAU_COMMENT.sub("", text)
                self.memo[path] = (_luau_names(text), LUAU_WHOLE_KIT.search(code) is not None, False)
            elif path.endswith((PY_EXT, SH_EXT)):
                self.memo[path] = (set(WORD.findall(text)), False, PY_READS_KIT.search(text) is not None)
            else:
                self.memo[path] = (set(), False, False)
        return self.memo[path]


def kit_hit(suite, readers, change, all_blocks):
    """The reason this Kit-taking suite is listed for change, or None."""
    if suite.name in EVERY_KIT_FIELD:
        return "reads every Kit field"
    if change.every:
        return "a Kit change reaches no one block"
    if any(recursive for _, recursive in suite.reach_folders):
        return "reads a whole tree that holds Kit"
    names, regex_names, reads_text, whole_path = readers.of_suite(suite)
    if whole_path is not None:
        return "indexes or iterates Kit (" + whole_path + ")"
    hits = sorted(change.blocks & names)
    if hits:
        return "Kit." + ", Kit.".join(hits)
    keys = sorted(k for k in change.keys & regex_names if len(k) >= SHORTEST_KEY)
    if keys:
        return "reads Kit's text and names " + ", ".join(keys)
    if not names & all_blocks and not reads_text:
        return "takes Kit and names no block"
    return None


def field_hit(suite, readers, change):
    """The reason this Kit-taking suite is on the run command for a change that narrows, or None."""
    if suite.name in EVERY_KIT_FIELD:
        return "reads every Kit field"
    names = readers.of_suite(suite)[0]
    fields = sorted(change.fields & names)
    if fields:
        return "names " + ", ".join(fields)
    blocks = sorted(change.comment_blocks & names)
    return "Kit." + ", Kit.".join(blocks) + " (a comment-only hunk)" if blocks else None


Pick = namedtuple("Pick", "name tier reason")
# picks: the run command. wider: the whole wider set when a Kit change narrows and it holds more, else empty.
Result = namedtuple("Result", "picks total full unread kit_change extras wider wider_extras")


def _one_reason(paths):
    ordered = sorted(paths)
    more = len(ordered) - 1
    return ordered[0] + (" and %d more" % more if more > 0 else "")


def analyze(tree, suite_list, changed, kit_changes=None):
    """The suites for changed paths. suite_list is [(name, command)]; kit_changes is a KitChange for the Kit files in
    changed (None: no line ranges, so every suite that takes Kit)."""
    reader = Reader(tree)
    real_changed = {real for real in map(tree.real, changed) if not is_rust_tool(real)}  # RUST_CHECK covers those
    full = sorted(real_changed & FULL_SUITE_FILES)
    suites = [build_suite(tree, reader, name, cmd) for name, cmd in suite_list]
    kit_touched = real_changed & KIT_FILES
    plain = real_changed - KIT_FILES
    change = kit_changes if kit_changes is not None else kit_map.EVERY
    all_blocks = kit_map.block_names(_kit_text(tree))
    readers = KitReaders(tree)
    narrow = len(kit_touched) > 0 and kit_map.narrows(change)
    picks, wide_picks, read_paths = [], [], set(real_changed & FULL_SUITE_FILES)
    for suite in suites:
        wide_reason, main_reason = None, None
        if kit_touched and takes_kit(suite, reader):
            wide_reason = kit_hit(suite, readers, change, all_blocks)
            main_reason = field_hit(suite, readers, change) if narrow else wide_reason
        pick = _pick(suite, plain, main_reason, read_paths)
        wide = _pick(suite, plain, wide_reason if wide_reason is not None else main_reason, read_paths)
        if pick is not None:
            picks.append(pick)
        if wide is not None:
            wide_picks.append(wide)
    unread = sorted(p for p in plain - read_paths if _needs_a_reader(p))
    names = {s.name for s in suites}
    wider = wide_picks if len(wide_picks) > len(picks) else []
    return Result(picks, len(suites), full, unread, change if kit_touched else None, _extras(names, picks), wider,
                  _extras(names, wider))


def _extras(names, picks):
    """Suites --only would also run for picks: those whose name holds a selected name."""
    selected = {p.name for p in picks}
    return sorted(n for n in names - selected if any(s in n for s in selected))


def _needs_a_reader(path):
    if not path.endswith(ATTRIBUTED_EXTS):
        return False
    return not path.startswith(DOCS_PREFIX) or DOCS_TOOLS in path


def _kit_text(tree):
    return tree.text(KIT_MODULES[0])


def _pick(suite: Suite, plain: set[str], kit_reason: str | None,
          read_paths: set[str]) -> Pick | None:
    """The suite's pick at its first tier that holds a changed path, or None. Every changed path the suite reads at any
    tier goes into read_paths, so a fixture its closure reaches counts as read when its own test file also changed."""
    direct = plain & suite.roots
    closure = plain & suite.files
    in_folder = {p for p in plain if _under(p, suite.reach_folders)}
    read_paths |= direct | closure | in_folder
    if direct:
        return Pick(suite.name, TIER_DIRECT, _one_reason(direct))
    if closure:
        return Pick(suite.name, TIER_CLOSURE, _one_reason(closure))
    if kit_reason is not None:
        return Pick(suite.name, TIER_KIT, kit_reason)
    if in_folder:
        return Pick(suite.name, TIER_FOLDER, _one_reason(in_folder))
    return None


def _under(path, folders):
    parent = os.path.dirname(path)
    for folder, recursive in folders:
        if parent == folder or (recursive and path.startswith(folder + "/")):
            return True
    return False


def run_line(picks):
    return " ".join([RUN_LINE] + [ONLY + " " + shlex.quote(p.name) for p in picks])


def full_lines(reason: str) -> list[str]:
    """The full-suite answer: the plain run line, why, and that it replaces any list (FULL_ONLY)."""
    return [RUN_LINE, FULL_REASON + reason, FULL_ONLY]


def _counts(result: Result) -> str:
    return ", ".join("%d %s" % (sum(p.tier == t for p in result.picks), t) for t in TIERS)


def report_lines(result: Result) -> list[str]:
    """The lines to print, the run line first. A full-suite answer lists no suites: only the full run is to be run."""
    if result.full or result.unread:
        reason = FULL_SHARED + ", ".join(result.full) if result.full else FULL_UNREAD + ", ".join(result.unread)
        counts = FULL_COUNTS % (len(result.picks), result.total, _counts(result))
        return full_lines(reason) + [counts] + _kit_lines(result)
    lines = [run_line(result.picks)] if result.picks else ["no suites to run"]
    if result.wider:
        lines.append("wider, if the field is read generically: %d suites: %s" % (len(result.wider), run_line(result.wider)))
    lines.append("%d of %d suites: %s" % (len(result.picks), result.total, _counts(result)))
    lines += _kit_lines(result)
    for name in result.extras:
        lines.append("note: --only also matches " + name)
    for name in result.wider_extras:
        lines.append("note: the wider line's --only also matches " + name)
    for tier in TIERS:
        for pick in result.picks:
            if pick.tier == tier:
                lines.append("  %s %s: %s" % (tier, pick.name, pick.reason))
    return lines


def _kit_lines(result: Result) -> list[str]:
    lines: list[str] = []
    if result.kit_change is not None:
        if result.kit_change.every:
            lines.append("Kit: a change reaches no one block, so every suite that takes Kit")
        else:
            lines.append("Kit blocks changed: " + (", ".join(sorted(result.kit_change.blocks)) or "none"))
        if kit_map.narrows(result.kit_change):
            lines.append("Kit fields changed, derived ones included: " + ", ".join(sorted(result.kit_change.fields)))
    return lines


def numerics_inputs(repo: str) -> set[str]:
    """The numerics manifest's inputs, as it names them; OSError, ValueError or KeyError when it can't be read."""
    with open(os.path.join(repo, NUMERICS_MANIFEST), encoding="utf-8") as f:
        return set(json.load(f)[NUMERICS_DEPENDENCIES])


def numerics_lines(repo, changed):
    """The numerics reminder, when changed touches the manifest's inputs."""
    try:
        inputs = numerics_inputs(repo)
        with open(os.path.join(repo, NUMERICS_README), encoding="utf-8") as f:
            commands = NUMERICS_COMMAND.findall(f.read())
    except (OSError, ValueError, KeyError) as e:
        return ["which_suites: can't read the numerics inputs, so regenerate if in doubt: %r" % (e,)]
    touched = sorted(inputs & set(changed))
    if not touched:
        return []
    return ["numerics inputs changed (%s): regenerate, then check:" % _one_reason(touched)] \
        + ["  " + command for command in commands]


def proof_lines(tree, changed, kit_change, base):
    """eclipse_proofs.sh and rave_golden.sh, per the numerics README's "When these two run", when the diff touches what
    ECLIPSE's dumps read. Listed, never run. Text can't tell a Kit block's stadium fields from ECLIPSE's, so a Kit reason
    carries the README's skip; the stadium's generated numerics don't count."""
    reader = Reader(tree)
    readers = KitReaders(tree)
    all_blocks = kit_map.block_names(_kit_text(tree))
    real = {tree.real(p) for p in changed}
    code = {p for p in real - KIT_FILES if not p.startswith(STADIUM_DATA)}
    lines = []
    for script, dump in PROOFS:
        files, folders = reader.closure([dump])
        hits = sorted(code & files)
        reason = _one_reason(hits) if hits else None
        note = ""
        if reason is None and real & KIT_FILES:
            probe = Suite(script, frozenset([dump]), frozenset(), True, frozenset(files), frozenset(folders))
            change = kit_change if kit_change is not None else kit_map.EVERY
            reason = kit_hit(probe, readers, change, all_blocks)
            note = STADIUM_NOTE
        if reason is not None:
            lines.append("reminder, not run: sh %s %s (the diff touches what ECLIPSE runs: %s)%s"
                         % (script, base, reason, note))
    return lines


def is_rust_tool(path: str) -> bool:
    """True for a path under RUST_TOOLS_PREFIX, which RUST_CHECK checks instead of any suite."""
    return path.startswith(RUST_TOOLS_PREFIX)


def rust_lines(changed: set[str]) -> list[str]:
    """The RUST_CHECK reminder, when changed touches the Rust tools."""
    touched = sorted(p for p in changed if is_rust_tool(p))
    if not touched:
        return []
    return ["reminder, not run: %s (the diff touches the Rust tools: %s)" % (RUST_CHECK, _one_reason(touched))]


def show_data_prefixes(tree: Tree) -> list[str]:
    """The show data folders (SHOW_GENERATOR's GENERATED_SINKS, as tools/land.sh reads them) and the manifests beside
    it, as path prefixes; ValueError when the generator's line can't be found."""
    line = SHOW_SINKS_LINE.search(tree.text(SHOW_GENERATOR))
    base = SHOW_SINK_BASE.search(line.group(0)) if line is not None else None
    if line is None or base is None:
        raise ValueError(NO_SINKS)
    sinks = [base.group(1) + "/" + name + "/" for name in SHOW_SINK_NAME.findall(line.group(0))]
    return sinks + sorted(p for p in tree.in_folder(NUMERICS_TOOLS, False) if p.endswith(SHOW_MANIFEST_SUFFIX))


def hold_blockers(tree: Tree, changed: set[str]) -> list[str]:
    """hold.landing_blockers for changed (real paths): the Kit files, Plan.luau, HOLD_BLOCKED_PREFIXES, the numerics
    inputs and the show data. An input that can't be read blocks, named by its file."""
    files = set(KIT_FILES | {PLAN_FILE})
    prefixes = list(HOLD_BLOCKED_PREFIXES)
    unread = []
    try:
        files |= {p.split(NUMERICS_INPUT_PART)[0] for p in numerics_inputs(tree.root)}
    except (OSError, ValueError, KeyError):
        unread.append(UNREADABLE_INPUT % NUMERICS_MANIFEST)
    try:
        prefixes += show_data_prefixes(tree)
    except ValueError:
        unread.append(UNREADABLE_INPUT % SHOW_GENERATOR)
    return unread + holds.landing_blockers(changed, files, prefixes)


def suite_reach(tree: Tree, suite_list: list[tuple[str, str]], names: set[str]) -> dict[str, set[str]]:
    """For each suite of suite_list in names, the other suites it reaches: those whose own script (studio/<name>) its
    closure reads, so it runs their code. A read through a folder (Suite.reach_folders) doesn't count: it reads files,
    and would make the gate and this script's own test reach every suite."""
    reader = Reader(tree)
    scripts = {run_suites.STUDIO + "/" + name: name for name, _ in suite_list}
    reach = {}
    for name, cmd in suite_list:
        if name in names:
            files = build_suite(tree, reader, name, cmd).files
            reach[name] = {scripts[f] for f in files if f in scripts and scripts[f] != name}
    return reach


def apply_hold(result: Result, hold: holds.Hold, reach: dict[str, set[str]], names: list[str],
               blockers: list[str]) -> tuple[Result, list[str]]:
    """result without the picks whose --only would run a held suite or one reaching it (reach, from suite_reach over
    every suite those picks select), and the lines to print: a LEFT_OUT line per pick, the hold's line and the
    verdict."""
    out = holds.left_out(hold, [p.name for p in result.picks + result.wider], names, reach)
    picks = [p for p in result.picks if p.name not in out]
    wider = [p for p in result.wider if p.name not in out]
    wider = wider if len(wider) > len(picks) else []
    kept = result._replace(picks=picks, extras=_extras(set(names), picks), wider=wider,
                           wider_extras=_extras(set(names), wider))
    needs_full = len(result.full) > 0 or len(result.unread) > 0
    return kept, list(out.values()) + [hold.line(), holds.verdict(hold, needs_full, blockers)]


def hold_report(tree: Tree, suite_list: list[tuple[str, str]], result: Result,
                changed: set[str]) -> tuple[Result, list[str]]:
    """apply_hold under the hold file's hold, or result and no lines when there is none. HoldError when it can't be
    read."""
    hold = holds.read_hold()
    if hold is None:
        return result, []
    names = [name for name, _ in suite_list]
    reach = suite_reach(tree, suite_list, holds.selected_by([p.name for p in result.picks + result.wider], names))
    return apply_hold(result, hold, reach, names, hold_blockers(tree, changed))


def git(args):
    return subprocess.run(["git", *args], capture_output=True, text=True, errors="replace", cwd=REPO)


def default_base():
    result = git(["merge-base", "HEAD", UPSTREAM])
    return result.stdout.strip() if result.returncode == 0 else None


HUNK = re.compile(r"^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@", re.M)


def parse_hunks(diff):
    """([(old first, count)], [(new first, count)]) from `git diff -U0` text."""
    old, new = [], []
    for m in HUNK.finditer(diff):
        old.append((int(m.group(1)), 1 if m.group(2) is None else int(m.group(2))))
        new.append((int(m.group(3)), 1 if m.group(4) is None else int(m.group(4))))
    return old, new


def kit_change_between(base, head):
    """The KitChange of Kit's sources between base and head (None: the working tree), or EVERY if git can't say."""
    diff_args = ["diff", "-U0", base] + ([head] if head is not None else [])
    change = kit_map.NO_CHANGE
    for path in KIT_MODULES:
        diff = git(diff_args + ["--", path])
        if diff.returncode != 0:
            return kit_map.EVERY
        if diff.stdout == "":
            continue
        if path == PALETTE_FILE:
            old_ranges, new_ranges = parse_hunks(diff.stdout)
            change = kit_map.merge(change, _palette_change(path, base, head, old_ranges, new_ranges))
            continue
        change = kit_map.merge(change, _file_change(path, base, head, diff.stdout))
    return change


def _show(ref, path):
    if ref is None:
        try:
            with open(os.path.join(REPO, path), encoding="utf-8") as f:
                return f.read()
        except OSError:
            return None
    shown = git(["show", "%s:%s" % (ref, path)])
    return shown.stdout if shown.returncode == 0 else None


def _file_change(path, base, head, diff):
    old_ranges, new_ranges = parse_hunks(diff)
    old_text, new_text = _show(base, path), _show(head, path)
    if old_text is None or new_text is None:
        return kit_map.EVERY
    return kit_map.merge(kit_map.kit_change(old_text, old_ranges), kit_map.kit_change(new_text, new_ranges))


def _palette_change(path, base, head, old_ranges, new_ranges):
    """Kit.Palette's values are its own file: a change there is block Palette at the changed swatches' names, and spreads
    through Kit by those names."""
    kit_text = _show(head, KIT_MODULES[0])
    if kit_text is None:
        return kit_map.EVERY
    keys = set()
    for ref, ranges in ((base, old_ranges), (head, new_ranges)):
        text = _show(ref, path)
        if text is None:
            return kit_map.EVERY
        lines = text.split("\n")
        for first, count in ranges:
            for line in lines[max(first - 1, 0):max(first - 1, 0) + count]:
                keys.update(WORD.findall(kit_map.code_of(line))[:1])
    return kit_map.palette_change(kit_text, keys)


def changed_between(base, head):
    """Changed paths between base and head (None: the working tree, untracked files included). Renames count as a delete
    and an add."""
    args = ["diff", "--name-only", "--no-renames", base] + ([head] if head is not None else [])
    out = git(args)
    if out.returncode != 0:
        return None
    paths = set(out.stdout.splitlines())
    if head is None:
        paths.update(git(["ls-files", "--others", "--exclude-standard"]).stdout.splitlines())
    return paths


def repo_tree():
    out = git(["ls-files", "--cached", "--others", "--exclude-standard"])
    return Tree(REPO, out.stdout.splitlines())


def main():
    ap = argparse.ArgumentParser(description="List the suites to run for a diff (see the module docstring).")
    ap.add_argument("base", nargs="?", help="base ref (default: the merge-base with %s)" % UPSTREAM)
    ap.add_argument("--files", nargs="+", metavar="PATH", help="take these paths instead of a diff")
    args = ap.parse_args()
    os.chdir(REPO)
    tree = repo_tree()
    kit_change = None
    if args.files is not None:
        changed = {os.path.normpath(p) for p in args.files}
        base_label = BASE_PLACEHOLDER
    else:
        base = args.base if args.base is not None else default_base()
        if base is None:
            print("\n".join(full_lines("no merge-base with %s to diff against" % UPSTREAM)))
            return 0
        changed = changed_between(base, None)
        if changed is None:
            print("\n".join(full_lines("git can't diff against %s" % base)))
            return 0
        base_label = args.base if args.base is not None else base[:8]
        if {tree.real(p) for p in changed} & KIT_FILES:
            kit_change = kit_change_between(base, None)
    suite_list = run_suites.discover()
    result = analyze(tree, suite_list, changed, kit_change)
    real_changed = {tree.real(p) for p in changed}
    try:
        result, hold_lines = hold_report(tree, suite_list, result, real_changed)
    except holds.HoldError as e:
        print(e)
        return holds.UNREADABLE_EXIT
    for line in report_lines(result) + hold_lines + numerics_lines(REPO, real_changed) \
            + proof_lines(tree, changed, kit_change, base_label) + rust_lines(real_changed):
        print(line)
    return 0


if __name__ == "__main__":
    sys.exit(main())
