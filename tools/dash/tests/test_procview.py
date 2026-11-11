#!/usr/bin/env python3
"""procview's names over fixture paths and command lines: where a path is and whose it is, what a run is (past its
shell wrappers to the tool), each process's kind, and the top cpu sums over a fixture `ps` output; and the
observations' parsers (ps's elapsed time, lsof's cwd lines).
Run from the repo root: python3 tools/dash/tests/test_procview.py
"""
from __future__ import annotations

import unittest

import dashtest as dt

import procview as pv

observe = dt.observe

MAIN = "/Users/k/M/k-bbq-roblox"
SCRATCH = "/private/tmp/claude-501/-Users-k-M-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad"
WRAP = ("/bin/zsh -c source /Users/k/.claude/shell-snapshots/snapshot-zsh-1.sh 2>/dev/null || true && "
        "eval 'cd /x; python3 studio/gates/run_suites.py --only a --only b > $L 2>&1; echo \"DONE exit $?\" >> $L'")
PYTHON = "/Library/Developer/CommandLineTools/Library/Frameworks/Python3.framework/Versions/3.9/Python"
PS_OUT = f"""\
    1     0   0.0 /sbin/launchd
  408     1  45.2 /System/Library/WindowServer -daemon
30553     1  84.3 /Applications/RobloxStudio.app/Contents/MacOS/RobloxStudio -isInstallerLaunch true
  500     1   0.0 claude --model x
  501   500  10.2 claude --effort high
  600   500   0.0 {WRAP}
  601   600   0.5 {PYTHON} studio/gates/run_suites.py --only a --only b
  602   601  90.0 {PYTHON} studio/context/tests/seoul_site_test.py
  603   601  40.0 luau studio/npc/tests/x.luau
  700     1  60.0 {PYTHON} studio/context/seoul_plan.py --check
  701   700  80.0 {PYTHON} -c from multiprocessing.spawn import spawn_main; spawn_main()
  800     1   5.0 {PYTHON} {SCRATCH}/b10/probe.py
  900     1  30.0 /Users/k/.rustup/toolchains/x/bin/cargo test
  901   900  70.0 /Users/k/.rustup/toolchains/x/bin/rustc --crate-name geom
  902   900  20.0 (luau-lsp)
  903   900   2.0 /Users/k/M/k-bbq-roblox-b4-gate/tools/rs/target/debug/deps/roundtrip-cedddcef7fdd7c13
bad line
"""


def procs_of(rows: list) -> dict:
    return {pid: (ppid, command) for pid, ppid, _, command in rows}


class PlaceTest(unittest.TestCase):
    def test_place_and_owner(self) -> None:
        cases = [
            (MAIN, "main", "main"),
            (MAIN + "/studio/npc", "main", "main"),
            (MAIN + "-b2-lk-site", "b2-lk-site", "b2"),
            (MAIN + "-b4/tools/rs", "b4", "b4"),
            (MAIN + "-testplace2", "testplace2", "testplace2"),
            (MAIN + "-g2-60kit/", "g2-60kit", "g2"),
            (SCRATCH + "/b10/lk-site", "scratch:7656958b/b10", "scratch:7656958b/b10"),
            ("/tmp/claude-501/p/7656958b-x/scratchpad/mb1", "scratch:7656958b/mb1", "scratch:7656958b/mb1"),
            ("/", None, None),
            ("/Users/k/M/other", None, None),
            ("/Users/k/M/k-bbq-robloxy", None, None),
            (None, None, None),
            ("studio/x", None, None),
        ]
        for path, where, who in cases:
            with self.subTest(path=path):
                self.assertEqual(pv.place(path, MAIN), where)
                self.assertEqual(pv.owner(pv.place(path, MAIN)), who)

    def test_scratch_file_is_not_a_folder(self) -> None:
        self.assertEqual(pv.place(SCRATCH + "/probe.py", MAIN, folder=False), "scratch:7656958b")
        self.assertEqual(pv.place(SCRATCH + "/b10/probe.py", MAIN, folder=False), "scratch:7656958b/b10")
        self.assertEqual(pv.place(SCRATCH, MAIN), "scratch:7656958b")


