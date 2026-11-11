"""Development speed (brief 63 item 9), read from the `progress` branch's files: `progress/<YYYY-MM-DD>/<writer>.jsonl`,
the journal lines mcheck flush copied there, in the same format.

The files are read from the progress worktree, `<main checkout's parent>/<main checkout's name>PROGRESS_SUFFIX`, when it
exists, else from PROGRESS_REF in the main checkout's git.

Per task, from its last start: duration (start to done), the time of each step (from the step to the next step or the
done), time blocked (each block to the next step or the done), waits (the steps whose stage names a wait, WAIT_STAGES,
after an optional `<label>: ` (PARENT_LABEL: a child tool's step of its parent's task, mcheck::checkin's
LABEL_SEPARATOR, as `run_suites: lock` or `mjob: slots`): how many and their time) and the result. A task with no done yet has no duration and no open intervals counted.

The conventions that group tasks (the page sums done tasks by each):
- kind: the task id's prefix before the first `:`, or the title's first word, looked up in KINDS (`land:<branch>` a
  landing, `regen:<name>` a regeneration, `turn:<n>` a MOONLIGHT turn, `suites:<id>` a suite run); KIND_OTHER for the
  rest;
- brief: `brief<NN>` at the start of the task id (`brief62:...`), else `brief <NN>` in the title; BRIEF_NONE for none;
- builder: the start's owner, else the writer.
"""
from __future__ import annotations

import os
import re
import subprocess

import events as ev

PROGRESS_DIR = "progress"
PROGRESS_SUFFIX = "-progress"
PROGRESS_REF = "origin/progress"
PROGRESS_FILE = re.compile(r"progress/\d{4}-\d{2}-\d{2}/[A-Za-z0-9._-]{1,64}\.jsonl\Z")
SPEED_S = 30.0          # how often the server looks for new progress files
GIT_TIMEOUT_S = 20.0
RECENT_SHOWN = 30       # done tasks listed, newest first
KINDS = {"land": "landing", "regen": "regeneration", "turn": "turn", "suites": "suites"}
KIND_OTHER = "other"
BRIEF_ID = re.compile(r"brief(\d+)(?:[:/._-]|\Z)", re.IGNORECASE)
BRIEF_TITLE = re.compile(r"\bbrief\s+(\d+)\b", re.IGNORECASE)
BRIEF_NONE = "none"
WAIT_STAGES = ("wait", "slots", "queue", "lock")
PARENT_LABEL = re.compile(r"[A-Za-z0-9._-]+: ")  # a child tool's label before its stage, under a parent's task
GROUPS = ("kind", "builder", "brief")
SOURCE_WORKTREE = "worktree {path}"
SOURCE_REF = "git {ref}"


def task_kind(task: str, title: str) -> str:
    prefix = task.split(":", 1)[0].lower() if ":" in task else ""
    if prefix in KINDS:
        return KINDS[prefix]
    words = title.split()
    first = words[0].lower() if words else ""
    return KINDS.get(first, KIND_OTHER)


def task_brief(task: str, title: str) -> str:
    match = BRIEF_ID.match(task) or BRIEF_TITLE.search(title)
    return match.group(1) if match else BRIEF_NONE


def is_wait(stage: str) -> bool:
    label = PARENT_LABEL.match(stage)
    stage = stage[label.end():] if label else stage
    return stage.lower().startswith(WAIT_STAGES)


def _from_last_start(task_events: list) -> list:
    ordered = sorted(task_events, key=ev.sort_key)
    starts = [i for i, e in enumerate(ordered) if e["kind"] == ev.KIND_START]
    return ordered[starts[-1]:] if starts else ordered


def _until_next(ordered: list, index: int, kinds: tuple) -> float | None:
    """Seconds from ordered[index] to the next event of kinds, or None when there is none."""
    for later in ordered[index + 1:]:
        if later["kind"] in kinds:
            return ev.epoch(later["t"]) - ev.epoch(ordered[index]["t"])
    return None


def task_figures(name: str, task_events: list) -> dict:
    """The speed figures of one task from its events (any order)."""
    ordered = _from_last_start(task_events)
    first = ordered[0]
    start = first if first["kind"] == ev.KIND_START else None
    owner = start["owner"] if start else first["writer"]
    title = start["title"] if start else ""
    done = next((e for e in ordered if e["kind"] == ev.KIND_DONE), None)
    if done is not None:
        ordered = ordered[:ordered.index(done) + 1]
    closers = (ev.KIND_STEP, ev.KIND_DONE)
    steps, blocked_s, wait_s, waits = [], 0.0, 0.0, 0
    for i, event in enumerate(ordered):
        span = _until_next(ordered, i, closers) if event["kind"] in (ev.KIND_STEP, ev.KIND_BLOCK) else None
        if event["kind"] == ev.KIND_STEP:
            steps.append({"stage": event["stage"], "s": span})
            if is_wait(event["stage"]):
                waits += 1
                wait_s += span or 0.0
        elif event["kind"] == ev.KIND_BLOCK and span is not None:
            blocked_s += span
    duration = ev.epoch(done["t"]) - ev.epoch(start["t"]) if done is not None and start is not None else None
    return {"task": name, "owner": owner, "title": title, "kind": task_kind(name, title),
            "brief": task_brief(name, title), "started": start["t"] if start else None,
            "ended": done["t"] if done else None, "result": done["result"] if done else None,
            "duration_s": duration, "steps": steps, "blocked_s": blocked_s, "waits": waits, "wait_s": wait_s}


