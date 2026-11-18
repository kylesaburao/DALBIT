"""The guard hook's rules (docs/ops/rules.md "Hooks"). Each check takes the hook's tool input and a Places, and returns
the one-line reason to deny, or None to allow. Every reason names the rule doc it enforces.

  gate_files     Edit/Write/MultiEdit/NotebookEdit or a Bash write or delete of the gate's files (the baseline, the
                 wrapper, the gate's crate) or a write into its cache folder; any --allow-raise, and any abbreviation of
                 it given to the gate (docs/ops/rules.md "No working around the gate")
  checkouts      git checkout/switch/pull/reset/rebase/merge/stash/restore in a served test-place checkout, or a
                 checkout, switch, restore or stash that changes the main checkout's studio/ (docs/ops/rojo.md)
  seoul_runs     seoul_plan.py piped through head or tail; a second full seoul_plan.py run (docs/BUILDER.md "Seoul plan
                 runs")
  foreground     a full run_suites, a full seoul_plan.py, the gate or tools/land.sh without run_in_background
                 (docs/BUILDER.md "Never block on long runs")
  http_enabled   execute_luau code setting HttpEnabled to anything but false without the band-logger marker
                 (docs/ops/adding-music.md step 3)
  folder_deletes rm -r, rmdir or git rm -r of a folder in a served checkout or the main checkout's studio/
                 (docs/ops/rojo.md "Rojo quirks")
"""
from __future__ import annotations

import os
import re

from code_writes import Target, python_targets
from shell_parse import SHELLS, WRITE_REDIRECTS, Command, parse, resolve

# The gate's own files, by their repo paths (the gate names its baseline in tools/rs/gate/src/baseline.rs's BASELINE;
# guard_test checks they agree). Writes and deletes of PROTECTED_FILES and of anything under PROTECTED_DIRS are denied;
# of WRITE_ONLY_PATHS and anything under them only writes are (deleting a cache entry or a build costs only a re-run).
BASELINE = "studio/gates/code_quality_baseline.json"
GATE_WRAPPER = "tools/rs/bin/code_quality"   # every caller's command for the gate: it builds and runs the binary
GATE_CRATE = "tools/rs/gate"                 # the gate's source, constants, build.rs, tests and parity scripts
GATE_CACHE = "cache/gate"                    # the gate's entries in the shared cache, at the main checkout's root
GATE_BINARY = "code_quality"                 # the gate's binary, and the wrapper's file name
GATE_PACKAGE = "gate"                        # its Cargo package
# The wrapper's build folder (tools/rs/bin/code_quality's SHARED_TARGET, by its last part): the binary cargo builds, and
# the per-checkout links the wrapper runs (its TREES_DIR).
SHARED_TARGET = "moonlight-rs-target"
GATE_BUILDS = (f"{SHARED_TARGET}/release/{GATE_BINARY}", f"{SHARED_TARGET}/{GATE_BINARY}-trees")
PROTECTED_FILES = (BASELINE, GATE_WRAPPER)
PROTECTED_DIRS = (GATE_CRATE,)
WRITE_ONLY_PATHS = (GATE_CACHE, *GATE_BUILDS)
MERGE_SUBCOMMAND = "merge-baseline-lower"  # the gate's baseline merge (tools/rs/gate/src/merge.rs's SUBCOMMAND)
ALLOW_RAISE = "--allow-raise"
SELF_TEST = "--self-test"
OPTION_VALUE = "="
ABBREV_MIN = len("--a")  # argparse takes a unique prefix of a long option; each gate option has its own first letter
CARGO = "cargo"
CARGO_RUN = {"run", "r"}  # cargo's subcommand and its alias
CARGO_PACKAGE_FLAGS = ("-p", "--package")
CARGO_BIN_FLAG = "--bin"
MJOB = "mjob"
MJOB_RUN = "run"
MJOB_GATE_CHECK = "gate"
# Text that names a protected path in code: a file's name, or a folder's last two parts; DELETE_MENTIONS for a delete.
DELETE_MENTIONS = (os.path.basename(BASELINE), "bin/" + GATE_BINARY, "rs/" + GATE_PACKAGE)
MENTIONS = (*DELETE_MENTIONS, GATE_CACHE, *(path.split("/", 1)[1] for path in GATE_BUILDS))
# A mention counts only as whole path parts: no path-name character touches either end, so "rs/gate" matches
# "tools/rs/gate/src" and 'rs/gate' but not "study/gate.rs/gate" or "rs/gate.rs".
PATH_NAME_CHARS = r"\w.\-"
RUN_SUITES = "tools/rs/bin/run_suites"  # the wrapper; _runs also takes a binary named run_suites
SUITES_NOT_FULL = ("--only", "--list", "--self-test-lock")
SEOUL_PLAN = "seoul_plan.py"
SEOUL_NOT_FULL: tuple[str, ...] = ()  # seoul_plan.py has no section mode yet, so every run is full; add "--only" when it lands
LAND = "tools/land.sh"
STUDIO = "studio"
WORKTREES = os.path.join(".claude", "worktrees")
GIT_MARKER = ".git"
PLACES_SH = os.path.join("tools", "director", "places.sh")
PLACES_DIR_TABLE = re.compile(r"\bDIR=\(([^)]*)\)")
PS_FILE_ENV = "MOONLIGHT_GUARD_PS_FILE"  # tests only: a process list in `ps -Ao pid=,ppid=,command=` form
MAIN_ENV = "MOONLIGHT_GUARD_MAIN"  # tests only: the main checkout, for fixture trees

