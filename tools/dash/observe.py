"""What the reconciler observes, each read cheaply enough for a pass every reconcile interval, read-only:

- processes: one `ps` call (pid -> (ppid, command, started), started in unix seconds from ps's elapsed time); a pid's
  life by `kill(pid, 0)`;
- the top cpu rows: one `ps` call (rows of pid, ppid, CPU% and command; ps's comm is left out, since macOS cuts it to
  16 characters and it may hold spaces, and the command's first word is the same program in full);
- cwds: a process's working folder by `lsof`, one batched call per lookup for the pids not yet known, at most a given
  number of them (Cwds), cached by pid and command line, since macOS ps has no cwd; lsof's -b skips the kernel calls
  that can block, which also halves its time;
- the machine: the load average; the machine-lock pool's free slots and the holder lines of the held ones, through
  studio/gates/machine_lock.py's own probe (Pool._probe_held, which opens each slot file and tries a brief shared lock);
  the hold, through studio/gates/hold.py (its HOLD_FILE_ENV overrides the path);
- git, in the main checkout: main's and origin/main's heads and every branch head in one for-each-ref; whether a commit
  is on main (or on given refs), cached by the commit and the refs' heads; whether a branch's reflog shows a commit of
  its own since a time (OWN_WORK), cached by the reflog file's size and time; main's latest commits, cached by its head;
- places: `tools/director/places.sh status`, run by the server at most every PLACES_S.
Each failure becomes an error line in the part it belongs to; none stops a pass. PS_OUTPUT_ENV and TOP_OUTPUT_ENV name
files read in place of the two ps calls' output, so a test's server sees a fixed process listing, never the machine's.
"""
from __future__ import annotations

import os
import re
import subprocess
import sys
import threading
import time

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(REPO, "studio", "gates"))

import hold  # noqa: E402
import machine_lock  # noqa: E402

PS_COMMAND = ("ps", "-axo", "pid=,ppid=,etime=,command=")
TOP_COMMAND = ("ps", "-axo", "pid=,ppid=,pcpu=,args=")
PS_TIMEOUT_S = 5.0
PS_OUTPUT_ENV = "DASH_PS_OUTPUT"     # a file read in place of PS_COMMAND's output (tests)
TOP_OUTPUT_ENV = "DASH_TOP_OUTPUT"   # a file read in place of TOP_COMMAND's output (tests)
LSOF_COMMAND = ("lsof", "-b", "-w", "-a", "-d", "cwd", "-Fn", "-p")
LSOF_TIMEOUT_S = 5.0
LSOF_PID = "p"
LSOF_NAME = "n"
ETIME_BASE = 60          # etime's fields are hours, minutes and seconds
DAY_S = 24 * 3600
FIRST_USER_PID = 2   # launchd (pid 1) and the kernel have no working folder worth asking for
GIT_TIMEOUT_S = 5.0
PLACES_COMMAND = (os.path.join(REPO, "tools", "director", "places.sh"), "status")
PLACES_TIMEOUT_S = 15.0
PLACES_S = 30.0
MAIN_BRANCH = "main"
MAIN_REFS = ("refs/heads/" + MAIN_BRANCH, "refs/remotes/origin/main")
# Reflog messages of updates that made a commit of the branch's own (git's own wording); a fast-forward or a reset
# to another branch's commit is none of these
OWN_WORK = ("commit", "cherry-pick", "revert", "rebase")
REFLOG_DIR = os.path.join("logs", "refs", "heads")
CACHE_MAX = 4096   # a cache this full is emptied: old heads and reflog sizes are never asked about again
MAIN_COMMITS = 5
FIELD_SEP = "\x1f"
HOLDER_PATTERN = re.compile(re.escape(machine_lock.LOCK_HOLDER)
                            .replace(re.escape("{pid}"), r"(?P<pid>\d+)")
                            .replace(re.escape("{cwd}"), r"(?P<cwd>.+)")
                            .replace(re.escape("{start}"), r"(?P<since>\S+)") + r"\Z")


def pid_alive(pid: int) -> bool:
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True  # alive, owned by another user
    return True


def elapsed_s(text: str) -> int | None:
    """ps's etime, `[[dd-]hh:]mm:ss`, in seconds; None when it isn't one."""
    days, _, clock = text.rpartition("-")
    fields = clock.split(":")
    if not (days.isdigit() or not days) or not 2 <= len(fields) <= 3 or not all(f.isdigit() for f in fields):
        return None
    seconds = 0
    for field in fields:
        seconds = seconds * ETIME_BASE + int(field)
    return seconds + int(days or 0) * DAY_S


