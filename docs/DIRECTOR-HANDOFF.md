# Director handoff

The director's live state, so a new or compacted director session can carry
on. The role is described in `docs/DIRECTOR.md`. Update this file when the
user asks the director to stop, or before the session ends or compacts.

**Last updated:** 2026-10-31 night, before the director's compaction (main at or after f24166a2).

## Live state (2026-10-31 night): read this first

- **All builders and their helpers were stopped by the user (2026-10-31 night), mid-step; the user then said "RESUME" and chose "Compact first, then start": after compaction the director starts six new `builder` subagents b1 to b6 (stopped agents can't be resumed, so the ids below are dead; tell each new builder the others' new ids).** Rojo and the auto-pull
  still run in the director's session. A resuming director restarts each builder (same name and area) from its
  `docs/builders/<name>.md` plus the in-flight list below. A builder's file may be behind its last report, so check
  each named branch and worktree for commits and uncommitted work before redoing anything. b2's
  Setting.unassign implementer finished just before the stop; its report wasn't read, so check main and branch
  b2-unassign.
- **Running in the director's session (background, keep alive, never restart a connected serve):** Rojo 34872 main →
  MOONLIGHT, 34874 TestPlace (checkout `../k-bbq-roblox-testplace` at 5bd48f71), 34873 TestPlace2 (fcfd84dd), 34875
  TestPlace3 (3437898c), 34876 TestPlace4 (0b415495), 34877 TestPlace5 (54889d73), plus the main auto-pull loop. The
  user connected all six. Logs: `/private/tmp/claude-501/rojo/<port>.log`. If this session ends, these die and the
  places lose Rojo: a new director restarts them and asks the user to reconnect.
- **Builders: six `builder` subagents of this session** (ids for SendMessage; peers know them). Each area's state is
  in `docs/builders/<name>.md`; `docs/builders/README.md` has the map.
  - b1 `a2ad878f56d24b89a` TestPlace: NPCs, staff, animation, tipsy, celebrities. In flight: Open-table fix on
    31-b1-tray (goes to b2), 31-b1-celeb (bugs 7 and 8), wobble rebase and merge. Queued: bug 6 (calls b2's
    Setting.unassign), bug 3 (with b4 for the pit), Life deps retyping, brief 34 (NPC seated poses; generates all
    nine animations into `studio/anim/out/features34`), its section-4 steps.
  - b2 `a6009c97705683366` TestPlace2 (replaced today; the old b2 is never resumed): food, ordering, MOON shop,
    bars. 6b3-b2 at 6862de3f plus bites2, soju, trayjob and unassign implementers. Next: merge them, b1's tray, main
    after b3's stage 2, new files to 0, TestPlace2 run, bugs 1, 4 and 5, scripts to main after each owner's OK
    (b1 FoodBus, b3 settings files, b6 Kit), then its section-4 steps.
  - b3 `a63eea006d635805e` TestPlace3: player features and sound. Stage 2: sound and emotes merged; settings
    8ce49772, moon c31524f9 and the any-fix go as one combined sha → the director moves TestPlace3 → Play smoke
    (incl. client string requires) → main. Then brief 34, then section 4.
  - b4 `ae4f49e80757ba4ab` TestPlace4: the ECLIPSE club. Wave 2 (server, clientsmall, rig, clublife, dancehud) stacks
    into one branch → full suite → TestPlace4 Play run → main. Then brief 34, the StaffSpeech wiring, section 4.
  - b5 `af953fac68ae583d3` TestPlace5: lifts, sky, streets, display. Streets any-fix merges alone; then a combined
    sky+lifts sha → the director moves TestPlace5 → Play run → main. Then brief 34, bug 8's panel reason, section 4.
  - b6 `a0ab1b55a674bdfb2` no test place: building code, gate tools, loose service scripts. In flight: the gate's
    `:: any` count, C2, C5 (redirected to BuildNames), generator strict headers, the shared Kit loader, the lounger
    side tables (bug 2, with Plan list spacing). Queued: section-4 step 1 (DalbitShared helpers, BuildNames),
    rave.sh throughput, brief 34's LED surfaces, the remaining chunks. Building-code changes ride the integration
    branch b6-cq to one MOONLIGHT turn at the end (a `moonlight-writer`, released by the director).
- **Other sessions:** d2 (bug triage, then feature design: both done, stopped) and d3 (architecture proposal: done,
  stopped). Reach a session with SendMessage to its name; the director's session name was k-bbq-roblox-51.
- **Decided today (the user), all recorded:** subagent pause lifted, cap of five per builder (shared with a
  replacement during a handover); builder handover trial at 400k `subagent_tokens` (likely a running total, not the
  context); luau-lsp gate with Roblox types (CLAUDE.md); the `:: any` ban and its gate count; joints_test guard
  narrowed to Kit.Detail and Kit.Joint; brief 33 (architecture) approved, its pattern guide in `docs/ops/rules.md`;
  brief 34 (area features from d2's notes); the nine bugs ruled (`docs/reviews/bug-triage-2026-10-31.md`).
- **Process rules added today (docs/BUILDER.md):** report to `main` whoever woke you; arm a self-wake (end or FAIL
  lines only) before handing back with helpers running; unique b<n>- log names; targeted suites while working and
  one full run before merge; Play on the test place before main for runtime restructures. Implementer hand-backs
  often reach the director: relay them to the owning builder.
- **For the user:** save MOONLIGHT when convenient (script syncs: chat bubbles, cleanup merges). Uploads: the nine
  brief 34 animations go into USER_REQUIRED_ACTIONS as b1 merges each.
- **Open:** D1 (one beat grid for the club, a later club brief).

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