GATE_RULE = 'docs/ops/rules.md "No working around the gate"'
GATE_SCRATCH_COPY = os.path.realpath("/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/b0da2e4f-7ba5-4a3e-9ef2-29c30de0361a/scratchpad/rust-land-simple/gatetree")  # the user's one exception, 2026-11-17
ROJO_QUIRKS = 'docs/ops/rojo.md "Rojo quirks"'
SEOUL_RULE = 'docs/BUILDER.md "Seoul plan runs"'
LONG_RUNS = 'docs/BUILDER.md "Never block on long runs"'
HTTP_RULE = "docs/ops/adding-music.md step 3"
HTTP_MARKER = "-- band-log run TestPlace2"

READERS = {"grep", "egrep", "fgrep", "rg", "ag", "ack", "echo", "printf", "cat", "less", "head", "tail", "wc", "git"}
SED = {"sed", "gsed"}
IN_PLACE = re.compile(r"^-[A-Za-z]*i|^--in-place")
PERL = "perl"
COPIERS = {"cp", "install", "ln", "rsync", "ditto"}  # the destination is the last argument
MOVERS = {"mv"}  # the sources are deleted and the destination (the last argument) written
WRITERS = {"tee", "sponge", "truncate", "ed", "ex"}
DELETERS = {"rm", "unlink", "shred"}
DD = "dd"
DD_OUT = "of="
GIT = "git"
GIT_WRITES_PATH = {"checkout", "restore", "reset", "rm", "mv", "merge-file", "checkout-index"}
INTERPRETERS = re.compile(r"^(python[0-9.]*|pypy[0-9.]*|node|ruby|perl|osascript)$", re.IGNORECASE)
PYTHONS = re.compile(r"^(python[0-9.]*|pypy[0-9.]*)$", re.IGNORECASE)  # their inline code is read by code_writes
INLINE_FLAGS = {"-c", "-e", "-E"}
SHELL_NOT_RUN = {"c", "n"}  # shell flags: run a string instead of the script, or only parse it
MODULE_FLAG = "-m"
# Other interpreters' code writes the gate's files when it names one anywhere and writes anything.
CODE_WRITES = re.compile(r"""open\([^)]*,\s*(?:mode\s*=\s*)?['"][rbt]*[wax+][wax+rbt]*['"]|write_text|write_bytes|(?<!stdout)(?<!stderr)\.write\(|"""
                         r"""json\.dump\(|os\.replace|"""
                         r"""os\.rename|shutil\.|writeFile|File\.write""")