def ps_output(command: tuple, fixture_env: str) -> str:
    """The output of the ps call command, or the text of the file fixture_env names when it is set."""
    fixture = os.environ.get(fixture_env)
    if fixture:
        with open(fixture) as f:
            return f.read()
    return subprocess.run(command, capture_output=True, text=True, timeout=PS_TIMEOUT_S, check=True).stdout


def processes() -> dict:
    """pid -> (ppid, command, started unix seconds or None) for every process."""
    now = time.time()
    out = ps_output(PS_COMMAND, PS_OUTPUT_ENV)
    procs = {}
    for text in out.splitlines():
        parts = text.split(None, 3)
        if len(parts) >= 3 and parts[0].isdigit() and parts[1].isdigit():
            age = elapsed_s(parts[2])
            procs[int(parts[0])] = (int(parts[1]), parts[3] if len(parts) > 3 else "",
                                    None if age is None else round(now - age))
    return procs


def parse_top(out: str) -> list:
    """(pid, ppid, cpu, command) rows from TOP_COMMAND's output."""
    rows = []
    for text in out.splitlines():
        parts = text.split(None, 3)
        if len(parts) >= 3 and parts[0].isdigit() and parts[1].isdigit():
            try:
                cpu = float(parts[2])
            except ValueError:
                continue
            rows.append((int(parts[0]), int(parts[1]), cpu, parts[3] if len(parts) > 3 else ""))
    return rows


def top_rows() -> list:
    return parse_top(ps_output(TOP_COMMAND, TOP_OUTPUT_ENV))


def parse_lsof(out: str) -> dict:
    """pid -> cwd from `lsof -F n` output (a `p<pid>` line, then the file's `n<name>` line)."""
    found, pid = {}, None
    for text in out.splitlines():
        if text.startswith(LSOF_PID) and text[1:].isdigit():
            pid = int(text[1:])
        elif text.startswith(LSOF_NAME) and pid is not None:
            found[pid] = text[1:]
    return found


class Cwds:
    """Working folders by pid, cached by (pid, command line); safe to share between the server's loops."""

    def __init__(self) -> None:
        self.lock = threading.Lock()
        self.known: dict = {}   # (pid, command) -> cwd or None

    def lookup(self, wanted: dict, limit: int | None = None) -> dict:
        """pid -> cwd (None when lsof gave none or it wasn't asked yet) for wanted (pid -> command), with one lsof call
        for the first limit unknown ones in wanted's order (all with no limit); entries for pids not in wanted are
        dropped."""
        with self.lock:
            keys = [(pid, command) for pid, command in wanted.items() if pid >= FIRST_USER_PID]
            self.known = {key: cwd for key, cwd in self.known.items() if key in set(keys)}
            missing = [pid for pid, command in keys if (pid, command) not in self.known][:limit]
            if missing:
                done = subprocess.run([*LSOF_COMMAND, ",".join(map(str, missing))], capture_output=True, text=True,
                                      timeout=LSOF_TIMEOUT_S)
                found = parse_lsof(done.stdout)   # lsof exits 1 when any pid has gone; the rest still print
                for pid in missing:
                    self.known[(pid, wanted[pid])] = found.get(pid)
            return {pid: self.known.get((pid, command)) for pid, command in wanted.items()}


def parse_holder(text: str) -> dict | None:
    match = HOLDER_PATTERN.match(text.strip())
    if match is None:
        return None
    return {"pid": int(match.group("pid")), "cwd": match.group("cwd"), "since": match.group("since")}


def pool(lock_path: str) -> dict:
    """{size, free, holders (parsed holder lines of the held slots), unparsed (held slots whose line isn't one)}."""
    probe = machine_lock.Pool(path=lock_path)
    held = probe._probe_held()  # machine_lock's own read-only probe (the brief: through its module)
    holders, unparsed = [], []
    for path in held:
        with open(path, encoding="utf-8", errors="replace") as f:
            text = f.read()
        parsed = parse_holder(text)
        if parsed is None:
            unparsed.append(text.strip() or machine_lock.LOCK_HOLDER_UNKNOWN)
        else:
            holders.append(parsed)
    return {"size": probe.size, "free": probe.size - len(held), "holders": holders, "unparsed": unparsed}


def hold_view() -> dict:
    """{line, summary, since, regen, error} for the hold: line None when there is none."""
    none = {"line": None, "summary": None, "since": None, "regen": None, "error": None}
    try:
        current = hold.read_hold()
    except hold.HoldError as e:
        return dict(none, error=str(e))
    if current is None:
        return none
    return dict(none, line=current.line(), summary=current.summary(), since=current.since, regen=current.regen)


