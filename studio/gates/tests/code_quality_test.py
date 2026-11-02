#!/usr/bin/env python3
"""The code-quality gate (docs/ops/rules.md, "Code quality"): a per-file ratchet over every Luau file Rojo serves.

Scope: every .luau file under studio/ that git tracks, except a path with a `tests` directory segment (Rojo ignores
those). The baseline, studio/gates/code_quality_baseline.json, records per file:
  - strict:          the file starts with `--!strict` on its first line (a BOM or a blank line before it doesn't count);
  - literals:        literal-string name accesses: GetAttribute, SetAttribute, GetAttributeChangedSignal, WaitForChild,
                     FindFirstChild, FindFirstChildOfClass and the CollectionService tag calls (GetTagged, HasTag,
                     AddTag, RemoveTag, GetInstanceAddedSignal, GetInstanceRemovedSignal) whose name argument is a
                     quoted string, and `.Name == "x"` / `~=` either way round; comments and string contents don't count;
  - analyze:         `luau-lsp analyze --formatter=plain` with the Roblox type definitions pinned at
                     tools/luau/globalTypes.None.d.luau and a sourcemap that `rojo sourcemap default.project.json`
                     writes once per run (to a temp file): the diagnostics on the file's own lines (luau-lsp also
                     reports the modules the file requires; those lines and its [INFO]/[WARN] log lines don't count),
                     or "too-complex" when it reports the file too complex to typecheck (its count is then partial and
                     not ratcheted). A symlinked mirror (the DalbitShared links into studio/build) is analyzed as its
                     real file, the path the sourcemap records, so its requires resolve through the real file's
                     instance; the count is charged to the mirror's own entry and ratcheted there;
  - selene_errors, selene_warnings: selene's diagnostics with the repo's selene.toml (moonlight.yml, the Roblox
                     standard library with the rule's deprecated globals);
  - stylua_hunks:    the hunks StyLua's check mode would change with the repo's stylua.toml (hunks, not lines: one
                     reflowed call is one hunk however many lines it becomes). StyLua never runs in write mode here.
  - any_casts:       `:: any` type casts: a `::` followed directly by the type name `any` as a whole word, with or
                     without whitespace between (`x :: any`, `x::any`, `(x :: any)`, `x :: any?`, `x :: any | nil`
                     all count; `:: anything`, `:: AnyThing` and a cast to a type built around any, such as
                     `:: {any}`, don't); comments and string contents don't count.

The analyze step runs luau-lsp on batches of files: "I want the lock to compass a batch for parallelism rather than
waste trying to pipeline one script at a time" (the user, 2026-11-01). Each distinct file (a mirror and its real file
are one) goes in one of up to ANALYZE_BATCHES batches (the pool's size times ANALYZE_BATCHES_PER_SLOT, largest files
dealt first), and one luau-lsp process runs each batch, holding one slot, with a timeout of ANALYZE_TIMEOUT_S per file.
Attribution is as for a file analyzed alone: luau-lsp prints one block per file on its command line, so a sentinel
file after each file (BATCH_SENTINEL_STEM) ends its block, and each file's count is analyze_count over its own block
only; a required module's lines in another file's block are never charged to it. A batch that times out, whose
sentinels are missing or out of order, or that writes a diagnostic to stderr is analyzed again file by file (a NOTE
line says so). --per-file runs every file alone; --dump-analyze <out.json> writes each file's analyze record and
too-complex flag and exits, writing nothing else, so the two paths can be compared on one commit.

The analyze step draws on the machine-wide pool of thread slots FULL_RUN_LOCK (studio/gates/machine_lock.py), the CPU
cores minus ANALYZE_FREE_CORES, shared with every worktree's gates and run_suites.py suites: the one-shot sourcemap and
each luau-lsp process hold one slot while they run, with up to ANALYZE_WORKERS (the pool's size) at once, so two gates
share the pool. When no slot is free the gate prints `waiting for lock <path> (<free> of <size> slots free; held by
<holders>)` once, then `lock taken`. Run as a suite under run_suites.py, the gate's first slot is the one its parent
holds for it (machine_lock.LOCK_HELD_ENV), so it always progresses. Counts don't depend on it.

A normal run fails on: a file not in the baseline (record it with --rebaseline; it must be strict); a file recorded
strict that isn't; any count above its baseline; a file with a numeric analyze count that becomes too complex; a
missing tool; a file whose baseline entry lacks a count key (record it with --rebaseline); a failed tool run, never
read as zero diagnostics: a file whose luau-lsp run exits nonzero or logs an [ERROR] (luau-lsp exits 0 when it reports
diagnostics; a failed batch is analyzed file by file, so the failure names the file), or a selene run that exits
nonzero with no diagnostic, is killed by a signal, writes to stderr or writes a line that isn't JSON (selene exits 1
when it reports diagnostics, so its exit alone can't tell). Baselines only go down: a
task that migrates a file runs --rebaseline in the same commit.

    python3 studio/gates/tests/code_quality_test.py
    python3 studio/gates/tests/code_quality_test.py --rebaseline   [--allow-raise]
    python3 studio/gates/tests/code_quality_test.py --self-test
    python3 studio/gates/tests/code_quality_test.py --dump-analyze <out.json> [--per-file]

--rebaseline only ever lowers the baseline: counts go down and strict goes from false to true. It writes nothing and
fails if any count rose, if a new file isn't strict or has any non-zero count (a new file starts at 0: recording its
debt would make the debt the baseline), or if any file failed to measure. On success it prints a RATCHET DOWN ONLY
line listing what went down. Deleted files are removed. A count key an entry lacks is filled from
the measured count and printed as a FILLED line, never changing a key the entry has: when the key is absent from every
entry in scope (a count newly added to the gate), each entry is filled whatever its count, the one case where
--rebaseline records a non-zero count the baseline did not hold; when other entries have the key, an entry is filled
only at 0, and a non-zero count fails as a new file's debt does (a new file starts at 0).
--allow-raise (only with --rebaseline) records the tree as it is, raises and non-strict new files included. Only the
user may accept a raise (CLAUDE.md "Gate tampering is forbidden"), so every run with it prints a GATE TAMPERING
WARNING to stdout and stderr at the start, beside each raise and at the end. Run from the repo root.
"""
import argparse
import concurrent.futures
import contextlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
sys.path.insert(0, os.path.dirname(HERE))  # studio/gates, for machine_lock
from machine_lock import FULL_RUN_LOCK, LOCK_HELD_ENV, Pool, held_by_ancestor, inherited_slots, pool_size  # noqa: E402

SCOPE_ROOT = "studio"
SCOPE_EXT = ".luau"
EXCLUDED_SEGMENT = "tests"
BASELINE = os.path.join("studio", "gates", "code_quality_baseline.json")
STRICT_DIRECTIVE = "--!strict"

STRICT = "strict"
LITERALS = "literals"
ANALYZE = "analyze"
SELENE_ERRORS = "selene_errors"
SELENE_WARNINGS = "selene_warnings"
STYLUA_HUNKS = "stylua_hunks"
ANY_CASTS = "any_casts"
COUNTS = (LITERALS, ANALYZE, SELENE_ERRORS, SELENE_WARNINGS, STYLUA_HUNKS, ANY_CASTS)
TOO_COMPLEX = "too-complex"

