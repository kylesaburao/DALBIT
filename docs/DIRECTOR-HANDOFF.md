# Director handoff

The director's live state, so a new or compacted director session can carry
on. The role is described in `docs/DIRECTOR.md`. Update this file when the
user asks the director to stop, or before the session ends or compacts.

**Last updated:** 2026-10-31 late, before the director's compaction (main at or after 363d2032).

## Resume attempt (2026-10-31, later; the user restarted Claude before builders started): read this first

- The user: "MOONLIGHT roblox studio MCP is the published game. All the other TestPlace from MCP query are
  available for use on MCP and [Rojo]." All six places were listed in the MCP: MOONLIGHT and TestPlace 1 to 5.
- At the user's word ("Please kill the prior ROJO servers and restart for all of them") the director stopped the
  old serves and the auto-pull, then started six serves from its session: 34872 main → MOONLIGHT, 34874
  `../k-bbq-roblox-testplace` (still at 5bd48f71, b1's 6b3-L test commit), 34873 `../k-bbq-roblox-testplace2`
  (still at fcfd84dd, b2's), 34875/34876/34877 TestPlace3/4/5 checkouts, moved to main 060fb73b before their
  serves started. The user answered "All six connected". Then, at the user's word ("shutdown the rojo
  to[o]"), the director stopped all six serves and the auto-pull: nothing is serving. A new director starts
  all six serves and the auto-pull (`docs/ops/rojo.md`), and asks the user to reconnect every place.
- **Builder split for five test places (the user's answer, the recommended option):** b1 TestPlace (34874)
  NPCs, staff, animation, tipsy, celebrities; b2 TestPlace2 (34873) food, ordering, MOON shop, bars;
  b3 TestPlace3 (34875) player features (sprint, emotes, settings, photo mode, events, updraft, HUD helpers)
  and sound; b4 TestPlace4 (34876) the ECLIPSE club; b5 TestPlace5 (34877) lifts, sky, streets, and the
  building and city build code (`studio/build`, `studio/context`). b3 to b5 need new `docs/builders/<name>.md`
  files and rows in `docs/builders/README.md`. No builders were started.
- **Pending question:** whether to lift the subagent pause. The user wanted to clarify it before answering; ask
  what they want to clarify first.

## Live state (2026-10-31, closed up at the user's word)

- **Closed up:** the director session ended with both builder subagents idle and their state on main
  (`docs/builders/b1.md`, `b2.md`); the builders' subagent pause is still in force. A new director: take the
  role, restart Rojo and the auto-pull, ask the user to reconnect the places, start b1 and b2 from their files,
  and ask the user whether to lift the pause.
- **Serving (the director's session, background):** Rojo 34872 main → MOONLIGHT, 34874 TestPlace checkout,
  34873 TestPlace2 checkout, plus the main auto-pull loop (fetch + ff-only every 15 s). The user reconnected all
  three. Both test checkouts are detached at 1bcc0243 (main at dispatch); move them only by the safe
  fast-forward checks in the director skill.
- **Builders (subagents of the director's session since 2026-10-31):** the old b1 and b2 sessions handed off
  (`docs/builders/b1.md` 20ecd361, `b2.md` 5455476c) and closed. New `builder` subagents b1 (TestPlace 34874,
  NPCs/staff/animation/tipsy/celebrities) and b2 (TestPlace2 34873, food/ordering/MOON shop/Bars/Profile) run
  in the background; if this session is lost, start new ones of the same names from their files.
  - b2: 6b3-away merged into 6b3-b2 (7fd2cfc4); 6b3-f continues on 6b3-f2 (merge blockers: the +8 analyze
    raise fixed with no raise, the user's ruling; garlic and mushrooms laid by SideRecipe); HandClient's +1
    raise removed the same way; Food.server split (6b3-foodsplit) and MenuPanel split (6b3-menusplit) before
    B1 to B3 and the cards. Grill v2 Kit values merge with its scripts (no constructor reads them).
  - b1: first step is 31-b1-life 4fbe0080 (6b3-L) rebase, then the director's TestPlace move and the smoke
    run; 31-b1-tipsy 38b0ef65 (D1 to D3) merges with D4; then E1 to E4, D4, item 45, E's Play run. Tipsy
    levels 3-4 walk much slower (the user, brief 31).
- **Subagent pause (the user, 2026-10-31):** "Please do not permit the builders to spawn any more subagents",
  then "Pause until I say". Builders start no new subagents; the ones already running finish and get merged,
  then the builders wait. Lift only on the user's word.
  - Both builders idle, no subagents running (2026-10-31 late). b1: Life split, E2, D4 and the Dining anim ids
    on main (e895f11c); next steps in b1.md. b2: 6b3-b2 at 4f1b4641 (wave 1 merged except B2); B2 done on
    6b3-w1-b2 979f6edf, merge held (Eat.core conflict needs an implementer); next steps in b2.md (91d055df).
    Today's answers in brief 31: soju by volume, all food multi-bite (replaces single bite), spot capacities.
    Gate (main): --allow-raise prints a GATE TAMPERING WARNING; --rebaseline only lowers and refuses new-file
    debt.
  - Pending after the pause (the user, 2026-10-31): new files start at 0 analyze diagnostics; the gate gets
    Roblox type definitions (gate-tool change, studio/gates, unowned), then every file is rebaselined down and
    this session's new files are fixed to 0 (b1: TipsyTracker 32, TipsyWalk 17, LifeJobs 20, TableJobs 2, the
    Life* modules; b2: its new Food*/Menu* modules).
  - b1 at the pause: D4 ready on 31-b1-tipsy2 378c8490 (not merged; rebase onto main first, its diff vs main
    shows the pre-split Life files as D). It touches studio/player/client/Sprint.client.luau (player area,
    unowned; the director allowed it as the single WalkSpeed writer). Hiccup sound is a stand-in id 0: a
    library sound, not a user upload, when work resumes. b2 must add the Drink and Chaser BindableEvents in
    ServerStorage.DalbitFood. E2 done on 31-b1-jobs2 6899fad6 (rebased on main, no DR, 94/0, not merged);
    LifeJobs.SPOT copies b2's spot names until 6b3-b2 merges. b1 has no subagents running.
- **6b3 (brief 31) state:** contracts C1 to C8 all signed off (b2's interfaces.md "6b3" on 6b3-b2; b1's C5 and
  keyed-parts list). b1: 6b3-G merged (10 Dining animations, main bb2454de); Tipsy D1 done on 31-b1-tipsy
  189b0699 (not merged). b2: B0 Eat split and Grill v2 on 6b3-b2 988dda07, held off main until B1 to B3 and one
  TestPlace2 run; hand groundwork 6b3-a, away timer 6b3-away. New items added today, all in brief 31: ordering
  cards on every ordering screen and the MOON shop (b2 owns MenuPanel/MenuLayout), the away timer ring, the
  tipsy answers, TableItems and DalbitProfile (C7) to b2.
- **User to-do:** upload the 10 Dining animations (USER_REQUIRED_ACTIONS "Ready now"); sounds need no uploads.
- **Bugs logged today, after 6b3 (the user: "6b3 only, bugs later"):** brief 23 items 14 (photocard clips into
  the arm) and 15 (STAFF VISIT chips do nothing), brief 29 item 9 (RELEASE keeps the booker's table), brief 22
  item 47 (communal seats repeat SEAT 1 to 4); item 48 (hotteok empty plates) is in b2's 6b3-F. Brief 25 item 9
  closed (the user was STAFF).
  Also seen in b1's Life smoke on TestPlace: EventsHud nil errors at lines 93 and 308 (player area, unowned).
- **Open suggestions to the user, unanswered:** one bug list per area in the builder files; clean the stale
  `.claude/worktrees/agent-*` and give each builder a fixed worktree.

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
