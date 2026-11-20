---
name: moonlight-playtest
description: Fresh reminder for running a Moonlight Play test in Roblox Studio. Use before any Play run, when briefing a Play-test subagent, or when acting as one.
---

# Moonlight Play test: reminder

Read `docs/ops/studio-mcp.md` (picking the instance, Play control, the Server and Client data models) and the
checklist in the brief that asked for this run. Then follow this list.

**Before the run**
- **The runner is a new `playtest` subagent** (`subagent_type: "playtest"`, `.claude/agents/playtest.md`,
  pinned to Sonnet), one per run, with a short brief. Never continue an earlier prep or
  investigation agent, and never use Opus for a Play run. The brief holds the checklist, the test place, and any
  prepared chunk files to load.
- **Is a Play run worth it?** Only for what offline tests can't show: client feel, replication, NPC paths in
  the real building, integration. Anything else is proved by offline tests.
- **Never wait a song out** (the user, 2026-11-13: "the playtest tends to run through an entire song, which is way too
  long"; answer "Rule + offline"). A DJ Play checks the look, the controls and the sound only; whatever runs on song
  time (a song counting, call-up, handover, clock-out, the hall's release, the turn cap, a SKIP DJ pass) is proved
  offline by `studio/services/ServerScriptService/DalbitMix/tests/mix_line*.luau` with a fake clock, never by waiting in Play. A brief that asks for it
  is refused back to its builder.
- **Which place:** your assigned test place, picked by placeId from `list_roblox_studios`, never by name or
  position. MOONLIGHT only for a turn's one short smoke check. The place is already synced for you; a Play
  test never touches git, Rojo or checkouts.

**During the run**
- Every `execute_luau` call stays short, a few seconds at most, with no long `task.wait` inside. For
  anything that unfolds over minutes (a visit, a set, an NPC evening), install a server-side recorder that
  logs events with timestamps, then read it back with short calls. Do the waiting outside Studio
  (run_in_background or a Monitor that ends itself), never with inline `sleep`, wait loops or a file watcher (follow the run through `get_console_output`) (BUILDER.md "Runs and waits").
- Two-player checks use a scripted second participant in Play, through the same remotes and handlers. The user never
  runs manual tests (the user, 2026-10-31: "I am not going to be testing manually"); report what was verified live and
  what only by reading code.
- **Raw timings, no lag stories** (the user, 2026-11-01: "I meant your agents keep thinking the server is falling
  behind"; timing artifacts were blamed for the slow-NPC bug run after run). Measure with
  `workspace:GetServerTimeNow()` or `DateTime` and report the raw numbers. Never conclude from clock comparisons
  (`os.clock` against wall time, an unfocused Studio) that the server is falling behind, physics is throttled or game
  time ran slow.
- **PlayKit** (`ServerStorage.DalbitPlayKit`, each module's header is its contract): `PlayKit.open()` first (it lists the
  server's errors with Studio's noise dropped), `PlayKit.stageClient()` before a client tool, `PlayKit.log()` for the
  console since the mark and `PlayKit.close()` last (it undoes every tool's change). Other tools: `PlayKitProbe`
  (attrs, prompt, music, lift, cueLog, kit), `PlayKitRec` (a bounded sampler), `PlayKitSky`, `PlayKitHud`.
- **Play recipes** (brief 83 item 5): when the brief names a recipe (`food.rotations`), run it instead of the steps by
  hand, one recipe per call (a recipe waits in its call for the game, up to about ten seconds): after `PlayKit.open()` and `PlayKit.stageClient()`, call `PlayKitRecipeClient.arm()` once in the
  Client data model, then on the Server `return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitRecipe).report("<name>")`
  (`.names()` lists them). Each PASS, FAIL or NOT RUN line is a result read from live state; report them as they are and
  play by hand only what no recipe covers.
- Force rare events from a server script (a visit, an order, a flare-up) rather than waiting for chance.
- **Unseat before any teleport:** `PlayKitGo.go(key)` or `.to(x, y, z)` (`.list()` names the keys) unseats, moves and
  streams for you; by hand set `Humanoid.Sit = false` and wait a frame, or teleport only while
  `Humanoid.SeatPart == nil`. A seated character's SeatWeld carries its Seat with a `PivotTo` or CFrame write, so an
  anchored Seat gets moved (gust-hall's TestPlace Play, 2026-11-13: Bench_210's Seat followed the character).
- A run that touches a screen captures every state the change affects, at desktop and phone (844 x 390), saved under `docs/*-captures/`, and says what each shows (`docs/ops/ui-loop.md` stage 4). Phone is always possible: `PlayKitView.viewport("phone")` on the Server (`PlayKit.close()` restores it; `docs/ops/ui-loop.md` "Phone captures in Studio"); never report a phone capture as impossible. Other captures only when the brief asks.
- No FPS, frame-time or MicroProfiler checks.

**Finishing**
- Check the console for errors from the scripts under test, with get_console_output.
- Stop Play. Remove every probe, recorder and dummy you added. Leave the place as you found it.

**The report** (short, to whoever briefed you):
- each checklist item, PASS or FAIL, with the observed value;
- console lines from the scripts under test;
- anything skipped and why;
- the model that ran it.
- **Error gate first** (the user, 2026-11-09: "Play test runs need to confirm no errors before they spend time running a
  playtest. I shouldn't need to surface these issues"): read the Server and Client logs (`PlayKit.open()`, then `PlayKit.log()` on the Server and `PlayKitClient.log()` on the Client after `PlayKit.stageClient()` (Studio's noise dropped)) right after Play starts and
  again once in the area under test; any game-script error stops the run at once and is reported with its trace, every
  item NOT RUN. Whoever lands a change that goes live checks the same right away, before reporting it live.