ANALYZE_TOOL = "luau-lsp"
ANALYZE_ARGS = ["analyze", "--formatter=plain"]
ANALYZE_DEFS = os.path.join(REPO, "tools", "luau", "globalTypes.None.d.luau")
ANALYZE_DEFS_FLAG = "--defs="
ANALYZE_SOURCEMAP_FLAG = "--sourcemap="
# luau-lsp names a file mapped in the sourcemap by its absolute path then " [instance path]", and an unmapped one by
# its path relative to the working directory then ":".
ANALYZE_MAPPED_SUFFIX = " ["
ANALYZE_UNMAPPED_SUFFIX = ":"
SOURCEMAP_TOOL = "rojo"
SOURCEMAP_PROJECT = "default.project.json"
SOURCEMAP_SUFFIX = ".json"
ANALYZE_WORKERS = pool_size()  # luau-lsp worker threads: the machine pool's size, cores minus ANALYZE_FREE_CORES
ANALYZE_TIMEOUT_S = 120  # per file (a batch gets this times its file count); the largest file (Fitout) takes seconds
# Batches per slot: more batches than workers, so a worker that finishes a light batch takes another while the heavy
# ones run (load balance); few enough that each process's load of the definitions and sourcemap is shared by many files.
ANALYZE_BATCHES_PER_SLOT = 4
ANALYZE_BATCHES = ANALYZE_WORKERS * ANALYZE_BATCHES_PER_SLOT
ANALYZE_LINE = re.compile(r"^.*?:\d+:\d+(?:-\d+)?: \([EW]\d+\) ")
ANALYZE_TOO_COMPLEX = "too complex to typecheck"
# luau-lsp prints one block per file on its command line, in order, each with the diagnostics of the modules that file
# requires. A sentinel file after each file ends its block: its unused local is always reported, as
# `<its path>:1:7-<n>: (W0) LocalUnused: ...`, so its line marks where the block ends.
BATCH_SENTINEL_STEM = "MoonlightAnalyzeEnd"
BATCH_SENTINEL_SOURCE = "local moonlightAnalyzeEnd{index} = 1\n"
BATCH_SENTINEL_LINE = re.compile(r"(?:^|/)" + BATCH_SENTINEL_STEM + r"(\d+)" + re.escape(SCOPE_EXT) + r":\d+:\d+")
BATCH_FALLBACK = "NOTE analyze batch of {count} files from {first} analyzed file by file: {why}"
BATCH_TIMED_OUT = "the batch timed out after {seconds} s"
BATCH_STDERR_DIAGNOSTIC = "luau-lsp wrote a diagnostic to stderr, which has no sentinels to place it by file"
BATCH_SENTINELS_MISSING = "its output's sentinels are missing or out of order"
BATCH_RUN_FAILED = "the luau-lsp run failed ({why})"
# A failed luau-lsp run: luau-lsp exits 0 whether or not it reports diagnostics, so a nonzero exit (a missing file, a
# bad argument, a crash; negative for a signal) is a failure, and so is an [ERROR] log line on stderr (an unreadable
# definitions file, which it reports and then analyzes without). Such a file's record is ANALYZE_FAILED + the reason.
ANALYZE_ERROR_LOG = "[ERROR]"
ANALYZE_FAILED = "luau-lsp failed: "
DUMP_ANALYZE = "analyze"
DUMP_TOO_COMPLEX = "too_complex"

SELENE_TOOL = "selene"
SELENE_CONFIG = "selene.toml"
SELENE_ERROR_SEVERITY = "Error"
SELENE_DIAGNOSTIC = "Diagnostic"
SELENE_PARSE_ERROR = "parse_error"
# selene exits 1 both when it reports diagnostics and when it fails (a bad config or std, an unreadable file), so a
# failed run is one with a nonzero exit and no diagnostic, a signal, any stderr line or a stdout line that isn't JSON.
SELENE_NO_DIAGNOSTICS = "exited {code} with no diagnostics"
SELENE_SIGNAL = "killed by signal {signal}"
SELENE_STDERR = "wrote to stderr: {line}"
SELENE_NOT_JSON = "wrote a line that isn't JSON: {line}"
STYLUA_TOOL = "stylua"
STYLUA_CONFIG = "stylua.toml"
TOOL_TIMEOUT_S = 600  # selene's and StyLua's one run over every file

INSTALL = {
    ANALYZE_TOOL: "install luau-lsp 1.70.1 (the macOS zip from github.com/JohnnyMorganz/luau-lsp releases) to "
                  "~/.local/bin/luau-lsp, on PATH; it pairs with tools/luau/globalTypes.None.d.luau",
    SOURCEMAP_TOOL: "install Rojo (brew install rojo), which writes the sourcemap luau-lsp reads",
    SELENE_TOOL: "install selene (brew install selene)",
    STYLUA_TOOL: "install StyLua (brew install stylua)",
}

# Methods whose first argument is a name (an attribute, a child, a class or a tag).
NAME_METHODS = {
    "GetAttribute", "SetAttribute", "GetAttributeChangedSignal",
    "WaitForChild", "FindFirstChild", "FindFirstChildOfClass",
    "GetTagged", "GetInstanceAddedSignal", "GetInstanceRemovedSignal",
}
# Tag methods called both ways: inst:HasTag("T") and CollectionService:HasTag(inst, "T").
TAG_METHODS = {"HasTag", "AddTag", "RemoveTag"}
NAME_FIELD = "Name"
COMPARISONS = {"==", "~="}
CAST = "::"
ANY_TYPE = "any"

# token kinds
NAME, STRING, LONG, OTHER = "name", "string", "long", "other"


def long_bracket(src, i):
    """The level of a long bracket opening at i ([[, [=[, ...), or -1."""
    if src[i] != "[":
        return -1
    j = i + 1
    while j < len(src) and src[j] == "=":
        j += 1
    return j - i - 1 if j < len(src) and src[j] == "[" else -1


def skip_long(src, i, level):
    """The index after the long bracket opening at i with this level closes (or the end)."""
    close = "]" + "=" * level + "]"
    end = src.find(close, i + level + 2)
    return len(src) if end < 0 else end + len(close)


def tokens(src):
    """Luau tokens as (kind, text): names, quoted strings (their contents), long strings, and every other symbol.
    Comments and whitespace are dropped; an interpolated `string` is one LONG token (its contents never count)."""
    out = []
    i, n = 0, len(src)
    while i < n:
        c = src[i]
        if c.isspace():
            i += 1
        elif src.startswith("--", i):
            level = long_bracket(src, i + 2) if i + 2 < n else -1
            if level >= 0:
                i = skip_long(src, i + 2, level)
            else:
                end = src.find("\n", i)
                i = n if end < 0 else end
        elif c == "[" and long_bracket(src, i) >= 0:
            j = skip_long(src, i, long_bracket(src, i))
            out.append((LONG, src[i:j]))
            i = j
        elif c in "\"'`":
            j = i + 1
            text = []
            while j < n and src[j] != c and (c == "`" or src[j] != "\n"):
                if src[j] == "\\" and j + 1 < n:
                    text.append(src[j:j + 2])
                    j += 2
                else:
                    text.append(src[j])
                    j += 1
            out.append((LONG if c == "`" else STRING, "".join(text)))
            i = j + 1
        elif c.isalpha() or c == "_":
            j = i + 1
            while j < n and (src[j].isalnum() or src[j] == "_"):
                j += 1
            out.append((NAME, src[i:j]))
            i = j
        elif c.isdigit() or (c == "." and i + 1 < n and src[i + 1].isdigit()):
            j = i + 1
            while j < n and (src[j].isalnum() or src[j] in "._" or (src[j] in "+-" and src[j - 1] in "eEpP")):
                j += 1
            out.append((OTHER, src[i:j]))
            i = j
        else:
            for op in ("...", "..", "==", "~=", "<=", ">=", "::", "->", "//"):
                if src.startswith(op, i):
                    out.append((OTHER, op))
                    i += len(op)
                    break
            else:
                out.append((OTHER, c))
                i += 1
    return out


def second_argument(toks, i):
    """The token starting the second argument of the call whose '(' is at i, or None."""
    depth = 0
    for j in range(i, len(toks)):
        kind, text = toks[j]
        if kind != OTHER:
            continue
        if text in "([{":
            depth += 1
        elif text in ")]}":
            depth -= 1
            if depth == 0:
                return None
        elif text == "," and depth == 1:
            return toks[j + 1] if j + 1 < len(toks) else None
    return None


