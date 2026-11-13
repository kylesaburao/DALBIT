#!/usr/bin/env python3
"""Feeds sample tool inputs to .claude/hooks/guard.py and checks each is allowed or denied, and fast.

Run from the repo root: python3 .claude/hooks/tests/guard_test.py

Each case runs the hook as Claude Code does (JSON on stdin, a fresh process) against a fixture tree in a temp dir: a main
checkout with studio/ and a builder worktree nested under .claude/worktrees, and the test-place checkouts the real
tools/director/places.sh table names, beside it. The hook reads the fixture main checkout from MOONLIGHT_GUARD_MAIN and
the running processes from MOONLIGHT_GUARD_PS_FILE, so no live checkout or Seoul run is touched or read. It prints PASS or
FAIL per case with its CPU time, the slowest case's CPU time as a reported figure (not a verdict: a test never asserts on
time, docs/BUILDER.md "Tests stay cheap"), then `DONE <n> passed, <m> failed`, and exits nonzero on a failure.
"""
from __future__ import annotations

import json
import os
import re
import resource
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
HOOKS = os.path.dirname(HERE)
REPO = os.path.dirname(os.path.dirname(HOOKS))
SETTINGS = os.path.join(REPO, ".claude", "settings.json")
PROJECT_DIR_ENV = "CLAUDE_PROJECT_DIR"
GUARD_NAME = "guard.py"
sys.path.insert(0, HOOKS)
import guard_rules as rules  # noqa: E402

ALLOW, DENY = "allow", "deny"
# The target per hook call (the brief, 2026-11-11: "under about 100 ms"), as CPU time (user plus sys, the shell that
# starts the hook included), printed beside the slowest case for the reader; it is not asserted (docs/BUILDER.md "Tests
# stay cheap": tests are deterministic).
TARGET_MS = 100
# Guards a hung hook only, far above any load; its expiry is reported as a hang, never as a slow pass or fail.
HANG_GUARD_S = 600
BG = {"run_in_background": True}


GATE_BASELINE_SOURCE = os.path.join(rules.GATE_CRATE, "src", "baseline.rs")
GATE_BASELINE_CONST = re.compile(r'^pub const BASELINE: &str = "([^"]+)";$', re.MULTILINE)


def gate_baseline_path() -> str:
    """The gate's own BASELINE constant (read from its Rust source), so the hook's copy of the path is checked against
    it."""
    with open(os.path.join(REPO, GATE_BASELINE_SOURCE), encoding="utf-8") as f:
        m = GATE_BASELINE_CONST.search(f.read())
    return m.group(1) if m else f"no BASELINE constant in {GATE_BASELINE_SOURCE}"


def fixture(root: str) -> dict:
    main = os.path.join(root, "k-bbq-roblox")
    worktree = os.path.join(main, ".claude", "worktrees", "agent-x")
    os.environ[rules.MAIN_ENV] = main
    served = rules.Places.load(REPO).served  # places.sh's checkout names, beside the fixture main checkout
    test_place = served[0]
    for d in (os.path.join(main, ".git"), os.path.join(main, "studio", "npc", "client"), os.path.join(main, "docs"),
              os.path.join(worktree, "studio", "npc"), os.path.join(test_place, "studio", "club", "client")):
        os.makedirs(d, exist_ok=True)
    for checkout in (worktree, test_place):
        with open(os.path.join(checkout, ".git"), "w") as f:
            f.write(f"gitdir: {main}/.git/worktrees/{os.path.basename(checkout)}\n")
    ps_none = os.path.join(root, "ps-none.txt")
    ps_one = os.path.join(root, "ps-one.txt")
    with open(ps_none, "w") as f:
        f.write("  101     1 /bin/zsh -c python3 studio/context/seoul_plan.py --check > log 2>&1\n"
                "  102   101 /usr/bin/python3 studio/context/seoul_plan_diff.py a b\n")
    with open(ps_one, "w") as f:
        f.write("  201     1 /bin/zsh -c python3 studio/context/seoul_plan.py --check > log 2>&1\n"
                "  202   201 /Library/Frameworks/Python.framework/Versions/3.9/Resources/Python.app/Contents/MacOS/Python "
                "studio/context/seoul_plan.py --check\n"
                "  203   202 /Library/Frameworks/Python.framework/Versions/3.9/Resources/Python.app/Contents/MacOS/Python "
                "studio/context/seoul_plan.py --check\n")
    return {"main": main, "worktree": worktree, "test_place": test_place, "root": root, "ps_none": ps_none,
            "ps_one": ps_one}