class WhatTest(unittest.TestCase):
    def test_named(self) -> None:
        cases = [
            ("/bin/zsh tools/rs/bin/code_quality --full --rebaseline", "code_quality --full --rebaseline"),
            ("python3 studio/gates/run_suites.py", "run_suites (full)"),
            ("python3 -u studio/gates/run_suites.py --only a --only=b --only c", "run_suites (3 suites)"),
            ("python3 studio/context/seoul_plan.py --check", "seoul_plan --check"),
            ("python3 studio/context/seoul_plan.py", "seoul_plan"),
            ("/bin/zsh tools/land.sh --dry-run b4-63-dashfix", "land.sh b4-63-dashfix"),
            ("/Users/k/M/k-bbq-roblox/tools/rs/target/release/mjob run --keep 5483212d0abcdef gate", "mjob gate 5483212d0"),
            ("cargo +nightly test -p geom", "cargo test"),
            ("python3 other.py", None),
        ]
        for command, label in cases:
            with self.subTest(command=command):
                self.assertEqual(pv.named(pv.tokens(command)), label)

    def test_heavy(self) -> None:
        trees = "/Users/k/M/k-bbq-roblox-b4/tools/rs/target/code_quality-trees/ab12/release/code_quality"
        cases = [
            # the Python scripts, by their interpreter
            ("python3 studio/context/seoul_plan.py --check", True),
            (f"{PYTHON} studio/gates/run_suites.py --only a", True),
            # the Rust binaries by name: the gate (its wrapper or a built tree), run_suites, mjob run
            ("/bin/zsh tools/rs/bin/code_quality --full", True),
            (f"{trees} --full --rebaseline", True),
            (f"{trees} --self-test", False),
            ("tools/rs/bin/code_quality merge-baseline-lower a.json b.json", False),
            ("/Users/k/M/k-bbq-roblox/tools/rs/target/release/run_suites --only a", True),
            ("/Users/k/M/k-bbq-roblox/tools/rs/target/release/mjob run 5483212d0 gate", True),
            ("mjob checks", False),
            # land.sh
            ("/bin/zsh tools/land.sh b4-63-dashfix", True),
            # a shell's -c script that runs one, and one that only names one
            ("/bin/zsh -c source snap.sh && eval 'cd /x && L=/y; python3 studio/gates/run_suites.py > $L 2>&1'", True),
            ("/bin/zsh -c tools/land.sh b4 > /tmp/land.log 2>&1", True),
            ("/bin/zsh -c grep -n run_suites.py tools/land.sh; cat tools/rs/bin/code_quality", False),
            # not a run: the dropped Python gate, an editor, a grep, cargo, a python script of another name
            (f"{PYTHON} studio/gates/tests/code_quality_test.py --full", False),
            ("vim studio/gates/run_suites.py", False),
            ("grep -rn seoul_plan.py docs", False),
            ("cargo test", False),
            ("python3 run_suites", False),
            ("python3 other.py", False),
        ]
        for command, heavy in cases:
            with self.subTest(command=command):
                self.assertEqual(pv.is_heavy(command), heavy)

    def test_walks_past_wrappers(self) -> None:
        rows = observe.parse_top(PS_OUT)
        procs = procs_of(rows)
        self.assertEqual(pv.what(600, procs), "run_suites (2 suites)")
        self.assertEqual(pv.what(900, procs), "cargo test")
        self.assertEqual(pv.what(800, procs), "python3 probe.py")
        self.assertEqual(pv.what(701, procs), "python3 -c")

    def test_shell_script_fallback(self) -> None:
        # the wrapper's tool has not started yet: its -c script names it
        self.assertEqual(pv.what(1, {1: (0, WRAP)}), "run_suites (2 suites)")
        nested = {1: (0, "/bin/zsh -c 'time nohup env A=1 sleep 5'"), 2: (1, "time nohup env A=1 sleep 5"),
                  3: (2, "nohup env A=1 sleep 5"), 4: (3, "env A=1 sleep 5"), 5: (4, "sleep 5")}
        self.assertEqual(pv.what(1, nested), "sleep")
        self.assertEqual(pv.what(1, {1: (0, "/bin/zsh -c 'true'")}), pv.SHELL_LABEL)
        self.assertEqual(pv.what(1, {1: (0, "/bin/zsh ./tools/rs/check.sh"), 2: (1, "cargo clippy")}), "cargo clippy")


