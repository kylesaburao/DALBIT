# Director handoff

## Live state (2026-11-11, resumed; k-bbq-roblox-5c)

**Sessions.** k-bbq-roblox-5c directs buildings and construction (brief 60, the towers). It owns every Rojo serve and the
main auto-pull, and manages the shared places: regenerations, folder-vanishing ranges, project-file changes, MOONLIGHT
turns and checkout moves go through it (lean multi-director rules). The session "gameplay" directs the player gameplay and
DJ work (brief 61, `docs/M1-HANDOFF.md`).

**Places.** All five serves and the main auto-pull run under `tools/director/places.sh` (pids and logs in
`/private/tmp/moonlight-director/`; `places.sh status`). MOONLIGHT 34872 (main; Seoul
ea47fef26d93 in all six sections after brief 60, 404,612 parts, plus gameplay's hall turn); TestPlace2 34873 (b2, at 1d5c014ca);
TestPlace3 34875 (b3, at 8113b8179); TestPlace 34874 (gameplay's g1, at 5d4760e69); TestPlace4
34876 (gameplay's g2, at 5d4760e69). All connected by the user.

**Builders (subagents of this session, message by name).** b4 (from 2026-11-11, no test place) holds Rust tooling, brief 62
(`docs/builders/b4-rust.md`); tell it when b2's regeneration ends (it builds with CARGO_BUILD_JOBS=2 until then). b2 holds the kit, SKY GATE, the site and
roads, Below, the train and the deploy pack, plus GUST and Production (laser_aim_windows after the regeneration). b3
holds NEEDLE, the roof and the Stadium.

**Brief 60 in flight (2026-11-11 evening).**
- **LIVE: brief 60 in MOONLIGHT (404,612 parts); gameplay's hall Build turn also done (338f78964; Building 55,965 in the
  sums). Main's gate green again (g2-audio f4c7a3a6c). Now: b2's Towers second pass (lock flags, chamfer sampling, drones
  x -70, suite fixes) regenerates alone, then lands, then I release its Towers turn (writer gates only, no separate Play:
  the user checks). b3 lands roof_accepted, the split and ribfill. Main's remaining red suites: b2's and b3's fix lists.
  Check review settled (docs/detail-notes/62/check-review*.md); SKY GATE's skin hole waits for the Rust roof.**
- **The user, 2026-11-11 evening: "Stop before starting 'Queued after that'. No additional work for roblox builds, finish
  up what is mentioned for this session now."** This session finishes only: the regeneration and "regen clear"; b2's
  second-pass landing and its Towers turn if pages changed; towerfix2's regeneration, landing and Towers turn; b3's
  split and ribfill (and their Roof turn) and its four main-green fixes; my g2-musicdj landing; b4's trap, mwait, fast
  gate, Rust which_suites and hold file (kit finishes; no seoul-core). Not started: tower interiors and anything
  else queued below. **Changed later the same evening (the user): expedite b4; all future work is based on the Rust tooling;
  the Rust seoul rewrite starts now** (rules.md "Tooling is Rust").
- **Late night:** b5 replaced (past 400k; new b5 from b5-rust-seoul.md, integration of seven Roof branches in flight).
  Dashboard up (brief 63, `places.sh dash`, http://127.0.0.1:34900/; every task checks in with mcheck); b4 fixing its
  sections. Open user threads: brief 64 tower facades (3D studies by a Fable agent, scratchpad facade-3d.html, to
  publish to the facade-studies artifact); brief 65 Hanmadang dark (b3: zone and doors now, glass with b5's Rust
  Stadium); NEEDLE through the stadium roof (b3, rides towerfix2: no tower mass enters the stadium, roof closes);
  towerfix2 now also locks Below, Site and Production (the DalbitSeoul hover lag) and carries ribfill's Roof pages: one
  regeneration, one MOONLIGHT turn. b4: gate switch, then Kit-section narrowing (BUILDER 3a), run_suites switch.
- **Parallel push (the user, 2026-11-11 night, on a usage reset: "expedite and parallelize for thoroughness and clear
  improvements"):** new builder **b5** (no test place) owns the Rust seoul rewrite and then the other generators (brief 62
  items 3 and 5); b4 keeps the tools (fast gate, Rust which_suites, hold file, mjob). b2 (fresh) lands the train d32db22d
  and towerfix2 49224d1ec (my calls in brief 60: TRIM locked whole, 24-stud chamfer samples), then a Towers turn; b3
  (fresh) the split, ribfill, main-green fixes. Four Fable analysts (read-only, reports in my scratchpad
  `fable-{seoul,landing,generators,process}-efficiency.md`): seoul and generators go to b5 and b4, landing to b4,
  process to me (cuts to the rule docs are mine to write).
- **Next session's list (not this one):** brief 61 item 140 (the user, via gameplay c1f5c259f): "support DJ in ECLIPSE and
  HANMADANG. The light system should still somehow work with mixing." A design round with the user before any build (the
  saved shows are this side's); gameplay's blend options are in brief 61 item 140. The stadium was never ruled NPC-only
  (gameplay's correction, a9ce90f90). Then tower interiors and the Rust seoul rewrite.
- **Evening, after compaction:** b3 replaced (old one past 400k): the new b3 runs from docs/builders/b3.md (3368dbdfa);
  roof_accepted landed 4e6daaddb (seoul_roof_test skipped: the 1800 s cap); next the split 7a02f7f8, then ribfill with
  its 13 new deck x skin pairs fixed at source (no raised accepted count). b2 (430k) writes its replacement record while
  the regeneration runs; a fresh b2 lands it. New rules on main: whole-tree stop (4d402ae2b), the hold file (6e8ee1ff8),
  landing during a hold (2b339b778), the fast gate with the user's approval (671063080). b4's order: trap, mwait, fast
  gate plus Rust which_suites, hold file, seoul-core. Gameplay lands g2-pview and g2-pulse under the hold rule; g1-roles
  waits for my "regen clear" (message gameplay and b4 then).
- **At compaction (2026-11-11 afternoon):** b2's regeneration runs alone on b2-sp-train d32db22d (tests, gust_interior,
  drones x -70, seoul_room timing); no MOONLIGHT turn if its plan diff shows no page change; b2-sp-towerfix2 (lock flags,
  flag check, chamfer sampling) is the next batch with its own regeneration and Towers turn. Tell gameplay when the
  regeneration ends (g2-pview waits unless its suites avoid seoul_plan_check and prepared_freshness). b3 (about 370k
  tokens; the 400k overlapped replacement applies) lands roof_accepted 831511ba, the split (local 7a02f7f8) and ribfill
  897f13bc after its Roof probe; its main-green fixes: seoul_patch, forks (land may come back as a design call), seat,
  brace, lobby. b4 (Rust, brief 62): items 1 and 2 and the kernel crates on main (a22e5c688); wave 2 (poly, kit, luaupage)
  then seoul-core and Roof's interface nodes; it builds the checks crate's tiers from check-review.md plus
  check-review-corrections.md and adds a whole-place cap check. My g2-musicdj landing (scratchpad land-musicdj) still
  owed: rerun `tools/land.sh --director g2-musicdj-land` when the pool is free (it runs seoul suites; land by hand if they
  are main's known red). Landings whose listed suites are red on main come to me (rebase, gate, own suites, push).
  Play runs: the user checks the place; turns run the writer's gates only (the user, via "Expedite work").
- b2's train `origin/b2-60-train` 69dd52fc (b2-60-rig 9d3d18c1 folded: Towers probe 32 PASS; gust_interior_test's
  TypeError is on deploy.md's second-pass suite list). Earlier train content, from 80dc526f: main 2be31e08, deploy.md (no rehearsal, one writer, Play in MOONLIGHT after
  the last section, backups kept until it passes), towerfix 3b5e466c, below 32290776 (dock off column lines; ramp at x
  1887 to 1911), runs 19560217, writer-brief.md 409d59bd (writer brief, expected diff, Play checklist). Pre-roof
  regeneration: Context, Site, Below, Stadium and district clear.
- b3's `b3-60-roofskin` 39cc407c (curb crash 92c3c67d, F 2554e6bb, C, check_slot a6b329ff). Roof FAILs left 10, on
  parallel helpers: J (corner smoothing in seoul_roof_geom, approved), E (`b3-60-roofE`), the deck/rib pair
  (`b3-60-roofdeck`), G (`b3-60-roofG`); H clears with b2-60-rig. b3 folds them, runs one Roof section probe, sends b2
  the sha.
- Expedited (the user, 2026-11-11): roof misses under 0.1 stud warn this delivery (brief 60 Corrections); b2 regenerates
  on roofskin 8f0ac2570 (deck pair, G, J) without waiting for E; E and the J landing pair go to the second pass.
- Then b2: one full regeneration (numerics included, the 19 obsolete SharedFamilyScene deletes approved), the plan
  checks, the gate, the folder check, **a message to the director with the sha before the merge**, the merge, then the
  director runs the Source-size check on MOONLIGHT (PreparedNumerics delete+add) before b2's release request; one
  moonlight-writer for every section, one fresh Sonnet Play in MOONLIGHT.
- No code-quality gate on the train's merge (the user, 2026-11-11; brief 60 Corrections): b2 lands it with a plain
  fast-forward push after the plan checks and the suites; the gate runs in the second pass (fixes in code, never an upward
  rebaseline). Until then the director lands gameplay's branches if main's gate fails on the train's files only.
- Director's calls this session are in brief 60 "The director's calls" (housed columns, slot check, beam end, G,
  corner smoothing). The user kept brief 60 on "plan checks must pass" (visible-only blocking starts after it).
- **Regeneration runs alone** (BUILDER.md "Heavy runs" item 3): gameplay holds landings and suites with seoul_plan_check
  or prepared_freshness until I say b2's regeneration is done; tell gameplay then. My g2-musicdj landing (scratch worktree
  scratchpad/land-musicdj, branch g2-musicdj-land) was stopped for it: rerun `tools/land.sh --director g2-musicdj-land` after.
- Gameplay's hall MusicDj change (g2-musicdj fa4df13fb, brief 61 items 95 and 97) needs no regeneration: no constructor
  reads it and TrackData is unchanged. Gameplay lands it with land.sh.
- Project hooks (`.claude/hooks/guard.py`, `docs/ops/rules.md` "Hooks") and `tools/land.sh` are on main 7d1fe04b2.

**MOONLIGHT turns queued after brief 60's deploy and Play:** gameplay's hall Build turn (brief 61 items 118, 130, 131:
HallGear about 93 parts; the hall's mix-driven fixtures, 25 parts and 8 lights). Gameplay's side writes the constructors on
an unmerged branch and sends the sha, expected diff and counts; I release the turn and its builder runs one writer.

**Queued after brief 60 (tool speed, from the pipeline measurement, 2026-11-11):** seoul_fork's `run_ordered` stops the
pool on the first job error (a crash now surfaces only after every job ends); seoul_plan prints a per-check FAIL tally at
the end (output only); a `--only <section>` mode from b3's section probe. The user said yes (2026-11-11, after brief 60): seoul_fork's
workers take slots from machine_lock's pool (shared with the gate) so concurrent runs queue instead of oversubscribing.
Also the user's yes (2026-11-11): a deterministic local job runner. A builder queues a check (seoul_plan --check,
district checks, numerics --check, suites, the gate) against a sha; the runner takes a worktree at that sha, runs on the
machine pool, writes the full log plus a grouped report (one line per distinct failing check), and notifies the builder.
No LLM on the runner's side. Its interface stays the same if it later points at a remote or containerized runner.
Also queued (the user, 2026-11-11: "Ideally scripts should be probable on status"): every long run (seoul_plan, the section
probes, run_suites, the gate, numerics, land.sh) writes a one-line `<log>.status` beside its log, rewritten at each stage:
pid, stage, step n of N, elapsed, and `sources loaded` once its imports are done (so a builder knows when it may edit);
the `status` command below lists them. Also queued with the user's yes (2026-11-11), after brief 60: a Studio deploy driver (one Luau module running each
section's sibling build, trial diff, graft and gates as one short call from a generated call plan, returning a structured
verdict); `places.sh move` ending with the script-to-disk size and duplicate check; a generated expected-diff list from the
live build stamps; a fixed console error gate for Play runs; and a `status` command from git, jobs and places instead of
status messages. Built now (the user): project hooks that block rule violations, and `land.sh` for builders.
Also queued (2026-11-11, from today's landing jam; for b4, in Rust): **landings judge a red suite against main**: a suite
that fails on the branch also runs (or is read from mjob's cached result) on the branch's origin/main base; failing on
both, it is main's known red and doesn't stop the landing (it's listed); failing only on the branch, it stops. Until it
exists, branches whose listed suites are red on main come to the director to land by hand.
Also queued (the user, 2026-11-11, after brief 60): **narrower test selection**: which_suites (now Rust, `tools/rs/bin/which_suites`) reads which Kit
section (and which plan page) a change touches, so a Kit.Sound edit runs the sound and club suites, not seoul_plan_check
(a one-line MusicDj change ran the whole Seoul plan suite); and **the computed-result cache** (`docs/ops/rules.md`
"Computed-result cache", rule written): a `cache/` helper keyed by input fingerprints, written atomically with the old
entry deleted, used first by the Seoul section runs; a hook check that refuses `git add` of `cache/`; one cold and warm
comparison before deliveries use it.
After brief 60, first (the user, 2026-11-11, `DIRECTOR.md` "Game-scale checks"): the check review (each Seoul check, what it
protects, would a player notice; the user picks block, warn or retire), then the blocking/warning split in seoul_plan's
output, then the changed-rows-only iteration mode.

**Queued after brief 60 is live (the user, 2026-11-11):** merge the builder process docs (`.claude/agents/builder.md`,
the builder skill, `docs/BUILDER.md`, `docs/ops/rules.md`, `docs/HANDOFF.md`, about 21k tokens with repeats) into one
shorter doc, keeping every rule; a reviewer checks no rule was lost. Each builder splits its area file into a short live
record plus history at its close-out.

## Earlier states

Every earlier live state, pause and close-up is in `DIRECTOR-HANDOFF-history.md` (newest first).