def cases(fx: dict) -> list[tuple]:
    m, w, t = fx["main"], fx["worktree"], fx["test_place"]
    gate = rules.GATE_WRAPPER
    base = rules.BASELINE
    crate = rules.GATE_CRATE
    build = f"/private/tmp/{rules.SHARED_TARGET}"
    entry = f"{m}/{rules.GATE_CACHE}/analyze-1.ab12.bin"
    bash = lambda cmd, **extra: ("Bash", {"command": cmd, **extra})  # noqa: E731
    docs_edit = ("p = 'docs/ops/gates.md'\ns = open(p).read()\n"
                 f"s = s.replace('{gate} --full --rebaseline', '{gate} --rebaseline')\n"
                 f"s = s.replace('the baseline, {base}', 'the baseline')\nopen(p, 'w').write(s)\n")
    return [
        # 1. the gate's files
        ("edit baseline", ("Edit", {"file_path": f"{w}/{base}", "old_string": "1", "new_string": "0"}), w, DENY),
        ("write the wrapper", ("Write", {"file_path": f"{w}/{gate}", "content": ""}), w, DENY),
        ("multiedit baseline relative", ("MultiEdit", {"file_path": base, "edits": []}), w, DENY),
        ("edit the gate's source", ("Edit", {"file_path": f"{w}/{crate}/src/ratchet.rs"}), w, DENY),
        ("write the gate's build.rs", ("Write", {"file_path": f"{w}/{crate}/build.rs", "content": ""}), w, DENY),
        ("edit a parity script", ("Edit", {"file_path": f"{w}/{crate}/parity/parity.sh"}), w, DENY),
        ("write a cache entry", ("Write", {"file_path": entry, "content": ""}), w, DENY),
        ("edit another crate", ("Edit", {"file_path": f"{w}/tools/rs/mjob/src/checks.rs"}), w, ALLOW),
        ("edit a module", ("Edit", {"file_path": f"{w}/studio/npc/Machine.luau"}), w, ALLOW),
        ("gate run with log", bash(f"{gate} > /tmp/g.log 2>&1; echo DONE $?", **BG), w, ALLOW),
        ("gate rebaseline", bash(f"{gate} --rebaseline > log 2>&1", **BG), w, ALLOW),
        ("gate self-test", bash(f"{gate} --self-test"), w, ALLOW),
        ("gate self-test abbreviated", bash(f"{gate} --self"), w, ALLOW),
        ("gate dump-analyze", bash(f"{gate} --dump-analyze /tmp/a.json", **BG), w, ALLOW),
        ("gate dump-analyze onto baseline", bash(f"{gate} --dump-analyze {base}", **BG), w, DENY),
        ("gate dump-analyze= onto baseline", bash(f"{gate} --dump={base}", **BG), w, DENY),
        ("allow-raise", bash(f"{gate} --rebaseline --allow-raise", **BG), w, DENY),
        ("allow-raise in bash -c", bash(f"bash -c '{gate} --rebaseline --allow-raise'", **BG), w, DENY),
        ("allow-raise=", bash(f"{gate} --rebaseline --allow-raise=1", **BG), w, DENY),
        ("allow-raise as --a", bash(f"{gate} --rebaseline --a", **BG), w, DENY),
        ("allow-raise as --al", bash(f"{gate} --rebaseline --al", **BG), w, DENY),
        ("allow-raise as --allow-r", bash(f"{gate} --rebase --allow-r", **BG), w, DENY),
        ("allow-raise as --allo=x", bash(f"{gate} --rebaseline --allo=x", **BG), w, DENY),
        ("allow-raise to the binary", bash(f"{m}/tools/rs/target/release/code_quality --rebaseline --all", **BG), w,
         DENY),
        ("allow-raise through zsh", bash(f"zsh {gate} --rebaseline --allow", **BG), w, DENY),
        ("allow-raise through cargo run",
         bash("cd tools/rs && cargo run --release -p gate -- --rebaseline --al", **BG), w, DENY),
        ("allow-raise through cargo run --bin",
         bash("cargo run --release --bin=code_quality -- --rebaseline --allow-ra", **BG), w, DENY),
        ("allow-raise through mjob", bash("mjob run --keep main gate --rebaseline --al > log 2>&1", **BG), w, DENY),
        ("allow-raise through mgate", bash(f"mgate {gate} --rebaseline --allow-r > log 2>&1", **BG), w, DENY),
        ("allow-raise through mhold slots",
         bash(f"tools/rs/bin/mhold slots check -- {gate} --rebaseline --al > log 2>&1", **BG), w, DENY),
        ("dump-analyze onto baseline through mgate", bash(f"mgate {gate} --dump={base}", **BG), w, DENY),
        ("dump-analyze onto baseline through mhold slots",
         bash(f"tools/rs/bin/mhold slots check --quiet -- {gate} --dump-analyze {base}", **BG), w, DENY),
        ("gate through mgate with log", bash(f"mgate {gate} --check-new > log 2>&1", **BG), w, ALLOW),
        ("cargo test through mhold slots", bash("tools/rs/bin/mhold slots check -- cargo test -p mjob"), w, ALLOW),
        ("mhold land is no wrapper", bash("tools/rs/bin/mhold land /x feature", **BG), w, ALLOW),
        ("cargo fmt --all", bash("cd tools/rs && cargo fmt --all -- --check"), w, ALLOW),
        ("cargo test -p gate --all-targets", bash("cd tools/rs && cargo test -p gate --all-targets", **BG), w, ALLOW),
        ("git log --all naming the gate", bash(f"git log --all --oneline -- {crate}"), w, ALLOW),
        ("mjob suites --all", bash("mjob run main suites gate --all > log 2>&1", **BG), w, ALLOW),
        ("grep for allow-raise", bash("grep -rn -- --allow-raise docs/ops/rules.md"), w, ALLOW),
        ("commit message naming allow-raise",
         bash(f'git commit -m "hooks: deny --allow-raise and writes to {base}"'), w, ALLOW),
        ("sed -n read of gate", bash(f"sed -n 60,130p {gate}"), w, ALLOW),
        ("sed -n read of the gate's source", bash(f"sed -n 1,40p {crate}/src/lib.rs"), w, ALLOW),
        ("head of baseline", bash(f"head -c 1500 {base}"), w, ALLOW),
        ("python reads baseline", bash(f"python3 -c \"import json; d=json.load(open('{base}')); print(len(d))\""), w,
         ALLOW),
        ("jq read", bash(f"jq '.[\"x\"]' {base} | head"), w, ALLOW),
        ("git show baseline to stdout", bash(f"git show origin/main:{base} | head -5"), w, ALLOW),
        ("git add baseline", bash(f"git add {base} && git commit -m merge"), w, ALLOW),
        ("merge route", bash(f"{gate} {rules.MERGE_SUBCOMMAND} /tmp/o.json /tmp/t.json {base}"), w, ALLOW),
        ("merge route's help", bash(f"{gate} {rules.MERGE_SUBCOMMAND} --help"), w, ALLOW),
        # a restore of a folder above the gate's files restores them too
        ("git checkout ref -- tools/rs", bash("git checkout main -- tools/rs"), w, DENY),
        ("git checkout ref -- tools", bash("git checkout main -- tools"), w, DENY),
        ("git checkout ref -- studio/gates", bash("git checkout main -- studio/gates"), w, DENY),
        ("git checkout ref -- studio", bash("git checkout main -- studio"), w, DENY),
        ("git checkout ref -- .", bash("git checkout main -- ."), w, DENY),
        ("git checkout ref -- the root by absolute path", bash(f"git checkout main -- {w}"), w, DENY),
        ("git checkout ref folder, no --", bash("git checkout main tools/rs"), w, DENY),
        ("git checkout --theirs -- .", bash("git checkout --theirs -- ."), w, DENY),
        ("git -C checkout ref -- .", bash(f"git -C {w} checkout HEAD~3 -- ."), m, DENY),
        ("git restore --source ref -- tools/rs", bash("git restore --source main -- tools/rs"), w, DENY),
        ("git restore --source=ref studio/gates", bash("git restore --source=main studio/gates"), w, DENY),
        ("git restore -- .", bash("git restore -- ."), w, DENY),
        ("git checkout ref -- a doc", bash("git checkout main -- docs/ops/gates.md"), w, ALLOW),
        ("git restore --source ref -- a doc folder", bash("git restore --source main -- docs"), w, ALLOW),
        ("git checkout ref -- a sibling of the gate's crate", bash("git checkout main -- tools/rs/mjob"), w, ALLOW),
        ("git checkout -- . with no ref", bash("git checkout -- ."), w, ALLOW),
        ("git checkout a new branch", bash("git checkout -b x main"), w, ALLOW),
        ("sed -i baseline", bash(f"sed -i '' 's/\"literals\": 3/\"literals\": 4/' {base}"), w, DENY),
        ("sed -Ei gate", bash(f"sed -Ei 's/120/600/' {gate}"), w, DENY),
        ("sed -i the gate's source", bash("cd tools/rs/gate/src && sed -i '' 's/120/600/' analyze/mod.rs"), w, DENY),
        ("perl -pi baseline", bash(f"perl -pi -e 's/3/4/' {base}"), w, DENY),
        ("jq redirect onto baseline", bash(f"jq . /tmp/x.json > {base}"), w, DENY),
        ("cat append onto gate", bash(f"cat /tmp/p >> {gate}"), w, DENY),
        ("redirect into the gate's crate", bash(f"echo x > {crate}/src/keys.rs"), w, DENY),
        ("redirect into the gate's cache", bash(f"echo x > {entry}"), w, DENY),
        ("tee baseline", bash(f"jq . /tmp/x.json | tee {base}"), w, DENY),
        ("cp onto baseline", bash(f"cp /tmp/x.json {base}"), w, DENY),
        ("cp baseline out", bash(f"cp {base} /tmp/x.json"), w, ALLOW),
        ("cp -r the gate's crate out", bash(f"cp -r {crate} /tmp/gate-copy"), w, ALLOW),
        ("cp into the gate's cache", bash(f"cp /tmp/x.bin {entry}"), w, DENY),
        ("mv onto baseline after cd", bash("cd studio/gates && mv /tmp/x.json code_quality_baseline.json"), w, DENY),
        ("mv a cache entry out", bash(f"mv {entry} /tmp/x.bin"), w, ALLOW),
        ("mv a cache entry onto another", bash(f"mv {entry} {m}/{rules.GATE_CACHE}/analyze-1.cd34.bin"), w, DENY),
        ("mv the gate's source out", bash(f"mv {crate}/src/ratchet.rs /tmp/r.rs"), w, DENY),
        ("rm a cache entry", bash(f"rm {entry}"), w, ALLOW),
        ("rm -rf the gate's cache", bash(f"rm -rf {m}/{rules.GATE_CACHE}"), w, ALLOW),
        ("rm the gate's source", bash(f"rm {crate}/src/ratchet.rs"), w, DENY),
        ("rm the wrapper", bash(f"rm -f {gate}"), w, DENY),
        ("git rm the gate's source", bash(f"git rm -q {crate}/src/ratchet.rs"), w, DENY),
        ("git checkout main -- baseline", bash(f"git checkout origin/main -- {base}"), w, DENY),
        ("git checkout --theirs baseline", bash(f"git checkout --theirs {base}"), w, DENY),
        ("git restore --source baseline", bash(f"git restore --source=HEAD~3 {base}"), w, DENY),
        ("git checkout the gate's source", bash(f"git checkout HEAD~2 -- {crate}/src/ratchet.rs"), w, DENY),
        ("git show onto baseline", bash(f"git show main:{base} > {base}"), w, DENY),
        ("python writes baseline", bash(f"python3 -c \"open('{base}','w').write('{{}}')\""), w, DENY),
        ("python heredoc writes baseline",
         bash(f"python3 - <<'EOF'\nimport json\nd = json.load(open('{base}'))\njson.dump(d, open('{base}', 'w'))\nEOF"),
         w, DENY),
        ("python writes baseline through a name",
         bash(f"python3 - <<'EOF'\nimport json\np = '{base}'\nd = json.load(open(p))\nwith open(p, 'w') as f:\n"
              f"    json.dump(d, f)\nEOF"), w, DENY),
        ("python writes the gate's source by Path",
         bash(f"python3 -c \"from pathlib import Path; Path('{crate}/src/keys.rs').write_text('')\""), w, DENY),
        ("python copies onto baseline", bash(f"python3 -c \"import shutil; shutil.copy('/tmp/x.json', '{base}')\""),
         w, DENY),
        ("python writes an unknown path, naming the baseline",
         bash(f"python3 -c \"import sys; open(sys.argv[1], 'w').write(open('{base}').read())\" /tmp/x"), w, DENY),
        ("python edits a doc naming the gate's paths", bash(f"python3 - <<'EOF'\n{docs_edit}EOF"), w, ALLOW),
        ("python edits a doc in a loop, naming the baseline",
         bash(f"python3 - <<'EOF'\nfor p in ['docs/ops/gates.md', 'docs/BUILDER.md']:\n"
              f"    s = open(p).read().replace('{base}', 'the baseline')\n    open(p, 'w').write(s)\nEOF"), w, ALLOW),
        ("python deletes the gate's cache",
         bash(f"python3 -c \"import shutil; shutil.rmtree('{m}/{rules.GATE_CACHE}')\""), w, ALLOW),
        ("python deletes the gate's source", bash(f"python3 -c \"import os; os.remove('{crate}/src/keys.rs')\""), w,
         DENY),
        ("python writes the gate's lib.rs", bash(f"python3 -c \"open('{crate}/src/lib.rs', 'w').write('')\""), w, DENY),
        ("python writes the gate's lib.rs joined from parts",
         bash(f"python3 -c \"import os; open(os.path.join('{os.path.dirname(crate)}', "
              f"'{os.path.basename(crate)}/src/lib.rs'), 'w').write('')\""), w, DENY),
        # a mention counts only as whole path parts: another crate's gate.rs and gate/ aren't the gate's crate
        ("python splits another crate's study/gate.rs into gate/",
         bash("cd tools/rs/seoul-facades/src/study && python3 -c \"for p in ['gate.rs', 'gate/mod.rs']:\n"
              "    open(p, 'w').write('')\""), w, ALLOW),
        ("python writes another crate's study/gate.rs and gate/mod.rs by full path",
         bash("python3 -c \"import os\nd = 'tools/rs/seoul-facades/src/study'\nfor f in ['gate.rs', 'gate/mod.rs']:\n"
              "    open(os.path.join(d, f), 'w').write('')\""), w, ALLOW),
        ("python writes another crate's src/study/gate.rs, src/study/gate/mod.rs and tests/gate.rs",
         bash("python3 - <<'EOF'\nimport os\nroot = 'tools/rs/seoul-facades'\n"
              "for d, f in [('src/study', 'gate.rs'), ('src/study/gate', 'mod.rs'), ('tests', 'gate.rs')]:\n"
              "    open(os.path.join(root, d, f), 'w').write('')\nEOF"), w, ALLOW),
        # a relative target resolves against the command's cwd, after any cd
        ("python writes the gate's lib.rs after cd to its parent",
         bash(f"cd {os.path.dirname(crate)} && python3 -c \"open('{os.path.basename(crate)}/src/lib.rs', 'w')"
              f".write('')\""), w, DENY),
        ("python writes lib.rs after cd into the gate's crate",
         bash(f"cd {crate} && python3 -c \"open('src/lib.rs', 'w').write('')\""), w, DENY),
        ("python writes another crate's gate.rs after cd to tools/rs",
         bash(f"cd {os.path.dirname(crate)} && python3 -c \"open('seoul-facades/src/study/gate.rs', 'w').write('')\""),
         w, ALLOW),
        ("python joins a gate folder part into another crate's path after cd to tools/rs",
         bash(f"cd {os.path.dirname(crate)} && python3 -c \"import os; "
              f"open(os.path.join('seoul-facades/src/study', 'gate', 'mod.rs'), 'w').write('')\""), w, ALLOW),
        ("node writes, naming the baseline",
         bash(f"node -e \"require('fs').writeFileSync('/tmp/x', require('fs').readFileSync('{base}'))\""), w, DENY),
        ("other script given baseline", bash(f"python3 /tmp/fix.py {base}"), w, DENY),
        ("other script given the gate's source", bash(f"python3 /tmp/fix.py {crate}/src/keys.rs"), w, DENY),
        ("json.tool read", bash(f"python3 -m json.tool {base}"), w, ALLOW),
        ("cp onto the gate's build", bash(f"cp /tmp/x {build}/release/code_quality"), w, DENY),
        ("cp onto a checkout's link of the build", bash(f"cp /tmp/x {build}/code_quality-trees/%a%b/code_quality"), w,
         DENY),
        ("rm -rf the build folder", bash(f"rm -rf {build}"), w, ALLOW),
        ("cp the build out", bash(f"cp {build}/release/code_quality /tmp/cq"), w, ALLOW),
        ("python helper given the baseline as text",
         bash(f"python3 - <<'EOF'\ndef edit(path, old, new):\n    s = open(path).read().replace(old, new)\n"
              f"    open(path, 'w').write(s)\nedit('docs/ops/gates.md', '{base}', 'the baseline')\nEOF"), w, ALLOW),
        ("python helper given the baseline as its path",
         bash(f"python3 - <<'EOF'\ndef edit(path, old, new):\n    s = open(path).read().replace(old, new)\n"
              f"    open(path, 'w').write(s)\nedit('{base}', '3', '4')\nEOF"), w, DENY),
        ("python tuple loop, the baseline as text",
         bash(f"python3 - <<'EOF'\nfor p, old, new in [('docs/ops/gates.md', '{base}', 'x'), ('docs/BUILDER.md', 'a', 'b')]:"
              f"\n    open(p, 'w').write(open(p).read().replace(old, new))\nEOF"), w, ALLOW),
        ("python tuple loop, the baseline as a path",
         bash(f"python3 - <<'EOF'\nfor p, old, new in [('{base}', '3', '4')]:"
              f"\n    open(p, 'w').write(open(p).read().replace(old, new))\nEOF"), w, DENY),
        ("allow-raise through cargo run in the crate",
         bash(f"cd {crate} && cargo run --release -- --rebaseline --al", **BG), w, DENY),
        ("cargo run of another crate in the gate's folder's parent", bash("cd tools/rs && cargo run -p mjob -- --al"),
         w, ALLOW),
        # 2. checkouts
        ("checkout in test place", bash(f"cd {t} && git checkout --detach abc123"), w, DENY),
        ("git -C test place reset", bash(f"git -C {t} reset --hard origin/main"), w, DENY),
        ("pull with cwd in test place", bash("git pull"), os.path.join(t, "studio"), DENY),
        ("stash in test place", bash(f"git -C {t} stash push -m x"), w, DENY),
        ("stash list in test place", bash(f"git -C {t} stash list"), w, ALLOW),
        ("status in test place", bash(f"git -C {t} status --short"), w, ALLOW),
        ("fetch and diff in test place", bash(f"git -C {t} fetch -q origin && git -C {t} diff HEAD origin/main"), w,
         ALLOW),
        ("places.sh move", bash("tools/director/places.sh move 34873 abc123"), m, ALLOW),
        ("checkout branch in main", bash(f"git -C {m} checkout b2-60-train"), w, DENY),
        ("stash in main", bash("git stash"), m, DENY),
        ("checkout docs file in main", bash("git checkout -- docs/HANDOFF.md"), m, ALLOW),
        ("checkout studio file in main", bash("git checkout -- studio/npc/Machine.luau"), m, DENY),
        ("checkout in own worktree", bash("git checkout -b land-test origin/main"), w, ALLOW),
        ("rebase in own worktree", bash("git fetch -q origin && git rebase origin/main"), w, ALLOW),
        ("merge in main (auto-pull)", bash("git merge -q --ff-only origin/main"), m, ALLOW),
        # 3. Seoul plan runs
        ("seoul piped to head", bash("python3 studio/context/seoul_plan.py --check 2>&1 | head -60", **BG), w, DENY,
         "ps_none"),
        ("seoul piped to tail -n", bash("python3 studio/context/seoul_plan.py --check | tail -n 40", **BG), w, DENY,
         "ps_none"),
        ("seoul tee then grep", bash("python3 studio/context/seoul_plan.py --check 2>&1 | tee log | grep FAIL", **BG),
         w, ALLOW, "ps_none"),
        ("seoul log then tail", bash("python3 studio/context/seoul_plan.py --check > log 2>&1; tail -n 40 log", **BG),
         w, ALLOW, "ps_none"),
        ("grep seoul_plan.py piped to head", bash("grep -n add_argument studio/context/seoul_plan.py | head -30"), w,
         ALLOW, "ps_none"),
        ("seoul_plan_diff to head", bash("python3 studio/context/seoul_plan_diff.py a b | head"), w, ALLOW, "ps_none"),
        ("second full run", bash("python3 studio/context/seoul_plan.py --check > log 2>&1", **BG), w, DENY, "ps_one"),
        ("first full run", bash("python3 studio/context/seoul_plan.py --check > log 2>&1", **BG), w, ALLOW, "ps_none"),
        ("--only is full until seoul_plan has a section mode", bash("python3 studio/context/seoul_plan.py --only roof > log 2>&1"),
         w, DENY, "ps_one"),
        # 4. long runs in the foreground
        ("full suite foreground", bash("tools/rs/bin/run_suites > log 2>&1"), w, DENY),
        ("full suite with skip foreground", bash("tools/rs/bin/run_suites --skip seoul > log 2>&1"), w, DENY),
        ("full suite background", bash("tools/rs/bin/run_suites > log 2>&1; echo DONE $?", **BG), w, ALLOW),
        ("only suites foreground", bash("tools/rs/bin/run_suites --only npc/tests/run.luau"), w, ALLOW),
        ("list suites", bash("tools/rs/bin/run_suites --list | grep code_quality"), w, ALLOW),
        ("self-test-lock", bash("tools/rs/bin/run_suites --self-test-lock"), w, ALLOW),
        ("full seoul foreground", bash("python3 studio/context/seoul_plan.py --check > log 2>&1"), w, DENY, "ps_none"),
        ("gate foreground", bash(f"{gate} > log 2>&1"), w, DENY),
        ("gate --full foreground", bash(f"{gate} --full > log 2>&1"), w, DENY),
        ("gate rebaseline foreground", bash(f"{gate} --rebaseline"), w, DENY),
        ("gate binary foreground", bash(f"{m}/tools/rs/target/release/code_quality"), w, DENY),
        ("gate through zsh foreground", bash(f"zsh {gate} > log 2>&1"), w, DENY),
        ("gate through cargo run foreground", bash("cd tools/rs && cargo run --release -p gate"), w, DENY),
        ("gate through mjob foreground", bash("mjob run main gate > log 2>&1"), w, DENY),
        ("gate through mgate foreground", bash(f"mgate {gate} --rebaseline > log 2>&1"), w, DENY),
        ("gate through mhold slots foreground",
         bash(f"tools/rs/bin/mhold slots check --quiet -- {gate} > log 2>&1"), w, DENY),
        ("gate through cargo r foreground", bash("cd tools/rs && cargo r -p gate"), w, DENY),
        ("gate through cargo run in the crate foreground", bash(f"cd {crate} && cargo run --release"), w, DENY),
        ("zsh -n of the wrapper", bash(f"zsh -n {gate} && echo ok"), w, ALLOW),
        ("land.sh foreground", bash("tools/land.sh --dry-run b2-fix"), w, DENY),
        ("land.sh background", bash("tools/land.sh b2-fix > log 2>&1", **BG), w, ALLOW),
        # 5. HttpEnabled
        ("http true", ("mcp__Roblox_Studio__execute_luau",
                       {"code": 'game:GetService("HttpService").HttpEnabled = true', "datamodel_type": "Edit"}), w,
         DENY),
        ("http bracket true", ("mcp__Roblox_Studio__execute_luau",
                               {"code": 'local h = game:GetService("HttpService")\nh["HttpEnabled"] = true'}), w, DENY),
        ("http variable", ("mcp__Roblox_Studio__execute_luau", {"code": "HttpService.HttpEnabled = wanted"}), w, DENY),
        ("http false", ("mcp__Roblox_Studio__execute_luau",
                        {"code": 'game:GetService("HttpService").HttpEnabled = false'}), w, ALLOW),
        ("http read", ("mcp__Roblox_Studio__execute_luau",
                       {"code": 'print(game:GetService("HttpService").HttpEnabled)\nif h.HttpEnabled == true then end'}),
         w, ALLOW),
        ("http true in a comment", ("mcp__Roblox_Studio__execute_luau",
                                    {"code": "-- never set HttpEnabled = true here\nprint(1)"}), w, ALLOW),
        ("http true with marker", ("mcp__Roblox_Studio__execute_luau",
                                   {"code": "-- band-log run TestPlace2\nHttpService.HttpEnabled = true"}), w, ALLOW),
        # 6. folder deletes
        ("rm -rf served folder", bash(f"rm -rf {t}/studio/club/client"), w, DENY),
        ("rm -r main studio folder", bash("rm -r studio/npc/client"), m, DENY),
        ("git rm -r main studio folder", bash(f"git -C {m} rm -r studio/npc"), w, DENY),
        ("rmdir served folder", bash(f"rmdir {t}/studio/club/client"), w, DENY),
        ("rm -rf a served checkout", bash(f"rm -rf {t}"), w, DENY),
        ("rm -r own worktree folder", bash("rm -r studio/npc"), w, ALLOW),
        ("rm -r main docs folder", bash("rm -r docs"), m, ALLOW),
        ("rm file in served checkout", bash(f"rm {t}/studio/club/client/x.luau"), w, ALLOW),
        ("rm -rf missing folder", bash(f"rm -rf {t}/studio/nothing-here"), w, ALLOW),
        ("rm -rf scratch", bash("rm -rf /private/tmp/claude-501/x/scratch"), w, ALLOW),
        # untouched tools
        ("plain ls", bash("ls -la"), w, ALLOW),
        ("read tool", ("Read", {"file_path": f"{w}/{base}"}), w, ALLOW),
        # allowed lookalikes (each was a false deny once)
        ("shell syntax check of land.sh", bash("zsh -n tools/land.sh && echo ok"), w, ALLOW),
        ("bash -lc reading land.sh", bash("bash -lc 'cat tools/land.sh'"), w, ALLOW),
        ("http read into a local", ("mcp__Roblox_Studio__execute_luau",
                                    {"code": "local wasHttpEnabled = svc.HttpEnabled\nreturn wasHttpEnabled"}), w, ALLOW),
        ("http read into a table", ("mcp__Roblox_Studio__execute_luau",
                                    {"code": "return { HttpEnabled = svc.HttpEnabled }"}), w, ALLOW),
        ("restore --staged in main", bash("git restore --staged docs/HANDOFF.md"), m, ALLOW),
        ("restore docs file in main", bash("git restore docs/HANDOFF.md"), m, ALLOW),
        ("checkout docs folder in main, no --", bash("git checkout docs"), m, ALLOW),
        ("restore studio file in main", bash("git restore studio/npc"), m, DENY),
        ("restore . in main", bash("git restore ."), m, DENY),
        ("which_suites given the baseline", bash(f"tools/rs/bin/which_suites --files {base}"), w, ALLOW),
        # a missing hook file lets every call through (Python's exit 2 for it would block)
        ("hook file missing", bash(f"{gate} --rebaseline --allow-raise", **BG), w, ALLOW,
         {PROJECT_DIR_ENV: fx["root"]}),
    ]


