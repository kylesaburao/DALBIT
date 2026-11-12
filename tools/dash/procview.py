"""Who and what a process is, for the untracked runs and the top cpu table, pure: names from paths and command lines.

place(path, main_root, folder)  the short name of where a path is, or None:
    main                    the main checkout (main_root) or a path under it
    <short>                 a worktree beside it named <main name>-<short> (k-bbq-roblox-b2-lk-site gives b2-lk-site)
    scratch:<session8>/<x>  a session scratchpad, <tmp>/claude-<uid>/<project>/<session>/scratchpad/<x>/..., where
                            <x> is the folder under the scratchpad (scratch:<session8> for a file directly in it);
                            folder says the path itself is a folder (a cwd), so its last part counts as <x>
owner(place)  who a place belongs to: a worktree's first token, cut at the first "-" (b2-lk-site gives b2); main and a
    scratchpad are their own owner.
NAMED  the tools the dashboard knows by name, each with its label and whether a run of it is heavy:
    seoul_plan.py and run_suites.py      python scripts, heavy
    run_suites, code_quality              the Rust binaries (or a shell running a wrapper of that name), heavy, the gate
                                          not with --self-test or merge-baseline-lower
    mjob                                  heavy for `mjob run`
    land.sh                               heavy
    cargo                                 named, not heavy
match(words) gives a command line's (label, heavy) from NAMED, or None; is_heavy(command) is a heavy NAMED match of
    the command, or of a tool its shell's `-c` script runs (reconcile.py's heavy runs).
what(pid, procs)  the run's tool and its main arguments, short: the shallowest process at or under pid that a NAMED
    pattern matches, else a NAMED tool the root's own `-c` script runs, else the first process that is not a WRAPPER
    (a shell running a `-c` script, time, nohup, env, pyenv-exec), as `python3 <script>` or the program's name.
kind(command, chain)  a process's kind for the top cpu table (KINDS); chain is its ancestors' command lines: by its
    program's name, a python's by the script it or an ancestor runs, else cargo's for a binary cargo runs, else other.
owners(rows, cwds, main_root)  pid -> owner: by the process's cwd, else an absolute path in its command line, else its
    nearest ancestor's owner, else SYSTEM.
top(rows, owners, chains, limit)  CPU% summed per owner, the busiest first, each with its kinds, the busiest first.

procs is pid -> (ppid, command, ...) and rows are (pid, ppid, pcpu, command), as observe.py reads them.
"""
from __future__ import annotations

import os
import re
import shlex

MAIN = "main"
SYSTEM = "system"
UNKNOWN = "other"
SCRATCH = "scratch:{session}"
SCRATCH_AT = "scratch:{session}/{x}"
SESSION_SHOWN = 8
SCRATCH_PATTERN = re.compile(r"^(?:/private)?/tmp/claude-\d+/[^/]+/(?P<session>[^/]+)/scratchpad(?:/(?P<rest>.*))?$")
OWNER_CUT = "-"

PYTHON_LABEL = "python3"
SHELLS = ("zsh", "bash", "sh", "-zsh", "-bash", "-sh")
WRAPPERS = ("time", "nohup", "env", "pyenv-exec", "caffeinate", "timeout")
SHELL_SCRIPT_FLAG = "-c"
SEPARATORS = (";", "&&", "||", "|", "&")
COMMAND_PREFIX = ("{", "(", "then", "do", "else", "eval", "exec", "command", *WRAPPERS)
SHA_SHOWN = 9
SHELL_LABEL = "shell"
QUOTE_DEPTH = 2   # an eval string in the -c script and a quoted command in that

CODE_QUALITY = "code_quality"
GATE_LIGHT = ("--self-test", "merge-baseline-lower")   # gate commands that check nothing heavy
RUN_SUITES_PY = "run_suites.py"
RUN_SUITES = "run_suites"
SEOUL_LABEL = "seoul_plan"
SEOUL_PLAN = SEOUL_LABEL + ".py"  # built, not written out: which_suites reads a "<name>.py" literal as a read of that file
LAND = "land.sh"
MJOB = "mjob"
MJOB_RUN = "run"
CARGO = "cargo"
ONLY_FLAG = "--only"
CHECK_FLAG = "--check"
SUITES_FULL = "run_suites (full)"
SUITES_ONE = "run_suites (1 suite)"
SUITES_SOME = "run_suites ({n} suites)"

