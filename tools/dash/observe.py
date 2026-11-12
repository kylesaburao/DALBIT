"""What the reconciler observes, each read cheaply enough for a pass every reconcile interval, read-only:

- processes: one `ps` call (pid -> (ppid, command)); a pid's life by `kill(pid, 0)`;
- the machine: the load average; the machine-lock pool's free slots and the holder lines of the held ones, through
  studio/gates/machine_lock.py's own probe (Pool._probe_held, which opens each slot file and tries a brief shared lock);
  the hold, through studio/gates/hold.py (its HOLD_FILE_ENV overrides the path);
- git, in the main checkout: main's and origin/main's heads and every branch head in one for-each-ref; whether a commit
  is on main, cached by the commit and both heads; whether a branch's reflog shows a commit of its own since a time
  (OWN_WORK), cached by the reflog file's size and time; main's latest commits, cached by its head;
- places: `tools/director/places.sh status`, run by the server at most every PLACES_S.
Each failure becomes an error line in the part it belongs to; none stops a pass.
"""
from __future__ import annotations

import os
import re
import subprocess
import sys

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(REPO, "studio", "gates"))

import hold  # noqa: E402
import machine_lock  # noqa: E402

PS_COMMAND = ("ps", "-axo", "pid=,ppid=,command=")
PS_TIMEOUT_S = 5.0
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


def processes() -> dict:
    """pid -> (ppid, command) for every process."""
    out = subprocess.run(PS_COMMAND, capture_output=True, text=True, timeout=PS_TIMEOUT_S, check=True).stdout
    procs = {}
    for text in out.splitlines():
        parts = text.split(None, 2)
        if len(parts) >= 2 and parts[0].isdigit() and parts[1].isdigit():
            procs[int(parts[0])] = (int(parts[1]), parts[2] if len(parts) > 2 else "")
    return procs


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
    """{line, regen, error} for the hold: line None when there is none."""
    try:
        current = hold.read_hold()
    except hold.HoldError as e:
        return {"line": None, "regen": None, "error": str(e)}
    if current is None:
        return {"line": None, "regen": None, "error": None}
    return {"line": current.line(), "regen": current.regen, "error": None}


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

    def main_shas(self) -> tuple:
        return tuple(self.heads[ref][0] for ref in MAIN_REFS if ref in self.heads)

    def on_main(self, sha: str) -> bool:
        key = (sha, self.main_shas())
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