def chain_ends_in_name(toks, j):
    """Whether the expression starting at token j is a name chain (a.b[c].Name) whose last field is Name."""
    if j >= len(toks) or toks[j][0] != NAME:
        return False
    last = toks[j][1]
    j += 1
    while j < len(toks):
        kind, text = toks[j]
        if text == "." and kind == OTHER and j + 1 < len(toks) and toks[j + 1][0] == NAME:
            last = toks[j + 1][1]
            j += 2
        elif text == "[" and kind == OTHER:
            depth = 0
            while j < len(toks):
                if toks[j] == (OTHER, "["):
                    depth += 1
                elif toks[j] == (OTHER, "]"):
                    depth -= 1
                    if depth == 0:
                        break
                j += 1
            last = None
            j += 1
        else:
            break
    following = toks[j][1] if j < len(toks) and toks[j][0] == OTHER else None
    return last == NAME_FIELD and following not in (":", "(")


def count_literals(src):
    """The file's literal-string name accesses (the module docstring lists them)."""
    toks = tokens(src)
    count = 0
    for i, (kind, text) in enumerate(toks):
        if kind == NAME and i >= 1 and toks[i - 1] == (OTHER, ":") and (text in NAME_METHODS or text in TAG_METHODS):
            nxt = toks[i + 1] if i + 1 < len(toks) else None
            if nxt is not None and nxt[0] == STRING:  # inst:WaitForChild"X"
                count += 1
            elif nxt == (OTHER, "("):
                first = toks[i + 2] if i + 2 < len(toks) else None
                if first is not None and first[0] == STRING:
                    count += 1
                elif text in TAG_METHODS:
                    second = second_argument(toks, i + 1)
                    if second is not None and second[0] == STRING:
                        count += 1
        elif kind == OTHER and text in COMPARISONS and i >= 1:
            left = toks[i - 1]
            right = toks[i + 1] if i + 1 < len(toks) else None
            if right is not None and right[0] == STRING and left == (NAME, NAME_FIELD) and i >= 2 \
                    and toks[i - 2] == (OTHER, "."):
                count += 1
            elif left[0] == STRING and chain_ends_in_name(toks, i + 1):
                count += 1
    return count


def count_any_casts(src):
    """The file's `:: any` casts (the module docstring says which count); comments and strings are dropped by tokens."""
    toks = tokens(src)
    return sum(1 for i in range(len(toks) - 1) if toks[i] == (OTHER, CAST) and toks[i + 1] == (NAME, ANY_TYPE))


def is_strict(raw):
    """Whether the file's first line is the strict directive (bytes as read; a BOM in front means it isn't)."""
    first = raw.split(b"\n", 1)[0].rstrip()
    return first == STRICT_DIRECTIVE.encode()


def scope():
    out = subprocess.run(["git", "ls-files", "--", SCOPE_ROOT], capture_output=True, text=True, check=True).stdout
    return sorted(p for p in out.splitlines()
                  if p.endswith(SCOPE_EXT) and EXCLUDED_SEGMENT not in p.split("/")[:-1])


def own_lines(lines, path, absolute):
    """The output lines about this file itself (path as passed, absolute its absolute path)."""
    prefixes = (absolute + ANALYZE_MAPPED_SUFFIX, absolute + ANALYZE_UNMAPPED_SUFFIX, path + ANALYZE_UNMAPPED_SUFFIX)
    return [line for line in lines if line.startswith(prefixes)]


def analyze_count(lines, path, absolute):
    """The file's analyze record from luau-lsp's output lines: its own diagnostics, or TOO_COMPLEX."""
    own = own_lines(lines, path, absolute)
    if any(ANALYZE_TOO_COMPLEX in line for line in own):
        return TOO_COMPLEX
    return sum(1 for line in own if ANALYZE_LINE.match(line))


def analyze_target(path, absolute, real, repo):
    """The file luau-lsp analyzes for path, as (repo-relative path, absolute path). A symlinked mirror (real, its
    resolved absolute path, differs from absolute) is analyzed as the real file, the path Rojo's sourcemap records,
    so `script` resolves; the result is still charged to the mirror's own entry."""
    if real == absolute:
        return path, absolute
    return os.path.relpath(real, repo), real


def target_of(path):
    """analyze_target for a repo-relative path in the working tree."""
    absolute = os.path.abspath(path)
    return analyze_target(path, absolute, os.path.realpath(path) if os.path.islink(path) else absolute, REPO)


def analyze_command(sourcemap, files):
    return [ANALYZE_TOOL, *ANALYZE_ARGS, ANALYZE_DEFS_FLAG + ANALYZE_DEFS, ANALYZE_SOURCEMAP_FLAG + sourcemap, *files]


def run_failure(r):
    """Why a finished luau-lsp run failed (a nonzero exit or an [ERROR] log line on stderr), or None."""
    errors = [line.strip() for line in r.stderr.splitlines() if line.startswith(ANALYZE_ERROR_LOG)]
    if r.returncode != 0:
        detail = errors or [line.strip() for line in (r.stderr + "\n" + r.stdout).splitlines() if line.strip()][-1:]
        return f"exited {r.returncode}" + (f": {detail[0]}" if detail else "")
    return errors[0] if errors else None


def is_failed(record):
    """True when an analyze record is a failed run (ANALYZE_FAILED + its reason)."""
    return isinstance(record, str) and record.startswith(ANALYZE_FAILED)


def analyze_file(target, sourcemap, slots, runner=subprocess.run):
    """One luau-lsp process on one file, holding one slot: the analyze record of target ((path, absolute path), as
    analyze_target gives it), None when it times out, or ANALYZE_FAILED + the reason when the run failed."""
    try:
        with slots.slot():
            r = runner(analyze_command(sourcemap, [target[1]]), capture_output=True, text=True,
                       timeout=ANALYZE_TIMEOUT_S)
    except subprocess.TimeoutExpired:
        return None
    why = run_failure(r)
    if why is not None:
        return ANALYZE_FAILED + why
    return analyze_count((r.stdout + r.stderr).splitlines(), *target)


def analyze_one(path, sourcemap, slots):
    return path, analyze_file(target_of(path), sourcemap, slots)


def write_sentinels(directory, count):
    """count end-of-block sentinels in directory, each a one-line file whose unused local luau-lsp always reports."""
    paths = []
    for i in range(count):
        path = os.path.join(directory, f"{BATCH_SENTINEL_STEM}{i}{SCOPE_EXT}")
        with open(path, "w", encoding="utf-8") as f:
            f.write(BATCH_SENTINEL_SOURCE.format(index=i))
        paths.append(path)
    return paths


def batch_command(sourcemap, files, sentinels):
    """One luau-lsp command over files, each followed by its own sentinel (sentinels[i] after files[i])."""
    return analyze_command(sourcemap, [part for pair in zip(files, sentinels) for part in pair])


def split_blocks(lines, count):
    """luau-lsp's stdout lines for a batch of count files cut into one block per file: the lines before sentinel 0,
    then those between each sentinel and the next. None when the sentinels aren't 0 to count - 1 in order, each once,
    with nothing after the last (the output then can't be split by file)."""
    blocks, block = [], []
    for line in lines:
        m = BATCH_SENTINEL_LINE.search(line)
        if m is None:
            block.append(line)
            continue
        if int(m.group(1)) != len(blocks):
            return None
        blocks.append(block)
        block = []
    if len(blocks) != count or any(line.strip() for line in block):
        return None
    return blocks


def batch_records(stdout, stderr, targets):
    """({absolute path: analyze record}, None) for a batch run over targets ((path, absolute path) pairs, in command
    order), each file's record from its own block alone, exactly as analyze_count reads a run on that file alone; or
    (None, why) when the output can't be charged file by file: a diagnostic on stderr (stderr has no sentinels to place
    it in a block) or sentinels missing or out of order."""
    if any(ANALYZE_LINE.match(line) or ANALYZE_TOO_COMPLEX in line for line in stderr.splitlines()):
        return None, BATCH_STDERR_DIAGNOSTIC
    blocks = split_blocks(stdout.splitlines(), len(targets))
    if blocks is None:
        return None, BATCH_SENTINELS_MISSING
    return {t[1]: analyze_count(block, *t) for t, block in zip(targets, blocks)}, None