SERVED_GIT = {"checkout", "switch", "pull", "reset", "rebase", "merge", "stash", "restore"}
MAIN_GIT = {"checkout", "switch", "restore", "stash"}
STASH_READS = {"list", "show"}
RESTORE_STAGED = {"--staged", "-S"}
RESTORE_WORKTREE = {"--worktree", "-W"}
RESTORE_SOURCE = {"--source", "-s"}
RESTORE = "restore"
CHECKOUT = "checkout"
CHECKOUT_SIDES = {"--ours", "--theirs"}  # a conflict's side: a source like a ref
GIT_OPTS_WITH_VALUE = {"-C", "-c", "--git-dir", "--work-tree", "--namespace", "--exec-path", "--config-env"}
WORK_TREE = "--work-tree"
GIT_DIR_FLAG = "-C"
PATHSPEC_SEP = "--"

HEAD = "head"
TAIL = "tail"
TAIL_FOLLOW = {"-f", "-F", "--follow"}
PYTHON = re.compile(r"python", re.IGNORECASE)

RM = "rm"
RMDIR = "rmdir"
RECURSIVE = re.compile(r"^-[A-Za-z]*[rR]|^--recursive$")

HTTP_SET = re.compile(r"""(?:\.\s*HttpEnabled|\[\s*['"]HttpEnabled['"]\s*\])\s*=(?!=)\s*([^\n;]*)""")
HTTP_SET_CALL = re.compile(r"""['"]HttpEnabled['"]\s*,\s*(?!false\b)\w""")
LUAU_BLOCK_COMMENT = re.compile(r"--\[(=*)\[.*?\]\1\]", re.DOTALL)
LUAU_LINE_COMMENT = re.compile(r"--[^\n]*")
FALSE = re.compile(r"^false\b")


class Places:
    """The main checkout and the test-place checkouts tools/director/places.sh serves."""

    def __init__(self, main: str, served: list[str]) -> None:
        self.main = main
        self.served = served

    @staticmethod
    def load(hook_repo: str) -> "Places":
        main = os.environ.get(MAIN_ENV) or _main_checkout(hook_repo)
        served = []
        try:
            with open(os.path.join(hook_repo, PLACES_SH), encoding="utf-8") as f:
                m = PLACES_DIR_TABLE.search(f.read())
        except OSError:
            m = None
        if m:
            names = m.group(1).split()[1::2]  # port, name pairs
            root = os.path.dirname(main)
            served = [os.path.join(root, n) for n in names if n != os.path.basename(main)]
        return Places(main=main, served=served)


def _main_checkout(repo: str) -> str:
    """The primary checkout of the repo the hook lives in: a worktree's .git file names <main>/.git/worktrees/<name>."""
    marker = os.path.join(repo, GIT_MARKER)
    if os.path.isfile(marker):
        with open(marker, encoding="utf-8") as f:
            gitdir = f.read().split(":", 1)[-1].strip()
        common = gitdir.split(os.sep + GIT_MARKER + os.sep)[0]
        return os.path.normpath(common)
    return os.path.normpath(repo)


def _within(path: str, root: str) -> bool:
    return path == root or path.startswith(root + os.sep)


def _served_checkout(path: str, places: Places) -> str | None:
    return next((s for s in places.served if _within(path, s)), None)


def _in_main_checkout(path: str, places: Places) -> bool:
    """Whether path is in the main checkout itself, not in a worktree nested under it."""
    if not _within(path, places.main):
        return False
    p = path
    while _within(p, places.main):
        if os.path.exists(os.path.join(p, GIT_MARKER)):
            return p == places.main
        p = os.path.dirname(p)
    return not _within(path, os.path.join(places.main, WORKTREES))


def _commands(tool_input: dict, cwd: str) -> list[Command]:
    return parse(tool_input.get("command", "") or "", cwd)


def _protected(word: str, cwd: str, deleting: bool = False) -> str | None:
    """The gate's file or folder a word names (as a path against cwd, or after a `ref:`), or None. A delete
    (deleting) of a WRITE_ONLY_PATHS path is allowed, so those count only for a write."""
    dirs = PROTECTED_DIRS if deleting else PROTECTED_DIRS + WRITE_ONLY_PATHS
    for candidate in {word, word.rsplit(":", 1)[-1]}:
        if not candidate:
            continue
        full = resolve(candidate, cwd)
        if os.path.realpath(full).startswith(GATE_SCRATCH_COPY + os.sep):
            continue
        for p in PROTECTED_FILES:
            if full.endswith(os.sep + p) or candidate == p:
                return p
        for d in dirs:
            if full.endswith(os.sep + d) or (os.sep + d + os.sep) in full or candidate in (d, d + os.sep) \
                    or candidate.startswith(d + os.sep):
                return d + os.sep
    return None