def _git(root: str, *args: str) -> subprocess.CompletedProcess:
    return subprocess.run(["git", "-C", root, *args], capture_output=True, text=True, timeout=GIT_TIMEOUT_S)


class GitView:
    """The main checkout's refs, read once per pass, with the answers that depend only on commits cached."""

    def __init__(self, root: str) -> None:
        self.root = root
        self.heads: dict = {}       # ref -> (sha, commit unix time)
        self.common_dir: str | None = None
        self._on_main: dict = {}
        self._own_work: dict = {}
        self._commits: tuple = (None, None)

    def refresh(self) -> None:
        if self.common_dir is None:
            done = _git(self.root, "rev-parse", "--path-format=absolute", "--git-common-dir")
            if done.returncode != 0:
                raise OSError(done.stderr.strip() or "git rev-parse failed")
            self.common_dir = done.stdout.strip()
        fmt = FIELD_SEP.join(("%(refname)", "%(objectname)", "%(committerdate:unix)"))
        done = _git(self.root, "for-each-ref", f"--format={fmt}", "refs/heads", *MAIN_REFS)
        if done.returncode != 0:
            raise OSError(done.stderr.strip() or "git for-each-ref failed")
        heads = {}
        for text in done.stdout.splitlines():
            ref, sha, when = text.split(FIELD_SEP)
            heads[ref] = (sha, int(when or 0))
        self.heads = heads

    def main_shas(self, refs: tuple = MAIN_REFS) -> tuple:
        return tuple(self.heads[ref][0] for ref in refs if ref in self.heads)

    def on_main(self, sha: str, refs: tuple = MAIN_REFS) -> bool:
        """Whether sha is on any of refs (main and origin/main by default)."""
        key = (sha, self.main_shas(refs))
        if len(self._on_main) > CACHE_MAX:
            self._on_main.clear()
        if key not in self._on_main:
            self._on_main[key] = any(_git(self.root, "merge-base", "--is-ancestor", sha, main).returncode == 0
                                     for main in key[1])
        return self._on_main[key]

    def branch_head(self, branch: str) -> tuple | None:
        return self.heads.get("refs/heads/" + branch)

    def own_work_since(self, branch: str, since: int) -> bool | None:
        """Whether the branch's reflog has an OWN_WORK update at or after since (unix seconds); None when the branch
        has no reflog."""
        path = os.path.join(self.common_dir or "", REFLOG_DIR, branch)
        try:
            st = os.stat(path)
        except OSError:
            return None
        key = (path, st.st_size, st.st_mtime_ns, since)
        if len(self._own_work) > CACHE_MAX:
            self._own_work.clear()
        if key not in self._own_work:
            self._own_work[key] = _reflog_has_own_work(path, since)
        return self._own_work[key]

    def main_commits(self) -> dict:
        """{ref, commits: [{sha, t, author, subject}]} for origin/main, else main; cached by its head."""
        ref = next((r for r in reversed(MAIN_REFS) if r in self.heads), None)
        if ref is None:
            return {"ref": None, "commits": [], "error": "no main"}
        head = self.heads[ref][0]
        if self._commits[0] != head:
            fmt = FIELD_SEP.join(("%h", "%ct", "%an", "%s"))
            done = _git(self.root, "log", f"-{MAIN_COMMITS}", f"--format={fmt}", head)
            commits = [dict(zip(("sha", "t", "author", "subject"), x.split(FIELD_SEP, 3)))
                       for x in done.stdout.splitlines()]
            self._commits = (head, {"ref": ref, "commits": commits,
                                    "error": done.stderr.strip() if done.returncode else None})
        return self._commits[1]


def _reflog_has_own_work(path: str, since: int) -> bool:
    """A reflog line is `<old> <new> <name> <email> <unix time> <zone>\t<message>`."""
    with open(path, encoding="utf-8", errors="replace") as f:
        for text in f:
            head, _, message = text.partition("\t")
            fields = head.split()
            if len(fields) >= 2 and fields[-2].isdigit() and int(fields[-2]) >= since and message.startswith(OWN_WORK):
                return True
    return False


def places(command: list) -> dict:
    """{lines, error} from the places command."""
    try:
        done = subprocess.run(command, capture_output=True, text=True, timeout=PLACES_TIMEOUT_S)
    except (OSError, subprocess.TimeoutExpired) as e:
        return {"lines": [], "error": str(e)}
    error = f"exit {done.returncode}: {done.stderr.strip()}" if done.returncode else None
    return {"lines": done.stdout.splitlines(), "error": error}
