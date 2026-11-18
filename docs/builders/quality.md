# Builder quality

## Pause record (2026-11-17, form: pause)
- **Phase and step:** brief 70 landings, plus the start of brief 74's share. The second quality builder holds the area
  (it took over at aea280eb8); "Live state at handover" below still holds, except where this record updates it.
- **HEAD:** main 627608ff5. Every `q70-*` branch and `q74-acts` is pushed to origin. Nothing is uncommitted.
- **Place:** TestPlace3 is still on q70-tp3 at 1d15d3b93, its Building rebuilt from that checkout, with
  `ServerStorage.Building_PreTP3Rebuild` kept. MOONLIGHT is untouched by quality. No Play was running, and no transient
  test changes were left in either place.
- **Done:**
  - Landed on main: q70-kit-core (58a698042), q70-fix-settings (ae1ff05a9), q70-fix-booth and q70-fix-dead (627608ff5:
    LaserGroups deleted, ClubStickTool uses ToolFlip's flip).
  - q70-pk 5cbe1c089: the six pk-* tools folded together, `droppedSample` added to the PlayKit replies, PlayKitLocks
    (locks with roots passed as a parameter; joints stays offline) and four `_G.gateRoots` doc lines fixed. Suites 228
    passed, gate ALL PASS. It carries the additive `Kit.Display.PhoneViewport*` values. Not landed.
  - q70-douse 1c5e692a7: q70-foodclient merged in, with the HandScene `readEntries` conflict resolved (douse's
    `p.food` now goes through foodclient's `addEntry`). Suites 50 passed, gate ALL PASS. Held for the next Play.
  - Agreed with meshes (brief 72 runtime switch, note `docs/detail-notes/72/runtime-switch.md` §5 on meshes-72-rt
    81411d063): FoodMeshModels.paint replaces FoodClient's paint, and the stage switch must not depend on per-frame paint
    (because of ColourMemo). trimHeld gains a typed `left`. The setFill unweld is keyed on RelCF and covers parts copies.
    Tests: a parts copy at setFill, and the scale stays fixed across the b stages. Its phase 2 diff comes to quality for
    review.
- **Half done:**
  - **q70-batch** 23e1ca53b: ten squashed fixes (tap, dance, playlist, clubtests, weak, lifts, celebwait, fix-mix,
    foodclient, spots) on a fresh branch from origin/main, landing through one land.sh (pid 17476, log in the quality
    session's scratchpad `qB/landbatch.log`). It was still running at the pause. On resume, check `git log origin/main`
    for the squash commits. If they aren't there, rerun `tools/land.sh q70-batch` in `../k-bbq-roblox-q70-batch`.
  - **q70-tp4** eaac1fe25: main, douse (before its foodclient merge), moon and q70-pk, built for the next TestPlace3
    Play. It is stale: rebuild it from main after the batch lands, then merge q70-douse 1c5e692a7, q70-moon and
    q70-pk. Run the Rojo folder check against 1d15d3b93 and ask the director for the move.
  - **q74-acts** 78cd1a588: food's skeleton 62d4b60b8 plus main and the batch's food branches. q70-douse 1c5e692a7
    still has to be merged in. Then two implementers: Dip and Blow (ToolServer, HandTools, HandClient, Eat.onAct with
    the 4th argument, and the `Kit.Food.Tools.Gaps` keys); and PourAssist (FoodClient, the EatDrinks `poured` hook, and
    the two `Food.server` lines plus brief 71's `usePickups` line). The spec is §2 of
    `docs/detail-notes/74/eating-depth-design.md` on food-74. Feed is cancelled. Message food before changing any stub
    signature.
- **Waiting on:**
  - food: nothing, the skeleton is in hand.
  - meshes (brief 72): its phase 2 diff for FoodClient, EatHeldModel and EatFood.
  - npc-clock: F4-05, F4-07 and the ledge staff job.
  - sky-car: told once moon and celebwait land.
  - The director: a MOONLIGHT turn for dupes, buildperf and ledge.
- **Resume:**
  1. Confirm q70-batch landed, or rerun it.
  2. Rebuild q70-tp4 and ask for the TestPlace3 move, then the next Play: the stew pot laid server-side with a forced
     flare-up (douse and stew-thin), the moon gift paths, and one spike of each new PlayKit tool.
  3. Merge douse into q74-acts and start its two implementers. After the Play, land douse, moon and q70-pk, then add
     the rule-doc pointers to the kit.


**Area** (the user, 2026-11-16: "Check for other deferred code review or quality tasks"): deferred code-review and
code-quality work across the house. Started by the director in session dir4. Test place: TestPlace3 (placeId
115358272845375, port 34875, checkout k-bbq-roblox-testplace3 at afa67a72c), held but not needed for the survey.

**Owns:** the open list below, until the user picks items. A picked item's files stay with their area's owner in
`docs/builders/README.md` "The area map". Where that area has no builder (food, player and sound, club, lifts/sky/streets,
NPCs, the building code), quality does the fix. A `studio/build` or Build-read Kit change merges only at a MOONLIGHT turn.
The gate's own code (`tools/rs/gate`) changes only through the user's diff route (`docs/ops/gates.md`).

**Worktrees and branches:** `k-bbq-roblox-quality-1` on `quality-survey` (this file only). **Live:** nothing.
**In flight:** nothing. The director takes the list to the user, who picks what to fix.

## The open list (survey 2026-11-16, main ea0e3c47d; read-only)

Sources swept: `docs/reviews/*` (including the 2026-11-01 external review's PICKS.md and REVIEW.md),
`DIRECTOR-HANDOFF*.md`, `M1-HANDOFF.md`, `ROADMAP.md`, `docs/prompts/*`, `docs/builders/**` and
`studio/gates/code_quality_baseline.json`. The external review holds 414 findings. Only its picked groups were fixed,
and the rest are "not this session" (the user, 2026-11-01), so about 40 of them were triaged here and the rest are
untriaged.

How each item was checked. **[v]** means quality read the line on main itself. **[h]** means a Sonnet helper read it on
main. **[u]** means the item is still listed in a doc but no one has checked it against the code.

### 1. Correctness bugs found by review, still in the code

1. **F1-16, a Mix into a held glass skips the table-access check** [v]. Source: external review 01-food-server.
   - Open: `ToolServer.luau:207` runs `hand.mayAct(..PourBegin..)` only when `a ~= Hand.TARGET.Held`, so anyone can mix
     into a glass a diner holds out. The review's question 4 (should "a glass another diner holds out" mean tablemates
     only?) is unanswered.
   - Where: `studio/services/ServerScriptService/DalbitFood/ToolServer.luau:198-212`.
   - Area: food (no builder). Scope: one file.
2. **F6-06, the settings close doesn't wait for a leave save already running** [v]. Source: external review 06.
   - Open: `PlayerRemoving` sets `states[player] = nil` before it saves, so `BindToClose` doesn't count that save. The
     last player's settings can be lost when the server shuts down.
   - Where: `studio/player/Settings.server.luau:185-216`.
   - Area: player features (no builder). Scope: one file.
3. **F3-05, `boothOf` climbs past the zone folder** [v]. Source: external review 03.
   - Open: the loop runs until `workspace`, so a champagne tower ordered at a non-booth ECLIPSE seat stands at the wrong
     booth.
   - Where: `studio/services/ServerScriptService/DalbitBars/Bars.server.luau:237-249`.
   - Area: food and bars (no builder). Scope: one file.
4. **F2-01 (High), phone taps land about one topbar height off** [h]. Source: external review 02. It was not picked
   on 2026-11-01, and the review rates it about 80% likely.
   - Open: `ViewportPointToRay` runs on `GetMouseLocation` and on tap positions.
   - Where: `services/ReplicatedStorage/DalbitFood/HandClient.client.luau:267,511`.
   - Area: food client. Scope: one file. It needs a check on a phone emulator.
5. **Sessions and timeouts with no end** [h]. Each item needs a user decision on its limit.
   - F5-01: a celebrity visit waiting for a table never expires (`CelebRuntime.luau` has no deadline).
   - F4-06: a star lent to the club holds its party's stay with no limit (`studio/npc/LifePartyStep.luau:138-146`).
   - Area: NPCs and celebrity visits (no builder). Scope: several files.
6. **Lost retries** [h].
   - F10-02: one slow track load drops that track for the server's life (`studio/sound/Playlists.luau:197-219`).
   - F11-01: a street body that fails to build is never retried (`studio/streets/Streets.server.luau:100`). The code
     comment says this is by design ("not tried again"), so the user decides whether it stays.
   - Area: sound, streets. Scope: one file each.
7. **F7-05, the DANCE panel starts a dance on a seated or dead character** [h]. `studio/club/client/DanceHudDance.luau:228`
   has no check. Area: club (no builder). Scope: one file.
8. **F13-03 and F6-05, weak Instance-keyed tables can drop entries still in use** [h]. This is the same bug class as
   F10-01, which is already fixed, so one shared fix covers both.
   - `studio/build/Build/Ambient.client.luau:92,145,432`. This is Build, so it merges at a MOONLIGHT turn.
   - `studio/player/client/MixerGraph.luau:77-80`.
   - Scope: two files.
9. **F1-17, scrap and put-back spots are never written** [h]. No Scrap, Bowl, Stand or Ledge spot is written
   (`SettingSpots.luau`; `place` is called only from `Setting.luau:826`).
   - Open: either build the spots or record the cut (the review's question 6).
   - Area: food. Scope: several files.
10. **MOON edge cases** [u]. Source: DIRECTOR-HANDOFF-history, about line 1062.
    - A refund made during the giver's last leave save can be lost.
    - A committed `UpdateAsync` whose reply fails can still deliver a refused gift.
    - Area: DalbitProfile. Scope: one or two files.
11. **Unverified review items** [u], to read before anyone picks them.
    - F4-05: the arrival deadline is shorter than the arrival's own waits (`studio/npc/LifeArrive.luau`).
    - F4-07: a split ticket lays its items at both tables (`Kitchen.luau:467-518`).
    - F1-13: the water bottle can't douse or thin, because `Eat.douse` may have no caller.
    - F1-12, F1-06, F4-08, F4-09, F6-02.
    - 41-show-control-review finding 1 (High): ClubRig bus families have a reader and no writer.

### 2. Per-frame cost (perf findings, still in the code)

12. **F13-01 and F7-04: ClubRig runs its whole rig in RenderStepped on every client wherever it is streamed** [h]
    (`studio/build/Build/ClubRig.client.luau:158-159`). F13-02: Ambient steps every tracked piece each Heartbeat with
    no gate (`Ambient.client.luau:468`). Both are Build, so they merge at a MOONLIGHT turn.
13. **F8-02, the lift client steps every door, display, LED and HUD each frame, even with no car moving** [h]
    (`studio/lifts/client/LiftClient.client.luau:78-90`). Area: lifts. Scope: several files.
14. **F2-04 and F2-05, FoodClient re-decodes and recolours every near grill piece each frame** [h]
    (`FoodClient.client.luau:405`). The hand's scan walks every TableDetail model, but no one checked the scan.
    Area: food client.
15. **2026-11-01-npc-efficiency** [u].
    - A1 (High): about four times Studio's unanchored bodies. Anchoring the dancers is the user's call.
    - B2: every house walk plans afresh and runs a pocket scan per waypoint.
    - B3: about 130 polling threads.
    - A2-A5, B1, B4 and B5 are fixed (540a7724). Area: NPCs.

### 3. Duplication and dead code

16. **`ToolFlip.flip` and `ClubStickToolRules.flip` have identical bodies** [v]. Their diffs match after the module
    name is swapped.
    - Where: `DalbitFood/ToolFlip.luau:28` and `studio/club/ClubStickToolRules.luau:55`; test
      `DalbitFood/tests/tool_flip.luau`.
    - Area: food and club. Scope: two files plus a test. The shared home has to be on both sides' require paths.
17. **`studio/club/client/LaserGroups.luau` (114 lines) has no requirer** [v]. Grep finds only the file itself and the
    baseline. Removing it is a file delete whose folder survives, which is Rojo-safe. Area: club. Scope: one file.
18. **Drifted duplicates** [u].
    - F2-07: FoodClient and Interact keep their own click rules.
    - `studio/sound/client/StreetSoundNames.luau` duplicates the traffic names until a context names table exists (b6.md).
    - `DjWord.Eclipse` duplicates the EclipseDj chip word (`MixVenues.luau:276`; mb4.md).

### 4. Gate-baseline debt (`studio/gates/code_quality_baseline.json`, 1696 files)

19. The totals:
    - 81 files are not `--!strict`. Each was checked on disk: none is stale.
    - Counts: any_casts 210, literals 186, analyze 70, selene_errors 1, selene_warnings 118, stylua_hunks 2769.
    - Debt by folder, as files carrying any debt (non-strict files):

      | Folder | Files with debt | Non-strict |
      |---|---|---|
      | `studio/npc` | 46 | 17 |
      | ServerScriptService | 20 | 17 |
      | ReplicatedStorage | 19 | 16 |
      | `studio/context` | 16 | 14 |
      | `studio/build` | 15 | 12 |
      | `studio/gates` | 4 | 4 (clearances, joints, locks, pathfinding) |
      | `studio/anim` | 1 | 1 |
      | `studio/player` | 1 | 0 |

    - These folders carry no debt: club, lifts, sky, sound, streets, display and first.
    - The single selene error is in `DalbitCeleb/CelebRuntime.luau`.
    - The largest by count are the two Kit copies (952 StyLua hunks each), `Build/init.luau`, `Build/Fitout.luau`,
      `context/Context.luau`, `Shops`, `Shophouse` and `Build/Club`.
    - The worst any_casts are `npc/LifeDeps` 24, `LifeController` 18, `LifeFood` 12, `LifeWarm` 11 and
      `LifePartyStep` 11.
    - The worst literals are `DalbitBars/Bars.server` 16, `context/TaxiMotion.client` 15, `DalbitFood/Setting` 14,
      `npc/SeatPrompts.server` 11 and `context/DistrictSound` 10.
    - Runtime folders can migrate one file at a time. Build and context migrations ride a MOONLIGHT turn.
20. **Files over the ~1,000-line split rule** (`docs/ops/rules.md:88`).
    - `DalbitFood/Setting.luau` is 1824 lines, non-strict, with 14 literals and analyze 7. F1-07 says the same.
    - `DalbitProfile/Profile.server.luau` is 999 lines and non-strict. mb1.md says it "needs a split and a typed rewrite
      before more is added".
    - `studio/player/client/MixPanelInput.luau` 1024 and `studio/sky/Sky.server.luau` 1014 (strict).
    - Near the line: `SkyMask.luau` 935 and `StreetLookData.luau` 916.
    - Build and context files: `Kit` 19059, `SkyCarRecipes` 6271, `Build/init` 5681, `Fitout` 3238, `Context` 2041,
      `Shophouse` 1771, `Club` 1710, `Shops` 1687, `Service` 1563, `Circulation` 1439.
21. **Kit migration (b6.md "The migration plan", steps 4-10, C0b-C10)** [h]. Cross-system, at MOONLIGHT turns.
    - Kit is not strict, and `typeof(Kit.Display)` infers as `any`.
    - Runtime sections still need to move to their owners' `<Sys>Config` and `<Sys>Names`.
    - Constructor-read names still need to move to BuildNames.
    - The generated `Plan.luau`, `ContextPlan.luau` and `SkyGardenPlan.luau` are non-strict. Their generators must emit
      row types first.
22. **`Kit.Room.Detail.HallPave = 0.1` should read `Kit.Hall.PaveT`** [v]. The literal's comment says PaveT is "not on
    this branch yet", but it now exists. Where: `Kit.luau:18506` and `:13463`; source gust-room.md. Build-read, so it
    merges at a MOONLIGHT turn.
23. **Unread values and loose types** [h, partly u].
    - `Kit.Atmosphere.Rain.Drop.run`, `Streak.out` and `Streak.depth` have no reader found.
    - `LineConfig.Hud.BarUnits` and `LiftStuds` (`DalbitLine/LineConfig.luau:23-24,86-87`).
    - `StreetProps.piece` takes `finish: any` (`studio/streets/StreetProps.luau:35`).

### 5. Test gaps

24. `ClubLightsRig` and `EclipseShadow` have no harness (mb4.md) [h]. mb4.md also documents three issues it left
    unfixed:
    - `Mix.server` requires DalbitClub statically through MixVenueProbe (`Mix.server.luau:88`).
    - `ClubLifeMusic.djRate` and `djStart` ignore the deck speed.
    - `ClubLightsRules` times LASER SWEEP and BLACKOUT DROP in nominal bpm.

### 6. The gate's blind spots (report only: only the user may change the gate)

25. External review F14-01 and F14-02 [h]: the Rust gate's `count_any_casts` (`tools/rs/gate/src/counts.rs`) counts only
    `:: any`, so it misses `: any` locals and aliases. F14-04 and F14-05 [u]: the ratchet trusts the baseline in the
    tree, and in-file suppressions or tool configs can zero counts. Any change goes through the user's diff route.

### 7. Tooling debt (brief 62, the Rust rewrites)

26. **Python tools still on main awaiting a Rust rewrite** [h].
    - `plans/render_plan.py` (4373 lines), `export_luau.py` and `npc_approaches.py`.
    - `studio/anim/build_anims.py`.
    - `studio/context/{context,district,maple}_plan.py` and the frozen `seoul*.py` pages.
    - `studio/gates/*.py` (hold, kit_source, luau_bundle, machine_lock, machine_slot, mock_snapshot).
    - `tools/dash` and `tools/meshes`.
    - Area: b4-rust (offline). Its held items wait for the director's word: the gate slot (`b4-62-gateslot`), the client
      fix (`build_mock_test.py`'s whole-folder read), the Python freeze hook and the deploy driver.
27. **Smaller tool items** [h]. Owners: b5-rust-seoul, b6, gust-hall and b3.
    - `seoul_plan_diff.py` crashes on the Models rows.
    - `mock_snapshot --ref` can't reference an older main when a branch adds modules.
    - `build_mock`'s EXTRA flag.
    - The `f64::hypot` TODO: 79 sites in `tools/rs`.
    - `pysource/src/lib.rs` (323 lines) is due a split.
    - `seoul_roof.py:888` runs a `structural_all()` fix-up pass against the Construction architecture rule.
    - `SeoulGraft.luau:67` reaches into `DalbitBuild.SwapStamp`.

### 8. Repo housekeeping

28. **Worktree and branch sprawl** [h]. Plain `git worktree remove` and a merged-only `git branch -d` are the safe
    routes. Each removal needs the user's yes and an `lsof` check first.
    - `git worktree list` gives 387 entries. 271 of their branches are fully merged and 104 are ahead of main.
    - 1513 local branches: 1155 merged and 358 not.
    - Parked unmerged branches whose landing or drop was deferred: `b6-tspeed-tests`, `b6-64-d1a`,
      `b6-check-proved-tests`, `gust-hall-cornerbed`, `b5r-66-look` (superseded) and `b5r-62-pr13`.

## Dropped as already fixed (checked on main)

- DryZone convexity: `BowlRoof.luau` has a DentTolerance.
- `Sky.server` and `HostDesk` are strict, and HostDesk is now 952 lines.
- The `.kitcheck` copy is gone.
- The `which_suites` Kit line past the last statement: `kitrule.rs:7`.
- `RIG_TRUSSES_PENDING` is gone.
- The numerics digest: 58f565553.
- The rapid_fire dead code is gone.
- `LaserPlan` is down to 294 lines.
- `ClubFront.beatOf` is gone.
- `VenueStage` is down to 149 lines and `MoonPaneRules` to 591.
- F1-14 and F8-01.
- `HudText.width` is now pcall'd.
- HUD reviews: food H1-H3, M1 and L1-L3 are fixed. M2 and hud-player #3 (gamepad) are declined ("Not now").
- 61-state-audit and 61-dj-review: brief 61 item 174.

## Step 2: playtest efficiency (survey 2026-11-16; read-only, nothing built)

The user, 2026-11-16: "identify ways to improve playtest efficiency, like scripts that execute common sequences of work
rather having the agent manually handle the MCP and repeat common work over and over again across sessions". The
addition: "In another project /Users/kyle/Desktop/roblox, it had scripts copied to the game which could be invoked by an
agent".

### What a Play run costs now

The evidence comes from 159 playtest-subagent transcripts that contain a `start_stop_play` call, covering about three
weeks of runs and counted with jq.

**Calls per run:**
- About 76 tool calls on average: a median of 60, a p90 of 156 and a maximum of 292.
- About 55 of those are Studio MCP calls.

**The largest call totals across the 159 runs:**

| Call | Total | Note |
|---|---|---|
| execute_luau | 5,837 | about 37 a run; the payload averages 480 characters, and 181 are over 1,500 characters, rewritten each time |
| Bash | 2,092 | waits and file work |
| screen_capture | 625 | |
| user_mouse_input | 495 | |
| get_console_output | 445 | |
| Monitor | 418 | |
| start_stop_play | 298 | 142 runs have exactly 2 |
| get_studio_state | 285 | |
| user_keyboard_input | 285 | |

**Wasted calls:**
- 279 "is not a valid member" errors, mostly a wrong path, a part not yet streamed in, or the wrong data model.
- 49 "attempt to index nil".
- 23 "Infinite yield".
- 21 timeouts.

**Rewritten every run:**
- The console noise. "No cage data exists" appears 47 times, and the asset HttpError lines about 15. Each run filters
  them by eye, because the known-noise list exists only in prose (`playtest.md` "Error gate").
- `pathfinding.luau` (12 KB) and `hud_overlap.luau` (9 KB), pasted whole into the agent's context on every use.

**Procedures with no snippet at all, only prose:**
- seat-response (`gates.md` "Seat-response test in Play mode");
- audio (`gates.md` "Audio checks in Play mode");
- streaming (`gates.md` "Persistent streaming check in Play mode");
- the music-playing check (`playtest.md`);
- the sky cue.

### The precedent (`/Users/kyle/Desktop/roblox`, read only)

**How the scripts get into the place:** a local HTTP proxy, `studio-sync`, prints a one-line bootstrap, and Studio fetches
the real code over HttpService.

**Where the tools live:**
- The permanent tools are ModuleScripts in `ServerStorage.Tools`: TestKit, Ride, Audit, Shots, PlacePrecheck and
  EditCheck. ServerStorage never replicates.
- Each entry point is guarded by `RunService:IsStudio()`. Some error outside Studio, and the ride host returns early.
- The test-only stages are named `__Audit*`, and `Audit.cleanup()` removes them.

**How an agent calls them:**
- A single `execute_luau`, for example `require(ServerStorage.Tools.TestKit).log(since, {dropNoise=true})` or
  `TestKit.teleportRider(...)`.
- Every result is returned as `HttpService:JSONEncode` of plain values, because the MCP mangles tables.
- Client code is staged from the Server first, because a Client data model can't reach the tools.

**Long runs:** they return `{status="started", id}` at once and are read back once with `fresh-result`.

**Its rules, each from a failure:**
- Never retry a "Target is not reachable" call, because the Luau keeps running in Studio. One retry rebuilt a track
  three times.
- A check is a deterministic script written with the change; testers run it and never improvise.
- Its "Path B" uses `StudioTestService:ExecutePlayModeAsync`, so Play starts and ends inside one Edit call with a JSON
  report. `screen_capture` can't reach that kind of Play, so captures stay on a normal Play.

### Which of its patterns fit MOONLIGHT

| Pattern | Fits? | Why |
|---|---|---|
| HTTP bootstrap to load code | **No** | It breaks the rule against loading code over HTTP or changing `HttpEnabled`. MOONLIGHT doesn't need it: Rojo already serves every place from its checkout, so a Rojo-mapped tool folder replaces the bootstrap |
| Tools as ModuleScripts in ServerStorage, `IsStudio()`-guarded | **Yes** | The new folder would be `studio/playkit` mapped to `ServerStorage.DalbitPlayKit` (name to be checked). Its new files enter the code-quality gate at strict and 0. Adding a folder is Rojo-safe; removing it later is a folder vanish (`docs/ops/rojo.md`) |
| The same folder in the live place | **User's call** | `default.project.json` serves MOONLIGHT too, so the kit would sync into the live 18+ place. It would be inert there (server-only, not replicated, every entry errors outside Studio), like the precedent. The other option is a test-place-only project file, a serve change the director owns, but then a MOONLIGHT release Play couldn't use the kit |
| Client half staged from the Server | **Yes** | A `stageClient()` clones the client module into the test player's PlayerGui during the run, and `close()` removes it, so nothing client-side ships |
| JSON returns, kept short (`--keys`, `--max-chars`) | **Yes** | Each tool returns one compact JSON line and pages anything long |
| Detach plus result for long runs | **Yes** | This fits pathfinding (about 40 minutes, already partial and resumable through `_G.walkRows`) and the seat-response cases |
| Never retry an unreachable call | **Yes, as a rule** | It goes in `playtest.md` and `docs/ops/studio-mcp.md` |
| Path B (`ExecutePlayModeAsync`) | **Spike first, test places only** | It would cut the start, stop and state calls for checks with no screen. Captures still need a normal Play. It needs one spike Play in a test place |
| Checks written as scripts with the change | **Process change, user's call** | The kit makes it possible. Requiring it is a rule for the director |

**Rust ("Tooling is Rust"):**
- A Rust tool can't drive the MCP, because the agent makes those calls.
- So Rust covers the off-Studio parts: filing captures, generating snippets and the size digest.
- The in-place kit has to be Luau.

### Proposed tools, ranked by savings

The savings figures are estimates from the counts above.

1. **`PlayKit.open()` and `PlayKit.close()`: the run envelope** (Luau module; Server data model).
   - `open()` waits for the test character with a bounded wait, then returns its position and the run's
     `LogService:GetLogHistory()` errors on the server. The known-noise filter comes from a named constant table, so it
     is no longer prose.
   - `clientLog()`, run after `stageClient()`, does the same on the client.
   - `close()` undoes everything the kit registered: the viewport override, MoonBalanceFixture, SkyStaff, recorders,
     probes and staged client modules. Then it returns the errors since `open()`.
   - The MCP still makes the calls for listing Studio, the state check, start and stop.
   - Replaces: the twice-run console gate on both sides with its filter by eye, the forgotten-override and
     leftover-probe class, and the 116 hand-written `Destroy()` cleanups.
   - Saves about 4 to 6 calls a run (about 1,000 over the 159 runs) and the noise reading.
2. **Named probes `PlayKit.probe.*`** (Luau; Server and Client).
   - The probes: `attrs(path)`, `gui(screenGui)` (the visible buttons and labels with their absolute boxes and the screen
     point for a `user_mouse_input` click), `prompt(path)`, `music()` (IsPlaying and TimePosition over two samples, the
     check `playtest.md` requires), `lift(id)`, `cueLog()` and `kit(path)` (a Kit value read from the published copy).
   - Each one resolves its path with a streamed-in check and a bounded wait, and returns `{missing=...}` instead of
     throwing.
   - Replaces: most of the 5,837 hand-written `execute_luau` payloads (GetAttribute 1,487, GetDescendants 2,045,
     AbsolutePosition/AbsoluteSize 427) and most of the 279 bad-path errors.
   - Saves about 8 to 15 calls a run and the large rewritten payloads.
3. **`PlayKit.go(key)`: named teleports** (Server).
   - Its keys come from the place's own named spots: the SkySync.Panel teleports and Plan keys.
   - It sets `Sit=false`, waits a frame, runs `PivotTo` and `RequestStreamAroundAsync`, then returns the server-side
     position.
   - Replaces: about 418 PivotTo payloads, the stadium, floor and G coordinates typed by hand, and the
     unseat-then-teleport rule in `/moonlight-playtest`.
   - Saves 1 to 2 calls and one failure per move.
4. **`PlayKit.sky(cue)` and `PlayKit.skyReady()`** (Server).
   - `sky(cue)` sets SkySync on the server, the workaround for negative test UserIds in `release-check.md`, and returns
     at once.
   - `skyReady()` reads ClockTime against `SkySync.Keys`, and is called once after an outside wait.
   - Replaces: the sky payloads (85) and the hand-checked 25 s ease.
   - Saves about 2 calls each.
5. **The UI shot pair**: `PlayKit.viewport("phone"|"desktop")` (Client, sizes from `Kit.Display`, registered for
   `close()`), plus a Rust `mshot <dir> <name> <viewport>`.
   - `mshot` files the newest `screen_capture` image as `docs/<x>-captures/<name>-<viewport>.jpg` and prints the path.
   - The capture call stays an MCP call.
   - Replaces: the 45 hand-typed `Vector3.new(844,390,1)` and their clears, and the `cp` of each capture.
   - Saves about 2 calls per state and viewport, so a five-state screen drops from about 40 calls to about 25.
6. **The gate scripts become kit modules.**
   - `hud_overlap` becomes `PlayKit.hudOverlap(gui, skips)` and `pathfinding` becomes `PlayKit.walk.start()` and
     `walk.read()`, detached.
   - Seat-response, audio (RmsLevel) and streaming (the client BasePart count against `context.sums`) become modules
     too, where today they are prose only.
   - Replaces: pasting 9 KB and 12 KB into context, and about 6 or more calls for each seat-response case.
   - Saves context on every UI run, and turns three procedures that exist only as prose into one call each.
7. **`PlayKit.rec`: a standard recorder** (`start(spec)`, `read()`, `stop()`, registered for `close()`).
   - Replaces: the hand-written `_G.Rec`, `_G.rt0` and `_G.__chk` recorders (about 111 `_G` uses).
8. **The size compare without the paste.**
   - `PlayKit.sizes.digest()` in Edit replaces pasting `msizes snippet --digest`. Its output must match what `msizes`
     parses, so it is a port at parity and is tested against `msizes`.
   - Paging stays the same.
   - Saves 1 to 2 calls and the 100-line paste per compare. This is the lowest saving.

**Rules to point at the kit once it is built** (each pointer replaces prose, so the docs shrink):
- `.claude/agents/playtest.md`: "Before the run", "Error gate first", "Finishing" and "One Play run at a time".
- The `/moonlight-playtest` skill: teleport and viewport.
- `.claude/agents/studio-reader.md`.
- `docs/ops/studio-mcp.md`: the never-retry rule.
- `docs/ops/ui-loop.md`: phone captures and hud_overlap.
- `docs/ops/captures.md`: filing.
- `docs/ops/gates.md`: the walkability, seat-response, audio and streaming sections.
- `docs/ops/release-check.md`: the sky cue workaround.
- `docs/ops/rojo.md`: the size compare.
- `Workspace.README`: a short section on the kit.

**Questions for the user before any build:**
1. Ship the kit folder in MOONLIGHT (inert, server-only, Studio-guarded), or test places only (a separate project file)?
2. Spike Path B (`ExecutePlayModeAsync`) for checks with no screen?
3. Make "a check is a script written with the change" a rule, as the precedent does?

Suggested first build: items 1 to 4. They are one new folder, pure Luau, and offline-testable by the pure parts: the
noise filter, key resolution and JSON shaping. One spike Play in TestPlace3 would prove them.

## Live state at handover (2026-11-16, first quality builder winding down at about 400k tokens)

The new quality builder takes over from this section. Every `q70-*` branch has a worktree at
`../k-bbq-roblox-q70-<name>`, cut from main or from `q70-kit-core`. Spec: `docs/prompts/70-quality-fixes-and-playkit.md`
(items 1 to 6), plus brief 74's tool-act share.

**TestPlace3** (port 34875) runs `q70-tp3` at 1d15d3b93: main, every runtime fix, and the PlayKit core. Its Building
was rebuilt from that checkout; Context and District were not, so NPC staff can't path. The old Building is at
`ServerStorage.Building_PreTP3Rebuild`. Rule: a test-place Play that reads build attributes rebuilds the Building
first.

**Play results** (TestPlace3; the details are in the handoff report to the director):
- **Play A:** all 9 items PASS. That covers:
  - the PlayKit spike: `open`, `stageClient`, the client log, `log` and `close`;
  - F7-05, the glowsticks, F2-01, F10-02, F8-02, F6-05 and the ECLIPSE lights.
- **Play B:**
  - PASS: F3-05 (non-booth and booth seats), F1-17 grill-table spots, F2-04 colours, and F2-05/F2-07 picks.
  - Not run: Open-table spots, because TestPlace3 has no Open key. They rest on offline tests.
  - Blocked: F1-13 douse, because the stew never arrived.
  - Not run: F1-16, which needs two players. The director lists it for USER_REQUIRED_ACTIONS's two-player tests.

**Landing on main (group A):** started as one sequential land.sh job; log `scratchpad/landA.log`.
- Landed: kit-core, as 58a698042.
- Queued in order: fix-settings, fix-dead, tap, dance, playlist, clubtests, weak, lifts, celebwait.
- Check the log or main to see which of these landed. Rerun any that stopped (`tools/land.sh q70-<name>` in its
  worktree).

**Group B, Play-passed, to land next** (offline tests cover what Play couldn't reach):
- q70-fix-booth 36bf9674b
- q70-fix-mix eb79cae27
- q70-foodclient fc06e48c1
- q70-spots 0435c18b8

**Held for the next TestPlace3 Play:**
- **q70-douse** 9f4902445.
- **q70-moon** 5313b1a85. f5443a8d3 was in the Play; its newer commits are offline-only. Known open edge cases:
  - a double refund if both GiftDone and the owed path fail;
  - a delivered gift refunded when every one of the giver's later writes fails.

**The next Play's plan** (the director's call):
- Move TestPlace3 to a new integration branch: main, douse, moon, and the PlayKit tools below.
- Lay a stew pot at the player's table server-side and force a flare-up, then check the water bottle's douse and
  stew-thin.
- Check the moon gift paths for regressions.
- Spike each new PlayKit tool once.

**Held for a MOONLIGHT turn** (the director asks the user):
- **q70-dupes** e3d2a93fb: StreetSoundNames owns the names. It changes studio/context and gates.md.
- **q70-buildperf** c50ead487, complete:
  - ClubRig and Ambient gating, F13-03 (Ambient's weak tables), DalbitShared/ProximityGate and `Kit.ClientGate`.
  - RigSession gating: the new `studio/club/client/RigSight.luau` gates RaveRig's sessions on camera distance;
    RigClub sleeps while ClubRig's `Dormant` is true; stadium rigs read `Kit.ClientGate.Stadium` (Margin 400,
    Hysteresis 50, Interval 0.5). Those three values are unchecked and need a Play check that the LED wall and cones
    stay on in view.
  - Also touches RigSession, RigClub, RigStadium, RigStadiumSetup, RaveRig.client and the rave harness.
  - Suites 210 passed, 0 failed; rave_golden SAME; `--check-new` ALL PASS.
  - Still ungated: ClubBlastsWire, StickColor, DjScreens and StadiumDjLights.
  - Play steps: Dormant when far and near, waking with no flash, and the stadium margin.
  - Tell lasers (a815d745800699e06) before it lands: it edits RigStadiumSetup values too.
- **q70-ledge** 0725e6824: Ledge SetDown anchors (113 Attachments, 0 parts), Tables set-down registry, LedgeSpots, and
  Stand spots taken from ledges. Gate ALL PASS. It merges q70-spots, so land spots first.

**PlayKit tools built, not yet in any Play** (each passes its suites and `--check-new` unless noted):
- **pk-probe** 44d7431a8. `cueLog()` is a rig snapshot, because the club has no CueLog. The `click` point's inset
  needs a check against a known button.
- **pk-gosky** 4cd9c271f. `skyReady` uses CueAt plus Ease, because server Lighting never eases.
- **pk-view** fa8b6c404. Adds `Kit.Display.PhoneViewport*`.
- **pk-gates** c57bf9c87:
  - hud_overlap and the walk become kit modules, and studio/gates' two files are thin pastes;
  - gate and suites unconfirmed;
  - one copied-name choice is noted in the hand-back;
  - Life can clear the door holds (`holdsLost`).
- **pk-checks** aeaea5024: seat, audio and stream.
  - PlayKitGates (locks and joints) is blocked: studio/gates isn't Rojo-mapped, and joints doesn't yield.
  - Proposal: locks only, moved into the kit with roots passed as a parameter (the pk-gates pattern). Joints stays
    offline per gates.md.
- **pk-sizes** 48419f1d0: `PlayKitSizes.digest(<opts>)` and `.folder`. It also adds `msizes snippet <tsv> --kit-opts`.
  - Its output is byte-identical to the msizes snippets on a mock tree, and check.sh passed.
  - It returns raw text, not JSON, so `msizes compare` parses it unchanged.
  - `roots` is required.
  - The rojo.md pointer line is in the hand-back.
- **mshot** b6776bfde: the Rust capture filer. check.sh passed.
- **Expect merge conflicts.** Every client tool appends to `PlayKitNames.ClientModules`.
- **Follow-up:** `PlayKit.log` should return a short sample of the noise lines it dropped (director: yes).
- **After landing:** add one pointer line in each rule doc listed under "Rules to point at the kit", step 2.
  DIRECTOR.md edits go through the director.

**Brief 74 share** (the eating-depth tool acts; owner food, a9cf46f523a6b68af):
- Dip (tool out, for the wrap sauce), Blow, FoodClient's PourAssist layer and EatDrinks' `poured` hook.
- Feed is cancelled by the user ("Do not reintroduce"). Nothing in DalbitCeleb.
- Spec: §2 of `docs/detail-notes/74/eating-depth-design.md`, on branch food-74.
- Branch to use: `q74-acts`, cut from main.
- Start after group B and douse land, and after food sends its skeleton sha.

**Food's brief 73:** food is applying the grillSlots fix in EatHand.luau and Eat.luau on food-73. I said yes. No
conflict expected with douse's Eat.HAND rows.

**Open survey items still mine:**
- Retire the legacy click path in FoodClient (F2-07's real fix direction).
- `Interact.check`'s pick rule has drifted from `HandRules.mayPick`.
- FoodClient sends acts (bite, sip, pour, drop) that the server refuses.
- interfaces.md updates: `live.byKey` (line ~372), the Ledge and Stand wording (q70-ledge hand-back), and C2's
  Douse and StewWater acts (already in douse).
- Doc pointers: `ui-loop.md` for hud_overlap; `gates.md` and `release-check.md` for the walk.
- `captures.md`: the mshot line.

**Waiting on others:**
- npc-clock (a7194c02790767fa2): F4-05, F4-07, and a staff job that clears ledges (`Tables.setDownKeys`).
- sky-car (a5958b23ea33574b5): holding DalbitCeleb and DalbitProfile until moon and celebwait land; message it then.
- food: the brief 74 skeleton sha.

## Brief 70 (in flight, 2026-11-16)

Spec: `docs/prompts/70-quality-fixes-and-playkit.md`. Each fix has its own `q70-*` branch and worktree
(`../k-bbq-roblox-q70-<name>`). `q70-tp3` merges every runtime fix for one TestPlace3 Play before landing.

**Closed on verification (nothing to fix):**
- DjWord.Eclipse: `MixVenueNames.luau:47` is the only copy, and the chip was retired in 19a9cb47c.
- 41-show-control-review finding 1: fixed earlier by RoomBus (9a54377de).

**Handed to npc-clock:** F4-05 (the arrival deadline) and F4-07 (a split ticket with filled trays).

**The director's calls:**
- F1-16: Mix only for the holder's tablemates.
- F5-01: a 5-minute wait limit (`Kit.Celeb.WaitLimit`).
- F1-13: build douse and stew-thin.
- StreetSoundNames: `DalbitSound` owns the names. Held for MOONLIGHT because it touches `studio/context`.
- F1-17:
  - Dish placement: the free-spot search in the centre group, with no Kit offset.
  - Open tables anchored on a Seat get no dish and no Stand.
  - Stand covers the reach area in front of the seat. Booth seats far from their counter get theirs in q70-ledge's MOONLIGHT turn.
  - Bowl applies to stew only.
  - Ledge covers item 44's literal list, nook ledges excluded, with one SetDown per RingTop segment. Ledge keys are registered as Open. Held for MOONLIGHT.
- MOON follow-ups (a released paid payment, a recipient's last-leave delivery): yes.
- RigSession gating goes onto q70-buildperf. Held for MOONLIGHT.

**Held for a MOONLIGHT turn:**
- q70-dupes (StreetSoundNames)
- q70-buildperf (ClubRig, Ambient and RigSession gating; ProximityGate)
- q70-ledge