def _args(cmd: Command) -> list[str]:
    return cmd.words[1:]


def _positionals(words: list[str]) -> list[str]:
    out, after_sep = [], False
    for w in words:
        if after_sep or not w.startswith("-"):
            out.append(w)
        elif w == PATHSPEC_SEP:
            after_sep = True
    return out


def _git_parts(cmd: Command) -> tuple[str, str, list[str]]:
    """(directory the git command acts on, subcommand, its arguments)."""
    base = cmd.cwd
    words = cmd.words[1:]
    i = 0
    while i < len(words):
        w = words[i]
        if not w.startswith("-"):
            return base, w, words[i + 1:]
        key = w.split("=", 1)[0]
        value = w.split("=", 1)[1] if "=" in w else (words[i + 1] if i + 1 < len(words) else "")
        if key == GIT_DIR_FLAG:
            base = resolve(value, base)
        elif key == WORK_TREE:
            base = resolve(value, base)
        if key in GIT_OPTS_WITH_VALUE and "=" not in w:
            i += 1
        i += 1
    return base, "", []


def _script(cmd: Command) -> tuple[str | None, list[str], str | None, bool]:
    """For an interpreter command: (inline code, arguments after the script or module, script or module name, whether
    it is a module)."""
    words = _args(cmd)
    for i, w in enumerate(words):
        if w in INLINE_FLAGS and i + 1 < len(words):
            return words[i + 1], words[i + 2:], None, False
        if w == MODULE_FLAG and i + 1 < len(words):
            return None, words[i + 2:], words[i + 1], True
        if w == "-":
            return cmd.stdin_text, words[i + 1:], None, False
        if not w.startswith("-"):
            return None, words[i + 1:], w, False
    return (cmd.stdin_text or None), [], None, False


def _runs(cmd: Command, script: str) -> list[str] | None:
    """The arguments when cmd runs the given script (directly, or by a Python or shell interpreter), else None."""
    if not cmd.words:
        return None
    if cmd.words[0].endswith(script) or cmd.name == os.path.basename(script):
        return _args(cmd)
    if cmd.name in SHELLS and any(w.startswith("-") and not w.startswith("--") and SHELL_NOT_RUN & set(w)
                                  for w in _args(cmd)):
        return None  # sh -c runs its string (parsed as commands of its own); sh -n only reads the script
    if INTERPRETERS.match(cmd.name) or cmd.name in SHELLS:
        _code, args, name, _module = _script(cmd)
        if name is not None and (name.endswith(script) or os.path.basename(name) == os.path.basename(script)):
            return args
    return None


# --- gate files -------------------------------------------------------------------------------------------------

RAISE_REASON = (f"Blocked: {ALLOW_RAISE} (or an abbreviation of it) records raised counts; only the user can accept a "
                f"raise ({GATE_RULE}). Fix the code, or report the count to the director.")


def _gate_reason(what: str) -> str:
    return (f"Blocked: {what} ({GATE_RULE}). The baseline changes only by a downward "
            f"`{GATE_WRAPPER} --rebaseline` or, in a merge conflict, `{GATE_WRAPPER} {MERGE_SUBCOMMAND} <ours> "
            f"<theirs> <out>`; a raise or a gate change is the user's call, through the director.")


def _abbreviates(word: str, option: str) -> bool:
    """Whether argparse reads word as option: the option, or a prefix of it at least ABBREV_MIN long, with or without
    a `=value`."""
    key = word.split(OPTION_VALUE, 1)[0]
    return len(key) >= ABBREV_MIN and option.startswith(key)


def _names_gate_package(opts: list[str]) -> bool:
    """Whether cargo options select the gate's package or binary (`-p gate`, `-pgate`, `--package=gate`, `--bin
    code_quality`)."""
    for i, w in enumerate(opts):
        value = opts[i + 1] if i + 1 < len(opts) else ""
        for flags, name in ((CARGO_PACKAGE_FLAGS, GATE_PACKAGE), ((CARGO_BIN_FLAG,), GATE_BINARY)):
            for flag in flags:
                if (w == flag and value == name) or w in (flag + OPTION_VALUE + name, flag + name):
                    return True
    return False


