"""Splits a Bash tool command line into simple commands for the guard hook (guard.py).

parse(text, cwd) returns a list of Command: the words of one simple command (leading VAR=value words and wrappers such as
nohup, env, time and timeout removed), its redirects as (operator, target) pairs, the working directory it runs in (a
`cd X` before it with `;`, `&&` or a newline moves it), its pipeline and its place in that pipeline, and the body of a
heredoc fed to it. `bash -c '...'`, `sh -c`, `zsh -c` and `eval` are parsed again, so the commands inside them count.

It is a reader of command lines, not a shell: no expansion beyond `~` and $HOME, and no parameter or glob expansion.
Unbalanced quotes fall back to splitting on the separators and whitespace, so a parse never raises.
"""
from __future__ import annotations

import os
import re
import shlex

OPERATORS = ("&>>", "<<<", "&&", "||", "|&", ">>", "&>", ">|", ">&", "<&", "<<", "<>", ";;", "&", "|", ";", "(", ")",
             "<", ">")
SEPARATORS = {"&&", "||", "|", "|&", ";", ";;", "&", "(", ")"}
PIPES = {"|", "|&"}
CWD_KEEPERS = {";", ";;", "&&"}
WRITE_REDIRECTS = {">", ">>", ">|", "&>", "&>>", "<>"}
REDIRECTS = WRITE_REDIRECTS | {"<", "<<", "<<<", ">&", "<&"}
FD_DUPS = {">&", "<&"}
PUNCTUATION = ";&|()<>\n"
SHELLS = {"bash", "sh", "zsh", "dash"}
SHELL_COMMAND_FLAG = "c"
EVAL = "eval"
WRAPPERS = {"nohup", "time", "command", "exec", "builtin", "noglob", "caffeinate", "env", "nice", "timeout",
            "gtimeout", "stdbuf", "sudo", "mgate"}  # mgate <command> (tools/rs/README.md "mgate")
# Wrappers whose command follows a separator word: `mhold slots <profile> [--quiet] -- <command>`
# (tools/rs/README.md "mhold"); without the separator (`mhold land`) the word is the command itself.
WRAPPERS_UNTIL_SEP = {"mhold": "--"}
WRAPPERS_WITH_VALUE = {"nice": {"-n"}, "timeout": {"-s", "-k", "--signal", "--kill-after"},
                       "gtimeout": {"-s", "-k", "--signal", "--kill-after"}, "sudo": {"-u", "-g"}}
WRAPPERS_WITH_POSITIONAL = {"timeout", "gtimeout"}  # the duration before the command
ASSIGNMENT = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*=")
HEREDOC = re.compile(r"<<(-?)[ \t]*(['\"]?)([A-Za-z_][A-Za-z0-9_]*)\2")
HEREDOC_TOKEN = "__guard_heredoc_{}__"
HEREDOC_TOKEN_RE = re.compile(r"^__guard_heredoc_(\d+)__$")
HOME_VARS = ("${HOME}", "$HOME")
CD = {"cd", "pushd"}


class Command:
    """One simple command (a plain class: dataclasses' import costs the hook several ms per call)."""

    def __init__(self, words: list[str], redirects: list[tuple[str, str]], cwd: str, pipeline: int, position: int,
                 background: bool) -> None:
        self.words = words
        self.redirects = redirects
        self.cwd = cwd
        self.pipeline = pipeline
        self.position = position
        self.background = background
        self.stdin_text = ""

    @property
    def name(self) -> str:
        return os.path.basename(self.words[0]) if self.words else ""


def resolve(path: str, cwd: str) -> str:
    """An absolute, normalised path for a word, against cwd."""
    for var in HOME_VARS:
        if path.startswith(var):
            path = "~" + path[len(var):]
    path = os.path.expanduser(path)
    if not os.path.isabs(path):
        path = os.path.join(cwd, path)
    return os.path.normpath(path)


def _split_heredocs(text: str) -> tuple[str, list[str]]:
    """Moves each heredoc body out of the text, leaving `< __guard_heredoc_N__` in its place."""
    lines = text.split("\n")
    out: list[str] = []
    bodies: list[str] = []
    i = 0
    while i < len(lines):
        line = lines[i]
        pending = []

        def take(m: re.Match) -> str:
            pending.append((m.group(1) == "-", m.group(3)))
            bodies.append("")
            return "< " + HEREDOC_TOKEN.format(len(bodies) - 1)

        first = len(bodies)
        out.append(HEREDOC.sub(take, line))
        i += 1
        for k, (strip_tabs, delim) in enumerate(pending):
            body = []
            while i < len(lines):
                candidate = lines[i].lstrip("\t") if strip_tabs else lines[i]
                i += 1
                if candidate.strip() == delim:
                    break
                body.append(lines[i - 1])
            bodies[first + k] = "\n".join(body)
    return "\n".join(out), bodies


