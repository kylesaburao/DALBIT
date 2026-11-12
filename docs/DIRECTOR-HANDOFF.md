# Director handoff

## Pause (2026-11-12, about 00:40; the user: "start closing up")

**Done this session:** brief 64's Rust towers are LIVE in MOONLIGHT (main 95931259d + 173c6c0d9; 397,491 parts, Towers
73,214 in 2,033 elements, every writer gate PASS). towerfix2 live before it (f88c36a12). Python Seoul suites retired
(b9b99b6c6). Guards landed: tgt, tmpdir, tcap (30 GB target cap, land.sh deletes a worktree's target), onlymiss, the
user's Fusion exclusion (82b1d9f15) and `code_quality --check-new` (b9824b34e); implementers run `--check-new` before
hand-back and now have SendMessage (b82f8df46).

**Resume order (a new director reads both handoffs; gameplay's is docs/M1-HANDOFF.md):**
1. **Brief 64 item 30** (b6, docs/builders/b6-rust-facades.md): item 21 not delivered: the towers and the stadium join
   with no void, a closed stadium with a door per tower, the loose roof-seat blocks; the gaps in the ground round the
   towers; the Sky Garden lift box rotated. The user's captures were local; item 30 describes them.
2. **The deferred tower Play** (b6's checklist), by a new playtest subagent.
3. **Lift the holds:** b4 lands clash e837006d3 (one cold cargo build), sdef, caps; b4's `--check-new` diff is ALREADY
   applied (its pause record's resume line is stale). b5 resumes wave 0 on b5r-62-psskel, then P15, P16, P14b, PR2.
4. **A land.sh guard (b4):** builders keep running land.sh on docs-only commits (b3, b5 at this pause) though "Heavy
   runs" item 2 says not to; make land.sh take a docs-only range as a plain rebase and push, with no gate.
5. **Next-pass lists** in each area file (b2: NE_SERVICE_AT, stale worktrees, the DalbitDistrict_Pre5o backup in
   ServerStorage; b3: doors runtime b3-65-doors waits on b5's door leaves; item 29's five dark NEEDLE chamfer lines with
   the ArchLooks hash fix for the user).

**Builders at pause (historical ids; a new director starts new builders from the area files):** b2 a37eb2f2070960637
(7856fbfcf), b3 ab1abb97173399272 (490fb150e), b4 ae4c4dc994f982edd (b4e928c43), b5 aa1927a1bf980c927 (af7cffc43), b6
ada52adb5d183ca02 (39ecdd574); each record is at the top of docs/builders/<file>. Nothing running.

**The user saved MOONLIGHT after the pause** (2026-11-12), with the Rust towers in it.

**Left as is:** b6's package worktrees k-bbq-roblox-b6-* (remove next session), D1a parked at b6-64-d1a 346ae3d7c; in the
main checkout, docs/reviews/61-board-check.md (modified, not this seat's) and an untracked "Pasted ... .textClipping"
(the user's). No Studio backups left. Rojo serves and the auto-pull are stopped (`places.sh serve` restarts them).

## Live state (2026-11-11, resumed; k-bbq-roblox-5c)

**Sessions.** k-bbq-roblox-5c directs buildings and construction (brief 60, the towers). It owns every Rojo serve and the
main auto-pull, and manages the shared places: regenerations, folder-vanishing ranges, project-file changes, MOONLIGHT
turns and checkout moves go through it (lean multi-director rules). The session "gameplay" directs the player gameplay and
DJ work (brief 61, `docs/M1-HANDOFF.md`).

**Places.** All five serves and the main auto-pull run under `tools/director/places.sh` (pids and logs in
`/private/tmp/moonlight-director/`; `places.sh status`). MOONLIGHT 34872 (main; Seoul
ea47fef26d93 in all six sections after brief 60, 404,612 parts, plus gameplay's hall turn); TestPlace2 34873 (b2, at 1d5c014ca);
TestPlace3 34875 (b3, at 8113b8179); TestPlace 34874 (gameplay's g1, at 5d4760e69); TestPlace4
34876 (gameplay's g2, at 5d4760e69). All connected by the user.

**Builders (subagents of this session, message by name).** b4 (from 2026-11-11, no test place) holds Rust tooling, brief 62
(`docs/builders/b4-rust.md`); tell it when b2's regeneration ends (it builds with CARGO_BUILD_JOBS=2 until then). b2 holds the kit, SKY GATE, the site and
roads, Below, the train and the deploy pack, plus GUST and Production (laser_aim_windows after the regeneration). b3
holds NEEDLE, the roof and the Stadium.

**At compaction (2026-11-11 night).** Dashboard http://127.0.0.1:34900/. Builders (message by id): b2 a37eb2f2070960637,
b3 ab1abb97173399272, b4 ae4c4dc994f982edd, b5 aa1927a1bf980c927, b6 ada52adb5d183ca02 (old b3-b6 idle; never message
them; a TaskStop on a builder kills its helpers, a killed helper resumes when messaged by id). Gameplay director: uds
/tmp/cc-socks/33626.sock. TestPlace2 (34873) is free (the user skipped the tower look).

**The user's direction tonight** (all in the docs): Python is frozen, towerfix2 is the last Python change (rules.md
"Tooling is Rust"); the Python Seoul suites are deleted right after towerfix2's turn ("Retire and delete"); tooling only
where it shortens delivery; a recurring fault gets a tool or hook guard (DIRECTOR.md); never touch global machine
configuration (rules.md; the repo pins Python 3.15.2 in its own .python-version only); don't overdo accuracy; no look
before delivery (brief 64 item 26).

**The ship plan (the user, 2026-11-11 night: "define a concrete plan of how to actually ship the tower work"):**
1. **towerfix2: LIVE** in MOONLIGHT from main f88c36a12 (all six Seoul sections, 0 unlocked; Workspace 411,045 parts).
2. **b4-62-retire: LANDED** at b9b99b6c6 (148 Python Seoul suite files gone). seoul_room green at e74203cda (item 29).
   Next MOONLIGHT turn: gameplay's g4 HANMADANG DJ build, then b6's.
3. **The Rust towers are LIVE in MOONLIGHT** (2026-11-12, main 95931259d plus the lift Kit key fix 173c6c0d9): every
   gate passed; Workspace 411,044 to 397,491 parts, Towers 86,767 to 73,214; backup deleted, hold cleared.
4. **Next session, in order:** (a) brief 64 item 30, the user's findings: the stadium-to-towers interface (item 21 not
   delivered: join the buildings with no void; a closed stadium with a door per tower), gaps in the ground round the towers, the Sky
   Garden lift box rotated; (b) the deferred Play (b6's area file); (c) lift b4's and b5's holds (clash lands first:
   one cold cargo build).
- **Paused until the next session:** D1a, the deploy driver (unless b6 says the turn needs it), b4's guards except tgt and
  Columns (gameplay's 271-suite cost), b5's Production and Stadium packages. No additions: questions keep today's build.
- **The decider:** G2 and G3b. The turn can't ship without them (no lobbies, tower lifts off), so they are the path.
- **No Python skip needed** (b6): nothing runs seoul_plan.py after towerfix2 and retire.

**Tooling guards (b4), landing one at a time:** tgt (refuse the shared CARGO_TARGET_DIR), sdef (cache on by default,
count line first), client (client-only diffs never pick context/club suites), caps (cargo in the pool, one landing at a
time), gate slot (Rust side; the gate-side variant "reserved slot plus free slots" comes as a user diff), the Python
freeze hook (user diff). Applied by the user today: c66e64d1f, 1d5368bed, f0667ad14 (gate-key cache), ca5032ef5.

**b5:** the Roof train landing (b5r-62-roof-train), then P15-P19; Production and Stadium surveys running, then packages
in Rust only (the stadium doors' leaves for b3's Luau runtime b3-65-doors; Rust targets: the tie-plate lip, beam 002
clearance, brief 60's AIMED re-aims). Five oracle dump scripts with broken docstrings to fix.

**For the user when ready:** the combined prune list (scratchpad prune-tools.md and gameplay's prune-club.md and
prune-gameplay.md; the Seoul list is moot); the club show-data sampling is the user's call. pyflakes under 3.15.2 is
missing: a project-local venv or the user installs it (ask).

## Earlier states

Every earlier live state, pause and close-up is in `DIRECTOR-HANDOFF-history.md` (newest first).