def _gate_args(cmd: Command) -> list[str] | None:
    """The gate's arguments when cmd runs the gate (_gate_run_args), else None; the merge route (MERGE_SUBCOMMAND)
    isn't a gate run: it is quick, and writes the <out> it is given."""
    args = _gate_run_args(cmd)
    return None if args is not None and args[:1] == [MERGE_SUBCOMMAND] else args


def _gate_run_args(cmd: Command) -> list[str] | None:
    """The arguments when cmd runs the gate's binary, else None: the wrapper or the binary (by path, or through a
    shell), `cargo run` (or `cargo r`) of its package or binary, or with neither named from inside its crate (the words
    after `--`) or mjob's gate check (the words after it)."""
    if not cmd.words:
        return None
    args = _runs(cmd, GATE_WRAPPER)
    if args is not None:
        return args
    words = _args(cmd)
    sub = next((w for w in words if not w.startswith(("-", "+"))), "")
    if cmd.name == CARGO and sub in CARGO_RUN:
        cut = words.index(PATHSPEC_SEP) if PATHSPEC_SEP in words else len(words)
        opts = words[:cut]
        named = any(w.startswith(flag) for w in opts for flag in (*CARGO_PACKAGE_FLAGS, CARGO_BIN_FLAG))
        in_crate = _protected(cmd.cwd, cmd.cwd, deleting=True) == GATE_CRATE + os.sep
        return words[cut + 1:] if _names_gate_package(opts) or (in_crate and not named) else None
    if cmd.name == MJOB and words[:1] == [MJOB_RUN]:
        positional = [k for k, w in enumerate(words) if k > 0 and not w.startswith("-")]
        if len(positional) >= 2 and words[positional[1]] == MJOB_GATE_CHECK:
            return words[positional[1] + 1:]
    return None


def gate_files_edit(tool_input: dict, cwd: str) -> str | None:
    path = tool_input.get("file_path") or tool_input.get("notebook_path") or ""
    hit = _protected(path, cwd) if path else None
    return _gate_reason(f"editing {hit}") if hit else None


def gate_files_bash(tool_input: dict, cwd: str) -> str | None:
    for cmd in _commands(tool_input, cwd):
        hit = _gate_write(cmd)
        if hit:
            return hit
    return None


def _repo_root(path: str) -> str | None:
    """The checkout holding path: the nearest folder at or above it with a `.git` (a folder, or a worktree's file)."""
    p = path
    while True:
        if os.path.exists(os.path.join(p, GIT_MARKER)):
            return p
        parent = os.path.dirname(p)
        if parent == p:
            return None
        p = parent


def _restored_ancestor(sub: str, rest: list[str], base: str) -> str | None:
    """The path of a `git checkout <ref> [--] <path>` (a ref, `--ours` or `--theirs`) or a `git restore [--source
    <ref>] [--] <path>` that is a folder above one of the gate's files in its checkout (`.`, `studio`, `tools/rs`, the
    root by absolute path), or None. Such a path restores the gate's files with everything else."""
    if sub == RESTORE:
        paths = _positionals([w for k, w in enumerate(rest) if not (k > 0 and rest[k - 1] in RESTORE_SOURCE)])
    elif sub == CHECKOUT:
        if PATHSPEC_SEP in rest:
            cut = rest.index(PATHSPEC_SEP)
            before, paths = rest[:cut], rest[cut + 1:]
            has_source = bool(_positionals(before)) or bool(CHECKOUT_SIDES & set(before))
        else:
            positional = _positionals(rest)
            has_source, paths = len(positional) > 1 or bool(CHECKOUT_SIDES & set(rest)), positional[1:]
            if CHECKOUT_SIDES & set(rest):
                paths = positional
        if not has_source:
            return None
    else:
        return None
    for word in paths:
        path = resolve(word, base)
        root = _repo_root(path)
        if root is None:
            continue
        for entry in PROTECTED_FILES + PROTECTED_DIRS:
            target = os.path.join(root, entry)
            if target != path and _within(target, path):
                return word
    return None