def _split_operators(token: str) -> list[str]:
    """A run of punctuation as shell operators, newlines as `;`."""
    parts = []
    rest = token
    while rest:
        if rest[0] == "\n":
            parts.append(";")
            rest = rest[1:]
            continue
        for op in OPERATORS:
            if rest.startswith(op):
                parts.append(op)
                rest = rest[len(op):]
                break
        else:
            parts.append(rest[0])
            rest = rest[1:]
    return parts


def _tokens(text: str) -> list[tuple[str, bool]]:
    """(token, is_operator) pairs."""
    lex = shlex.shlex(text, posix=True, punctuation_chars=PUNCTUATION)
    lex.whitespace = " \t\r"
    lex.whitespace_split = True
    out = []
    for tok in lex:
        if tok and all(ch in PUNCTUATION for ch in tok):
            out.extend((op, True) for op in _split_operators(tok))
        else:
            out.append((tok, False))
    return out


def _fallback_tokens(text: str) -> list[tuple[str, bool]]:
    out = []
    for piece in re.split(r"(&&|\|\||\|&|;|\||\n|&)", text):
        if piece in SEPARATORS or piece == "\n":
            out.append((";" if piece == "\n" else piece, True))
        else:
            out.extend((w.strip("'\""), False) for w in piece.split())
    return out


def _strip_wrappers(words: list[str]) -> list[str]:
    words = list(words)
    while words:
        if ASSIGNMENT.match(words[0]):
            words.pop(0)
            continue
        name = os.path.basename(words[0])
        sep = WRAPPERS_UNTIL_SEP.get(name)
        if sep is not None and sep in words:
            words = words[words.index(sep) + 1:]
            continue
        if name not in WRAPPERS:
            break
        words.pop(0)
        with_value = WRAPPERS_WITH_VALUE.get(name, set())
        while words and (words[0].startswith("-") or (name == "env" and ASSIGNMENT.match(words[0]))):
            flag = words.pop(0)
            if flag in with_value and words:
                words.pop(0)
        if name in WRAPPERS_WITH_POSITIONAL and words:
            words.pop(0)
    return words


def parse(text: str, cwd: str, _depth: int = 0) -> list[Command]:
    text = text.replace("\\\n", " ")
    text, bodies = _split_heredocs(text)
    try:
        tokens = _tokens(text)
    except ValueError:
        tokens = _fallback_tokens(text)

    commands: list[Command] = []
    raw: list[str] = []
    redirects: list[tuple[str, str]] = []
    pipeline = 0
    position = 0
    state = {"cwd": cwd}

    def finish(sep: str) -> None:
        nonlocal raw, redirects, pipeline, position
        words = _strip_wrappers(raw)
        if words or redirects:
            cmd = Command(words=words, redirects=redirects, cwd=state["cwd"], pipeline=pipeline, position=position,
                          background=(sep == "&"))
            for op, target in redirects:
                m = HEREDOC_TOKEN_RE.match(target)
                if op == "<" and m:
                    cmd.stdin_text = bodies[int(m.group(1))]
            commands.append(cmd)
            if cmd.name in CD and sep in CWD_KEEPERS | {""}:
                target = next((w for w in words[1:] if not w.startswith("-")), "~")
                state["cwd"] = resolve(target, state["cwd"])
            if _depth < 3 and words:
                inner = None
                if cmd.name in SHELLS:
                    for k, w in enumerate(words[1:-1], start=1):
                        if w.startswith("-") and not w.startswith("--") and SHELL_COMMAND_FLAG in w:
                            inner = words[k + 1]
                            break
                elif cmd.name == EVAL:
                    inner = " ".join(words[1:])
                if inner is not None:
                    for sub in parse(inner, state["cwd"], _depth + 1):
                        sub.pipeline = -1 - len(commands)  # its own pipelines, apart from the outer ones
                        commands.append(sub)
        if sep in PIPES:
            position += 1
        else:
            pipeline += 1
            position = 0
        raw = []
        redirects = []

    i = 0
    while i < len(tokens):
        tok, is_op = tokens[i]
        if is_op and tok in REDIRECTS:
            if raw and raw[-1].isdigit() and tok not in ("<<", "<<<"):
                raw.pop()  # a file descriptor number, as in 2>&1
            target = tokens[i + 1][0] if i + 1 < len(tokens) and not tokens[i + 1][1] else ""
            if tok in FD_DUPS and (target.isdigit() or target == "-"):
                i += 2
                continue
            redirects.append((tok, target))
            i += 2 if target else 1
            continue
        if is_op:
            finish(tok)
        else:
            raw.append(tok)
        i += 1
    finish("")
    return commands
