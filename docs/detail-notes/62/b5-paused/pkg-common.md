# Common rules for every b5 Rust package (read before your own brief)

- **Repo:** /Users/kyle/Documents/MOONLIGHT/k-bbq-roblox. Never write in that main checkout; work only in the worktree
  your brief names, on its branch. Commit there and push the branch. No git stash, no forced discards, no rebase onto
  main (b5 does that).
- **Quality bar:** /private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/crate-conventions.md
  and `tools/rs/README.md` "Quality bar": no unsafe, no unwrap/expect outside tests, named constants (Python names,
  with a `file:line` comment for a ported value), doc comments on public items, modules under about 300 lines, no
  duplicated helpers (search geom, poly, planar, keepout, seoul-core first; if you need a new shared helper, put it in
  the shared crate in its own small module and say so in your report).
- **Construction architecture** (`docs/ops/rules.md`): keep-outs first; place by construction; no fix-up loops; checks
  are assertions; no invented thresholds ("No invented checks"); don't overdo accuracy.
- **Python is frozen** (`docs/ops/rules.md`, db306349e): write no Python and edit no Python file. Oracles are the
  committed SeoulPlan*/SeoulShowPlan pages (read with luaupage or `seoul_core::peers`), committed fixtures by path, or
  invariants. Never run Python seoul code.
- **Cargo:** the worktree's own in-tree target (`CARGO_TARGET_DIR` unset), `CARGO_BUILD_JOBS=2` on every cargo call.
  The machine is at load ~100: build only the crates you touch (`-p`).
- **Check once, at the end:** `cargo fmt --check`, `cargo clippy -p <your crates> --all-targets -- -D warnings`,
  `cargo test -p <your crates>` as one background Bash job with a log ending `DONE exit N`, waited by
  `mwait <log> <pid> 60m` as its own background job. No sleep, no polling. Tests are deterministic; a failure is fixed
  at its cause, never rerun for a pass. No run_suites, gate, check.sh or land.sh (b5 lands).
- **mcheck:** `mcheck start brief62:b5-<pkg> --owner b5 --title "<pkg>"` at start, `mcheck done brief62:b5-<pkg>
  pass|fail --sha <head>` at the end.
- **Stop and report** on a design call your brief doesn't settle, a conflict with another package's files, or a figure
  your brief says goes to the director.
- **Report:** at most 15 lines in `S/b5n/<pkg>.md` (S = the scratchpad above's parent folder: /private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad):
  head sha, what's built, oracle and invariant results with numbers, edits outside your files, open items. Hand back
  only the path and head sha.