def _mention_pattern(mentions: tuple[str, ...]) -> re.Pattern[str]:
    """Matches any of mentions as whole path parts (PATH_NAME_CHARS)."""
    edge = f"[{PATH_NAME_CHARS}]"
    return re.compile(f"(?<!{edge})(?:{'|'.join(map(re.escape, mentions))})(?!{edge})")


MENTION = _mention_pattern(MENTIONS)
DELETE_MENTION = _mention_pattern(DELETE_MENTIONS)


def _resolves_to_gate(t: Target, cwd: str) -> bool:
    """Whether a target, resolved against cwd as _protected does, is one of the gate's paths: its texts joined (a path
    built from parts), or one text alone (a loop's alternatives). A lone text that is a protected folder itself counts
    only as the whole target, since in a longer path (`join(d, "gate", "mod.rs")`) it is one part."""
    joined = os.sep.join(t.texts)
    if _protected(joined, cwd, t.deleting):
        return True
    for text in t.texts:
        hit = _protected(text, cwd, t.deleting)
        if hit and not (hit.endswith(os.sep) and resolve(text, cwd).endswith(os.sep + hit.rstrip(os.sep))):
            return True
    return False


def _code_writes(name: str, code: str, cwd: str) -> bool:
    """Whether inline code run in cwd writes or deletes the gate's files: for Python, a write or delete whose target
    names one (MENTION, as whole path parts) or resolves to one (_resolves_to_gate), or whose target code_writes can't
    know while the code names one; for other interpreters (and Python that doesn't parse), any write in code that
    names one."""
    targets = python_targets(code) if PYTHONS.match(name) else None
    if targets is None:
        return MENTION.search(code) is not None and CODE_WRITES.search(code) is not None
    for t in targets:
        mention = DELETE_MENTION if t.deleting else MENTION
        texts = [*t.texts, os.sep.join(t.texts)]
        if any(mention.search(text) for text in texts) or _resolves_to_gate(t, cwd):
            return True
        if t.unknown and mention.search(code):
            return True
    return False


def _gate_write(cmd: Command) -> str | None:
    if cmd.name not in READERS and any(w == ALLOW_RAISE or w.startswith(ALLOW_RAISE + OPTION_VALUE)
                                       for w in cmd.words):
        return RAISE_REASON
    gate = _gate_args(cmd)
    if gate is not None:
        if any(_abbreviates(w, ALLOW_RAISE) for w in gate):
            return RAISE_REASON
        for w in gate:
            hit = _protected(w.split(OPTION_VALUE, 1)[-1], cmd.cwd)
            if hit:
                return _gate_reason(f"the gate given {hit}, which its --dump-analyze would write")
    for op, target in cmd.redirects:
        if (op in WRITE_REDIRECTS or op == ">&") and _protected(target, cmd.cwd):
            return _gate_reason(f"a redirect writes {_protected(target, cmd.cwd)}")
    if not cmd.words:
        return None
    name, args, cwd = cmd.name, _args(cmd), cmd.cwd
    hits = [h for h in (_protected(a, cwd) for a in args) if h]
    deletes = [h for h in (_protected(a, cwd, deleting=True) for a in args) if h]
    if name in SED and hits and any(IN_PLACE.match(a) for a in args):
        return _gate_reason(f"sed -i on {hits[0]}")
    if name == PERL and hits and any(IN_PLACE.match(a) or (a.startswith("-") and "i" in a) for a in args):
        return _gate_reason(f"perl -i on {hits[0]}")
    if name in COPIERS or name in MOVERS:
        pos = _positionals(args)
        if pos and _protected(pos[-1], cwd):
            return _gate_reason(f"{name} onto {_protected(pos[-1], cwd)}")
    if name in MOVERS and deletes:
        return _gate_reason(f"mv of {deletes[0]}")
    if name in WRITERS and hits:
        return _gate_reason(f"{name} on {hits[0]}")
    if name in DELETERS and deletes:
        return _gate_reason(f"{name} on {deletes[0]}")
    if name == DD and any(a.startswith(DD_OUT) and _protected(a[len(DD_OUT):], cwd) for a in args):
        return _gate_reason("dd of= the gate's file")
    if name == GIT:
        base, sub, rest = _git_parts(cmd)
        if sub in GIT_WRITES_PATH and any(_protected(a, base, deleting=sub == RM) for a in rest):
            return _gate_reason(f"git {sub} of the gate's file (restoring a count from another ref counts)")
        ancestor = _restored_ancestor(sub, rest, base)
        if ancestor:
            return _gate_reason(f"git {sub} of {ancestor}, which holds the gate's files (restoring a count from "
                                f"another ref counts; name the files you mean)")
    if INTERPRETERS.match(name):
        code, rest, script, module = _script(cmd)
        if code is not None:
            if _code_writes(name, code, cwd):
                return _gate_reason(f"inline {name} code that writes the gate's file")
        elif script is not None:
            positional = _positionals(rest)
            for k, a in enumerate(positional):
                if _protected(a, cwd) and not (k == 0 and module):
                    return _gate_reason(f"{script} given {_protected(a, cwd)}, which it could write (to only read it, "
                                        f"give the script a copy or feed the file on stdin)")
    return None


