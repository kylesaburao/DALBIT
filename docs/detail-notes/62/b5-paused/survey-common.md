# Production and Stadium survey: the common brief (b5, Rust seoul rewrite)

You are a read-only surveyor for b5, who is rewriting Seoul's plan generator (Python, studio/context/seoul_*.py) as Rust
crates, section by section. The Roof is nearly done; Production and Stadium start now. Your survey becomes the design
input (`docs/detail-notes/62/rust-production-stadium.md`) b5 briefs implementers from.

## Where to read
- The Python, pinned: a detached read-only worktree at
  /private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/b5n/ref-ps
  (main ac3f6854b), paths `studio/context/` there. Never edit or run anything there. Never run seoul_plan*,
  run_suites, the gate, cargo or any heavy run; never import the seoul modules in Python (the machine is at load ~100).
  Reading, grep and git show only. Never open generated pages (`SeoulPlan*.luau`) whole: grep them.
- The model to follow: `docs/detail-notes/62/rust-roof.md` in the main checkout (sections 3 to 7: crates, fact types,
  keep-out classes, the element graph table, fix-up loops to rules, checks to Rust forms). Rules:
  `docs/ops/rules.md` "Construction architecture" (keep-outs first; elements with fingerprints; local checks; two tiers;
  no fix-up loops) and "No invented checks".
- What is already in Rust (read the `lib.rs` docs, don't re-specify): `tools/rs/seoul-core` (archive, frames, rows,
  facts incl. `RigEnvelope`, `PlacedForm`, `Joint`, `ShellData`, `EndFrame`, `MouthPlan`, consts per Python file),
  `seoul-production` (rig envelopes), `seoul-stadium` (`joints.all`), `seoul-towers` (form, joint), `keepout`, `geom`,
  `poly`, `planar`, `spatial`, `graph`. The Roof's edges (end frames, mouths) are on branch `b5r-62-p10`.
- Check tiers: `tools/rs/checks/tables/seoul.tiers` (main) and `docs/detail-notes/62/check-review.md` with
  `check-review-corrections.md`.
- Intents already decided (carry them, don't re-derive): `docs/builders/b5-rust-seoul.md` "Python Seoul intents to
  carry over" items 5 (the bronze tie's AIMED re-aims), 7 (brief 65 black glass), 8 (the stadium envelope keep-outs:
  `stadium-drum-wall`, `stadium-rig-clearance`; b6's `towers.clear-stadium-envelope` reads them), 9 (lowered rig
  columns), 11 (the 28 stadium door leaves and their contract).
- **Show data (binding):** Production's fixture positions, aims, rest poses and every table the ECLIPSE and Hanmadang
  shows read (SeoulShowPlan, the fixture list, lasers, heads, rig table) stay byte-identical to the Python's; see
  `docs/detail-notes/45-precomputed-shows/README.md` "Stage and fixture changes". Name every such output and its reader.

## What to produce
One markdown file (path in your own brief). Not a line-by-line port map. Concise, factual, `file:line` refs.
1. **Per module** (each of yours): 2 to 4 lines on what it computes and the algorithm; inputs (other modules'
   functions and their section, Kit fields, context_plan constants, archive objects, other sections' tables through
   ctx.tables); outputs (rows: shapes, finishes, flags, the Meta sourceId/group/component strings exactly as written,
   with the key part's pattern; tables and facts other modules or sections read, client/show tables).
2. **Named constants**: name, value, file:line (a table). Tolerances separately, marked as tolerances.
3. **Fix-up loops and give-ups:** every iterative nudge (rounds, settles, lifts, drops, retries) and every ACCEPT_* or
   accepted count: what it fixes, how many rounds, and the keep-out or placement rule that replaces it by construction
   (which element reserves what keep-out with which named clearance, or which candidate rule). Where you can't find one,
   say so plainly and why.
4. **Checks:** name as the log prints it, the tier-table id and tier, and its Rust form (C assertion in the producing
   node, L local check over contacts or keep-outs, W whole-section, P page assembly).
5. **Proposed Rust elements:** node ids `seoul.<section>.<kind>.<key>`, inputs, outputs (rows, keep-outs reserved,
   facts), rough node count. Keep-out producers first, fills after. Note order constraints against the other surveys
   (PR Production; SA Stadium core: dims, geom, parts, drum, floor, stage, lobby, heads, walk, djgear, djsets,
   entrances; SB Stadium wall: wall*, innerwall*, joints, joint_band, joint_block, louvres; SC Stadium forks:
   wall_forks*, wall_fork_runs) and the Roof.
6. **Proposed packages:** disjoint file sets for parallel implementers, each with its interface signature, its
   dependencies and its oracle (a `python3 -I` dump, values within 1e-9, discrete structure exact) or invariant.
7. **Algorithmic improvements:** where the Python is quadratic, sampled or iterative and an exact or indexed method
   exists (with which shared crate).
8. **Visible-joint and visible-change risks:** anything where building by construction changes what a player sees
   (flag for the director, don't decide).
Put a 10-line summary at the top of the file. Your final reply is only the file path and that summary.
