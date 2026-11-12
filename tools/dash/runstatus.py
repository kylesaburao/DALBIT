"""A run's `<log>.status` file (tools/rs/common/src/status), read-only and pure but for read(): the one line a long run
rewrites atomically beside its log, in the order the Rust writer gives its fields:

    pid 4242; stage build; step 2 of 6; started 1762900000; elapsed 41s; sources loaded; done exit 0

`sources loaded` and `done exit <code>` are present once true; `started` is the run's start and `elapsed` the seconds
from it to the line's last write. The constants below are the Rust ones (tests/test_runstatus.py compares them with
line.rs and mod.rs).

parse(text)  the line as {pid, stage, step, steps, started, elapsed, sources_loaded, done}, or None for anything that
    is not exactly one whole line in that form: no trailing newline (a half-written file), a second line, a field out
    of order, an unknown field or a bad number. A None is a skipped file, never a guess.
read(log)  (status or None, skipped): the status file beside log; a missing file is (None, False), an unreadable or
    unparseable one (None, True). The temp file the writer renames from is never read.
log_in(words)  the log a command line names with `--log PATH` or `--log=PATH`, itself or in its shell's `-c` script
    (procview's flattening), or None. run_suites is the tool that names its log this way.
written(status)  the unix second of the line's last write (started + elapsed).
"""
from __future__ import annotations

import os

import procview

FIELD_SEPARATOR = "; "
PID_FIELD = "pid "
STAGE_FIELD = "stage "
STEP_FIELD = "step "
STEP_OF = " of "
STARTED_FIELD = "started "
ELAPSED_FIELD = "elapsed "
ELAPSED_UNIT = "s"
SOURCES_LOADED = "sources loaded"
DONE_FIELD = "done exit "
LINE_END = "\n"
STATUS_SUFFIX = ".status"
LOG_FLAG = "--log"
LOG_JOIN = "="
READ_MAX_BYTES = 4096   # far above any status line: a larger file is not one
REQUIRED = 5            # pid, stage, step, started, elapsed


def status_path(log: str) -> str:
    return log + STATUS_SUFFIX


def _count(text: str) -> int | None:
    return int(text) if text.isascii() and text.isdigit() else None


def _code(text: str) -> int | None:
    sign, digits = (text[0], text[1:]) if text[:1] == "-" else ("", text)
    return int(sign + digits) if digits.isascii() and digits.isdigit() else None


def parse(text: str) -> dict | None:
    if not text.endswith(LINE_END) or text.count(LINE_END) != 1 or "\r" in text:
        return None
    fields = text[:-len(LINE_END)].split(FIELD_SEPARATOR)
    if len(fields) < REQUIRED:
        return None
    pid, stage, step, started, elapsed = fields[:REQUIRED]
    if not (pid.startswith(PID_FIELD) and stage.startswith(STAGE_FIELD) and step.startswith(STEP_FIELD)
            and started.startswith(STARTED_FIELD) and elapsed.startswith(ELAPSED_FIELD)
            and elapsed.endswith(ELAPSED_UNIT)):
        return None
    n, of, total = step[len(STEP_FIELD):].partition(STEP_OF)
    out = {"pid": _count(pid[len(PID_FIELD):]), "stage": stage[len(STAGE_FIELD):], "step": _count(n),
           "steps": _count(total) if of else None, "started": _count(started[len(STARTED_FIELD):]),
           "elapsed": _count(elapsed[len(ELAPSED_FIELD):-len(ELAPSED_UNIT)]), "sources_loaded": False, "done": None}
    if None in (out["pid"], out["step"], out["steps"], out["started"], out["elapsed"]) or not out["stage"]:
        return None
    rest = fields[REQUIRED:]
    if rest[:1] == [SOURCES_LOADED]:
        out["sources_loaded"] = True
        rest = rest[1:]
    if rest:
        if not rest[0].startswith(DONE_FIELD):
            return None
        out["done"] = _code(rest[0][len(DONE_FIELD):])
        if out["done"] is None or len(rest) > 1:
            return None
    return out


def read(log: str) -> tuple:
    try:
        with open(status_path(log), "rb") as f:
            data = f.read(READ_MAX_BYTES + 1)
    except FileNotFoundError:
        return None, False
    except OSError:
        return None, True
    try:
        status = parse(data.decode("utf-8")) if len(data) <= READ_MAX_BYTES else None
    except UnicodeDecodeError:
        status = None
    return status, status is None


def log_in(words: list) -> str | None:
    for word_list in (words, procview.shell_script(words)):
        for i, word in enumerate(word_list):
            if word == LOG_FLAG and i + 1 < len(word_list):
                return word_list[i + 1]
            if word.startswith(LOG_FLAG + LOG_JOIN) and len(word) > len(LOG_FLAG + LOG_JOIN):
                return word[len(LOG_FLAG + LOG_JOIN):]
    return None


def resolve(log: str, cwd: str | None) -> str | None:
    """log as an absolute path: itself when absolute, else against cwd, else None."""
    if os.path.isabs(log):
        return log
    return os.path.join(cwd, log) if cwd else None


def written(status: dict) -> int:
    return status["started"] + status["elapsed"]
