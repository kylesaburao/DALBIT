#!/usr/bin/env python3
"""Offline check that the code-quality gate (code_quality_test.py) fails a crashed or failed luau-lsp or selene run
instead of reading it as zero diagnostics, and still reads a normal run with diagnostics as counts.

The tools never run here: each case gives the gate's runner a stub that returns a chosen exit code, stdout and stderr,
shaped like luau-lsp 1.70.1's and selene's real output (luau-lsp exits 0 when it reports diagnostics; selene exits 1).
The last case drives the gate's run() on a stubbed measure, so a failed luau-lsp run fails the run and --rebaseline
writes nothing. Run from the repo root:
    python3 studio/gates/tests/code_quality_crash_test.py
"""
import contextlib
import io
import json
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import code_quality_test as gate  # noqa: E402

PATH = "studio/a/A.luau"
ABS = "/repo/studio/a/A.luau"
OTHER = ("studio/a/B.luau", "/repo/studio/a/B.luau")
INFO = "[INFO] Loading definitions file: @roblox"
WARN = "[WARN] client does not allow didChangeWatchedFiles registration"
DEFS_ERROR = "[ERROR] Failed to read definitions file /x.d.luau. Extended types will not be provided"
DIAGNOSTICS = [f"{PATH}:2:1-21: (W0) TypeError: Expected this to be 'number'", f"{PATH}:2:7-7: (W0) LocalUnused: x"]
SIGSEGV = -11
SIGKILL = -9
SENTINELS = [f"/tmp/{gate.BATCH_SENTINEL_STEM}{i}{gate.SCOPE_EXT}" for i in range(2)]


def done(stdout, stderr="", code=0):
    """A stub runner: every command gets this finished run."""
    return lambda cmd, **kwargs: subprocess.CompletedProcess(cmd, code, "\n".join(stdout), "\n".join(stderr))


def by_file(runs):
    """A stub runner for a batch then its per-file reruns: a command with a sentinel crashes (SIGSEGV), a single file
    gets runs[its absolute path] as (stdout, stderr, code)."""
    def run(cmd, **kwargs):
        if any(gate.BATCH_SENTINEL_STEM in part for part in cmd):
            return subprocess.CompletedProcess(cmd, SIGSEGV, "", "")
        stdout, stderr, code = runs[cmd[-1]]
        return subprocess.CompletedProcess(cmd, code, "\n".join(stdout), "\n".join(stderr))
    return run


def analyze(runner):
    return gate.analyze_file((PATH, ABS), "sm.json", gate.SelfTestSlots(), runner)


def selene_line(severity, path=ABS):
    return json.dumps({"type": gate.SELENE_DIAGNOSTIC, "severity": severity, "code": "unused_variable",
                       "message": "x", "primary_label": {"filename": path, "span": {"start_line": 0}}})


def selene(stdout, stderr="", code=0):
    """(counts of ABS, the run's errors) for one stubbed selene run."""
    out, _, errors = gate.selene([ABS], runner=done(stdout, [stderr] if stderr else [], code))
    return out[ABS], errors


def run_gate(measured, rebaseline):
    """The gate's run() on a stubbed one-file tree: (exit code, printed lines, whether it wrote the baseline)."""
    wrote = []
    stubs = {"in_scope": lambda: [PATH], "load_baseline": lambda: {PATH: dict(record(3))},
             "measure": lambda paths, per_file: measured, "write_baseline": wrote.append}
    saved = {name: getattr(gate, name) for name in stubs}
    out = io.StringIO()
    try:
        for name, stub in stubs.items():
            setattr(gate, name, stub)
        with contextlib.redirect_stdout(out):
            try:
                gate.run(rebaseline, False)
                code = 0
            except SystemExit as e:
                code = e.code
    finally:
        for name, value in saved.items():
            setattr(gate, name, value)
    return code, out.getvalue().splitlines(), bool(wrote)


def record(analyzed):
    return {gate.STRICT: True, gate.LITERALS: 0, gate.ANALYZE: analyzed, gate.SELENE_ERRORS: 0,
            gate.SELENE_WARNINGS: 0, gate.STYLUA_HUNKS: 0, gate.ANY_CASTS: 0}


def crashed_gate_run(rebaseline):
    failed = gate.ANALYZE_FAILED + f"exited {SIGSEGV}"
    code, lines, wrote = run_gate(({PATH: record(failed)}, {}, [], {PATH: failed}), rebaseline)
    named = any(line.startswith(f"FAIL {gate.ANALYZE} {PATH}: ") and gate.ANALYZE_TOOL in line for line in lines)
    return code == 1 and named and not wrote


def selene_failed(errors):
    return len(errors) > 0


CASES = [
    ("luau-lsp diagnostics with only log lines on stderr are counts",
     lambda: analyze(done(DIAGNOSTICS, [INFO, WARN])), 2),
    ("luau-lsp exiting 0 with no diagnostics is 0", lambda: analyze(done([], [INFO, WARN])), 0),
    ("luau-lsp exiting 1 with no output is a failure, not 0",
     lambda: gate.is_failed(analyze(done([], [INFO, "Cannot get /repo/studio/a/A.luau: path does not exist"], 1))),
     True),
    ("luau-lsp killed by a signal is a failure, even with diagnostics printed",
     lambda: gate.is_failed(analyze(done(DIAGNOSTICS[:1], [INFO], SIGSEGV))), True),
    ("luau-lsp logging [ERROR] (unreadable definitions) is a failure",
     lambda: gate.is_failed(analyze(done(DIAGNOSTICS, [INFO, DEFS_ERROR]))), True),
    ("a crashed batch reruns each file and fails only the file that crashes alone",
     lambda: {k: gate.is_failed(v) if isinstance(v, str) else v for k, v in gate.analyze_batch(
         [(PATH, ABS), OTHER], "sm.json", gate.SelfTestSlots(), SENTINELS,
         by_file({ABS: (DIAGNOSTICS, [INFO], 0), OTHER[1]: ([], [], SIGSEGV)})).items()},
     {ABS: 2, OTHER[1]: True}),
    ("selene exiting 1 with diagnostics counts them and is no failure",
     lambda: selene([selene_line(gate.SELENE_ERROR_SEVERITY), selene_line("Warning")], code=1), ([1, 1], [])),
    ("selene exiting 0 with nothing is a clean run", lambda: selene([]), ([0, 0], [])),
    ("selene exiting 1 with no diagnostics and an error on stderr is a failure",
     lambda: selene_failed(selene([], "ERROR: Couldn't read config file: No such file", 1)[1]), True),
    ("selene exiting 1 with no output at all is a failure", lambda: selene_failed(selene([], code=1)[1]), True),
    ("selene writing a line that isn't JSON is a failure",
     lambda: selene_failed(selene(["thread 'main' panicked"], code=1)[1]), True),
    ("selene killed by a signal is a failure, even with diagnostics printed",
     lambda: selene_failed(selene([selene_line("Warning")], code=SIGKILL)[1]), True),
    ("a failed luau-lsp run fails the gate, naming the file and luau-lsp", lambda: crashed_gate_run(False), True),
    ("--rebaseline writes nothing when a luau-lsp run failed", lambda: crashed_gate_run(True), True),
]


def main():
    failed = 0
    for name, case, want in CASES:
        try:
            got = case()
        except Exception as e:  # a case that raises fails, and the rest still run
            got = f"raised {type(e).__name__}: {e}"
        ok = got == want
        failed += not ok
        print(f"{'PASS' if ok else 'FAIL'} {name}" + ("" if ok else f" (got {got!r}, want {want!r})"))
    print(f"{len(CASES) - failed} passed, {failed} failed")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