def analyze_batch(targets, sourcemap, slots, sentinels, runner=subprocess.run):
    """{absolute path: analyze record} for targets ((path, absolute path) pairs) from one luau-lsp process holding one
    slot, each file charged from its own block (batch_records). When the batch times out, fails (run_failure) or
    can't be split, it says so and analyzes each of its files alone (analyze_file), after freeing its slot."""
    cmd = batch_command(sourcemap, [t[1] for t in targets], sentinels)
    timeout = ANALYZE_TIMEOUT_S * len(targets)
    try:
        with slots.slot():
            r = runner(cmd, capture_output=True, text=True, timeout=timeout)
        failed = run_failure(r)
        if failed is not None:
            records, why = None, BATCH_RUN_FAILED.format(why=failed)
        else:
            records, why = batch_records(r.stdout, r.stderr, targets)
    except subprocess.TimeoutExpired:
        records, why = None, BATCH_TIMED_OUT.format(seconds=timeout)
    if records is not None:
        return records
    print(BATCH_FALLBACK.format(count=len(targets), why=why, first=targets[0][0]), flush=True)
    return {t[1]: analyze_file(t, sourcemap, slots, runner) for t in targets}


def plan_batches(targets, count, size_of):
    """targets split into at most count batches: largest first, dealt in turn, so each batch gets a similar share of
    the large files. Each target lands in exactly one batch."""
    batches = [[] for _ in range(max(1, min(count, len(targets))))]
    for i, t in enumerate(sorted(targets, key=lambda t: (-size_of(t), t[1]))):
        batches[i % len(batches)].append(t)
    return [b for b in batches if b]


def write_sourcemap(target):
    """Writes Rojo's sourcemap of the project to target; exits the run with a FAIL line if Rojo fails."""
    r = subprocess.run([SOURCEMAP_TOOL, "sourcemap", SOURCEMAP_PROJECT, "-o", target], capture_output=True,
                       text=True, timeout=TOOL_TIMEOUT_S)
    if r.returncode != 0:
        print(f"FAIL sourcemap: {SOURCEMAP_TOOL} sourcemap {SOURCEMAP_PROJECT} exited {r.returncode}: "
              f"{(r.stderr or r.stdout).strip()}")
        sys.exit(1)


def analyze(paths, per_file=False):
    """Writes the sourcemap and runs luau-lsp on paths, each process holding one slot of the machine pool
    (machine_lock) while it runs: one process per batch of files (plan_batches, up to ANALYZE_BATCHES), each distinct
    target analyzed once and charged to every path that maps to it; or with per_file one process per path."""
    slots = Pool(FULL_RUN_LOCK, inherited=inherited_slots(os.environ))
    fd, sourcemap = tempfile.mkstemp(suffix=SOURCEMAP_SUFFIX)
    os.close(fd)
    sentinel_dir = tempfile.mkdtemp()
    try:
        with slots.slot():
            write_sourcemap(sourcemap)
        with concurrent.futures.ThreadPoolExecutor(max_workers=ANALYZE_WORKERS) as pool:
            if per_file:
                return dict(pool.map(lambda p: analyze_one(p, sourcemap, slots), paths))
            targets = {p: target_of(p) for p in paths}
            batches = plan_batches(sorted(set(targets.values())), ANALYZE_BATCHES, lambda t: os.path.getsize(t[1]))
            sentinels = write_sentinels(sentinel_dir, max(len(b) for b in batches)) if batches else []
            records = {}
            for done in pool.map(lambda b: analyze_batch(b, sourcemap, slots, sentinels), batches):
                records.update(done)
            return {p: records[t[1]] for p, t in targets.items()}
    finally:
        os.remove(sourcemap)
        shutil.rmtree(sentinel_dir, ignore_errors=True)


def selene_failures(r, diagnostics, not_json):
    """Why a finished selene run failed, as a list (empty when it didn't): r the run, diagnostics how many it reported,
    not_json its stdout lines that aren't JSON."""
    errors = [SELENE_STDERR.format(line=line.strip()) for line in r.stderr.splitlines() if line.strip()]
    errors += [SELENE_NOT_JSON.format(line=line) for line in not_json]
    if r.returncode < 0:
        errors.append(SELENE_SIGNAL.format(signal=-r.returncode))
    elif r.returncode != 0 and diagnostics == 0:
        errors.append(SELENE_NO_DIAGNOSTICS.format(code=r.returncode))
    return errors


def selene(paths, runner=subprocess.run):
    """{path: [errors, warnings]} from one selene run over every file, {path: parse error} and why the run failed
    (selene_failures; the counts are then not to be trusted)."""
    r = runner([SELENE_TOOL, "--config", SELENE_CONFIG, "--display-style=Json2", "--no-summary", *paths],
               capture_output=True, text=True, timeout=TOOL_TIMEOUT_S)
    out = {p: [0, 0] for p in paths}
    unparsed = {}
    diagnostics, not_json = 0, []
    for line in r.stdout.splitlines():
        try:
            d = json.loads(line)
        except json.JSONDecodeError:
            if line.strip():
                not_json.append(line.strip())
            continue
        if d.get("type") != SELENE_DIAGNOSTIC:
            continue
        diagnostics += 1
        path = d["primary_label"]["filename"]
        if d.get("code") == SELENE_PARSE_ERROR:
            unparsed[path] = f"selene: {d['message']} at line {d['primary_label']['span']['start_line'] + 1}"
        elif path in out:
            out[path][0 if d["severity"] == SELENE_ERROR_SEVERITY else 1] += 1
    return out, unparsed, selene_failures(r, diagnostics, not_json)


def stylua(paths):
    """{path: hunks} from one StyLua check over every file (check mode only: it never writes), {path: parse error}
    and its other errors."""
    r = subprocess.run([STYLUA_TOOL, "--config-path", STYLUA_CONFIG, "--check", "--output-format=Json", *paths],
                       capture_output=True, text=True, timeout=TOOL_TIMEOUT_S)
    out = {p: 0 for p in paths}
    unparsed, errors = {}, []
    for line in (r.stdout + "\n" + r.stderr).splitlines():
        try:
            d = json.loads(line)
        except json.JSONDecodeError:
            if line.strip():
                errors.append(line.strip())
            continue
        if "file" in d and d["file"] in out:
            out[d["file"]] = len(d.get("mismatches", []))
        elif isinstance(d, list):
            for e in d:
                where = e.get("filename")
                if where in out:
                    unparsed[where] = f"stylua: {e.get('message')} at line {e.get('location', {}).get('start_line')}"
                else:
                    errors.append(json.dumps(e))
        elif d.get("type") == "error":
            errors.append(d.get("message", line))
    return out, unparsed, errors


def measure(paths, per_file=False):
    """{path: record} for the tree as it is, {path: why it doesn't parse} (its counts are then partial), the tools'
    other errors as "<tool> <error>" and {path: why its luau-lsp run failed}. per_file: analyze each file in its own
    luau-lsp process (analyze)."""
    analyzed = analyze(paths, per_file)
    failed = {p: rec for p, rec in analyzed.items() if is_failed(rec)}
    linted, unparsed, selene_errors = selene(paths)
    formatted, unformatted, stylua_errors = stylua(paths)
    unparsed.update(unformatted)
    tool_errors = [f"{SELENE_TOOL} {e}" for e in selene_errors] + [f"{STYLUA_TOOL} {e}" for e in stylua_errors]
    out = {}
    for p in paths:
        with open(p, "rb") as f:
            raw = f.read()
        src = raw.decode("utf-8", errors="replace")
        out[p] = {
            STRICT: is_strict(raw),
            LITERALS: count_literals(src),
            ANALYZE: analyzed[p],
            SELENE_ERRORS: linted[p][0],
            SELENE_WARNINGS: linted[p][1],
            STYLUA_HUNKS: formatted[p],
            ANY_CASTS: count_any_casts(src),
        }
    return out, unparsed, tool_errors, failed