KIND_CARGO = "cargo"
KIND_RUSTC = "rustc"
KIND_LUAU = "luau"
KIND_SUITES = "python suites"
KIND_SEOUL = "seoul workers"
KIND_LSP = "luau-lsp"
KIND_ROJO = "rojo"
KIND_STUDIO = "Studio"
KIND_CLAUDE = "claude"
KIND_OTHER = "other"
KINDS = (KIND_CARGO, KIND_RUSTC, KIND_LUAU, KIND_SUITES, KIND_SEOUL, KIND_LSP, KIND_ROJO, KIND_STUDIO, KIND_CLAUDE,
         KIND_OTHER)
# program name -> kind, for the kinds a program's own name decides
PROGRAM_KINDS = {"cargo": KIND_CARGO, "rustc": KIND_RUSTC, "clippy-driver": KIND_RUSTC, "luau": KIND_LUAU,
                 "luau-analyze": KIND_LUAU, "luau-lsp": KIND_LSP, "rojo": KIND_ROJO, "RobloxStudio": KIND_STUDIO,
                 "claude": KIND_CLAUDE}
SUITE_SCRIPTS = (RUN_SUITES, CODE_QUALITY)   # by substring: the python script and the Rust binary alike
TEST_SCRIPT_SUFFIX = "_test.py"
TOP_SHOWN = 6
CPU_DIGITS = 1


# Where

def place(path: str | None, main_root: str, folder: bool = True) -> str | None:
    if not path or not path.startswith("/"):
        return None
    path = os.path.normpath(path)
    scratch = SCRATCH_PATTERN.match(path)
    if scratch:
        session = scratch.group("session")[:SESSION_SHOWN]
        parts = (scratch.group("rest") or "").split("/")
        x = parts[0] if (len(parts) > 1 or folder) else ""
        return SCRATCH_AT.format(session=session, x=x) if x else SCRATCH.format(session=session)
    main_root = os.path.normpath(main_root)
    if path == main_root or path.startswith(main_root + "/"):
        return MAIN
    parent, name = os.path.split(main_root)
    prefix = os.path.join(parent, name + "-")
    if path.startswith(prefix):
        short = path[len(prefix):].split("/", 1)[0]
        return short or None
    return None


def owner(where: str | None) -> str | None:
    if where is None or where == MAIN or where.startswith(SCRATCH.format(session="")):
        return where
    return where.split(OWNER_CUT, 1)[0]


# What

def program(token: str) -> str:
    """A command's program name: the basename, without ps's parentheses for a process with no arguments."""
    return os.path.basename(token.strip("()"))


def is_python(token: str) -> bool:
    return program(token).lower().startswith("python")


def tokens(command: str) -> list:
    try:
        return shlex.split(command)
    except ValueError:
        return command.split()


def _cut(words: list) -> list:
    """words up to the first shell separator or redirection."""
    out = []
    for word in words:
        if word in SEPARATORS or word.startswith(">") or (word[:1].isdigit() and ">" in word):
            break
        if word.endswith(";"):
            out.append(word[:-1])
            break
        out.append(word)
    return out


def _flags(words: list) -> list:
    return [w.split("=", 1)[0] for w in words if w.startswith("--")]


def _positional(words: list) -> list:
    return [w for w in words if not w.startswith("-")]


def _script(words: list) -> tuple:
    """(script, its arguments) for a python or shell command line, else (program, arguments)."""
    if not words:
        return "", []
    first = program(words[0])
    if is_python(words[0]) or first in SHELLS:
        for i, word in enumerate(words[1:], 1):
            if not word.startswith("-"):
                return os.path.basename(word), words[i + 1:]
            if word in ("-m", SHELL_SCRIPT_FLAG):
                return "", []
    return first, words[1:]