class TopTest(unittest.TestCase):
    def test_parse(self) -> None:
        rows = observe.parse_top(PS_OUT)
        self.assertEqual(len(rows), 16)
        self.assertEqual(rows[1], (408, 1, 45.2, "/System/Library/WindowServer -daemon"))
        self.assertEqual(rows[-2], (902, 900, 20.0, "(luau-lsp)"))

    def test_kinds(self) -> None:
        rows = observe.parse_top(PS_OUT)
        parents = {pid: ppid for pid, ppid, _, _ in rows}
        commands = {pid: command for pid, _, _, command in rows}
        got = {pid: pv.kind(commands[pid], [commands[p] for p in pv.ancestry(pid, parents)]) for pid in commands}
        under_rust = pv.kind(f"{PYTHON} studio/npc/tests/check.py", ["/x/tools/rs/target/release/run_suites --only a"])
        self.assertEqual(under_rust, pv.KIND_SUITES)
        self.assertEqual(got, {1: pv.KIND_OTHER, 408: pv.KIND_OTHER, 30553: pv.KIND_STUDIO, 500: pv.KIND_CLAUDE,
                               501: pv.KIND_CLAUDE, 600: pv.KIND_OTHER, 601: pv.KIND_SUITES, 602: pv.KIND_SUITES,
                               603: pv.KIND_LUAU, 700: pv.KIND_SEOUL, 701: pv.KIND_SEOUL, 800: pv.KIND_OTHER,
                               900: pv.KIND_CARGO, 901: pv.KIND_RUSTC, 902: pv.KIND_LSP, 903: pv.KIND_CARGO})

    def test_owners_and_top(self) -> None:
        rows = observe.parse_top(PS_OUT)
        cwds = {500: MAIN, 600: MAIN + "-b2-lk-site", 700: MAIN + "-g2-60kit", 900: MAIN + "-b4-gate/tools/rs",
                408: "/", 30553: "/"}
        who = pv.owners(rows, cwds, MAIN)
        self.assertEqual(who[501], "main")             # its parent's folder
        self.assertEqual(who[602], "b2")               # its ancestor's folder
        self.assertEqual(who[701], "g2")
        self.assertEqual(who[800], "scratch:7656958b/b10")   # a path in its command line
        self.assertEqual(who[408], pv.SYSTEM)
        got = pv.top(rows, who, limit=4)
        self.assertEqual([(r["who"], r["cpu"]) for r in got],
                         [("g2", 140.0), ("b2", 130.5), ("system", 129.5), ("b4", 122.0)])
        self.assertEqual([r["kinds"] for r in got],
                         [[pv.KIND_SEOUL], [pv.KIND_SUITES, pv.KIND_LUAU], [pv.KIND_STUDIO, pv.KIND_OTHER],
                          [pv.KIND_RUSTC, pv.KIND_CARGO, pv.KIND_LSP]])
        self.assertEqual(len(pv.top(rows, who)), 6)


class ObserveParseTest(unittest.TestCase):
    def test_elapsed(self) -> None:
        self.assertEqual(observe.elapsed_s("01:02"), 62)
        self.assertEqual(observe.elapsed_s("03:01:02"), 3 * 3600 + 62)
        self.assertEqual(observe.elapsed_s("2-03:01:02"), 2 * 86400 + 3 * 3600 + 62)
        self.assertIsNone(observe.elapsed_s("x"))
        self.assertIsNone(observe.elapsed_s("1-2-03:04"))

    def test_lsof(self) -> None:
        out = "p12\nfcwd\nn/Users/k/M/k-bbq-roblox-b4\np13\nfcwd\nn/\n"
        self.assertEqual(observe.parse_lsof(out), {12: "/Users/k/M/k-bbq-roblox-b4", 13: "/"})


if __name__ == "__main__":
    unittest.main()