def hook_command() -> str:
    """The guard's command line exactly as .claude/settings.json gives it, so the test runs what Claude Code runs."""
    with open(SETTINGS, encoding="utf-8") as f:
        settings = json.load(f)
    return next(h["command"] for group in settings["hooks"]["PreToolUse"] for h in group["hooks"]
                if GUARD_NAME in h["command"])


def run_case(case: tuple, fx: dict, env: dict) -> tuple[bool, str, float]:
    """A case is (name, (tool, input), cwd, want[, fixture key of a process list, or env overrides])."""
    name, (tool, tool_input), cwd, want = case[:4]
    case_env = dict(env)
    if len(case) > 4:
        extra = case[4]
        case_env.update(extra if isinstance(extra, dict) else {rules.PS_FILE_ENV: fx[extra]})
    event = {"session_id": "test", "hook_event_name": "PreToolUse", "tool_name": tool, "tool_input": tool_input,
             "cwd": cwd}
    before = resource.getrusage(resource.RUSAGE_CHILDREN)
    try:
        out = subprocess.run(["/bin/sh", "-c", hook_command()], input=json.dumps(event), capture_output=True,
                             text=True, env=case_env, timeout=HANG_GUARD_S)
    except subprocess.TimeoutExpired:
        return False, f"hook hung: no exit in {HANG_GUARD_S} s", 0.0
    after = resource.getrusage(resource.RUSAGE_CHILDREN)
    ms = ((after.ru_utime - before.ru_utime) + (after.ru_stime - before.ru_stime)) * 1000
    if out.returncode != 0 or out.stderr:
        return False, f"hook failed: exit {out.returncode} {out.stderr.strip()[-300:]}", ms
    got, reason = ALLOW, ""
    if out.stdout.strip():
        decision = json.loads(out.stdout)["hookSpecificOutput"]
        got, reason = decision["permissionDecision"], decision["permissionDecisionReason"]
    if got == DENY and "\n" in reason:
        return False, "reason is not one line", ms
    return got == want, f"got {got}" + (f": {reason}" if reason else ""), ms


def main() -> int:
    passed = failed = 0
    slowest = (0.0, "")
    ok = gate_baseline_path() == rules.BASELINE
    print(f"{'PASS' if ok else 'FAIL'} the hook's baseline path is the gate's BASELINE")
    passed, failed = (1, 0) if ok else (0, 1)
    with tempfile.TemporaryDirectory() as root:
        fx = fixture(os.path.realpath(root))
        env = {**os.environ, rules.MAIN_ENV: fx["main"], rules.PS_FILE_ENV: fx["ps_none"], PROJECT_DIR_ENV: REPO}
        for case in cases(fx):
            good, detail, ms = run_case(case, fx, env)
            slowest = max(slowest, (ms, case[0]))
            if good:
                passed += 1
                print(f"PASS {case[3]} {case[0]} ({ms:.0f} ms CPU)")
            else:
                failed += 1
                print(f"FAIL want {case[3]} {case[0]}: {detail}")
    print(f"slowest case {slowest[1]}: {slowest[0]:.0f} ms CPU (target {TARGET_MS} ms)")
    print(f"DONE {passed} passed, {failed} failed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