def keys_absent_everywhere(base, paths):
    """The count keys absent from every baseline entry still in scope (a count newly added to the gate)."""
    entries = [base[p] for p in paths if p in base]
    return {key for key in COUNTS if entries and all(key not in rec for rec in entries)}


def missing_key_outcome(path, key, measured, rebaseline, absent_everywhere):
    """(note, failure) for a baseline entry that lacks a count key; one of the two is None.

    A normal run fails it. --rebaseline fills it from the measured count when the key is absent from every entry;
    when other entries have the key, it fills it only at 0 and otherwise fails as a new file's debt does."""
    if not rebaseline:
        return None, f"FAIL {key} {path}: not in the baseline entry (record it with --rebaseline)"
    if absent_everywhere or measured == 0:
        return f"FILLED {path} {key} {measured} (the entry lacked the key; filled from the measured count)", None
    return None, f"FAIL new-debt {path}: {NEW_FILE_DEBT} {key} {measured} (the entry lacks the key)"


def worse(key, now, old):
    """Why now is worse than old for this key, or None."""
    if key == STRICT:
        return "no longer --!strict" if old and not now else None
    if now is None:
        return f"{key} timed out"
    if key == ANALYZE and now == TOO_COMPLEX:
        return None if old == TOO_COMPLEX else f"analyze {old} -> too complex to typecheck"
    if key == ANALYZE and old == TOO_COMPLEX:
        return None
    return f"{key} {now} > baseline {old}" if now > old else None


def better(key, now, old):
    """True when now improves on old for this key (a count went down, or the file became strict)."""
    if key == STRICT:
        return bool(now) and not old
    if not isinstance(now, int) or not isinstance(old, int):
        return False
    return now < old


NEW_FILE_DEBT = "a new file starts at 0, it has"


def new_file_debt(rec):
    """What a new file carries above zero, as text, or an empty string."""
    debt = [f"{key} {rec[key]}" for key in COUNTS if rec[key] != 0]
    return ", ".join(debt)


def totals(records):
    vals = list(records.values())
    numeric = [v[ANALYZE] for v in vals if isinstance(v[ANALYZE], int)]
    return (f"{sum(v[STRICT] for v in vals)} of {len(vals)} files strict, {sum(v[LITERALS] for v in vals)} literal "
            f"accesses, {sum(numeric)} analyze diagnostics, {sum(v[ANALYZE] == TOO_COMPLEX for v in vals)} too-complex "
            f"files, {sum(v[SELENE_ERRORS] for v in vals)} selene errors, {sum(v[SELENE_WARNINGS] for v in vals)} "
            f"selene warnings, {sum(v[STYLUA_HUNKS] for v in vals)} stylua hunks, {sum(v[ANY_CASTS] for v in vals)} any casts")


def load_baseline():
    if not os.path.exists(BASELINE):
        return {}
    with open(BASELINE, encoding="utf-8") as f:
        return json.load(f)


def write_baseline(records):
    with open(BASELINE, "w", encoding="utf-8") as f:
        f.write("{\n")
        rows = sorted(records.items())
        for k, (path, rec) in enumerate(rows):
            fields = ", ".join(f"{json.dumps(key)}: {json.dumps(rec[key])}" for key in (STRICT, *COUNTS))
            f.write(f"  {json.dumps(path)}: {{{fields}}}{',' if k + 1 < len(rows) else ''}\n")
        f.write("}\n")


def missing_tools():
    return [f"FAIL tool {tool} not found: {INSTALL[tool]}" for tool in (ANALYZE_TOOL, SOURCEMAP_TOOL, SELENE_TOOL, STYLUA_TOOL)
            if shutil.which(tool) is None]


TAMPER_RULE = (
    "GATE TAMPERING WARNING: RULE VIOLATION. Circumventing, bypassing or working around the code-quality gate is "
    'forbidden (CLAUDE.md "Gate tampering is forbidden", docs/ops/rules.md "No working around the gate"). '
    "Raising a baseline count is an attempted workaround whatever the justification; only the user may accept a "
    "raise. An agent that sees this must stop, revert the baseline change and report it to the director."
)


def tamper_warning(what):
    """Prints the gate-tampering warning with what triggered it, on stdout and stderr, so it lands in any log."""
    line = f"{TAMPER_RULE} Trigger: {what}."
    print(line, flush=True)
    print(line, file=sys.stderr, flush=True)


def in_scope():
    """The files in scope, from the repo root, after checking the tools are installed (exits if one is missing)."""
    os.chdir(REPO)
    missing = missing_tools()
    if missing:
        print("\n".join(missing))
        sys.exit(1)
    paths = scope()
    print(f"{len(paths)} files in scope")
    return paths


def dump_analyze(out, per_file):
    """Writes {path: {DUMP_ANALYZE: record, DUMP_TOO_COMPLEX: flag}} for every file in scope to out (a path outside the
    repo, or relative to the caller's directory) and exits: the analyze step only, read-only on the tree and the
    baseline, so the batched and per-file paths can be compared on one commit."""
    out = os.path.abspath(out)
    paths = in_scope()
    analyzed = analyze(paths, per_file)
    with open(out, "w", encoding="utf-8") as f:
        json.dump({p: {DUMP_ANALYZE: analyzed[p], DUMP_TOO_COMPLEX: analyzed[p] == TOO_COMPLEX} for p in paths}, f,
                  indent=1, sort_keys=True)
        f.write("\n")
    print(f"wrote {out}: {len(paths)} files analyzed {'file by file' if per_file else 'in batches'}")
    failed = [p for p in paths if is_failed(analyzed[p])]
    for p in failed:
        print(f"FAIL {ANALYZE} {p}: {analyzed[p]}")
    print("DONE")
    sys.exit(1 if failed else 0)


def run(rebaseline, allow_raise, per_file=False):
    paths = in_scope()
    base = load_baseline()
    now, unparsed, tool_errors, failed = measure(paths, per_file)
    failures = [f"FAIL {e}" for e in tool_errors]
    new_keys = keys_absent_everywhere(base, paths)
    notes = []
    written = {}
    lowered = []
    for p in paths:
        rec = now[p]
        if p in unparsed or p in failed:
            why = f"parse {p}: {unparsed[p]}" if p in unparsed else f"{ANALYZE} {p}: {failed[p]}"
            failures.append(f"FAIL {why} (its baseline is kept)")
            if p in base:
                written[p] = base[p]
            continue
        if p not in base:
            if not rec[STRICT] and not allow_raise:
                failures.append(f"FAIL strict {p}: new file does not start with {STRICT_DIRECTIVE}")
            elif rebaseline:
                debt = new_file_debt(rec)
                if debt and not allow_raise:
                    failures.append(f"FAIL new-debt {p}: {NEW_FILE_DEBT} {debt}")
                    continue
                written[p] = rec
                notes.append(f"ADDED {p}")
                if not rec[STRICT]:
                    tamper_warning(f"recorded non-strict new file {p}")
                if debt:
                    tamper_warning(f"recorded new file {p} with {debt}")
            else:
                failures.append(f"FAIL new {p}: not in the baseline (record it with --rebaseline)")
            continue
        old = base[p]
        kept = dict(rec)
        missing = [key for key in COUNTS if key not in old]
        for key in missing:
            note, failure = missing_key_outcome(p, key, rec[key], rebaseline, key in new_keys)
            if note is not None:
                notes.append(note)
            if failure is not None:
                failures.append(failure)
        present = [key for key in (STRICT, *COUNTS) if key not in missing]
        lowered.extend(
            f"{p} {key} {old.get(key)} -> {rec[key]}"
            for key in present
            if better(key, rec[key], old.get(key))
        )
        for key in present:
            why = worse(key, rec[key], old.get(key))
            if why is None:
                continue
            if rebaseline and allow_raise:
                notes.append(f"RAISED {p}: {why}")
                tamper_warning(f"raised {key} in {p} ({why})")
            else:
                failures.append(f"FAIL {key} {p}: {why}")
                kept[key] = old.get(key)
        written[p] = kept
    for p in sorted(set(base) - set(paths)):
        notes.append(f"{'REMOVED' if rebaseline else 'STALE'} {p} (no longer in scope)")
    for line in notes + failures:
        print(line)
    if rebaseline and failures and not allow_raise:
        print(f"{BASELINE} NOT written: --rebaseline only lowers counts, and the failures above would not")
    elif rebaseline:
        write_baseline(written)
        print(f"wrote {BASELINE}")
        if allow_raise:
            tamper_warning(f"{BASELINE} was written with --allow-raise")
        else:
            print(f"RATCHET DOWN ONLY: no count rose and no new file carries debt; {len(lowered)} entries lowered")
            for line in lowered:
                print(f"  lowered {line}")
    print("totals: " + totals(now))
    if failures:
        print(f"{len(failures)} failures")
        sys.exit(1)
    print("ALL PASS")


