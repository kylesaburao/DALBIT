# Director handoff

## Live state (2026-11-11, resumed; k-bbq-roblox-5c)

**Sessions.** k-bbq-roblox-5c directs buildings and construction (brief 60, the towers). It owns every Rojo serve and the
main auto-pull, and manages the shared places: regenerations, folder-vanishing ranges, project-file changes, MOONLIGHT
turns and checkout moves go through it (lean multi-director rules). The session "gameplay" directs the player gameplay and
DJ work (brief 61, `docs/M1-HANDOFF.md`).

**Places.** All five serves and the main auto-pull run under `tools/director/places.sh` (pids and logs in
`/private/tmp/moonlight-director/`; `places.sh status`). MOONLIGHT 34872 (main, unchanged since brief 59: Seoul
f85c90af14d0 except Site d4f7db12a036 and Below dd17f0bee30e, 396,402 parts); TestPlace2 34873 (b2, at 1d5c014ca);
TestPlace3 34875 (b3, at 8113b8179); TestPlace 34874 (gameplay's g1, at 5d4760e69); TestPlace4
34876 (gameplay's g2, at 1852fb6de). All connected by the user.

**Builders (the user: two; subagents of this session, message by name).** b2 holds the kit, SKY GATE, the site and
roads, Below, the train and the deploy pack, plus GUST and Production (laser_aim_windows after the regeneration). b3
holds NEEDLE, the roof and the Stadium.

**Brief 60 in flight (2026-11-11 evening).**
- b2's train `origin/b2-60-train` 80dc526f: main 2be31e08, deploy.md (no rehearsal, one writer, Play in MOONLIGHT after
  the last section, backups kept until it passes), towerfix 3b5e466c, below 32290776 (dock off column lines; ramp at x
  1887 to 1911), runs 19560217, writer-brief.md 409d59bd (writer brief, expected diff, Play checklist). Pre-roof
  regeneration: Context, Site, Below, Stadium and district clear.
- b2-60-rig f1ac12b06 plus a follow-up in progress: SKY GATE 004 housed, 003 and beam 002 exposed; housed members
  skip their own housing; beam 002's end may sit in 004's pilaster; RT.EXPOSED 004 dropped only if no output changes.
- b3's `b3-60-roofskin` 39cc407c (curb crash 92c3c67d, F 2554e6bb, C, check_slot a6b329ff). Roof FAILs left 10, on
  parallel helpers: J (corner smoothing in seoul_roof_geom, approved), E (`b3-60-roofE`), the deck/rib pair
  (`b3-60-roofdeck`), G (`b3-60-roofG`); H clears with b2-60-rig. b3 folds them, runs one Roof section probe, sends b2
  the sha.
- Then b2: one full regeneration (numerics included, the 19 obsolete SharedFamilyScene deletes approved), the plan
  checks, the gate, the folder check, **a message to the director with the sha before the merge**, the merge, then the
  director runs the Source-size check on MOONLIGHT (PreparedNumerics delete+add) before b2's release request; one
  moonlight-writer for every section, one fresh Sonnet Play in MOONLIGHT.
- Director's calls this session are in brief 60 "The director's calls" (housed columns, slot check, beam end, G,
  corner smoothing). The user kept brief 60 on "plan checks must pass" (visible-only blocking starts after it).
- Gameplay's hall MusicDj track change (brief 61 item 95) touches the show-data hash: fold it into b2's regeneration if
  ready, else its own regeneration after the deploy.
- Project hooks (`.claude/hooks/guard.py`, `docs/ops/rules.md` "Hooks") and `tools/land.sh` are on main 7d1fe04b2.
- gameplay asked: move TestPlace4 to 5d4760e69 when g2's band-log run (brief 61 item 96, the user's one-run HttpEnabled
  exception in TestPlace4) ends; gameplay sends that request.

**Queued after brief 60 (tool speed, from the pipeline measurement, 2026-11-11):** seoul_fork's `run_ordered` stops the
pool on the first job error (a crash now surfaces only after every job ends); seoul_plan prints a per-check FAIL tally at
the end (output only); a `--only <section>` mode from b3's section probe. The user said yes (2026-11-11, after brief 60): seoul_fork's
workers take slots from machine_lock's pool (shared with the gate) so concurrent runs queue instead of oversubscribing.
Also the user's yes (2026-11-11): a deterministic local job runner. A builder queues a check (seoul_plan --check,
district checks, numerics --check, suites, the gate) against a sha; the runner takes a worktree at that sha, runs on the
machine pool, writes the full log plus a grouped report (one line per distinct failing check), and notifies the builder.
No LLM on the runner's side. Its interface stays the same if it later points at a remote or containerized runner.
Also queued with the user's yes (2026-11-11), after brief 60: a Studio deploy driver (one Luau module running each
section's sibling build, trial diff, graft and gates as one short call from a generated call plan, returning a structured
verdict); `places.sh move` ending with the script-to-disk size and duplicate check; a generated expected-diff list from the
live build stamps; a fixed console error gate for Play runs; and a `status` command from git, jobs and places instead of
status messages. Built now (the user): project hooks that block rule violations, and `land.sh` for builders.
After brief 60, first (the user, 2026-11-11, `DIRECTOR.md` "Game-scale checks"): the check review (each Seoul check, what it
protects, would a player notice; the user picks block, warn or retire), then the blocking/warning split in seoul_plan's
output, then the changed-rows-only iteration mode.

**Queued after brief 60 is live (the user, 2026-11-11):** merge the builder process docs (`.claude/agents/builder.md`,
the builder skill, `docs/BUILDER.md`, `docs/ops/rules.md`, `docs/HANDOFF.md`, about 21k tokens with repeats) into one
shorter doc, keeping every rule; a reviewer checks no rule was lost. Each builder splits its area file into a short live
record plus history at its close-out.

## Earlier states

Every earlier live state, pause and close-up is in `DIRECTOR-HANDOFF-history.md` (newest first).
