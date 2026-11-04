# Director handoff

The director's live state, so a new or compacted director session can carry
on. The role is described in `docs/DIRECTOR.md`. Update this file when the
user asks the director to stop, or before the session ends or compacts.

**Last updated:** 2026-11-03, brief 41 session, closed up: all agents stopped, every Rojo serve and the auto-pull shut down (the user). Next session: start the serves and builders afresh per docs/ops/rojo.md (TestPlace to TestPlace8, ports 34874 to 34880, MOONLIGHT 34872).

## Next session's scope

None set. Ask the user.

## Live state (2026-11-03, stadium session: the director absorbs brief 42): read this first

- **Scope:** the stadium work, brief 42 (`docs/prompts/42-seoul-2100.md`, answers to 112), from `docs/D2-HANDOFF.md`
  "Next" and the area files `docs/builders/s1.md` to `s5.md` (the user: "Resume on the stadium work"). Brief 41's
  leftovers (rave.sh, item 20, Haze/Blasts) are out of scope unless the user asks.
- **Rojo (all connected by the user):** 34872 MOONLIGHT main + auto-pull (rewrites BuildVersion.txt on HEAD change);
  34874 TestPlace at b85a6588 (b1-tp-cand: Stadium + Production, answer 111 guard); 34873 TestPlace2 at 0245cedc; 34875 TestPlace3 at 58ec4dce (s4 trial 3, moved 2026-11-03). TestPlace4 to 8 are closed.
- **Fast-forward targets (checked 2026-11-03):** TestPlace takes main and seoul-s3-main ead077e5 (so any candidate
  that merges main); TestPlace2 only candidates that merge b3-42-tp2 9ba186e4; TestPlace3 takes s4-v2t3 58ec4dce.