SELF_TEST_COUNTS = [
    ('x:GetAttribute("A")', 1),
    ("x:SetAttribute('A', 1)", 1),
    ('x:GetAttributeChangedSignal("A"):Connect(f)', 1),
    ('x:WaitForChild("A")', 1),
    ('x:WaitForChild("A", 5)', 1),
    ('x:FindFirstChild("A")', 1),
    ('x:FindFirstChild("A", true)', 1),
    ('x:FindFirstChildOfClass("Humanoid")', 1),
    ('CollectionService:GetTagged("T")', 1),
    ('CollectionService:HasTag(x, "T")', 1),
    ('x:HasTag("T")', 1),
    ('CollectionService:AddTag(x, "T")', 1),
    ('x:AddTag("T")', 1),
    ('x:WaitForChild"A"', 1),
    ('if x.Name == "A" then end', 1),
    ("if x.Name ~= 'A' then end", 1),
    ('if "A" == x.Name then end', 1),
    ('if "A" ~= a.b[1].Name then end', 1),
    ('x:GetAttribute(ATTR.X)', 0),
    ('x:GetAttribute(name)', 0),
    ('CollectionService:HasTag(x, TAG)', 0),
    ('x:FindFirstChild([[A]])', 0),
    ('x:FindFirstChild(`A{n}`)', 0),
    ('-- x:GetAttribute("A")', 0),
    ('--[[ x:GetAttribute("A")\nx.Name == "A" ]]', 0),
    ('--[==[ x:GetAttribute("A") ]] x.Name == "A" ]==]', 0),
    ('local s = \'x:GetAttribute("A")\'', 0),
    ('local s = "x.Name == \\"A\\""', 0),
    ('local s = [[x:WaitForChild("A")]]', 0),
    ('if "A" == x.Name:lower() then end', 0),
    ('local v = (y :: any):GetAttribute("A") -- and a comment x:GetAttribute("B")', 1),
]
SELF_TEST_ANY = [
    ("local v = x :: any", 1),
    ("local v = x::any", 1),
    ("local v = (x :: any).y", 1),
    ("local v = x :: any?", 1),
    ("local v = x :: any | nil", 1),
    ("local v = (a :: any) + (b ::any)", 2),
    ("local v = x :: anything", 0),
    ("local v = x :: AnyThing", 0),
    ("local v = x :: {any}", 0),
    ("local v: any = x", 0),
    ("-- local v = x :: any", 0),
    ("--[[ local v = x :: any ]]", 0),
    ("--[==[ x :: any ]] x :: any ]==]", 0),
    ('local s = "x :: any"', 0),
    ("local s = 'x::any'", 0),
    ("local s = [[x :: any]]", 0),
    ("local s = `x :: any`", 0),
    ('local v = x :: any -- y :: any "z :: any"', 1),
]
SELF_TEST_ANALYZE_PATH = "studio/a/M.luau"
SELF_TEST_ANALYZE_ABS = "/repo/studio/a/M.luau"
SELF_TEST_ANALYZE = [
    (["/repo/studio/a/M.luau [game/S/M]:3:1-4: (W0) TypeError: x"], 1),
    (["studio/a/M.luau:3:1-4: (W0) LocalShadow: x"], 1),
    (["/repo/studio/a/M.luau:3:1: (E0) SyntaxError: x"], 1),
    (["/repo/studio/a/Other.luau [game/S/Other]:3:1-4: (W0) TypeError: x"], 0),
    (["studio/a/M.luau.bak:3:1: (W0) x", "studio/a/MM.luau:3:1: (W0) x"], 0),
    (["[INFO] Loading definitions file: @roblox", "[WARN] client does not allow", "  {any} | {|  |}"], 0),
    (["/repo/studio/a/Other.luau:1:1: (E0) CodeTooComplex: Code is too complex to typecheck!"], 0),
    (["/repo/studio/a/M.luau [game/S/M]:1:1: (E0) CodeTooComplex: Code is too complex to typecheck!"], TOO_COMPLEX),
    (["/repo/studio/a/M.luau: code is too complex to typecheck"], TOO_COMPLEX),
]
SELF_TEST_TARGET = [
    (("studio/a/M.luau", "/repo/studio/a/M.luau", "/repo/studio/a/M.luau", "/repo"),
     ("studio/a/M.luau", "/repo/studio/a/M.luau")),
    (("studio/s/Shared/M.luau", "/repo/studio/s/Shared/M.luau", "/repo/studio/a/M.luau", "/repo"),
     ("studio/a/M.luau", "/repo/studio/a/M.luau")),
    (("studio/s/Shared/B/P.luau", "/repo/studio/s/Shared/B/P.luau", "/repo/studio/a/B/P.luau", "/repo"),
     ("studio/a/B/P.luau", "/repo/studio/a/B/P.luau")),
]
SELF_TEST_STRICT = [
    (b"--!strict\nlocal x = 1\n", True),
    (b"--!strict\r\nlocal x = 1\n", True),
    (b"\n--!strict\nlocal x = 1\n", False),
    (b"\xef\xbb\xbf--!strict\n", False),
    (b"--!nonstrict\n", False),
    (b"local x = 1 --!strict\n", False),
]


def self_test_ratchet():
    """The any_casts ratchet (a rise fails, an equal or lower count passes, a new file with a cast carries debt) and
    how an entry that lacks a count key is filled or refused."""
    zero = {key: 0 for key in COUNTS}
    lacking = {k: v for k, v in zero.items() if k != ANY_CASTS}

    def filled(path, measured, rebaseline, absent_everywhere):
        note, failure = missing_key_outcome(path, ANY_CASTS, measured, rebaseline, absent_everywhere)
        return failure is None and note is not None and note.startswith(f"FILLED {path} {ANY_CASTS} {measured} ")

    def refused(path, measured, rebaseline, absent_everywhere):
        note, failure = missing_key_outcome(path, ANY_CASTS, measured, rebaseline, absent_everywhere)
        want = f"FAIL {ANY_CASTS} {path}: not in the baseline entry (record it with --rebaseline)"
        return note is None and failure == want
    cases = [
        ("any_casts rise fails", worse(ANY_CASTS, 2, 1) is not None),
        ("any_casts equal passes", worse(ANY_CASTS, 1, 1) is None),
        ("any_casts drop is better", better(ANY_CASTS, 0, 1)),
        ("new file with a cast carries debt", new_file_debt({**zero, ANY_CASTS: 1}) == f"{ANY_CASTS} 1"),
        ("new file at zero carries none", new_file_debt(zero) == ""),
        ("a key absent from every entry in scope is new",
         keys_absent_everywhere({"a": {LITERALS: 0}, "b": {LITERALS: 1}}, ["a", "b"]) == set(COUNTS) - {LITERALS}),
        ("a key missing from some entries is not new",
         keys_absent_everywhere({"a": {**zero}, "b": lacking}, ["a", "b"]) == set()),
        ("an out-of-scope entry doesn't decide",
         keys_absent_everywhere({"a": {**zero}, "b": lacking}, ["b"]) == {ANY_CASTS}),
        ("a full baseline has no new keys", keys_absent_everywhere({"a": {**zero}}, ["a"]) == set()),
        ("a key absent everywhere is filled with its count", filled("b", 3, True, True)),
        ("a partial key at 0 is filled", filled("b", 0, True, False)),
        ("a partial key above 0 is refused as new-file debt",
         missing_key_outcome("b", ANY_CASTS, 2, True, False)
         == (None, f"FAIL new-debt b: {NEW_FILE_DEBT} {ANY_CASTS} 2 (the entry lacks the key)")),
        ("a normal run refuses a missing key", refused("b", 0, False, False) and refused("b", 3, False, True)),
    ]
    for name, ok in cases:
        print(f"{'PASS' if ok else 'FAIL'} ratchet {name}")
    return len(cases), sum(not ok for _, ok in cases)


