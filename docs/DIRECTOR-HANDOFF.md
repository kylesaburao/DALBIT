# Director handoff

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

**The order to MOONLIGHT:**
1. **towerfix2** (b2, k-bbq-roblox-b2-sp5 at 6ec89b9de): waits on b3-needle-roof-final (b3: an implementer adding the
   exact-match accepted entries for the 0.48 tie-plate lip and beam 002's gap, then the dj-lock merge; no force push).
   Then b2: gate and suites, the hold (`places.sh hold seoul_plan_check prepared_freshness --regen towerfix2`), the
   regeneration, the expected diff (stale Site page; 133 Site parts named or the writer stops), one moonlight-writer
   turn. Then b2 sends b6 its Towers changes.
2. **b4-62-retire** lands on my word after that turn: deletes the Python Seoul suites, seoul_plan_check and
   prepared_freshness; a which_suites test keeps them gone.
3. **b6's one turn branch:** the stack (wave 2: lowering, rooms, seals, L4-L8, 46 Kit entries), R1 (pages, binary),
   b6-64-rows (SeoulRows nonatomic stream, levelOfDetail cell), G2 (drum interface), G3b (ground level, lobbies,
   lift lobbies), G5 (bank per leg; names item 25), the 5 changed palette-01 values; one land.sh, the hold, one
   moonlight-writer turn. D1a (Folders/Models) and the deploy driver (b4) follow. Wave 0 and 1 are on main (b545ea465).
   Count about 76,200 tower parts (items 24 eaves as plates); MOONLIGHT about 395,500 of 500,000.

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