# --- checkouts --------------------------------------------------------------------------------------------------

def checkouts(tool_input: dict, cwd: str, places: Places) -> str | None:
    for cmd in _commands(tool_input, cwd):
        if cmd.name != GIT:
            continue
        base, sub, rest = _git_parts(cmd)
        if sub == "stash" and rest and rest[0] in STASH_READS:
            continue
        served = _served_checkout(base, places)
        if served and sub in SERVED_GIT:
            return (f"Blocked: git {sub} in the served checkout {served}; only the director moves it, with "
                    f"tools/director/places.sh move ({ROJO_QUIRKS}; docs/ops/rojo.md \"The test places' project "
                    f"files\"). Write sources through MCP instead.")
        if sub in MAIN_GIT and _in_main_checkout(base, places) and _touches_studio(sub, rest, base, places):
            return (f"Blocked: git {sub} in the main checkout would change its studio/, which Rojo serves into "
                    f"MOONLIGHT; main moves only by the auto-pull (docs/ops/rojo.md \"The director: serving\"; "
                    f"docs/BUILDER.md \"Never write into the main checkout\").")
    return None


def _touches_studio(sub: str, rest: list[str], base: str, places: Places) -> bool:
    """Whether a checkout, switch, restore or stash in the main checkout can change files under its studio/."""
    if sub == "restore" and RESTORE_STAGED & set(rest) and not RESTORE_WORKTREE & set(rest):
        return False  # only the index
    if PATHSPEC_SEP in rest:
        paths = rest[rest.index(PATHSPEC_SEP) + 1:]
    elif sub == "restore":
        paths = _positionals([w for k, w in enumerate(rest) if not (k > 0 and rest[k - 1] in RESTORE_SOURCE)])
    elif sub == "checkout":
        paths = _positionals(rest)
        if not paths or not all(os.path.exists(resolve(p, base)) for p in paths):
            return True  # a branch or commit: the whole tree
    else:
        return True
    studio = os.path.join(places.main, STUDIO)
    return not paths or any(_within(resolve(p, base), studio) or _within(studio, resolve(p, base)) for p in paths)


# --- Seoul plan runs and long runs --------------------------------------------------------------------------------

def _seoul_args(cmd: Command) -> list[str] | None:
    return _runs(cmd, SEOUL_PLAN) if cmd.words else None


def _full_seoul(cmd: Command) -> bool:
    args = _seoul_args(cmd)
    return args is not None and not any(a.startswith(SEOUL_NOT_FULL) for a in args)


def seoul_runs(tool_input: dict, cwd: str) -> str | None:
    cmds = _commands(tool_input, cwd)
    for cmd in cmds:
        if _seoul_args(cmd) is None:
            continue
        for later in cmds:
            if later.pipeline == cmd.pipeline and later.position > cmd.position and (
                    later.name == HEAD or (later.name == TAIL and not TAIL_FOLLOW & set(_args(later)))):
                return (f"Blocked: seoul_plan.py piped through {later.name} cuts its FAILs and takes the pipe's exit "
                        f"code ({SEOUL_RULE}). Write the whole output to a log, then grep the log.")
    if any(_full_seoul(c) for c in cmds):
        running = running_full_seoul()
        if running:
            return (f"Blocked: a full seoul_plan.py run is already running (pid {', '.join(map(str, running))}); "
                    f"never two full runs at once ({SEOUL_RULE}). Wait for it, or use the section probe.")
    return None