# held_by_ancestor: the analyze step skips the lock only under an ancestor's pid export (no deadlock under run_suites).
SELF_TEST_LOCK_HELD = (
    ({}, False),
    ({LOCK_HELD_ENV: "4242"}, True),
    ({LOCK_HELD_ENV: ""}, False),
    ({LOCK_HELD_ENV: "yes"}, False),
)

# Batch attribution, on luau-lsp's output shape for a batch (each file's block repeats the diagnostics of the modules it
# requires, mapped with " [instance]"; its own lines come last, unmapped): A requires B, so B's cyclic-dependency line
# shows in A's block and again in B's. A is charged its own line only; B its two own lines and the mapped line in its
# own block, as a run on B alone would give, never the copy in A's block.
SELF_TEST_BATCH_A = ("studio/a/A.luau", "/repo/studio/a/A.luau")
SELF_TEST_BATCH_B = ("studio/a/B.luau", "/repo/studio/a/B.luau")
SELF_TEST_BATCH_SENTINEL = "../../tmp/x/" + BATCH_SENTINEL_STEM + "{i}" + SCOPE_EXT + ":1:7-24: (W0) LocalUnused: v"
SELF_TEST_BATCH_DEPENDENCY = "/repo/studio/a/B.luau [game/S/B]:5:1-4: (W0) TypeError: Cyclic dependencies"
SELF_TEST_BATCH_STDOUT = [
    SELF_TEST_BATCH_DEPENDENCY,
    "  {any} | {|  |}",
    "studio/a/A.luau:3:1-4: (W0) LocalUnused: x",
    SELF_TEST_BATCH_SENTINEL.format(i=0),
    SELF_TEST_BATCH_DEPENDENCY,
    "studio/a/B.luau:7:1-4: (W0) LocalShadow: y",
    "studio/a/B.luau:8:1-4: (W0) LocalShadow: z",
    SELF_TEST_BATCH_SENTINEL.format(i=1),
]
SELF_TEST_BATCH_ALONE = {  # each file's output when analyzed alone, for the fallback
    SELF_TEST_BATCH_A[1]: ["studio/a/A.luau:3:1-4: (W0) LocalUnused: x"],
    SELF_TEST_BATCH_B[1]: [SELF_TEST_BATCH_DEPENDENCY, "studio/a/B.luau:7:1-4: (W0) LocalShadow: y",
                           "studio/a/B.luau:8:1-4: (W0) LocalShadow: z"],
}
SELF_TEST_BATCH_WANT = {SELF_TEST_BATCH_A[1]: 1, SELF_TEST_BATCH_B[1]: 3}
SELF_TEST_LOG = "[INFO] Loading definitions file: @roblox"
# The live check: two files with known diagnostics in one real luau-lsp batch. A has one type error and two unused
# locals (3); B parses badly (two syntax errors and two lints, 4). An empty sourcemap: the files require nothing.
SELF_TEST_LIVE = (("A", "--!strict\nlocal x: number = \"a\"\nlocal y = 1\n", 3), ("B", "local = \n", 4))
SELF_TEST_LIVE_SOURCEMAP = '{"name": "Game", "className": "DataModel", "children": []}'


class SelfTestSlots:
    """Stands in for a machine_lock.Pool: every slot is free at once."""

    def slot(self):
        return contextlib.nullcontext()


class SelfTestRun:
    """Stands in for subprocess.run on luau-lsp: a batch (a command with sentinels) gives batch_stdout or times out,
    a single file gives its SELF_TEST_BATCH_ALONE lines. Counts the single-file runs."""

    def __init__(self, batch_stdout=None, batch_stderr=""):
        self.batch_stdout, self.batch_stderr, self.singles = batch_stdout, batch_stderr, 0

    def __call__(self, cmd, **kwargs):
        if any(BATCH_SENTINEL_STEM in part for part in cmd):
            if self.batch_stdout is None:
                raise subprocess.TimeoutExpired(cmd, kwargs["timeout"])
            return subprocess.CompletedProcess(cmd, 0, "\n".join(self.batch_stdout), self.batch_stderr)
        self.singles += 1
        return subprocess.CompletedProcess(cmd, 0, "\n".join(SELF_TEST_BATCH_ALONE[cmd[-1]]), SELF_TEST_LOG)


def self_test_batch_fallbacks(pair, sentinels):
    """The batch's fallbacks: each case's analyze_batch result and how many files it analyzed alone."""
    def batch_of(runner):
        return analyze_batch(pair, "sm.json", SelfTestSlots(), sentinels, runner), runner.singles
    swapped = [SELF_TEST_BATCH_STDOUT[i] for i in (0, 1, 2, 7, 4, 5, 6, 3)]
    return [
        ("a batch charges each file from its own block", batch_of(SelfTestRun(SELF_TEST_BATCH_STDOUT)),
         (SELF_TEST_BATCH_WANT, 0)),
        ("a timed-out batch falls back to per-file", batch_of(SelfTestRun()), (SELF_TEST_BATCH_WANT, 2)),
        ("a batch missing a sentinel falls back to per-file", batch_of(SelfTestRun(SELF_TEST_BATCH_STDOUT[:-1])),
         (SELF_TEST_BATCH_WANT, 2)),
        ("a batch with sentinels out of order falls back to per-file", batch_of(SelfTestRun(swapped)),
         (SELF_TEST_BATCH_WANT, 2)),
        ("a batch with a diagnostic on stderr falls back to per-file",
         batch_of(SelfTestRun(SELF_TEST_BATCH_STDOUT, SELF_TEST_BATCH_ALONE[SELF_TEST_BATCH_A[1]][0])),
         (SELF_TEST_BATCH_WANT, 2)),
        ("a batch with only log lines on stderr stands", batch_of(SelfTestRun(SELF_TEST_BATCH_STDOUT, SELF_TEST_LOG)),
         (SELF_TEST_BATCH_WANT, 0)),
    ]


def self_test_batch_live():
    """One real luau-lsp batch over two temp files: (each file's record, the records of each analyzed alone, wanted),
    or None when luau-lsp isn't installed."""
    if shutil.which(ANALYZE_TOOL) is None:
        return None
    directory = os.path.realpath(tempfile.mkdtemp())
    try:
        sourcemap = os.path.join(directory, "sourcemap" + SOURCEMAP_SUFFIX)
        with open(sourcemap, "w", encoding="utf-8") as f:
            f.write(SELF_TEST_LIVE_SOURCEMAP)
        targets = []
        for name, source, _ in SELF_TEST_LIVE:
            path = os.path.join(directory, name + SCOPE_EXT)
            with open(path, "w", encoding="utf-8") as f:
                f.write(source)
            targets.append((os.path.relpath(path), path))
        sentinels = write_sentinels(directory, len(targets))
        batched = analyze_batch(targets, sourcemap, SelfTestSlots(), sentinels)
        alone = {t[1]: analyze_file(t, sourcemap, SelfTestSlots()) for t in targets}
        return batched, alone, {t[1]: want for t, (_, _, want) in zip(targets, SELF_TEST_LIVE)}
    finally:
        shutil.rmtree(directory, ignore_errors=True)