def _suites(args: list) -> str:
    n = sum(1 for w in args if w == ONLY_FLAG or w.startswith(ONLY_FLAG + "="))
    return SUITES_FULL if n == 0 else SUITES_ONE if n == 1 else SUITES_SOME.format(n=n)


def _mjob(args: list) -> str:
    rest = _positional(args)
    if rest[:1] == [MJOB_RUN] and len(rest) >= 3:
        return f"{MJOB} {rest[2]} {rest[1][:SHA_SHOWN]}"
    return " ".join([MJOB, *rest[:1]])


def _always(args: list) -> bool:
    return True


# name -> (run by a python interpreter, label(args), heavy(args))
NAMED = {
    SEOUL_PLAN: (True, lambda a: " ".join([SEOUL_LABEL, *(f for f in _flags(a) if f == CHECK_FLAG)]), _always),
    RUN_SUITES_PY: (True, _suites, _always),
    RUN_SUITES: (False, _suites, _always),
    CODE_QUALITY: (False, lambda a: " ".join([CODE_QUALITY, *_flags(a)]),
                   lambda a: not any(w in GATE_LIGHT for w in a)),
    MJOB: (False, _mjob, lambda a: _positional(a)[:1] == [MJOB_RUN]),
    LAND: (False, lambda a: " ".join([LAND, *_positional(a)[-1:]]), _always),
    CARGO: (False, lambda a: " ".join([CARGO, *[w for w in _positional(a) if not w.startswith("+")][:1]]),
            lambda a: False),
}


def match(words: list) -> tuple | None:
    """(label, heavy) for a command line's words from NAMED, or None."""
    words = _cut(words)
    if not words:
        return None
    name, args = _script(words)
    entry = NAMED.get(name)
    if entry is None or entry[0] != is_python(words[0]):
        return None
    _, label, heavy = entry
    return label(args), heavy(args)


def named(words: list) -> str | None:
    """The NAMED label for a command line's words, or None."""
    found = match(words)
    return found[0] if found else None


def _command_start(script: list, i: int) -> bool:
    """Whether script[i] is where a command starts: first, after a separator, a COMMAND_PREFIX or an assignment (so a
    grep or an editor naming a tool is not a run of it)."""
    if i == 0:
        return True
    before = script[i - 1]
    return (before in SEPARATORS or before in COMMAND_PREFIX or before.endswith(";")
            or ("=" in before and not before.startswith("-")))


def _script_matches(words: list):
    """The NAMED matches of the tools a shell's `-c` script runs, in order."""
    script = shell_script(words)
    for i in range(len(script)):
        found = match(script[i:]) if _command_start(script, i) else None
        if found:
            yield found


def is_heavy(command: str) -> bool:
    if not any(name in command for name in NAMED):
        return False   # most processes: no shlex needed
    words = tokens(command)
    found = match(words)
    if found:
        return found[1]
    return any(heavy for _, heavy in _script_matches(words))


def is_wrapper(words: list) -> bool:
    if not words:
        return True
    first = program(words[0])
    return first in WRAPPERS or (first in SHELLS and SHELL_SCRIPT_FLAG in words[1:])


def generic(words: list) -> str:
    if not words:
        return SHELL_LABEL
    if is_python(words[0]):
        for i, word in enumerate(words[1:], 1):
            if word == "-m" and i + 1 < len(words):
                return f"{PYTHON_LABEL} -m {words[i + 1]}"
            if word == SHELL_SCRIPT_FLAG:
                return f"{PYTHON_LABEL} -c"
            if not word.startswith("-"):
                return f"{PYTHON_LABEL} {os.path.basename(word)}"
        return PYTHON_LABEL
    name, _ = _script(words)
    return name or program(words[0])


def _flatten(words: list, depth: int) -> list:
    """words with each quoted word that holds spaces (an `eval '...'` string) split again, depth levels deep."""
    out = []
    for word in words:
        out.extend(_flatten(tokens(word), depth - 1) if depth and " " in word else [word])
    return out


def shell_script(words: list) -> list:
    """The words of a shell's `-c` script (ps shows it unquoted, so every word after -c), quoted strings in it split
    too, or []."""
    if words and program(words[0]) in SHELLS and SHELL_SCRIPT_FLAG in words[1:]:
        return _flatten(words[words.index(SHELL_SCRIPT_FLAG) + 1:], QUOTE_DEPTH)
    return []


