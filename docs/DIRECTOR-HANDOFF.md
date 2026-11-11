# Director handoff

## Live state (2026-11-11, resumed; k-bbq-roblox-5c)

**Sessions.** k-bbq-roblox-5c directs buildings and construction (brief 60, the towers). It owns every Rojo serve and the
main auto-pull, and manages the shared places: regenerations, folder-vanishing ranges, project-file changes, MOONLIGHT
turns and checkout moves go through it (lean multi-director rules). The session "gameplay" directs the player gameplay and
DJ work (brief 61, `docs/M1-HANDOFF.md`).

**Places.** MOONLIGHT on 34872 (main) plus the auto-pull; TestPlace2 on 34873 (b2); TestPlace3 on 34875 (b3). All three
were connected by the user. TestPlace (34874) and TestPlace4 (34876) are served and connected for "gameplay"'s builders; Serve
logs and pids are in this session's scratchpad (`rojo/`).

**Builders (the user: two).** b2 holds the kit, SKY GATE, the site and roads, Below, the train and the deploy pack, plus
GUST and Production (b1's area; laser_aim_windows after the regeneration). b3 holds NEEDLE, the roof and the Stadium.
Both resume from the pause record below.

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

## Paused (2026-11-11, the user: "this has been 6 hours of virtually no progress. prepare for shutdown")

Full stop. Every Rojo serve and the auto-pull are off. MOONLIGHT is unchanged: brief 59 is still live, Seoul sections
read f85c90af14d0, 396,402 parts. Nothing from brief 60 is in the place. m1 (brief 61, monetization) was asked to close
out; its handoff is its own.

**Brief 60, the three towers** (`docs/prompts/60-tower-redesign.md`, read "Expedited" and "Corrections and later
answers" first). The rules for the rest: ship on essentials (one uncapped regeneration, the plan checks, the
code-quality gate, one moonlight-writer for every section with backups, one Play in MOONLIGHT; no rehearsal), and
**a failing check gets the smallest fix that passes, never a new design element** (the user: "why are you expanding
scope again"). Bigger ideas go to the second pass.

**Where it stopped.** Everything is on b2's train, `origin/b2-60-train` 5d45d9f3: the kit with the swatch colours and
eave5, GUST, SKY GATE skygate3, terrace3, b3-60-cand, b3's roof edges, b3's planfix 7159a954 (0 Stadium FAILs), roads2
867ba200 (Site and district clear: prism slot (870,-920), boulevard walks end at x 1289/1297 and the Site forecourt
paves on to the ring plaza, links 1 and 2 built), m1's boutique and main's district_plan.py fix 821e513d.

Not yet on the train:
- `b2-60-towerfix` 7517111c (WIP): SKY GATE column 003 left exposed with face stone SET off the steel (kit towers only,
  CLEAR 2.0 elsewhere); NEEDLE's walk and seats end at fins 019/034/047, benches on the reachable segments (6 placed,
  BENCHES_MIN 4). One FAIL left in seoul_towers_terrace_test.
- `b3-60-roof` c2a557f6 (the train holds it up to c639781d: spines keep main's live curves and end COPLANAR_SET off the
  kit stone, no re-spring; headroom tested against the real ledge outline). c2a557f6 adds the roof under SKY GATE's
  beam 002 to the stone, exempt only from "roof over the rig" for beams framing into a housed column, still clear below
  the beam.
- `b3-60-roofskin` 18c5e82e (WIP): the last Roof FAILs (19 at pause).
- Below, 2 FAILs from the NE stair passage move: a footing break at "North-east service passage leg 3" (column 006)
  and 12 structure parts over the roof top near (1935,-275). b2-60-below has no edits yet.

**Resume order.**
1. b2: fix the terrace test FAIL on towerfix; the Below fix (smallest: a lintel over the break, trim the parts).
2. b3: on roofskin, merge b3-60-roof and the newest train, finish the Roof FAILs, one seoul_plan --check, sha to b2.
3. b2: fold all of it, then **one uncapped regeneration and the full plan checks on the combined train first**, so
   every conflict shows at once (this session's slowness came from checks run late and capped at 60 lines, so
   failures arrived in waves). Then the gate, deploy.md, merge to main, sha to b1 and b3.
4. b1: laser_aim_windows on that sha, Rig.Aims if a window moved.
5. b2: one moonlight-writer for every section (`docs/detail-notes/60-towers/writer-brief-draft.md`, with
   writer-notes-stadium.md, writer-notes-production.md, build5o-calls.md, deploy.md on the train), then one Play.

**Builder records.** Pause records at the top of `docs/builders/b1.md`, `b2.md`, `b3.md`. Builders are ephemeral:
start fresh ones from those files and the areas (GUST and Production; the kit, SKY GATE, site, roads, Below and the
train; NEEDLE, the roof and the Stadium).

**Second pass** (after the towers are live): the three grand lobbies (`docs/detail-notes/60-towers/lobbies/`), storey
window lines on all towers, the steeper course step, GUST's junction infill as MOONLIGHT's glass bays, NEEDLE's fin
openings so the terrace past the fins is reachable, SKY GATE column 003 housed with the roof landing, lifts at any
heading, the roof's curb look and spine kink, collar deck holes, GUST's lost spine-light stations, and the suite
failures deploy.md lists.

**Places.** Test places hold scratch copies only (Massing59_K in TestPlace, unsaved); nothing there needs keeping.

## Earlier states

Every earlier live state, pause and close-up is in `DIRECTOR-HANDOFF-history.md` (newest first).