def self_test_batch():
    """Batch attribution, its fallbacks, the batch plan and one live batch; returns (cases, failures)."""
    pair = [SELF_TEST_BATCH_A, SELF_TEST_BATCH_B]
    sentinels = [f"/tmp/x/{BATCH_SENTINEL_STEM}{i}{SCOPE_EXT}" for i in range(len(pair))]
    stdout = "\n".join(SELF_TEST_BATCH_STDOUT)
    empty_first = [SELF_TEST_BATCH_SENTINEL.format(i=0)] + SELF_TEST_BATCH_STDOUT[4:]
    complex_b = SELF_TEST_BATCH_STDOUT[:4] + ["/repo/studio/a/B.luau: code is too complex to typecheck",
                                              SELF_TEST_BATCH_SENTINEL.format(i=1)]
    targets = [(f"studio/a/F{i}.luau", f"/repo/studio/a/F{i}.luau") for i in range(10)]
    plan = plan_batches(targets, 3, lambda t: int(t[0][len("studio/a/F"):-len(SCOPE_EXT)]))
    cases = [
        ("the command puts each file's sentinel after it",
         batch_command("sm.json", [t[1] for t in pair], sentinels)[-4:],
         [pair[0][1], sentinels[0], pair[1][1], sentinels[1]]),
        ("each file is charged from its own block", batch_records(stdout, SELF_TEST_LOG, pair),
         (SELF_TEST_BATCH_WANT, None)),
        ("a file with no lines gets an empty block, not the next file's",
         batch_records("\n".join(empty_first), "", pair), ({pair[0][1]: 0, pair[1][1]: 3}, None)),
        ("too complex is charged to its own file only", batch_records("\n".join(complex_b), "", pair),
         ({pair[0][1]: 1, pair[1][1]: TOO_COMPLEX}, None)),
        ("a sentinel's line is in no block", split_blocks(SELF_TEST_BATCH_STDOUT, 2)[1][-1],
         "studio/a/B.luau:8:1-4: (W0) LocalShadow: z"),
        ("sentinel 1 is not sentinel 10",
         split_blocks([SELF_TEST_BATCH_SENTINEL.format(i=0), SELF_TEST_BATCH_SENTINEL.format(i=10)], 2), None),
        ("the plan puts every target in one batch",
         sorted(t for b in plan for t in b) == sorted(targets) and len(plan) == 3, True),
        ("the plan deals the largest first, in turn", [b[0][0] for b in plan],
         ["studio/a/F9.luau", "studio/a/F8.luau", "studio/a/F7.luau"]),
        ("the plan makes no more batches than targets", len(plan_batches(targets[:2], 5, lambda t: 0)), 2),
    ]
    cases += self_test_batch_fallbacks(pair, sentinels)
    failed = 0
    for name, got, want in cases:
        ok = got == want
        failed += not ok
        print(f"{'PASS' if ok else 'FAIL'} batch {name}" + ("" if ok else f" (got {got!r}, want {want!r})"))
    live = self_test_batch_live()
    if live is None:
        print(f"SKIP batch live: {ANALYZE_TOOL} is not installed ({INSTALL[ANALYZE_TOOL]})")
        return len(cases), failed
    batched, alone, want = live
    ok = batched == alone == want
    failed += not ok
    print(f"{'PASS' if ok else 'FAIL'} batch live: two files in one luau-lsp batch get their own counts, as alone"
          + ("" if ok else f" (batch {batched}, alone {alone}, want {want})"))
    return len(cases) + 1, failed


def self_test():
    failed = 0
    for src, want in SELF_TEST_COUNTS:
        got = count_literals(src)
        ok = got == want
        failed += not ok
        print(f"{'PASS' if ok else 'FAIL'} count {want} {src!r}" + ("" if ok else f" (counted {got})"))
    for src, want in SELF_TEST_ANY:
        got = count_any_casts(src)
        ok = got == want
        failed += not ok
        print(f"{'PASS' if ok else 'FAIL'} any_casts {want} {src!r}" + ("" if ok else f" (counted {got})"))
    ratchet_total, ratchet_failed = self_test_ratchet()
    failed += ratchet_failed
    for raw, want in SELF_TEST_STRICT:
        got = is_strict(raw)
        ok = got == want
        failed += not ok
        print(f"{'PASS' if ok else 'FAIL'} strict {want} {raw!r}")
    for lines, want in SELF_TEST_ANALYZE:
        got = analyze_count(lines, SELF_TEST_ANALYZE_PATH, SELF_TEST_ANALYZE_ABS)
        ok = got == want
        failed += not ok
        print(f"{'PASS' if ok else 'FAIL'} analyze {want} {lines!r}" + ("" if ok else f" (counted {got})"))
    for environ, want in SELF_TEST_LOCK_HELD:
        got = held_by_ancestor(environ)
        ok = got == want
        failed += not ok
        print(f"{'PASS' if ok else 'FAIL'} lock held by ancestor {want} {environ!r}")
    for args, want in SELF_TEST_TARGET:
        got = analyze_target(*args)
        ok = got == want
        failed += not ok
        print(f"{'PASS' if ok else 'FAIL'} analyze target {want} {args!r}" + ("" if ok else f" (got {got})"))
    mirror = SELF_TEST_TARGET[1][1]
    mirror_lines = [f"{mirror[1]} [game/S/M]:3:1-4: (W0) TypeError: x", f"{mirror[0]}:4:1: (W0) LocalShadow: x",
                    "studio/s/Shared/M.luau:5:1: (W0) TypeError: Unknown require: unsupported path"]
    ok = analyze_count(mirror_lines, *mirror) == 2
    failed += not ok
    print(f"{'PASS' if ok else 'FAIL'} analyze a mirror counts its real file's lines, mapped and unmapped")
    batch_total, batch_failed = self_test_batch()
    failed += batch_failed
    total = (len(SELF_TEST_COUNTS) + len(SELF_TEST_ANY) + ratchet_total + len(SELF_TEST_STRICT)
             + len(SELF_TEST_ANALYZE) + len(SELF_TEST_TARGET) + 1 + len(SELF_TEST_LOCK_HELD) + batch_total)
    print(f"{total - failed} passed, {failed} failed")
    sys.exit(1 if failed else 0)


def main():
    ap = argparse.ArgumentParser(description="The code-quality ratchet (see the module docstring).")
    ap.add_argument("--rebaseline", action="store_true", help="write the baseline from the tree (counts only go down)")
    ap.add_argument("--allow-raise", action="store_true", help="with --rebaseline: record raises and non-strict new files")
    ap.add_argument("--self-test", action="store_true", help="test the counters, the ratchet and the strict check on fixtures")
    ap.add_argument("--per-file", action="store_true",
                    help="analyze each file in its own luau-lsp process instead of in batches (same counts, slower)")
    ap.add_argument("--dump-analyze", metavar="OUT_JSON",
                    help="write each file's analyze record and too-complex flag to OUT_JSON and exit; writes nothing "
                         "else (no baseline, no ratchet)")
    args = ap.parse_args()
    if args.allow_raise and not args.rebaseline:
        ap.error("--allow-raise is allowed only with --rebaseline")
    if args.dump_analyze is not None and (args.rebaseline or args.allow_raise):
        ap.error("--dump-analyze runs only the analyze step: not with --rebaseline or --allow-raise")
    if args.self_test:
        self_test()
    if args.dump_analyze is not None:
        dump_analyze(args.dump_analyze, args.per_file)
    if args.allow_raise:
        tamper_warning("--allow-raise was passed: this run records raised counts and non-strict new files")
    run(args.rebaseline, args.allow_raise, args.per_file)


if __name__ == "__main__":
    main()