def subtree(pid: int, procs: dict) -> list:
    """pid and its descendants, shallowest first."""
    children: dict = {}
    for child, value in procs.items():
        children.setdefault(value[0], []).append(child)
    order, queue = [], [pid]
    while queue:
        current = queue.pop(0)
        order.append(current)
        queue.extend(sorted(children.get(current, [])))
    return order


def what(pid: int, procs: dict) -> str:
    chain = [p for p in subtree(pid, procs) if p in procs]
    words = {p: tokens(procs[p][1]) for p in chain}
    for p in chain:
        label = named(words[p])
        if label:
            return label
    for label, _ in _script_matches(words.get(pid, [])):
        return label
    for p in chain:
        if not is_wrapper(words[p]):
            return generic(words[p])
    return SHELL_LABEL


# Top cpu

def kind(command: str, chain: list) -> str:
    words = command.split()
    if not words:
        return KIND_OTHER
    first = program(words[0])
    if first in PROGRAM_KINDS:
        return PROGRAM_KINDS[first]
    if first.startswith(CARGO + "-"):
        return KIND_CARGO
    if is_python(words[0]):
        lines = [command, *chain]
        if any(SEOUL_PLAN in line for line in lines):
            return KIND_SEOUL
        if any(script in line for script in SUITE_SCRIPTS for line in lines) or TEST_SCRIPT_SUFFIX in command:
            return KIND_SUITES
    elif any(line.split()[:1] and program(line.split()[0]) == CARGO for line in chain):
        return KIND_CARGO   # a test or build binary cargo runs
    return KIND_OTHER


def ancestry(pid: int, parents: dict) -> list:
    """pid's ancestors in parents (pid -> ppid), nearest first, pid itself left out."""
    chain, seen = [], {pid}
    pid = parents.get(pid)
    while pid in parents and pid not in seen:
        chain.append(pid)
        seen.add(pid)
        pid = parents[pid]
    return chain


def _path_owner(command: str, main_root: str) -> str | None:
    for word in command.split():
        if word.startswith("/") or (word.startswith("--") and "=/" in word):
            found = owner(place(word.split("=", 1)[-1], main_root, folder=False))
            if found:
                return found
    return None


def owners(rows: list, cwds: dict, main_root: str) -> dict:
    parents = {pid: ppid for pid, ppid, _, _ in rows}
    commands = {pid: command for pid, _, _, command in rows}
    own: dict = {}

    def direct(pid: int) -> str | None:
        if pid not in own:
            own[pid] = owner(place(cwds.get(pid), main_root)) or _path_owner(commands.get(pid, ""), main_root)
        return own[pid]

    out = {}
    for pid, _, _, _ in rows:
        found = direct(pid)
        if found is None:
            found = next((f for f in map(direct, ancestry(pid, parents)) if f), None)
        out[pid] = found or SYSTEM
    return out


def top(rows: list, who: dict, limit: int = TOP_SHOWN) -> list:
    """[{who, cpu, kinds}] for the limit busiest owners; kinds busiest first."""
    parents = {pid: ppid for pid, ppid, _, _ in rows}
    commands = {pid: command for pid, _, _, command in rows}
    sums: dict = {}
    for pid, _, cpu, command in rows:
        if cpu <= 0:
            continue
        name = who.get(pid, SYSTEM)
        entry = sums.setdefault(name, {"cpu": 0.0, "kinds": {}})
        entry["cpu"] += cpu
        found = kind(command, [commands[p] for p in ancestry(pid, parents) if p in commands])
        entry["kinds"][found] = entry["kinds"].get(found, 0.0) + cpu
    ranked = sorted(sums.items(), key=lambda item: (-item[1]["cpu"], item[0]))[:limit]
    return [{"who": name, "cpu": round(entry["cpu"], CPU_DIGITS),
             "kinds": [k for k, _ in sorted(entry["kinds"].items(), key=lambda item: (-item[1], item[0]))]}
            for name, entry in ranked]
