# Brief 62: Rust tooling

The user, 2026-11-11: "Immediately begin Rust tooling adoption, and new tooling is Rust". Answers the same day: existing
tools move by "Full rewrite per tool"; the owner is "New builder b4" (no test place). Rule text: `docs/ops/rules.md`
"Tooling is Rust". Owner b4, area file `docs/builders/b4-rust.md`.

## The rules

1. **New tooling is Rust.** Every new tool, checker, generator or runner is a crate in the Cargo workspace `tools/rs/`
   (one crate per tool, binaries built to `tools/rs/target/`, which is gitignored). Not Rust: the game's Luau code;
   one-line shell glue in a doc; fixes to an existing Python or zsh tool until its Rust rewrite replaces it.
2. **Existing tools are rewritten whole, one tool at a time** (no Python and Rust mixed in one tool, no PyO3). The Python
   tool stays the one everyone runs until the Rust tool reaches parity; then one switch commit moves every call site
   (docs, land.sh, hooks, which_suites, briefs' commands) to the Rust binary and deletes the Python tool and its tests.
   A Rust tool never reads the Python's files at run time (b5, 2026-11-11): a ported constant is a Rust named const with
   the Python name and a `file:line` comment, covered by the crate's code hash; a dev-only drift test reads the Python
   and fails until the port follows a Python change, and is deleted with the Python at the switch.
3. **Parity** (every tool but seoul, which order item 3 covers) means the same inputs give byte-identical outputs at the same sha: every generated page, and every
   PASS, FAIL and WARN line with its numbers. A parity run compares both on main's head; the tool's tests are ported.
4. **Quality:** `rust-toolchain.toml` pins the installed toolchain (1.99.1); `cargo fmt --check`, `cargo clippy
   --all-targets -- -D warnings` and `cargo test` pass on every commit; no `unsafe`; no `unwrap` or `expect` outside
   tests; named constants carrying the Python names (no magic values); small modules. `tools/rs/README.md` lists each
   crate, its binary and what it replaces.
5. **The machine:** while the director has announced a delivery regeneration (`docs/BUILDER.md` "Heavy runs" item 3),
   b4 and b5 build with `CARGO_BUILD_JOBS=2` and start no Python seoul_plan run. Brief 62 is top priority: b4 and b5 run
   as many parallel helpers as the machine pool allows. A tool's parity batch (b4) runs without asking the director
   first; a Python seoul_plan run (b5's acceptance diff) is announced to the director before it starts. Either is one
   heavy run at a time, on a sha, never beside a delivery regeneration.
6. **The cache** follows `docs/ops/rules.md` "Computed-result cache"; the Rust tools implement it in `cache/`.
   **Deliveries:** the train owner's pre-merge `seoul_plan --check` runs cold (no cache) until a cold and a warm run of the
   same sha have once been compared and match; the director records that result here before warm delivery runs start.

## The order (the director's calls, for the user to overrule)

1. **The workspace:** `tools/rs/` with the toolchain pin, a shared `common` crate (logs that end on a DONE line, the
   `<log>.status` file, the machine-lock slots that `studio/gates/machine_lock.py` uses, so Python and Rust runs share
   one pool), the README and `tools/rs/check.sh` (fmt, clippy, test).
2. **The job runner and status** (new tools, queued in `DIRECTOR-HANDOFF.md`): `mjob` queues a check against a sha, takes
   a worktree at that sha, runs on the machine pool, writes the full log plus a grouped report (one line per distinct
   failing check) and its `<log>.status`; `mstatus` lists git branches, running jobs and places (`places.sh` table) in one
   screen. Every long run reachable through `mjob` writes `<log>.status` (pid, stage, step n of N, elapsed, sources
   loaded).
3. **seoul_plan, rewritten whole and re-architected** (the user, 2026-11-11, "Proceed" on the director's proposal: the
   compute hog, 3.2 min alone and 4 to 24 min under contention, whose checks find problems after the fact and whose
   generators patch them in fix-up loops). A `seoul` crate holding the plan, its six sections, the checks and the page
   writer, built this way:
   - **Keep-out first:** every tower, column, rig member and fixture reserves its keep-out volume (its clearance
     included) before the sections that must clear it are placed; roof, deck and skin pieces are cut against those
     volumes as they're placed, so a clearance holds by construction. Checks stay, as cheap assertions that should never
     fire, not as the search that finds problems.
   - **A dependency graph with fingerprints:** each element (a tower, a roof bay, a deck run, a district block) is a node
     with its inputs; a change rebuilds only its node and what reads it, everything else comes from `cache/`
     (`docs/ops/rules.md` "Computed-result cache"). `--only <section>` and `--element <id>` from the start.
   - **Local checks:** a spatial index, so a changed element is checked only against its neighbours.
   - **Two tiers:** a check is marked blocking (a player could see it: a gap, a hole, a part through a face) or warning;
     only blocking FAILs stop a merge. The check review the user approved for after brief 60 assigns the tiers.
   - **The expected diff** for a deploy comes from the graph: the elements whose fingerprints changed, as chunks.
   **No byte-identical parity for seoul** (it can't hold once parts are cut by construction). It replaces the Python
   tool when, at one main sha: every section has zero blocking FAILs; a diff report against the Python output lists,
   per element, every part added, removed or moved more than 0.1 stud, and the director has reviewed it; and a Play in a
   test place built from the Rust pages passes a look at the changed elements. The rest of brief 62 keeps byte parity.
   **Development order:** the shared geometry kernel and the graph, then Roof first (most of brief 60's rounds were
   there; during development it reads the earlier sections' committed pages as inputs), then Towers, Production,
   Stadium, Below, Site. The tool switches whole, once all six are done ("Full rewrite per tool"), except the Towers
   section's built parts, which switch first with brief 64's facades (the user, 2026-11-11, "Towers to Rust first";
   brief 64 item 17). Python Seoul fixes
   keep landing meanwhile (brief 60's second pass); b4 keeps the list of Seoul commits on main since it started and
   carries each one's intent into the Rust design.
4. **Beside 3, by helpers:** `which_suites` rewritten whole with narrower selection (it reads which Kit section and
   which plan page a change touches, so a Kit.Sound edit runs the sound and club suites, not seoul_plan_check), parity
   first on the current cases, then the narrowing; the cache crate.
5. **Every other building generator, re-architected the same way** (the user, 2026-11-11: "I want this improved process
   to be applied to all building scripts now and in the future"; `docs/ops/rules.md` "Construction architecture"):
   district_plan, skygarden_plan, skyceiling_plan, render_plan and the remaining `*_plan.py`, one at a time after
   seoul, each as a Rust crate on the shared kernel and graph, with item 3's acceptance (no byte parity); `Plan.luau`
   stays byte-identical through render_plan's rewrite. Owner b5 (from 2026-11-11 night). Order (the director, from the
   generators analysis): a `datum` crate inside the seoul work; district's streets and Site interface as nodes during
   seoul's Site section, then the rest of district (its fix-up loops become keep-out placement); one walk-clearance
   module, then npc_approaches and render_plan; skygarden and skyceiling; render_elevations if still used.
6. **b4's tools after the gate's runner** (byte parity, then the speed-ups): the Rust which_suites (its narrowing:
   the sys.path folder-read fix, process scripts to their own suites, Kit sections), run_suites with a per-suite result
   cache keyed by closure fingerprint and batched slot takes, the gate first in land.sh once the fast gate switches,
   then the numerics generator (per-track cache; its check stays a content hash). All caches use the main checkout's
   shared `cache/` (the user, 2026-11-11).

## Report

b4 reports to the director at each step's end: crate, sha, parity result (byte-identical or the first difference),
measured run time against the Python tool, and what it unblocks.

## Rust roof decisions (2026-11-11 night)

The user: SKY GATE's crest joint (0.608 at course 85) closes with **a seam along the crest**: S's crease lines become
cell edges, so the ridge carries a deliberate joint line ("Seam along the crest"); the seams are the beak-bridge
rays, at every inward step of every tower's outline (the user: "Every tower's steps"), never at every small bend.
**Each tower keeps its own visual language** (the user, 2026-11-11: "I still want each tower to maintain a distinct
visual language"): no rule in the Rust rewrite makes the towers look alike. Anything a tower shows (its seams, joints,
trim, finishes, accents, light lines) is a value of that tower's own entry in `Kit.SeoulTowers` and
`Kit.SeoulTowerKit`, never one shared value: the crest seams follow each tower's own steps, take that tower's own joint finish, and
a tower's design can turn them off. A shared rule decides only geometry that players don't read as style (clearances,
keep-outs, cuts). The director's calls on b5's Roof
survey (scratchpad survey-{A,B,C}), all as b5 recommended: no fin holes: the roof closes over the bowl and the towers stop at the stadium's outer envelope (brief 60, "NEEDLE through the stadium roof"; this replaces the director's earlier call to cut the holes exactly); exact slot_edge by offset union and sweep; the slot as a
deck and skin keep-out at GUST and SKY GATE; skin in skin by shared end planes within a course and a `rise` lap clearance
across courses (skin lifts over tower-edge and beam tops at SKY GATE); one tower-edge node (the shipped variant); rib ends
cut against the real member solids; resolve's loser order becomes a reservation order; rib stations keep the settle
candidate rule (the 2,141 station joints stay); curb heights in one exact pass; per-element lattice models; skin rim ends
keep the Python decomposition on the exact cell (the three kept deck boards stay); boards lift exactly over pads (no pad
cap). Tiers: roof.edges-light-line, roof.edges-uplights and roof.edges-uplight-window block; roof.height-probes warns;
INFO lines become notes, not checks. The flag_lines brass rule is enforced.

## Rust Production and Stadium decisions (2026-11-11 night)

The director's calls on b5's design (`docs/detail-notes/62/rust-production-stadium.md` section 10, branch
b5r-62-psdesign), as b5 recommended except Q3, Q4 and Q13 (no additions: `docs/DIRECTOR.md` "smallest fix"): Q1 A (two rig classes); Q2 C with (ii); Q3 B, no head track across the opening (next pass);
Q4: the tie ends as the Python builds them today, the 0.48 lip and the other accepted entries carried (next pass); Q5 as recommended (b5 names bead and pane sizes
in Kit, the transparency from brief 65's trial); Q6 A; Q7 B, the end screens stay clear (brief 65 answer 1: "behind the
louvres"); Q8 budgets reset to the built counts, the place cap holds (about 397,000 of 500,000 with the glass); Q9 to
Q12 as recommended. **Q13, the crest seams: B**, a joint strip in each tower's own `TowerAccentMetal<T>` with the
per-tower switch (all three on): each tower's seams take its own joint finish (section above) with no new Finish.

## P15 stop gate (2026-11-12)

- **SKY GATE's open skin joint** at plan (1528.05, -418.09), course 0229 (lobe 1, course 85): 0.608 against the 0.1
  hairline under every allowed seam (the step's nose folds inside one 3.5-stud piece). The user, 2026-11-12: "Accept it
  for now": an exact-match accepted entry at 0.608, keeping today's build; a seam along the fold comes in the next pass.
  Then b5 found a by-construction close: the fold rule applied to the two short plates too (refit on one across axis)
  gives 0.0978; if the refitted plates stay on S (ON_S_TOL) and inside their laps, the joint closes and needs no entry;
  otherwise the accepted entry stands (the director, 2026-11-12).
- **SKY GATE's second inward step** under the return's J bridge, plan (1518.22, -400.48) to (1520.98, -400.38): seamed
  like the others, by the user's word "every tower's steps" (the director, 2026-11-12).
- **P15's whole skin** (2026-11-12): 23 head joints past the 0.1 hairline (the Python page had 28), 20 at SKY GATE's
  step; decision 5's high-over-low lift raises course 0229's joint to 0.792 and course 0227's to 0.631, so the 0.608
  entry no longer applies. skin-head-joints is a warning-tier check. The director: ship as built (23 WARNs); a fold or
  seam at SKY GATE's step goes to the next pass; no invented cap on the lift.
- **The hook diff for mgate and mhold** (`.claude/hooks`, b4's hooks-wrappers.diff): the user, 2026-11-12: "Not now".
  Gate-slot Part A stays held until it is applied.

7. **Build isolation** (the user, 2026-11-14: "why is the stool change requiring an entire tower rebuild? this seems like a
   fault in the system designed to isolate build compnents"; then "Start a tooling builder now (Rec)"). Brief 68 item
   93 added 3 Seats to one element (Gust detail.23.6.0), and that one change:
   - renumbered the global Towers row list: 13 of 15 SeoulPlanTowers pages changed, 9 of them only in their header
     row range, while pages 14 and 15 carried about 21,000 renumbered index lines;
   - made the landing run the full `tools/rs/check.sh`, all 65 seoul-facades test programs, holding main for 20+
     minutes, though only the sky car tests read `skycar_pieces.json`.
   The place itself was isolated: the MOONLIGHT turn swaps only the changed element. Fixes, at byte-identical output
   for unchanged elements:
   - (a) **Local row numbering:** each page, or each element, numbers its own rows, so a change rewrites only the page
     it sits on.
   - (b) **A scoped landing check:** a data-only change runs the test programs that read that data plus one
     `towers --check`, not the whole crate.
   - (c) the queued rebase-stable page stamp (`docs/builders/b6-rust-facades.md`, "Queued for the next b6").
