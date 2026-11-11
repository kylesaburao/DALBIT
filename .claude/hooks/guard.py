#!/usr/bin/env python3
"""PreToolUse hook: blocks the rule violations docs/ops/rules.md "Hooks" lists, with a one-line reason naming the rule.

Reads the hook's JSON on stdin and prints a deny decision, or nothing to allow. A command that names none of the words
a rule looks for exits at once. The rules are in guard_rules.py; .claude/hooks/tests/guard_test.py feeds sample inputs.
A hook bug never blocks work: the settings command exits 0 when this file is missing (Python's own exit 2 for a missing
script would block every call), and an exception exits 1, which Claude Code reports and lets the call through.
/usr/bin/python3 runs it directly: the pyenv shim alone costs more than the whole check.
"""
from __future__ import annotations

import json
import os
import sys

sys.dont_write_bytecode = True  # no __pycache__ beside the hooks
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import guard_rules as rules  # noqa: E402

HOOK_REPO = os.path.dirname(os.path.dirname(HERE))
BASH = "Bash"
EDITS = {"Edit", "Write", "MultiEdit", "NotebookEdit"}
EXECUTE_LUAU = "mcp__Roblox_Studio__execute_luau"
# A Bash command naming none of these can't trip a rule (prefilter only; the rules parse the command). "gate" covers the
# gate's crate and cache folders, `cargo run -p gate` and `mjob run <ref> gate`.
BASH_WORDS = ("code_quality", rules.GATE_PACKAGE, rules.ALLOW_RAISE, "git", "seoul_plan", "run_suites", "land.sh", "rm",
              "merge_baseline")


def deny(reason: str) -> None:
    print(json.dumps({"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "deny",
                                             "permissionDecisionReason": reason}}))


def decide(event: dict) -> str | None:
    tool = event.get("tool_name", "")
    tool_input = event.get("tool_input") or {}
    cwd = event.get("cwd") or os.getcwd()
    if tool in EDITS:
        return rules.gate_files_edit(tool_input, cwd)
    if tool == EXECUTE_LUAU:
        return rules.http_enabled(tool_input)
    if tool != BASH:
        return None
    command = tool_input.get("command", "") or ""
    if not any(w in command for w in BASH_WORDS):
        return None
    places = rules.Places.load(HOOK_REPO)
    return (rules.gate_files_bash(tool_input, cwd)
            or rules.checkouts(tool_input, cwd, places)
            or rules.foreground(tool_input, cwd)
            or rules.seoul_runs(tool_input, cwd)
            or rules.folder_deletes(tool_input, cwd, places))


def main() -> int:
    reason = decide(json.load(sys.stdin))
    if reason:
        deny(reason)
    return 0


if __name__ == "__main__":
    sys.exit(main())
