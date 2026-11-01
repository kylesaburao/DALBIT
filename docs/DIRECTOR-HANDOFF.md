# Director handoff

The director's live state, so a new or compacted director session can carry
on. The role is described in `docs/DIRECTOR.md`. Update this file when the
user asks the director to stop, or before the session ends or compacts.

**Last updated:** 2026-11-01, end of the bugs-and-tools session.

## Next session's scope

None set. The 2026-11-01 bugs-and-tools session finished its scope and the user's additions. A new director takes the
role as DIRECTOR.md says, then asks the user what to do; the open items below are candidates, not scope.

**First question to the user: the external code review.** At the end of the session the director built a read-only
review bundle for the user: `~/Desktop/moonlight-review-a30ef274.zip` (main a30ef274, code and docs without media,
plus `REVIEW_INSTRUCTIONS.md`: 14 system passes and 6 cross-cutting passes, findings with severity, angle,
confidence, file:line and quoted evidence, output `review/REVIEW.md` and `review/passes/NN-*.md`). The user runs it
outside this repo. On taking the role, ask (AskUserQuestion) whether the review was done and, if so, for its output.
Then:
1. File it under `docs/reviews/<date>-external-review/` (REVIEW.md and the pass files as given) and commit.
2. Note that it reviewed a30ef274: before routing a finding, check it still holds on current main (later commits may
   have fixed or moved it).
3. Triage with the user before any builder works on it (the user, 2026-11-01, on scope creep: review findings go to
   the user first). Propose a short list (Critical and High first, grouped by area) and ask which to fix.
4. Route the chosen findings to the area builders; record the user's picks in the review folder.

## Live state (2026-11-01, end of the bugs-and-tools session): read this first

- **Published (the user):** MOONLIGHT saved and published at main 34800eaa (BUILD 3607). After it, main gained brief 38
  (the booking trail and its add-ons, d4585393) and the builders' docs: **brief 38 is in MOONLIGHT through Rojo but not
  yet published.**
- **Done this session, all on main:** handoff scope items 0 to 4 (HousePrompts, the deferred Play checks and the look
  round, the bugs, brief 37 food tools, living photocards and the bigger drone show) and the user's additions: the
  deferred food, NPC, lift and sky bugs; brief 38, the booking trail; brief 39, the build version in the STAFF header
  (`BUILD <count>  <sha8>` from the auto-pull's gitignored `studio/sky/client/BuildVersion.txt`); gate batching
  (49b8dc37); the STAFF panel review fixes (cf2cd4af; the hover cursor was the CanvasGroup root, the user confirmed
  it fixed, and DANCE got the same, 3beea11e); the three HUD reviews' fixes; the NPC efficiency review's fixes
  (34800eaa); the flying trays (10c3bf72: stale stack gap, empties kept, tray food welded about 175 studs off);
  lost orders (c2ea7767); the round tables, portions and held food (d3a7442c, 92b3a1d4); the 13 animation ids
  (USER_REQUIRED_ACTIONS, d8945700). Brief answers recorded: 37 answers 137 to 146, 38 answers 4 to 7, 39 answer 3;
  the reviews in `docs/reviews/2026-11-01-*.md` carry theirs.
- **Builders (400k replacement trial, all four replaced once):** b1 a7df44cf0eff08301 (NPCs, staff, animation,
  celebs), b2 a0e5b63c502f778f4 (food, ordering, MOON), b3 a4a55e977278b32e1 (player, sound, HUD helpers, STAFF
  panel), b4 a4889ad2657e8575b (club, lifts, sky). Each `docs/builders/<name>.md` holds its area's state and open
  items. Builders are ephemeral: next session starts fresh ones from those files.
- **Rojo:** serves running at session end: 34872 MOONLIGHT (main, with the auto-pull script
  `scratchpad/autopull.sh`, which also writes BuildVersion.txt), 34874 TestPlace (d4585393), 34873 TestPlace2
  (6b22a6fa), 34875 TestPlace3 (691e3d4d), 34876 TestPlace4 (50b9ac7b). The scratchpad is session-only: the next
  director recreates the auto-pull with the version writer (brief 39 item 1).
- **Rules added this session:** rule 6 relaxed (BUILDER.md: a clean merge where main changed only other entries of a
  shared file counts as not shared); no git stash in worktrees; never write into the main checkout; playtests never
  infer "the server is falling behind" from clock comparisons (the user); keep Play checks short (the user: "DONT OVER
  DO THIS"); review findings go to the user before any builder works on them (the user asked why new scope appeared).

## Open items for the next session (candidates; ask the user)

- **The live NPC walk slowdown (parked, b1.md):** the user sees every NPC glide very slowly live with normal leg
  speed. Ruled out in Studio: group pacing, tipsiness, server load, network ownership, the clock. Studio's MCP can't
  start a multi-player test. Look again if the user still sees it after the 34800eaa publish.
- **Private-room grill smoke (the user: "Yes, add smoke"):** building-code area, `motion = true` in hwaGrillTable
  (`studio/build/Build/init.luau` about line 2342), live after a Lower/Rooms rebuild at a MOONLIGHT turn.
- **Slow bartender deliveries to the Sky Garden loungers** (7 to 12 minutes; b1.md).
- **Parked for the user:** STAFF press look for SKIP, SEND and TELEPORT, and a panel answer for teleport refusals;
  gamepad pick-up, wheel and sliders ("Not now").
- **Code health in the area files:** Sky.server (about 980 lines), EmoteWheel.client (about 904) and HandClient (958)
  near the split rule; NpcWalk strict; FoodClient reading Kit directly; Interact's constant tables; the Kit StyLua
  downward rebaseline; ClubLifeDancer's double bench lookup.
- **Worktrees:** this session's spent builder worktrees can be retired with the user's yes, each after checking it is
  pushed and clean (lists in each area file).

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