def figures(all_events: list) -> list:
    """Every task's figures, from a list of events (duplicates by id are dropped)."""
    by_task: dict = {}
    seen: set = set()
    for event in all_events:
        if event["kind"] in ev.NEEDS_KINDS or event["id"] in seen:
            continue
        seen.add(event["id"])
        by_task.setdefault(event["task"], []).append(event)
    return [task_figures(name, task_events) for name, task_events in sorted(by_task.items())]


def _empty_sum() -> dict:
    return {"tasks": 0, "done": 0, "pass": 0, "fail": 0, "total_s": 0.0, "blocked_s": 0.0, "waits": 0,
            "wait_s": 0.0}


def summaries(task_figs: list) -> dict:
    """GROUPS -> group value -> sums over its tasks; durations, blocked and waits count done tasks only."""
    out: dict = {group: {} for group in GROUPS}
    for fig in task_figs:
        for group in GROUPS:
            key = fig["owner"] if group == "builder" else fig[group]
            total = out[group].setdefault(key, _empty_sum())
            total["tasks"] += 1
            if fig["result"] is None:
                continue
            total["done"] += 1
            total[fig["result"]] += 1
            total["total_s"] += fig["duration_s"] or 0.0
            total["blocked_s"] += fig["blocked_s"]
            total["waits"] += fig["waits"]
            total["wait_s"] += fig["wait_s"]
    return out


def view(all_events: list, malformed: int, source: str) -> dict:
    """The `speed` part: sums per group and the most recent done tasks."""
    figs = figures(all_events)
    recent = sorted((f for f in figs if f["ended"]), key=lambda f: f["ended"], reverse=True)[:RECENT_SHOWN]
    return {"source": source, "error": None, "malformed": malformed, "events": len(all_events),
            "sums": summaries(figs), "recent": recent}


def parse_files(texts: dict) -> tuple:
    """(events, malformed lines) from progress file path -> bytes."""
    found, malformed = [], 0
    for _, data in sorted(texts.items()):
        for raw in data.split(b"\n"):
            if not raw.strip():
                continue
            try:
                found.append(ev.parse_line(raw))
            except ev.Malformed:
                malformed += 1
    return found, malformed


def worktree_path(root: str) -> str:
    return os.path.join(os.path.dirname(root), os.path.basename(root) + PROGRESS_SUFFIX)


def worktree_files(worktree: str) -> dict:
    """path (relative, PROGRESS_FILE) -> (size, mtime) for every progress file in the worktree."""
    found = {}
    top = os.path.join(worktree, PROGRESS_DIR)
    for day in sorted(os.listdir(top)) if os.path.isdir(top) else []:
        folder = os.path.join(top, day)
        for name in sorted(os.listdir(folder)) if os.path.isdir(folder) else []:
            rel = f"{PROGRESS_DIR}/{day}/{name}"
            if PROGRESS_FILE.match(rel):
                st = os.stat(os.path.join(folder, name))
                found[rel] = (st.st_size, st.st_mtime_ns)
    return found


def read_worktree(worktree: str, files: dict) -> dict:
    texts = {}
    for rel in files:
        with open(os.path.join(worktree, rel), "rb") as f:
            texts[rel] = f.read()
    return texts


def _git(root: str, args: list, stdin: bytes | None = None) -> bytes:
    done = subprocess.run(["git", "-C", root, *args], input=stdin, capture_output=True, timeout=GIT_TIMEOUT_S)
    if done.returncode != 0:
        raise OSError(done.stderr.decode(errors="replace").strip() or f"git {args[0]} failed")
    return done.stdout


def ref_head(root: str, ref: str = PROGRESS_REF) -> str:
    return _git(root, ["rev-parse", "--verify", "-q", ref + "^{commit}"]).decode().strip()


def read_ref(root: str, ref: str = PROGRESS_REF) -> dict:
    """path -> bytes for every progress file at ref, read in one `git cat-file --batch`."""
    names = [n for n in _git(root, ["ls-tree", "-r", "--name-only", ref, "--", PROGRESS_DIR]).decode().splitlines()
             if PROGRESS_FILE.match(n)]
    if not names:
        return {}
    out = _git(root, ["cat-file", "--batch"], "".join(f"{ref}:{n}\n" for n in names).encode())
    texts, pos = {}, 0
    for name in names:
        header_end = out.index(b"\n", pos)
        size = int(out[pos:header_end].split()[2])
        texts[name] = out[header_end + 1:header_end + 1 + size]
        pos = header_end + 1 + size + 1
    return texts


class SpeedReader:
    """Reads the progress files when they changed (by file sizes and times, or the ref's head) and builds the view."""

    def __init__(self, root: str, worktree: str | None = None) -> None:
        self.root = root
        self.worktree = worktree or worktree_path(root)
        self._signature: object = None
        self._view: dict | None = None

    def read(self) -> dict:
        try:
            if os.path.isdir(self.worktree):
                files = worktree_files(self.worktree)
                signature, source = ("worktree", tuple(sorted(files.items()))), SOURCE_WORKTREE.format(
                    path=self.worktree)
                if signature != self._signature:
                    self._view = view(*parse_files(read_worktree(self.worktree, files)), source=source)
            else:
                signature, source = ("ref", ref_head(self.root)), SOURCE_REF.format(ref=PROGRESS_REF)
                if signature != self._signature:
                    self._view = view(*parse_files(read_ref(self.root)), source=source)
        except (OSError, ValueError, subprocess.TimeoutExpired) as e:
            self._signature = None
            return {"source": None, "error": str(e), "malformed": 0, "events": 0, "sums": {}, "recent": []}
        self._signature = signature
        return self._view