- **Builders (the user's split, "By place fit"):** b1 (TestPlace) the stadium shell and production (s2, s3); b2
  (TestPlace2) the plan core, Site, district and below the street (s1, s5); b3 (TestPlace3) the towers (s4). Each
  keeps its state in its areas' `s<n>.md` files, not `b<n>.md` (those hold brief 41's club state).
  b4 (TestPlace4, 34876, checkout da213637 since 2026-11-03, opened by the user to expedite) the tower interiors (lobbies, terraces,
  sky floors, SKY GATE's pod), split from b3 (the user, "Tower interiors"); its file `docs/builders/s4-interiors.md`.
  Ids: b1 `af640a058bb8a04fc`, b2 `acc9b9b0c7494ffcd`, b3 `a8ff11387de4efb4a`, b4 `ab3cbf600c30c0c31`, b5 `aebb8235dbeadfc49`.
  b5 (TestPlace5, 34877, checkout 81f6bd4a, fast-forwards to seoul/site2/s5-v2; opened by the user) takes s1 (plan
  core, Site, district roads, the `seoul` branch) from b2, which keeps s5 (the user, "Core, site and roads").
  Answers this session: 113 to 136. The stadium roof (119 to 131, the user's interview) is b1's, started now (136);
  the user approves its look on one capture set (bowl and above) once built. b3's trial 3 built in TestPlace3, captures shown to the user. First tasks: b1 reruns seoul-s3-main's
  suite and merges it, then seoul-s2-joint; b2 clears SeoulPlanBelow.luau's 31 diagnostics; b3 does answer 112's slide
  and trial 3 in TestPlace3 with the capture set.
- **Delivery (brief 42 answer 141, the user):** no look rounds or capture approvals for anything; one MOONLIGHT turn
  with everything including the roof, run by b5 (owner of `seoul`) with a moonlight-writer once the train holds it all
  and the roof passes its checks. The TestPlace5 whole-project build is the trial before it.
- **Club (brief 41 answer 27, the user: "Finish on ... just do"):** b6 `afcd3b571b1853acc`, no test place, finishes item
  20's ClubRig writers (strobe, wash, LED walls, glass lines, door leak, VIP) and switches Haze and Blasts on, offline
  only, no Play; tells me before merging to main (live in MOONLIGHT); the user saves after. State in `b6-club.md`.
- **Coordination changes (the user, 2026-11-03: "identify optimization or improvement on coordination, and apply it"):**
  the machine (18 cores, load 19 to 28) was the bottleneck, not helper count. BUILDER.md now has a merge train on `seoul`
  owned by b5 (one full suite per train, section owners send candidate shas), long runs as background jobs instead of
  under a 30-minute Monitor, and step reports that open with `helpers N/8; pool runs`.
- **Saturation (the user, 2026-11-03):** "Expedite with as many subagents in builders as possible. Maintain the queue
  saturation constantly." Each builder runs its full cap of 8 helpers and refills a slot as soon as it frees; the
  director checks for idle slots at every step report.

## Live state (2026-11-03, brief 41 session, before the second compaction): read this first

- **Scope:** brief 41 (`docs/prompts/41-show-control.md`, answers 1 to 25, items 1 to 21): every head scene (16),
  every ECLIPSE effect through the new core, the beat consumers, continuous song registration (analysis only), more
  than one venue. Plus managing d2's brief 42 (`docs/prompts/42-seoul-2100.md`, answers to 68 and d2's later ones)
  and its cross-area asks to b3 and b4.
- **Live in MOONLIGHT (main):** the heads on the new core with BASELINE (b0f7a11c), the grip fix (4d3013da), song
  registration (31532378). Since then only additive files nothing live reads: Kit.ShowCrowd + VenueCrowdRules
  (91586fc9), VenueNames (aba540f6), the doubled machine lock (ef2e6da0, `SLOTS_PER_CORE = 2`, the user's "builder
  lock limit 2x" = the luau checker pool, 32 slots here).
- **FALL_Z (b3's 49d853f6, -2085)** rides the ClubRig turn via b1-41-full: the writer runs Build5o.settings and reads back FallenPartsDestroyHeight (director's call 2026-11-03; a revert would make b3-42 re-add it).
- **Brief 41 LANDED (2026-11-03):** the look round approved (answer 26); b1-41-full 53a9b038 merged to main at b954bcd0; ClubRig MOONLIGHT turn done by b2's writer (trial diff empty, rows = building.sums, Rig ShowVenue/ShowRig checked, FALL_Z -2085 read back, locks and joints PASS, backup deleted). Saved by the user. Open: b1's direct rave.sh on full (running when merged); the phase review (reviewer, docs/reviews/41-show-control-review.md); 73 spent brief 41 worktrees removed with the user's yes (b1-41-full and -cand stay until rave.sh ends); trackkeys.luau NOT deleted: studio/club/tests/show/trackcues.luau:15 still requires it, so it isn't retired.
- **Brief 41 leftovers for next session (review 453ca47b):** (1) High: item 20's strobe/wash/LED/glass/door/VIP bus fields have no runtime writer, so those six run today's code; ask the user whether that half is still owed. (2) Medium: Kit.Show.Families Haze=false, Blasts=false; the feeds now exist, so the next step is switching them on with one Play, the user's call; fix the stale Kit comments. (3) Lows: stadium warnings in MOONLIGHT (VenueStage Names, PlacedZones, setList Hanmadang, empty STADIUM music row) until Seoul lands; blasts/shake bound to ECLIPSE; Show.Shadow and RaveRig's untagged-rig scan are dead paths; forced ShowScene drops head onsets from the room flash plan. (4) rave.sh is unverified on b954bcd0: it timed out under contention, and b1's direct run on b1-41-full was stopped at the close-up (the user). Run `sh studio/club/tests/rave.sh` alone first thing next session.
- **Next session: the director absorbs brief 42 (the user, 2026-11-03: "absorb", no new d2; "Next session" to taking it over now).** Start builders for d2's five areas from docs/builders/s1.md-s5.md and follow docs/D2-HANDOFF.md's next steps (s4 towers v2 trial 3 to TestPlace3 with the capture set; s3's answer 111 re-trial to TestPlace4).
- **d2 closed up (2026-11-03, the user's ask):** no more moves; its places stay at TestPlace2 0245cedc, TestPlace3 ffcb5ace, TestPlace4 32861523, TestPlace5 81f6bd4a, TestPlace6 5a91395b, TestPlace7 cb12280e, TestPlace8 cabe4e5c. Brief 42 runs to answer 111 (d897483c); the next director picks up from docs/D2-HANDOFF.md and the s1-s5 area files. b3-42-tp2 9ba186e4 (the -0 fix) is the next TestPlace2 base.
- **Merge rule:** nothing else from brief 41 merges before the user's look-round yes; b1 lands the whole set through
  its integration branch, including b4-42-venue, b3-42-reg and d2's seoul-s3-kit, seoul-s3-mf/-manifest and
  seoul-s3-looks (the hanmadang entry must land with Kit.ShowVenues). b3-42 (lifts, sound zone, CityLights, STAFF
  rows, FALL_Z, Kit) is held for Seoul's MOONLIGHT turn.
- **Rojo (all connected, moves by the four checks):** 34872 MOONLIGHT main + auto-pull; 34874 TestPlace (b1, 839634a7 b1-41-cand, place code final, 8-item Play granted; was
  next move = b1-41-cand); 34873 TestPlace2 (d2 s5, 0245cedc b3-42-tp2 = s5 06bf26d2 + b3-42-below; b3 below-street Play PASSED (all 5 banks; -0 on StageLift fixed offline), HttpEnabled read false; the logging exception does not pass with it); 34875 TestPlace3 (d2 s4 v2 trials, 61adc66b s4-v2t);
  34876 TestPlace4 (d2 s3, e2406753 seoul-s3-tp4); d2's only: 34877 TestPlace5 (s1, 81f6bd4a: seoul towers iteration 1 + s1 SeoulShow), 34878 TestPlace6 (s2 for the tower-joint trials, by the user via d2; 5a91395b = b1a3e0fb + b3's 61e52998),
  34880 TestPlace8 (d2's s4, v2 lobbies/terraces/sky floors; worktree ../k-bbq-roblox-testplace8 made 2026-11-03 at main cabe4e5c, placeId 101926913549033, user connected); 34879 TestPlace7 (s2, cb12280e; worktree ../k-bbq-roblox-testplace7 made this session, placeId 111075347620240).
- **Builders (message by id):**
  - b1 `a389c446c53e42e2f` (third b1, took over from b1.md at cfa05c57 after the second passed 400k; the old b1's implementers a6d2f054 (cand) and abf1e549 (full) report to it): b1-41-cand (room 666a94e1, nodata, wire-throw, forced scene reaching the room 1728bcfd) is
    running show/blasts/rave.sh; when green it sends the sha, I move TestPlace and it runs the 8-item Play
    (playchecklist.md, look-round steps, standing spot). In parallel b1-41-full folds b4-42-venue, b3-42-reg,
    seoul-s3-kit (VenueNames = main's superset), Show.Semantic -> ShowBeat, main; full suite + gate. Ready files in the
    session scratchpad: lookround.md (TestPlace, 17 Client command-bar lines, Seek_Eclipse 12/92), buildturn.md (b2:
    121-commit expected diff, the rig attribute/tag hand check), playchecklist.md. b4's 8a98181d to fold.
  - b2 fresh `a4afff713ff058f6b` (started early to prep the build-turn request offline; old b2 `a4686fa0135080192` retired past 400k); b2.md current at df7790c7 (build-turn draft committed as docs/detail-notes/show-control/clubrig-buildturn-draft.md). Start a fresh b2 from b2.md at the user's look-round yes, for the ClubRig build turn. Old notes: idle except a
    read-only review of b1-41-cand. 41-sc at 74b9314e (reach bound), b1-41-fits merged.
  - b3 `aaaeeb973843f1ab7` (took over at 53e39afd): 24 stadium tracks logged (answer 66 keeps the short ones; answer
    68 drops the silent PeakHourVelocity); b3-42-reg final at 6b26cb94 (gate down only, 257 passed), sent to b1;
    four stadium tracks have no detected drop (told d2). b3-42 56ece0a7 green (252/0, with b3-42-below 39644be5: optional row fields + terrace stop, answer 104), held for Seoul's turn. The TestPlace6
    tower-car Play is running (s4 holds writes until I say it's over); a second Play for the five below-street
    lifts waits for s5's Below built (TestPlace5).
  - b4 `ae630e7efd9202697` (past 400k at 407k; no replacement, since its queue is down to two small follow-ups: the
    hanmadang Rotation constants and ClubLifeMusic's PlacedTag switch at b1's fold; it writes b4.md at close-out): b4-42-venue 006b9152 (per-venue crowd and DJs, ECLIPSE levels Off/Low/Night/Full =
    Hina/22/30/38, Play passed); the NoPath was the navmesh not ready early in Play, not its code; Q's robustness fixes
    done: b4-42-venue 8a98181d sent to b1 to fold (gate down only). At b1's fold it switches the Rotation strings to Kit.ShowVenueRotation.
- **d2** (socket uds:/tmp/cc-socks/77178.sock): five builders s1-s5 at full parallel, s4 being replaced on its side;
  the user is redesigning the towers (iteration 2, answers 69+: same heights, about twice as wide). It asks me for
  every test-place move; I relay builder answers both ways.
- **Rules set this session (the user):** cap 8 subagents per builder; part cap about 500,000; the band-logger
  playtest may toggle HTTP in TestPlace2; the CROWD row stays; the session subagent limit is per session
  (`CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS=50` set in ~/.claude/settings.json, likely needs a restart); the luau checker
  pool doubled.
- **Waiting on the user later:** the look round on b1's candidate; the ClubRig MOONLIGHT build turn (buildturn.md);
  deleting `studio/club/tests/show/fixtures/trackkeys.luau` and spent worktrees (b4's -a..-f, -h..-p, b3's many) at the
  close-out; a session restart for the 50 limit; correcting the area table in docs/builders/README.md at close-out.

## Live state (2026-11-02, end of the brief 40 session): read this first

- **Brief 40 done** (held tools upright, seated against the palm, 1.5x; the grill strip pick; left-handed hold and
  live switch; the tablet display turned to its face; the tool-to-tool swap pose): b1, on main 24251554, synced into
  MOONLIGHT through Rojo (main 5a67bcab, BUILD 3765). The user saves and publishes; not asked yet. Causes and open
  items in `docs/builders/b1.md`; answers in the brief.
- **Open from brief 40:** F1-15 whole held pieces, sides and rice bowl have no chopsticks (the user: "Not now"); a
  standing player holding a strip when the grill fills still gets a silent click; the default camera (about 16 studs)
  is too far to make out a held bottle.
- **Rojo:** every serve and the auto-pull stopped at the close-out (the user's "Close out"). MOONLIGHT was synced
  to main 5a67bcab (BUILD 3765) before the stop. Test checkouts: TestPlace 2a928538 (an ancestor of main), the rest
  as in the earlier live state. The next director restarts them (DIRECTOR.md "Taking the role").
- **Process:** the playtest agent now has `screen_capture` (captures only when a brief asks; the user, 2026-11-02).
  Builders end a turn with a hand-back while their own runs go and can stall after; the director watches the run logs
  itself and resumes the builder (the user sent feedback on it).

## Live state (2026-11-01, end of the review-fixes session): read this first

- **Main and MOONLIGHT:** main 10bda64b (BUILD 3735) was in MOONLIGHT through Rojo at the close. The user saved after the
  SkyCeiling rebuild and was told publishing is safe; whether they published is theirs to say. Brief 38 rides along.
- **Rojo:** every serve and the auto-pull stopped at the user's word. The next director restarts them (DIRECTOR.md
  "Taking the role"; the auto-pull with the BuildVersion writer, brief 39 item 1). Each test place serves its untracked
  `testplace.project.json` (`servePlaceIds` pinned), never `default.project.json`: serving the default one gives the
  plugin a place-id error. Test checkouts at the close: TestPlace 9f296d14, TestPlace2 333b3014, TestPlace3 df0bcf51
  (all ancestors of main); TestPlace4 and 5 untouched.
- **Done this session, all on main:**
  - the external review of 9b0b363f, filed with the user's picks and answers in
    `docs/reviews/2026-11-01-external-review/PICKS.md` (all 14 picked groups fixed);
  - the soju and beer bottles as tools, brief 37 answers 147 to 153;
  - the SkyCeiling recolour queue (F13-04), rebuilt live at a MOONLIGHT context turn (b2's moonlight-writer), saved;
  - the hotbar picture that turned on every toggle (the user's report).
- **Builders this session** (ephemeral): b1 (TestPlace) food, NPCs and staff jobs; b2 (TestPlace2, offline at first)
  MOON and profile, rate limits, player, sound, club, lifts, sky, build and context, gate tools; b3 (TestPlace3) ordering
  and tables. Each area's state and open items: `docs/builders/b1.md`, `b2.md`, `b3.md` (b2's old food file is
  `b2-history-food.md`).
- **Lesson:** the director once approved merging a runtime candidate before its Play run, against BUILDER.md's "Play
  before main"; corrected the same hour. Move the test checkout to the candidate sha (the four checks allow a
  descendant of its commit), Play, then merge.

## Open items for the next session (candidates; ask the user)

- **Bug logged 2026-11-03 (the user), after the Seoul delivery, not in its scope:** "underground door signs are
  duplicated with one copy sitting in front of the sign that should be there." Below the stadium (brief 42's technical
  levels, `studio/context/seoul_below*.py`, s5's area), each door's sign plate has a second copy standing in front of the
  correct one. Likely two writers of the same plate (the room's ROOM_SIGNS plate and the corridor's wayfinding or
  opening `sign`), not yet investigated. Seen by the user in TestPlace5's build of seoul-train-below d9a21768.
  Then (the user): "Get a sonnet subagent to try and fix it. If it fixes it in time, it joins the current delivery."
  b2's Sonnet implementer fixes it; b5 folds it only if it's green before the train's final run.

- **Bug logged 2026-11-02 (the user), unassigned (brief 40's held items are b1's area):** held items such as the
  soju bottle float away from the user's own avatar's hand (screenshot: the bottle hangs in the air off the hand).
  The user suspects default R6/R15 bodies are fine and custom avatar meshes are not. The user's words: "If a way
  can be used to measure the actual character arm/hand mesh, that should be used to ensure food/drinks/items tools
  are actually positioned in the character hand." So the grip should come from the character's real hand part
  (its size, position and attachments), not a fixed offset, for every held food, drink and item tool.
  - **What the code does now (read 2026-11-02, not tested in Play):** `EatHeldModel.gripModel` welds the Tool's copy
    to the `RightHand` part (R6: `Right Arm`; `Kit.Food.Eat.GripPart`) at a frame from `ToolGrip.seat`. That frame
    starts at the hand part's **centre**. It then pushes the item forward until it clears the bounding boxes
    (`Size`) of the hand and the forearm (`RightLowerArm`), plus the kind's `gap` (`Kit.Food.Tools.Grip`). It assumes
    the hand is turned the way the hold pose (`Kit.Food.Tools.HoldPose`) says, not the way it actually is. `hold` and
    `holdFood` use a fixed offset from the hand's centre (`GripDown`, `GripOut`). No food code reads
    `RightGripAttachment`. Likely cause: a custom avatar's hand and forearm boxes are larger or offset from the
    visible mesh, so "clear of the boxes" pushes the item out into the air.
  - **Proposed fix:** start from the character's `RightGripAttachment` (`LeftGripAttachment` for LEFT-HANDED). Each
    avatar bundle places that attachment at its own fist, and Roblox scales it with the body. Use the hand's `Size`
    only to set the gap, never to push the item away from the forearm's box. Fall back to the current centre-based
    seat only when the hand has no grip attachment. Do the same for `hold`/`holdFood`. Precedent in the repo:
    `studio/streets/StreetProps.luau` (the grip attachment, else the hand's centre), `studio/club/ClubStick.luau` and
    the photocard's `Kit` row (`attachment = "RightGripAttachment"`). Roblox doesn't let the game read another
    player's avatar mesh vertices, so the grip attachment plus the hand's size is as precise as it can get. Check it
    in Play on the user's own avatar and on a default R15 body.
- **Unexamined:** a Soju ordered at a table already holding two soju bottles showed no new bottle within about 2
  minutes (b1's last Play run; b1.md).
- **Review findings not picked:** F2-01 (phone taps above the finger), F1-12 (a swig counts as a whole beer serving),
  F1-16 (Mix skips the table access check), F1-47's other half, F9-14, F8-01, and the rest of the 414 in the review.
- **MOON edges:** a refund made during the giver's own last leave save can be lost; a committed UpdateAsync whose reply
  fails could still deliver a refused gift; NOT ENOUGH MOON has no crescent glyph (the user's call).
- **Not checked in Play:** the SOMEONE'S PLACE note (needs a second player), F1-11's strip stand-up, and the saves
  themselves (no DataStore in Studio); all covered offline.
- **Code health:** Setting.luau (about 1,816 lines) and Sky.server.luau (1,004) over the split rule; HostDesk,
  Profile.server and SkyCeiling not strict; ToolFlip duplicates ClubStickToolRules.flip (one copy in DalbitShared).
- **Still open from earlier sessions:** the live NPC walk slowdown, the private-room grill smoke, slow bartender
  deliveries to the Sky Garden loungers, the parked STAFF and gamepad items (see the history file's last state).
- **Worktrees:** this session's spent builder worktrees (b1-*, b2-*, b3-*) can be retired with the user's yes, each
  after checking it is pushed and clean.

## Where things stand

- **HEXA Play run (builder4's resumed Sonnet agent, TestPlace4 at 3f47eea6; nothing saved):**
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
  HandTarget/HandAim/HandArm on main since c45234b6).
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
- **Code-quality gate** (a3cf160e; `docs/ops/rules.md` "Code quality"; `studio/gates/run_suites.py`):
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
