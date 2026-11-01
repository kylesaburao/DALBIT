# Director handoff

The director's live state, so a new or compacted director session can carry
on. The role is described in `docs/DIRECTOR.md`. Update this file when the
user asks the director to stop, or before the session ends or compacts.

**Last updated:** 2026-10-31 night, at the director's shutdown (main at or after fdcbdc72).

## Shutdown state (2026-10-31): read this first

- **Closed.** The user shut the session down. Every 2026-10-31 turn is saved, and the user **published** with
  main at 1b213313, with every fix in.
- **Nothing serves.** All Rojo serves (34872 MOONLIGHT, 34873 to 34877 test places), the main auto-pull and
  the test-place regen loop are stopped, TestPlace4's serve (34876) included.
- **To restart** (the next director):
  1. `rojo serve default.project.json` from the main checkout (34872), and restart the main auto-pull
     loop (`git fetch && git merge --ff-only` every 15 s);
  2. a test place's serve only when that place is needed:
     `cd ~/Documents/MOONLIGHT/k-bbq-roblox-testplaceN && rojo serve testplace.project.json --port PORT`;
  3. the user reconnects each one.

  Test checkouts are TestPlace 576fa645, TestPlace2 90e6d868, TestPlace3 3b5e083e, TestPlace4 1b213313
  and TestPlace5 97f6f9bf. All but TestPlace4 are behind 6c1's deletes, so moving them needs a stopped
  serve, then a checkout, then a restart.
- **Sessions:** builder1 uds:/tmp/cc-socks/1829.sock (TestPlace, 34874), builder2 1999.sock (TestPlace2,
  34873), builder3 2157.sock (TestPlace3, 34875), builder4 66899.sock (TestPlace4, 34876), builder5
  75525.sock (TestPlace5, 34877). All are idle and done.

## First task for the next session (the user, 2026-10-31)

6b3, hand-steered eating, alongside 6c2: brief `docs/prompts/31-6b3-hand-eating.md`, ready to dispatch.
It has:
- the spec (brief 22 items 42 to 44);
- 6b3-L LIFE SPLIT first;
- the waves, the sub-tasks, contracts C1 to C8 and the chokepoints;
- "Before dispatch": confirm the split and owners with the user.

6c2 (origin/6c2-builder5, offline) and its held seams are in brief 25 and the roadmap.

## Where things stand

- **HEXA Play run:** the user stopped it mid-rebuild at shutdown, then resumed it (a Sonnet agent, no Rojo
  needed). If no result is recorded below, it didn't finish.
  TestPlace4 (1b213313) may be left mid-rebuild or in Play; nothing was saved there. Still unseen in Play:
  HEXA's ECLIPSE set and hand-over, UNBROKEN at the rail, a send-home mid-set, the Cart_1 pickup walk on the
  4.5 strip, Lounger_150_10, the jeongja hop glide, and a stool glass on the counter top. Brief 23 item 13
  (cart orders never arrive) is probably related to the cart walk. Run these on a fresh Sonnet agent when
  next needed.
- **Live and published today:**
  - menu batch, item 38 table switch, items 40 and 41 (empty places stay set, clear after CHECK);
  - lift item 12 (load during the ride);
  - brief 29 party seating and booking with door plates, brief 30 updraft (walls removed);
  - item 33 lower numbers, item 36 empty tables;
  - 6b2 (bars, carts, lounges, pavilion, celebrities, tower; turn 2 moved the tower and widened
    CART_STRIP to 4.5);
  - 6c1 (MOON, boutique, EVENTS in MOON);
  - fixA and fixB scripts, builder2's SeatServe fixes, the DANCE and STAFF rest look.
- **Bug logged at shutdown, unassigned:** brief 23 item 13: drinks cart orders never arrive, and are lost when
  the diner moves to another table (seen by the user in the published game). Start by checking whether the cart bartender ever picks an order up.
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
