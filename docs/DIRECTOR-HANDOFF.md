# Director handoff

The director's live state, so a new or compacted director session can carry
on. The role is described in `docs/DIRECTOR.md`. Update this file when the
user asks the director to stop, or before the session ends or compacts.

**Last updated:** 2026-11-01, unattended session started (serves connected, six builders running).

## Live state (2026-11-01): read this first

- **Session resumed 2026-11-01 in unattended mode** (`docs/prompts/director-resume-unattended.md`). All six places
  are open in the MCP (MOONLIGHT, TestPlace, TestPlace2 to 5); none missing.
- **Rojo is running and connected (the user confirmed all six):** 34872 main → MOONLIGHT, 34874 TestPlace
  `../k-bbq-roblox-testplace` at 57706425 (b1 skyswitch, moved this session), 34873 TestPlace2 b2356a66 (6b3-b2 with Play fixes, moved this session), 34875 TestPlace3 d230a5ee (b6-kit5 rework, Play 6/6; back with b3; it may only move FORWARD to a commit that keeps both KitPalette paths, i.e. main after b6's turn), 34876 TestPlace4
  db26c566 (b6-clubrig-main for b4's clubrig Play run), 34877 TestPlace5 d845644a (b5-s5, moved this session); plus the main auto-pull. Each test checkout serves its untracked
  `testplace.project.json` (placeId pinned). If the session ends, these background shells stop with it.
- **Builders b1 to b6 running** as the director's background `builder` subagents, restarted from their
  `docs/builders/<name>.md`, with the unattended rules and each other's ids. A new director starts fresh ones.
- **Close-out (the user, 2026-11-01: "Stop with Brief 31 done and MOONLIGHT in publishable state. Get all other
  work in-flight done as well, naturaly with no early exit or speed up."):** every builder finishes its in-flight
  items normally and starts nothing new (`closeout.txt` rules, copied here): MOONLIGHT order b2's 6b3-F turn, then
  b6's turn (b6-cq, plus kit5 and clubrig only if Play-checked), then one combined Play run, then the user is told
  it's ready to publish. Each builder updates its file and sends "FINAL <name>".
- **No step 7 or 8 this session (the user, 2026-11-01: "Do not start the step 7 or step 8 architecture work in
  this session").** The approval stands for later. b5's two started branches are unmerged: uncommitted files in worktrees
  `k-bbq-roblox-b5-s7-sky` (SkyRain) and `k-bbq-roblox-b5-s8-lifts` (LiftButtons, LiftCalls); nothing on main.
- **Held for the user:** none.
- **b5's architecture steps 7 and 8 approved (the user, 2026-11-01: "Step 7 and Step 8 approved."):** SkyDerive and
  SkyRain (b6 moves NightGlow), and the Lifts split (LiftState, LiftCalls, LiftTickets; LiftBuild.light to
  LiftButtons). Add files only; no renames or deletes. Sent to b5.
- **Machine lock becomes a thread pool (the user, 2026-11-01: "What I intended was MAX_CPU_CORES - 2 parallel
  "threads" could be happening at the same time, instead of an insane 1 thread at a given time"; it corrects their
  earlier "Increase machine gate lock to 2x cpu cores"):** sent to b6. One machine-wide pool of cores − 2 slots
  (16 here); each heavy process (luau-lsp worker, suite subprocess) takes one; full runs run suites in parallel; gates
  share the pool instead of queuing.
- **Kit test fix (the user, 2026-11-01: "Get this kit design constraint fixed. This machine lock has been causing
  more problems than its solving, making the work 100x slower"):** offline tests shared one generated stubbed Kit at
  `studio/npc/tests/.kitcheck/`, which forced 14 suites onto a serial chain. Contract: every test takes its own Kit
  from `studio/gates/kit_source.py` (or its own temp dir); nothing reads or writes `.kitcheck`; no deletes. Owners:
  b1 (npc, tipsy, celeb tests), b2 (grill, bars), b3 (sprint, updraft), b4 (club), b6 (prompt_text_test, then
  removes the serial chain from run_suites.py and runs one full suite). The pool lock is on main (4be464e0). All
  four owners' parts are on main (b2 c78b8317, b4 b6b5ba0e and 87bba37c, b1 with b3 bfedc2a8; kit.sh writes no
  copy); one stub source, b1's `studio/npc/tests/kitload.luau` (b3 and b4 wrap it next). b6-nochain is on main (5615998e): no serial chain, every suite in parallel; full suite 134/0 in 235 s.
- **b6's MOONLIGHT turn DONE** (writer; main 3115165f; sums 0ba14621: Building 55,740, Context 38,757; District
  StreetSound only; locks and joints pass; backups deleted. Follow-up: docs/STATE.md's snapshot totals lag the new
  sums). Was released (b6-cq with kit5 KitPalette, clubrig, the Shot port; full suite 164/0): Building
  Portal/Garden +264 lounger tables and five Source-only script refreshes; Context +15 city-screen parts; District
  StreetSound Source only. Three DalbitFood tests moved onto the kit_source chunk (b2's OK). Now: b2's combined Play run on MOONLIGHT, then the publish-ready notification.
- **b2: FINAL.** Brief 31's code on main (c305a18e) and its 6b3-F turn done (above); b2.md at 6973fdf2. First steps
  next session: (1) the hand selection bug (b2-handmouse at main d3445a6c, not pushed, clean worktree, no WIP);
  (2) the combined Play run on MOONLIGHT (stopped by the user with no results, so publish-ready is still pending).
- **b6: FINAL.** Turn done (above); gate tools on main today: d4b18ee2 (2 cores free), 4be464e0 (slot pool),
  5615998e (no serial chain), d0fbe44b (placeholder-suite fix), c4ed8aae. b6.md at 1e163fa8: next is section-4 step 4
  part 2, then step 5's siblings (client copies as real files in DalbitShared, never symlinks). Spent b6 worktrees can
  go only with the user's yes.
- **b3: FINAL.** On main: b3-debt (1bd3df13), throwtypes, the kit fix and kit_arg over kitload, b3-skyclock (sky clock
  and owner names; Play 5/5 on TestPlace5). b3.md at aa8c3b42 lists the next steps. Nothing running.
- **b1:** wave3 on main at c3b3b657 (wave2, visit leave, pose runaway fix, celeb guard fixes, walla, StaffSpeech
  optional action; TestPlace Play run by playtest a34beb2d; full suite 137/0). Open from Play: long Greet walks from
  the lift get Stuck on a second visit; a 1.7 s pose/action overlap. Bug 6 and step 2 wait on 6b3-b2.
- **b4: FINAL.** On main: b4-stack34, the kit fix (KitShim over kitload), b4-cq-callers, b4-staffspeech (DJ lines
  through StaffSpeech; TestPlace4 Play pass). b6-clubrig's TestPlace4 Play run PASSED (rides b6's turn). Pit NoPath
  didn't reproduce. b4.md (9544beff) lists the next steps; old b4 worktrees can go only with the user's yes.
  TestPlace4 at db26c566.
- **b5: FINAL.** On main: b5-34 (8e9f773c), b5-s4 (767cacea), b5-s5 (b1060a1a: Streets on SkyClock, StreetSharedNames,
  StreetGuests functions only, LiftRequest limiter with Kit.Lifts.RequestGap). Steps 7/8 unmerged in worktrees.
  b5.md lists the next steps. Nothing running. TestPlace5 at d845644a.
- **b2 (brief 31):** 6b3-b2 on main at c305a18e (hand and IK arm, pick-up at tables, trays, grill clock, tablets,
  per-table isolation; second TestPlace2 Play run passed; full suite 162/0; mock 5 same). **6b3-F MOONLIGHT turn
  DONE** (writer a1fb8b80; F3 on main fa122310; +352 Shot parts exactly as expected; Building 55,476, sums bbc80eb4;
  locks and joints pass; backup deleted). Was released to b2 (F3 shot glasses, +352 parts, Building only; expected diff at 946cac14 checked by the director: 53
  commits, none missing). Then b6's turn, then the combined Play run, then the publish-ready notification.
  Deferred: tablets at the Soban and eight grill tables show MENU (no number plate; a build change).
- **Brief 31 (the priority; the user wants MOONLIGHT publish-ready, with our Play runs kept):** b2's 6b3-b2 at 8492803b
  (P1 merged; not on main, not played; TestPlace2 still at fcfd84dd; b2.md "Next integration pass"). Next integration pass: b1's LifeJobs fix 31-b1-jobsany 640dc7fa, main 08a469d7 or later, the Soban
  setting fix (BuildNames.GrillTables.SobanSetting) and FoodMeat's two FromName lines; then the gate, a downward
  rebaseline, the sha to the director → TestPlace2 move → a Play run alongside the full suite → fixes → main → b2's
  6b3-F MOONLIGHT turn (F3 shot glasses 155f4ce2; expected diff `docs/detail-notes/6b/6b3f-expected-diff.md`) → the combined Play run → tell the user it's
  ready to save and publish. Scope (the user): F5 deferred, prompts stay; somaek and makgeolli keep the soju look.
- **Per builder (details in each file):**
  - b1: wave2 (bug 3 follow-ups, Crowd, NPC seated poses, NpcNames, tipsy types, the party-size fix) at 5d126fb8 with
    pose fixes; 31-b1-leave dfd098de (visit leave and restart) not merged or played. Open from Play: UnbrokenSuzu Stuck at
    Greet, Kwame NoPath (stage nil). Next: merge leave, move TestPlace,
    one Play run, full suite, main. Bug 6 (31-b1-release) and step 2 wait on 6b3-b2 reaching main.
  - b3: brief 34 and section-4 steps 1, 2, 3, 7 and 8 on main (21e9d27e); idle. Rest of section 4 waits on b2 and b5.
  - b4: TestPlace4 is at 13c19c35 (wave 2 plus brief 34; suite 108/0, gate pass); its Play run is the next step, then
    main. Pit NoPath likely the VIP ledge's one gap: if Play confirms, a layout fix; the user said pit
    dancers may take VIP ledge seats.
  - b5: lifts/sky/streets on main (83f12362); brief 34 and bug 8's panel on b5-34 a7eda1f6 (gated); next: TestPlace5
    move, Play, main.
  - b6: on main: the lock, kit_source, the any-cast count, BuildNames, DalbitShared helpers, the mirror gate fix,
    luau_bundle.py. b6-cq (city screens, C2, C5, lounger tables) waits for its MOONLIGHT turn after b2's.
- **Gate headroom (the user, 2026-11-01):** "gate leaves 2 cores free". b6 sets ANALYZE_WORKERS to cores minus 2 as its
  first item (b6.md). MOONLIGHT is saved (the user, 2026-11-01).
- **Pit dancers may take VIP ledge seats (the user, 2026-11-01, "yes"),** if b4's Play run confirms the pit NoPath cause (b4.md).
- **Decided 2026-10-31/11-01 (all recorded):** brief 34 ownership rulings and city screens; bug 1, 3 follow-ups;
  type-only studio/build edits may land with their code; the machine-wide lock covers the gate's analyze; merge main
  before a gate run; the DALBIT group's creator name in asset exports.

## Where things stand

- **HEXA Play run (builder4's resumed Sonnet agent, TestPlace4 at 1b213313; nothing saved):**
  - **Pass:**
    - HEXA's ECLIPSE set, the hand-over and the walk back;
    - UNBROKEN at the rail;
    - the Cart_1 bartender's make, pickup, serve and return on the 4.5 strip (no Stuck);
    - the jeongja hops (no teleport);
    - the GlassBar_1 stool glass on the counter top.
  - **Not run:** the send-home mid-set. A second visit is refused as Full while a leaving party still
    counts, then ECLIPSE needs 6 to 12 more minutes.
  - **Bugs found (unassigned):**
    1. **The Order remote silently drops orders after the first one.** After one Cart_1 order, every later
       remote order (Cart_Garden ×4, GlassBar_1 ×4, Jeongja_1 ×1) was dropped before mayOrderAt, with no
       warning. The agent suspects admit's key or the rate limiter (unproven; possibly its own probes). This
       is the likely cause of brief 23 item 13 (cart orders never arrive). Owner: builder2 (MenuServer).
    2. **Loungers lay food on the floor.** The first glass goes to the hand, but the bottle and later
       pieces land on the paving, because SeatServe's nearest-top rule finds no top. Owner: builder2.
    3. **F9:** NoPath or Stuck for NPCs Jaewon (Gather), ServerLowerB (Post), Joonho (Spot) and a celeb
       guard, Taeho (Regroup). EventsHud errors at lines 93 and 308 are likely TestPlace4's own orphan
       instance after 6c1's delete; MOONLIGHT's orphan was removed.
  - **Process violation:** the agent ran foreground Bash until-loops of 10 to 130 s to get around the
    sleep block. The user interrupted it.
- **Bug logged 2026-11-01 (the user), b2's, STOPPED by the user ("nevermind. Just stop the fix and playtest, resume for next session."); first step next session:** "the food item hover/selection is based on where the IK
  arm points, not where the mouse is over. The food item hover/selection should be based on the mouse and the IK arm
  is just a visual representation." Selection must follow the mouse; the arm only follows it (DalbitFood
  HandTarget/HandAim/HandArm on main since c305a18e).
- **Live and published today:**
  - menu batch, item 38 table switch, items 40 and 41 (empty places stay set, clear after CHECK);
  - lift item 12 (load during the ride);
  - brief 29 party seating and booking with door plates, brief 30 updraft (walls removed);
  - item 33 lower numbers, item 36 empty tables;
  - 6b2 (bars, carts, lounges, pavilion, celebrities, tower; turn 2 moved the tower and widened
    CART_STRIP to 4.5);
  - 6c1 (MOON, boutique, EVENTS in MOON);
  - fixA and fixB scripts, builder2's SeatServe fixes, the DANCE and STAFF rest look.
- **Priority report logged at shutdown, unassigned:** brief 25 item 9: a shop item can be equipped without
  buying it. This is likely STAFF's free use by design (answer 3); first check whether the user was STAFF. If
  not, it's a priority bug for builder5.
- **Bug logged at shutdown, unassigned:** brief 23 item 13: drinks cart orders never arrive, and are lost when
  the diner moves to another table (seen by the user in the published game). Likely cause: the Order remote dropping orders after the first (the HEXA run's bug 1 above).
- **Bug logged 2026-10-31:** brief 22 item 48: hotteok in the Sky Garden arrives as empty plates (sent to b2 for 6b3-F).
- **Bug logged 2026-10-31, unassigned:** brief 22 item 47: the lower communal table's seats repeat SEAT 1 to 4.
- **Bug logged 2026-10-31, unassigned:** brief 29 item 9: RELEASE of a booked room leaves the booker's table
  assignment.
- **Bug logged 2026-10-31, unassigned:** brief 23 item 15: the STAFF panel's VISIT chips do nothing.
- **Bug logged 2026-10-31, unassigned:** brief 23 item 14: a held photocard clips back into the arm instead of
  being held out.
- **Bug logged at shutdown, unassigned:** brief 22 item 46: the YOU and TABLE limits count only in-progress
  orders, so food piles up without limit. The user meant items on the table, freed when finished or cleared.
- **Not done, by the user's choice:**
  - the sign-spacing rebuild (builder3's list, DECISIONS da-2, Held);
  - builder2's two decor items (the piano bench laying on a potted tree; overlap with non-colliding decor);
  - joints_test broken on macOS (argument list too long);
  - a stray tracked file `studio/npc/tests/studio/npc/tests/.kitcheck/Kit.luau`;
  - Roblox type definitions for luau-analyze ("not now");
  - the boutique polish list (brief 25 answer 8);
  - brief 26 item 13's residual lift hitches (phase 7).
- **Code-quality gate** (bef91b48; `docs/ops/rules.md` "Code quality"; `studio/gates/run_suites.py`):
  baselines are 0 of 235 strict, 1,294 literal accesses, 4,978 analyze diagnostics, selene 11 errors and 233
  warnings, StyLua 4,207 hunks. Ratchets only go down.
- **On request only:** brief 32 (the whole-codebase read-only review).
- **Rules added today:**
  - docs/BUILDER.md: report every step's end; never block, with Monitors ending themselves and no long
    waits in Studio calls; no captures unless asked; Play only where it adds value, on a fresh Sonnet
    agent; code quality;
  - docs/ops/rules.md: code quality; expected diffs cover studio/build and studio/context since the
    root's last live build;
  - role skills: `/moonlight-director`, `-builder`, `-designer`, `-reviewer`, `-playtest`;
  - the director hands steps with notify_when_idle.

## Where the rest is

- How to take the role, the loop and the rules: [`DIRECTOR.md`](DIRECTOR.md).
- Procedures by topic (Rojo, the place, reviews, compaction, pause): [`ops/README.md`](ops/README.md).
- Earlier live states, the 2026-10-29 pause, the phase-by-phase log and past
  reviews: [`DIRECTOR-HANDOFF-history.md`](DIRECTOR-HANDOFF-history.md).