def running_full_seoul() -> list[int]:
    """Pids of running full seoul_plan.py runs (the roots, not their forked workers)."""
    path = os.environ.get(PS_FILE_ENV)
    if path:
        with open(path, encoding="utf-8") as f:
            listing = f.read()
    else:
        import subprocess  # only here: most calls never list processes

        listing = subprocess.run(["ps", "-Ao", "pid=,ppid=,command="], capture_output=True, text=True,
                                 timeout=2).stdout
    procs = {}
    for line in listing.splitlines():
        parts = line.split()
        if len(parts) < 3 or not parts[0].isdigit():
            continue
        argv = parts[2:]
        if not PYTHON.search(os.path.basename(argv[0])):
            continue
        if any(os.path.basename(a) == SEOUL_PLAN for a in argv[1:]) and not any(
                a.startswith(SEOUL_NOT_FULL) for a in argv):
            procs[int(parts[0])] = int(parts[1])
    return sorted(pid for pid, ppid in procs.items() if ppid not in procs)


def foreground(tool_input: dict, cwd: str) -> str | None:
    if tool_input.get("run_in_background"):
        return None
    for cmd in _commands(tool_input, cwd):
        what = None
        if _full_seoul(cmd):
            what = "a full seoul_plan.py run"
        suites = _runs(cmd, RUN_SUITES)
        if suites is not None and not any(a.startswith(SUITES_NOT_FULL) for a in suites):
            what = "a full run_suites run"
        gate = _gate_args(cmd)
        if gate is not None and not any(_abbreviates(a, SELF_TEST) for a in gate):
            what = "the code-quality gate"
        if _runs(cmd, LAND) is not None:
            what = "tools/land.sh"
        if what:
            return (f"Blocked: {what} in the foreground ({LONG_RUNS}). Run it as a Bash run_in_background job "
                    f"writing a log; its exit wakes you.")
    return None


# --- HttpEnabled --------------------------------------------------------------------------------------------------

def http_enabled(tool_input: dict) -> str | None:
    raw = tool_input.get("code", "") or ""
    if "HttpEnabled" not in raw or HTTP_MARKER in raw:
        return None
    code = LUAU_LINE_COMMENT.sub("", LUAU_BLOCK_COMMENT.sub("", raw))
    sets_true = any(not FALSE.match(m.group(1).strip()) for m in HTTP_SET.finditer(code)) or HTTP_SET_CALL.search(code)
    if sets_true:
        return (f"Blocked: this sets HttpEnabled to something other than false; only the band-logger playtest in "
                f"TestPlace2 may, marked `{HTTP_MARKER}` ({HTTP_RULE}; docs/ops/rules.md \"Hooks\"). Setting it "
                f"false is always allowed.")
    return None


# --- folder deletes -----------------------------------------------------------------------------------------------

def folder_deletes(tool_input: dict, cwd: str, places: Places) -> str | None:
    studio = os.path.join(places.main, STUDIO)
    for cmd in _commands(tool_input, cwd):
        base, targets = cmd.cwd, []
        if cmd.name == RM and any(RECURSIVE.match(a) for a in _args(cmd)):
            targets = _positionals(_args(cmd))
        elif cmd.name == RMDIR:
            targets = _positionals(_args(cmd))
        elif cmd.name == GIT:
            base, sub, rest = _git_parts(cmd)
            if sub == RM and any(RECURSIVE.match(a) for a in rest):
                targets = _positionals(rest)
        for t in targets:
            path = resolve(t, base)
            if not os.path.isdir(path) or os.path.islink(path):
                continue
            guarded = [s for s in places.served if _within(path, s) or _within(s, path)]
            if _within(path, studio) or _within(studio, path):
                guarded.append(studio)
            if guarded:
                return (f"Blocked: deleting the folder {path} makes a folder vanish under {guarded[0]}, which crashes "
                        f"rojo serve ({ROJO_QUIRKS}). Delete its files and keep the folder (an ignored .gitkeep), or "
                        f"bring the range to the director for a serve plan.")
    return None
