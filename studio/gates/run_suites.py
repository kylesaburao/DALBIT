#!/usr/bin/env python3
"""Runs every offline suite in the checkout, one after another from the repo root, by the command its own header gives.

A suite is a test file git tracks under a `tests` directory in studio/ (.luau, .sh or .py) whose header (the first
HEADER_LINES lines) names its command: a `-- ` or `# ` comment line starting `luau studio/`, `sh studio/` or
`python3 studio/` (with its backslash continuations), the same command on an indented line of a Python docstring, or
"Run from the repo root: <command>" on one line. A trailing `[optional args]` placeholder is dropped. Commands are
de-duplicated, and a plain `luau <test>` is left out when a discovered shell script runs that test itself (the script
prepares what the test needs). A test with no command in its header is run by another suite's script, or is a Studio
script. So a new suite joins by writing its command in its header.

It prints one line per suite, `PASS <name> (<its last output line>)` or `FAIL <name>` with the tail of its output, then
`DONE <n> passed, <m> failed` (and the known failures, KNOWN below, counted apart), and exits nonzero on a failure.
A suite's name is the path under studio/ of the script its command runs last. Run from the repo root, in the
background with a log (docs/BUILDER.md):
    python3 studio/gates/run_suites.py [--only NAME ...] [--skip NAME ...] [--list]
--only and --skip match a name or part of it (run.luau matches every run.luau).
"""
import argparse
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
STUDIO = "studio"
TESTS_SEGMENT = "tests"
GENERATED_SEGMENT = ".kitcheck"  # kit.sh's generated Kit copies
SUITE_EXTS = (".luau", ".sh", ".py")
HEADER_LINES = 60
SUITE_TIMEOUT_S = 1800
TAIL_LINES = 15
FAIL_LINE = re.compile(r"^\s*FAIL\b")

TOOLS = r"(?:luau|sh|python3)"
COMMENT_COMMAND = re.compile(r"^(?:--|#)\s+(" + TOOLS + r" studio/.*)$")
DOCSTRING_COMMAND = re.compile(r"^\s+(" + TOOLS + r" studio/.*)$")
INLINE_COMMAND = re.compile(r"Run from the repo root:\s+(" + TOOLS + r" studio/\S+)\s*$")
CONTINUATION_PREFIX = re.compile(r"^(?:--|#)?\s*")
OPTIONAL_ARGS = re.compile(r"\s*\[[^\]]*\]\s*$")
SCRIPT = re.compile(r"\bstudio/\S+\.(?:luau|sh|py)\b")
PLAIN_LUAU = re.compile(r"^luau (studio/\S+\.luau)$")

# Suites that fail on main for a reason outside this runner, by name, with the reason: they print KNOWN instead of
# FAIL and don't fail the run. A suite comes off the list the moment its fix lands.
KNOWN = {
    "gates/tests/joints_test.luau": "its header passes Plan and two Kit sources as arguments (about 1.7 MB), over "
                                    "macOS's argument limit, so luau never starts",
}


def header_command(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        lines = f.read().splitlines()[:HEADER_LINES]
    for i, line in enumerate(lines):
        m = COMMENT_COMMAND.match(line) or (path.endswith(".py") and DOCSTRING_COMMAND.match(line)) \
            or INLINE_COMMAND.search(line)
        if not m:
            continue
        parts = [m.group(1).rstrip()]
        j = i
        while parts[-1].endswith("\\") and j + 1 < len(lines):
            j += 1
            parts[-1] = parts[-1][:-1]
            parts.append(CONTINUATION_PREFIX.sub("", lines[j]).rstrip())
        return " ".join(" ".join(parts).split())
    return None


def suite_name(cmd):
    scripts = SCRIPT.findall(cmd.split("&&")[-1]) or SCRIPT.findall(cmd)
    return scripts[0][len(STUDIO) + 1:] if scripts else cmd


def discover():
    """[(name, command)] in path order."""
    out = subprocess.run(["git", "ls-files", "--", STUDIO], capture_output=True, text=True, check=True).stdout
    files = [p for p in out.splitlines()
             if p.endswith(SUITE_EXTS) and TESTS_SEGMENT in p.split("/")[:-1] and GENERATED_SEGMENT not in p.split("/")]
    commands = []
    for path in sorted(files):
        cmd = header_command(path)
        if cmd is not None:
            cmd = OPTIONAL_ARGS.sub("", cmd)
            if cmd not in commands:
                commands.append(cmd)
    scripts_run = set(s for cmd in commands for s in SCRIPT.findall(cmd) if s.endswith(".sh"))
    wrapped = set()
    for sh in scripts_run:
        if os.path.exists(sh):
            with open(sh, encoding="utf-8", errors="replace") as f:
                wrapped.update(re.findall(r"\bluau (studio/\S+\.luau)", f.read()))
    suites = []
    for cmd in commands:
        plain = PLAIN_LUAU.match(cmd)
        if plain and plain.group(1) in wrapped:
            continue
        suites.append((suite_name(cmd), cmd))
    return suites


def run_suite(name, cmd):
    try:
        r = subprocess.run(["sh", "-c", cmd], capture_output=True, text=True, timeout=SUITE_TIMEOUT_S)
        lines = (r.stdout + r.stderr).rstrip().splitlines()
        ok = r.returncode == 0 and not any(FAIL_LINE.match(line) for line in lines)
        status = f"exit {r.returncode}"
    except subprocess.TimeoutExpired as e:
        lines = ((e.stdout or b"").decode(errors="replace") + (e.stderr or b"").decode(errors="replace")).splitlines()
        ok, status = False, f"timed out after {SUITE_TIMEOUT_S} s"
    last = next((line.strip() for line in reversed(lines) if line.strip()), "")
    if ok:
        print(f"PASS {name} ({last})", flush=True)
        if name in KNOWN:
            print(f"     {name} passes: take it off run_suites.py's KNOWN", flush=True)
        return "pass"
    label = "KNOWN" if name in KNOWN else "FAIL"
    print(f"{label} {name} ({status})" + (f" [known: {KNOWN[name]}]" if name in KNOWN else ""), flush=True)
    for line in lines[-TAIL_LINES:]:
        print("     " + line, flush=True)
    return "known" if name in KNOWN else "fail"


def main():
    ap = argparse.ArgumentParser(description="Run every offline suite (see the module docstring).")
    ap.add_argument("--only", action="append", default=[], metavar="NAME", help="run only suites matching NAME")
    ap.add_argument("--skip", action="append", default=[], metavar="NAME", help="skip suites matching NAME")
    ap.add_argument("--list", action="store_true", help="print the suites' names and commands")
    args = ap.parse_args()
    os.chdir(REPO)
    suites = [(n, c) for n, c in discover()
              if (not args.only or any(o in n for o in args.only)) and not any(s in n for s in args.skip)]
    if args.list:
        for name, cmd in suites:
            print(f"{name}: {cmd}")
        return
    results = [run_suite(name, cmd) for name, cmd in suites]
    known = results.count("known")
    print(f"DONE {results.count('pass')} passed, {results.count('fail')} failed"
          + (f", {known} known failures" if known else ""), flush=True)
    sys.exit(1 if "fail" in results else 0)


if __name__ == "__main__":
    main()
