# Director handoff

## Live state (2026-11-10; director-1, the only director): brief 59 complete, all five items live

**Places and serves (on; the director owns them).** MOONLIGHT on Rojo 34872 from the main checkout plus the main
auto-pull; TestPlace 34874, TestPlace2 34873, TestPlace3 34875, each checkout detached at main ab9475f3 (moved while
unserved) serving an untracked `testplace.project.json`. The user connected all four. Logs in the session scratchpad
(`rojo-<port>.log`, `autopull.log`). f5 and d2 are gone.

**Builders (subagents; message by name).**
- b1 (TestPlace): the laser engine, rig and STAFF (`b1.md`), plus the stadium crowd (`b3-stadium-crowd.md`). Brief 59
  items 1 (crowd fill: about 2 min, fill from the stage out) and 2 (laser clean-up; bar units on all four sets, Edge
  posts).
- b2 (TestPlace2): the roof, site, DJ podium, ring LEDs (`b2.md`), plus `seoul_towers_roof_seat` for item 4. Brief 59
  item 4's roof half.
- b3 (TestPlace3): the stadium walls (`w1.md`, its state under a "b3" heading). Item 3 closed (already live in brief 56
  v2); item 4's wall half (brief 56 item 67).

**Brief:** `docs/prompts/59-stadium-queue.md`, every answer recorded. Items 1 to 3 are done and live.

**Items 4 and 5 live (2026-11-10).** All four sections now read f85c90af14d0, deployed from ed27c03b. The MOONLIGHT Play
passed and the backups are deleted (detail in brief 59). The user restarted MOONLIGHT and TestPlace and reconnected both;
TestPlace3 is still not open, and its serve 34875 is up. No work in flight. b1, b2 and b3 are idle; their area files are
current (b2's bbeec4dc, w1's a63712f5). Next: wait for the user's next phase.

**Brief 60 (the tower redesign) started 2026-11-10** (`docs/prompts/60-tower-redesign.md`, 535a869b). The user chose
fresh builders; the old b1, b2 and b3 wound down (area files 6d86561b, bf6b5541, ae26bc5b). The fresh builders aren't
registered by name, so they are messaged by id:
- b1, GUST, TestPlace: a1b81caae02d28765;
- b2, the shared kit then SKY GATE, the roof seats and the site, TestPlace2: a66719d0c5ec26c3a;
- b3, NEEDLE, the forks' and tie's re-landing and the collars, TestPlace3: a66440fa0389fec1a.
All three test checkouts were at main 535a869b, and all four places were open and connected. Next: b2's kit plan and
sample bay, then the user's acceptance, then the towers in parallel.

**The design discussion that led to brief 60 (now recorded in the brief):** (the user, 2026-11-10: unify the towers with the
stadium's design language; "remain bold"; "thick and chunky super massive"; the build came out generic against the
reference image). Answers so far:
- stone-dominant skin, with glass set deep between thick stone piers;
- the oak and bronze lattice: accents only (superseding the first answer's full-height recessed lattice; see below);
- stepped monoliths, bold (over the reference forms);
- heights kept: NEEDLE 3,333, GUST 3,000, SKY GATE 2,667;
- names kept;
- part budget raised as needed;
- massing option A (picked over B):
  - GUST "pinwheel": four blocks, each turned 30 degrees on the one below;
  - NEEDLE "lean": sheer toward the drum, every step-back taken away from it, stepped stone crown and bronze mast;
  - SKY GATE "gate": an opening through the top third facing the drum, over a planted ledge;
- about twice as wide: bases about 600 to 660 studs, tower centres at r 620;
- moves moderately harder: turns of 30 degrees, step-backs of about 100;
- middle-ground thickness (the user: "too excessive on thickness. Scale in middleground"): bases about 530 to 565,
  centres at r 560;
- NEEDLE redone (the user: "Not a large fan of it"): the eye was dropped ("too similar to the sky gate"); the user then
  asked to "Combine concepts from Obelisk and Buttresses. Make the crown/peak thicker, I don't want a thin top":
  - the body is an obelisk tapering 550 to 430, its chamfer growing to an octagon;
  - four buttress fins spiral to 2,600, 2,200, 1,800 and 1,400;
  - two crowns are being compared: a broad bronze pyramidion, or a stepped stone capital;
- a techno-modern Korean layer (the user: "Maintain the general shapes and design language, but also add in
  techno-modern futuristic korean influence"):
  - upturned eave corners on every fascia band;
  - oak and bronze bracket sets (gongpo) under the bands;
  - lit lattice screens (changsal) in the glass slots, warm like hanji;
  - NEEDLE's bands become pagoda roof stones with upturned corners;
  - no five-colour accents; the palette is kept;
- a lit red dojang (seal) on each tower (the user's own addition):
  - it shows the tower's name in seal-script Hangul, its strokes glowing white out of the red;
  - it sits high, near the crown, on the face toward the arrival;
  - it is about 80 studs square;
  - the user's yes adds one seal red (deep vermilion) to the palette, for the seals only;
- the scratch model Massing59_A, at 1/10 scale, stays in TestPlace (unsaved); its sizes are in b1's messages.
- How it gets built (the user: "Once screencaptures are accepted and design is settled, consider developing a common
  construct kit or system to ensure consistency where it matters, then build in tower in parallel to expedite"):
  1. A shared tower kit comes first, owned by one builder. It covers the stone band with eave corners, the bracket set,
     the slot (pier, deep glass, recessed lattice, lattice screen), the seal, the buttress fin, the crown pieces and their
     Kit values.
  2. Then one builder per tower builds in parallel, each in its own test place.
- Fit and skin (the user, 2026-11-10):
  - MOONLIGHT reserve: GUST, at a block joint moved to about 2,000 studs; a double-height junction built as a shell
    only;
  - joint: a visible stone collar round each tower's base, up to the drum's top band (about 130), with eave corners;
  - show light: the eave and chamfer edges play with the show; the band warm lines and lattice screens stay steady;
  - interiors: redesigned in a follow-on phase; this brief keeps the lobbies and lifts working, refitted;
  - NEEDLE's crown: C2 as a pagoda top (its tiers become roof stones), under a short, thick bronze finial;
  - slots: tall vertical slots between thick stone piers;
  - glass: about a third of each face, set 8 studs deep;
  - night: most lattice screens glow warm;
  - stone: one shade deeper than the stadium's (a palette change, the user's yes).
  - lattice screens: one classic pattern per tower, in one family: GUST diagonal bitsal, NEEDLE the 亞-shaped ajasal,
    SKY GATE the open square tteulsal;
  - brackets: a row of oak and bronze gongpo under every band, one over each stone pier;
  - the oak X-diagonals are accents only (the user: "The X diagonal should not visually clutter the design. They only
    exist as accents"): in the base collars and across GUST's MOONLIGHT junction, nowhere else.
- Open: b1's massing round K (eaves, pagoda tiers, seals, collar, GUST junction); then the brief, the shared tower kit, and the towers in parallel.

Next: b1 builds two massing options per tower in TestPlace (scratch, no repo change), and b2 captures today's towers from
the reference's viewpoint. I check both before they go to the user. Then a brief, once the user asks.

History of the wait (kept for the record):
- Main is at f99fd99e, b3's train: b3's wall half, b2's roof 8be1a44d and one regenerate.
- f99fd99e passes 167 suites and the gate, numerics are fresh, and the folder check is clean.
- MOONLIGHT and TestPlace dropped out of Studio (MCP: two unnamed instances, "Place is not open"). The user can't
  reopen them now. Nothing was written.
- b3 holds the place for one writer run in the order Stadium, Towers, Roof, Production, all on f99fd99e. Its expected
  diffs are ready: Stadium root 000d3e04bfd7 to cb4fe4cd156b, Roof 56,534 to 55,685, Towers 70,594 to 70,475.
- The SKY GATE RoofSeat drop from 160 to 65 is explained (b2): the shortened span's rows, plus the tip bearer's 15.
- The user: "MOONLIGHT will be handled in a few hours. Do not block for this"; "Use the remaining test places for
  development so that once MOONLIGHT is established, deployment can proceed immediately". TestPlace2/3 checkouts moved to
  main 9bd5a34b (folder check clean). b3 rehearses the full writer run plus one Play in TestPlace3; b2 builds the arrival
  sections in TestPlace2 for its capture. Fixes land on a new sha.
- The user: "Just focus on getting everything settled assuming MOONLIGHT doesn't come back. When it does come back, I
  want the deploy to run immediately." Item 5 (bronze beam through the forks' crossings) folds into the same deploy. b3
  settles both offline and in TestPlace2 (TestPlace3 dropped mid-rehearsal) and leaves a ready writer brief in
  scratchpad `b3/turn/`.
- **Ready (b3):** main ed27c03b, plan f85c90af14d0, carries items 4 and 5. Checks: seoul_plan ALL PASS, numerics
  --check PASS, 164 suites, gate ALL PASS. Rehearsed in TestPlace2: all four sections grafted equal, gates passed, and two
  fresh Sonnet Plays passed. Stadium is 16,829 parts. The writer brief is final at scratchpad
  `b3/turn/MOONLIGHT-writer-brief.md`. The arrival captures with the tie were sent to the user.
- When MOONLIGHT is open (Rojo 34872 connected, main synced), send b3 "MOONLIGHT OPEN" at once.
- After the turns: b2's arrival capture in MOONLIGHT, one error-gated Play on a new Sonnet playtest, then the records
  (brief 59, ROADMAP).

## Live state (2026-11-09, late; d1): scope closed

**Sessions.** k-bbq-roblox-f5 manages the directors: it owns every Rojo serve, the main auto-pull and served checkout moves, and sequences show-data (numerics) and SeoulPlan regenerations, delete+add ranges, project-file changes and MOONLIGHT turns. Everything else merges directly. d2 (brief 56 walls, w1; brief 58 rave looks, w2) is spoken to directly.

**Places.** MOONLIGHT on Rojo 34872 (main) plus the auto-pull, both owned by f5. TestPlace (34874) and TestPlace2 (34873) are stopped (f5, at the user's request to free resources); ask f5 to start one if needed.

**Builders.** None running. b1 (`docs/builders/b1.md` at af35a2b6: lasers, rig, flash) and b2 (`docs/builders/b2.md` at aff41ff3: roof, site, podium, DJ runtime, ring LEDs) closed out and stopped. A new session starts builders from those files.

**Live and Play-checked this session.** Brief 55 complete: fire rate and the latch fix, ECLIPSE on the laser engine (67a2d173, Building Lower/Eclipse turn +89 parts, backup deleted), the centre deck lasers (a75a61fd), the per-lamp flash limit in both venues (8f96da80, 56e0639b), beams held in their aim window (items 30 to 32: b8a67fd3, 5e2aea63), and thinned lasers take turns (item 33: 0595e83a). The final Play on af35a2b6 had 0 errors, every ECLIPSE laser lit, and no aim-span or flash warnings. Brief 57 (ring LED patterns, bb66ac75) is complete. The user published after brief 56's walls (version 1).

**Process (the user, this session).** Focused suites while iterating; the full suite and gate once per candidate (`run_suites.py` holds a machine-wide lock); no reruns after an unrelated rebase; regenerated output never counts as shared (regenerate on main and rerun only freshness, --check and own suites); one error-gated Play per batch, folded into another director's post-turn Play when one is due. Playtests confirm music through AudioPlayer, not Sound.

**Next, for a later session (none started).**
- Brief 56 item 70: the stadium crowd fills slowly and stands thin (48 after about 17 min against 120 at Full); queued by d2 for this area.
- Brief 56 item 66: the roof's symmetric arrival mouth (deferred by the user; detail in the old queue below, item 5).
- b1's open items: split LaserPlan (931 lines) and the large Seoul production files before adding to them; Edge posts and bar units (items 48, 49); flash gaps outside FlashGuard.emitter; dead LaserGroups and rapid_fire code.
- Leftover worktrees not removed (unmerged commits or uncommitted files): `wt-b1-aim` (d4d0275e, superseded Kit comments), `wt-b1-flash` (3bdd2a0b), `wt-b1-dip`, `wt-b1-ecl`, under the session scratchpads.

## Stopped (2026-11-07, the user: "Stop all work")

Then "close up - cancel work in progress and document anything already done". b1 was stopped a few minutes in; nothing reached main and its area file is unchanged. What it had done on slice 5, now on `origin/b2-51-s5b` at 06c32d9d (pushed by the director after the stop):
- ada42e9b merges main (1bb9ab3a) into the candidate; 06c32d9d is the downward `--rebaseline` (4 new files at 0, 5 deleted files' entries gone; `studio/gates/code_quality_baseline.json`, 4 insertions, 5 deletions). Its gate run printed ALL PASS (79 analyze diagnostics in total).
- Cancelled before a result: the full suite (cut off mid-run, no summary) and the proofs (eclipse_dump and flash_probe, killed after taking the suite lock). Both need a rerun on 06c32d9d; the flash_probe dump still has to be read against item 72 (room rate at or under 10).
- Its worktree `k-bbq-roblox-b2-51s5b` and the logs in the session scratchpad (`s5/`) are left in place; `/private/tmp/moonlight-full-suite.lock` names pids that are no longer running.
The rest of the queue below ("Next, in order") is untouched. Rojo 34872 and 34874 and the main auto-pull are shut down; TestPlace's checkout stays at main ab1be6e9. A new director starts the serves again.

## Live state (2026-11-07, resumed after the 14:30 close-up): historical

**Places and serves (on).** MOONLIGHT (placeId 104997607967276) on Rojo 34872 from the main checkout, plus the main auto-pull. TestPlace (135283198056591) on 34874 from `k-bbq-roblox-testplace`, moved to main ab1be6e9 while unserved. The user reconnected both. No other test place is open.

**Builders.** One (the user: one test place, one builder, queue in order): b1 holds TestPlace and merges last session's three areas (b2's laser engine, b1's rig and STAFF, b3's roof, site and DJ podium). Its queue is the close-up's "Next, in order" list below, starting with slice 5.

## Closed up (2026-11-07 14:30, briefs 50 to 54): read this first

The user asked to close out at 14:30. Every builder wrote its area file; nothing is running. Rojo serves and the main auto-pull are stopped (start them again on resume, `docs/ops/rojo.md`). The stray `.kitcheck` Kit copy was deleted after the serves stopped (36efdb5d), so no reconnect was lost to it. Nothing needs a save (the user's rule: never ask for saves).

**Live in MOONLIGHT (this session).**
- Built (write turns, no save asked): the stadium roof rebuilt (brief 50, Roof 56,545 parts, budget 57,000, from main a02b5862); brief 52 (tower aprons +243, 183 seats turned, a22b513a); the Site kerb beds and widened tower walks (17,706, then the seam fix to 17,716 at e23736d9). Place 383,111 parts. No grafts or backups remain.
- Through Rojo: brief 54's STAFF panel (rail plus one pane, phone mode on touch-first or when the footprint doesn't fit, tower teleport headings, scroll-to-selected at 86006323) and the HANMADANG naming; brief 50's haze half, pool cap, shared colour source, LIGHTS pending per venue, even 12/12 halves, ring-laser tilt cap; brief 51's engine slices 0 to 4 and 6 (invisible: the stadium draws today's lasers until slice 5) and item 89's groups (60b936e9).
- Slice 5 (the stadium laser switch, items 92 and 93): not landed. Candidate `b2-51-s5b` at 3ef8fd50, pushed: full suite 485 of 486, the one failure the gate's bookkeeping (4 new files to record at 0, 5 stale entries for deleted files; a downward `--rebaseline` fixes it). Proofs DIFF as expected on laser rows, but the full flash_probe dump (286 lines) still has to be read against item 72 (StadiumHardstyle room rate 6 to 10, at the cap). State in `docs/builders/b2.md` (0c3852d3).

**Builders' area files (next session starts fresh builders from these):** `docs/builders/b1.md` (rig, emitters, STAFF), `b2.md` (laser engine), `b3.md` (roof, site, DJ podium).

**Next, in order.**
1. b2: if slice 5 isn't on main, finish `b2-51-s5b` (full suite, proofs with every NOLASER_ row SAME and room rate at or under 10, downward rebaseline) and land it; then one stadium Play run with a new playtest subagent.
2. b1: item 89's aim windows on the item 93 code (`b1-89aim-tool` a64b4e74, `b1-89aim` d4d0275e); 8.5% of lit beam samples are out of span until then (Wall and Speaker pans).
3. b3: brief 53 (DJ podium) from `b3-53` f2940e39, `b3-53-run` 0c6c1f19 and b1's `b1-84` 06db4db6. First the obsolete-numerics migration (18 stale SharedFamilyScene files; the 45-precomputed-shows procedure step 3, through the director), one regeneration, then a set-swap Play run and the Stadium and Production turn.
4. Then brief 51's slice 7 (haze swell), the Edge posts, bar units, ECLIPSE at its rebuild (f63097e0 held), and a Play run per venue.
5. **Deferred to a later session: the roof's arrival mouth made symmetric** (brief 56 item 66; the roof's builder, b2's
   area). The user, on a capture of the arrival: "The draft looks asymmetric", then "redesign the roof to carry the same
   curves and shape, but to be symmetric about the width visible from the front entrance. Supporting structure from the
   tower will carry the difference." Then: "DONT DO THIS ROOF REDESIGN YET", "IT IS IN A LATER SESSON".
   - The mouth's edge mirrors about 270 in height, but in plan it ends 45 studs further out at SKY GATE (r 305.1 against
     GUST's 260.1). w1's survey rows are in brief 56 item 66.
   - The wall's arch re-centring (item 67) and the fork re-landing go with it.
6. **(Done: live in brief 56 v2, b3 2026-11-10.) The fork's foot connector doesn't make physical sense** (brief 56 item 68; d2's builder w1, the stadium walls). The
   user, with a close capture of a fork's foot on the ring beam: "Also document the structural component of the
   roof-wall connector not making physical sense". What the capture shows:
   - The leaning oak branch runs into a plain vertical black block at an angle. It neither seats in a socket on its own
     axis nor bears on a face square to it.
   - The black base plate overhangs the ring beam with nothing under it (the survey's 7.0 studs out, 3.5 in).
   - Bronze bolt caps sit loose and tilted on the plate, reading as debris.
   - The top shoes under the roof's edge beam are to be checked for the same faults.
7. **The stadium crowd fills slowly and stands spread thin** (brief 56 item 70; d1's area, the crowd's movement). The
   user: "Yes, queue it". Brief 58's playtest saw 48 in the stadium after about 17 minutes against 120 at Full, spread
   thinly over the floor.

**Open with the user.** Brief 50 item 38: 30 short roof stations left open (0.03 to 0.35 studs, about 120 up). Below's 7 open stair corners (about 1.99-stud gaps behind wedges; the building code area, a later brief). Skin21 rows 54984/54897: a known false joints reading (item 37a).

**This session's rules from the user** (in docs and memory): no save gates; visuals as screenshots with SendUserFile, checked first; no invented checks (`docs/ops/rules.md` "No invented checks"); test checkouts move on the folder check alone, no fast-forward needed. Brief 51's lasers resolve at runtime: the draw-time hit test is the whole check (item 92), and each laser draws the part of a shape it faces (item 93).

## Live state (2026-11-07, briefs 50 to 54 active; written before compaction): historical

**Places and serves (on; compaction keeps them on).** MOONLIGHT (db955fd2..., placeId 104997607967276) on Rojo 34872 from the main checkout, plus the main auto-pull loop. TestPlace 34874 (checkout at 91fd9a35, b1's), TestPlace2 34873 (at 2b4bba18, b2's), TestPlace3 34875 (at 2b4bba18, b3's). All four connected by the user this session. Stale duplicate scripts: removed in TestPlace (4 identical pairs left) and TestPlace3; one identical pair each left in TestPlace2 (StaffBus) and TestPlace3 (StreetKit) until the next serve restart.

**Builders (subagents of this session; message by name).** b1 is a replacement (ref 1408f5; the first b1 hit its limit, area file `docs/builders/b1.md`): brief 51's rig, clearance and new emitters, and now brief 54 (STAFF dashboard). b2: brief 51's laser engine (slices 0 to 7) and the STAFF LASERS row (slice 6). b3 (about 240k): the roof (brief 50 items 9, 14, 22, 23, 27, 30 to 35), brief 52 follow-ups, then brief 53 (DJ podium). Replace a builder near 350 to 400k from its area file.

**User rules added this session** (also in memory and docs): no save gates, never ask the user to save ("Do not require me to save moonlight, continue operations"); visual reviews are screenshots sent with SendUserFile, never AskUserQuestion; screenshot and check padding and text fit before proposing any visual.

**Briefs.**
- 50 (`docs/prompts/50-leftovers.md`): answer-check table at its end. Live: haze half (681e9aae), pool cap, BusColour, LIGHTS pending per venue, ring-laser tilt cap (3090e34a), tool speed (d16161d1), joint-gate coplanar and lap fixes. Open: the roof (b3 integrating; about 55,860 of a 57,000 budget, closing every joint), the `.kitcheck` delete (b3-50-kitcheck 8d9adb04, a folder vanishes: land at the next planned serve restart, user reconnects), and next-stadium-rebuild items (item 27).
- 51 (`docs/prompts/51-laser-geometry.md`, items 1 to 84): lasers with a geometric anchor. Engine slices 0 to 3 on main; slice 4 built, stadium lit share low (2 of 15 hard tracks over 0.54) and b2 is reshaping ceilings/sheets/meeting points then re-running; slice 6 landing; slice 5 (the swap, first visible change) next, then a Play per venue. ECLIPSE keeps today's looks until its Booth/Walls rebuild (item 83). New emitters' data on main, not Live; DJ-platform set re-planned for brief 53's deck (item 84: 8 lasers on 1.2 m posts, render sent to the user, no reply yet). ECLIPSE positions held on b1-eclipse-emitters-2 (f63097e0) for its turn.
- 52 (`docs/prompts/52-outside-fixes.md`): live in MOONLIGHT (Towers +243 apron parts, 183 seats turned); Play passed seats and found the tower joints have no bed under them; b3 adds the bed and a stricter feet test in the roof's turn.
- 53 (`docs/prompts/53-dj-podium.md`): podium R 10.5 m, two CDJ sets (west main on the entry axis, east), all 4 DJs at one set, swap after random 1 to 4 tracks; stair stays; floor bands stay. b3 builds after the roof.
- 54 (`docs/prompts/54-staff-dashboard.md`): STAFF panel accepted as v5 (category rail + one detail pane, phone one column at a time) and the Hanmadang naming pass; b1 building. Sketch canvas https://claude.ai/artifact/JuMzfESiCokB8ysYvDjA6n; renders and generator `<scratchpad>/staffshot/` (shot.sh renders .dc.html with headless Chrome).

**Play (brief 50 batch, done in 4 runs):** passes recorded in the answer table; not seen: DJs walking the spiral, floor-band warmth, flash notice, beat-aligned DJ acts, crowd spread (14 to 248 includes DJs; unresolved), roof streamed out, ripple far ends, rams streaming.

**Next actions:** release the roof turn when b3 sends the expected diff and part count (moonlight-writer; no save wait); b2's slice 4 re-run then slice 5 and Plays; b1's brief 54 captures (send to the user as photos); brief 53 after the roof; land `.kitcheck` at a planned serve restart.

## Live state (2026-11-07, closing up briefs 46 to 49): historical

The user asked to close up (2026-11-07: "just start focusing on closing up, further optimization pass can be done later if any exist"; then "why are you still adding scope"). Add nothing. Specs: `docs/prompts/46-stadium-lights-lasers.md` (items 1 to 83), `47-partial-rebuilds.md`, `48-tool-optimization.md`, `49-staff-pending.md`.

**Delivery state.** Main at the commit carrying this section. MOONLIGHT `210641bd-9888-4220-b8f3-ba75848fe02f`, main checkout, Edit. Items 81 (rams) and the lift signs are written in place; the user saved after those writes. The two backups were deleted after that save, and that deletion needs the final save. Published by the user, final save included.

**Checks.** Full suite 468 passed, 0 failed at f8515765. ECLIPSE proofs on plain against 8f69fed7 at f8515765: `eclipse_dump` same, `flash_probe` 98 lines differ (stadium, as intended); GOLDEN SAME. After that: `Rate` at cf2567b0, 137 focused suites and the gate passed; `--check --plain` PASS at 2c6ce8bc. The full suite and proofs were not rerun after f8515765.

**Not done, by the user's decision to close.** The answer check of briefs 46 to 49 was stopped before it reported, so nothing has checked each item against the code as a whole.

**Accepted as they are.** Moment: 8 separate, turning pools, very faint on a dark floor (the user: "Leave them as they are"). Jets at `Rate` 90, `Size` {2, 8}: no columns from a raised view, small puffs on the stage wall from the floor (the user: "One more step, then accept").

**Seen in Play.** White blob gone, fog puff fixed; rams join by eye; pulse and flash notice work. Not seen: a floor pool at `PatchT` 0.45 at full level; a real refused VISIT press; REDUCE MOTION's 5 s pulse end; the rams going in and out of streaming; item 82's shape change by per-laser targets (b14 read it as correct offline); ripple's wall far ends and two clients.

**Later, none started.**
- Optimization: `b13-r1b` (5219a54e) unmerged, partly measured; needs plain numerics, proofs and golden on a later main. `b13-r1c`, `-r1d`, `-r1e` were dropped and kept for their numbers. Close-outs: `docs/reviews/2026-11-07-seoul-plan-tool-speed.md`, `2026-11-07-show-tool-speed.md`. Towers checks are now the Seoul plan's longest child.
- Rapid fire's alternate pattern lights 16 then 8 lasers; nobody has decided whether that's wanted.
- LIGHTS' pending pulse took 3.8 s once, unexplained, under its 5 s cap.
- One lonely-laser frame at `StadiumPeakTimeTechno` 108.42, inferred to be the last shape frame.
- The console line "commit failed ... Publish Assets - Http status error (500)" seen in MOONLIGHT; time unknown, reported to the user.
- Open with the user: failed saved-data load and reduce motion; roof heads; item 48's rib crossings; joints list owner; the bowl's haze; 11 flashes in a sampled second; burst strobing inside fire and the STROBE BURST probe.
- Clean-up: about 300 worktrees under the scratchpad, ROADMAP row, TestPlace2's backups, `studio/npc/tests/studio/npc/tests/.kitcheck/Kit.luau` (its folder's last file, so it needs a serve plan), Python 3.15 (moves 18 Seoul plan files), `docs/builders/b16-staff-panel.md` still says "Not seen live".

**Serves.** The user published on 2026-11-07, at main 2e832d24. Rojo 34872, 34873, 34874 and the main auto-pull are shut down; a new director starts them again (`docs/ops/rojo.md`).

## STOPPED at the user's request — 2026-11-06

This section supersedes the earlier active checkpoints below. Do not resume work without the user's request.

- User: "Can you just stop now?" / "I never asked you to solve world hunger". All agents stopped;
  historical builder `/root/b1` confirmed no jobs and both places in Edit with probes removed.
- Implementation **43f0dd2458dc45d1f0000c385b83ac601f4ed358** is pushed and synced to MOONLIGHT through Rojo.
  It is NOT saved/published by the assistant. Main was clean at stop. TestPlace is at d869ef0d.
- MOONLIGHT isolated34/current168-plan test passed: prepare sum4.536781s, envelope4.816209s,
  expensive family.prepareData calls0; original live isolated baseline91.061464s. This is preparation,
  not a measured natural-arrival speedup. Real168 fixture structures were visible.
- Live current/next/seek integration remains unverified: MCP-required VenueShows/Playlists registries were empty
  while the actual AudioPlayer advanced. The normal-game-context follow-up was prepared but CANCELLED BEFORE
  ANY STUDIO CALL. Do not describe it as executed. No source repair was made for this ambiguous probe result.
- Source review has no open findings. Rave97, focused60, corrected RaveShow19 passed. Quality registration passed
  down-only:73 new strict modules with zero debt. Ten unchanged known geometry-suite failures remain outside scope;
  do not claim an entirely green repository suite. No heavy jobs remain.
- Package:44 venue/track pairs,68 modules,47,823,810 formatted source bytes; source size is not network payload.
  No geometry/streaming changes or part reductions. Investigation: `docs/detail-notes/45-precomputed-shows/stadium-investigation.md`.
- Durable live evidence and review: `docs/detail-notes/45-precomputed-shows/delivery/`.
- Unmerged diagnostic bridge commits remain in the task worktrees: d902eac1 (families), b872e10f+81ae6301
  (runtime), installer `/private/tmp/game-context-install.luau`. They are NOT installed. Worktrees remain
  `/private/tmp/moonlight-show-{precompute,families,runtime,export,parity}`; do not delete them casually.
- Director is shutting down only owned Rojo34872/PID48203, Rojo34874/PID48204, and auto-pull/PID48925 as the
  final stop action. Check actual process state before any future resume; no auto-resume is authorized.
- STAFF metadata was corrected via director-owned ignored BuildVersion.txt to5229/43f0dd24. The current
  auto-pull script only fetches/fast-forwards; it does not update that stamp automatically.
- If the user later resumes, first decide whether they want the remaining normal-game-context playback check.
  Otherwise no additional optimization, tests or documentation work is queued. Only the user saves/publishes.


The director's live state, so a new or compacted director session can carry
on. The role is described in `docs/DIRECTOR.md`. Update this file when the
user asks the director to stop, or before the session ends or compacts.

**Last updated:** 2026-11-05, brief 45 active: precomputed published show data. See the current state below before the historical closed sessions.

## Next session's scope

Brief 46: see the live state at the top.

## Current state (2026-11-05, brief 45 active)

- User: "Connect ROJO and begin delegating the fix for precomputing this state for publish. You are now a director."
  Subsequent explicit constraints: "NO COMPUTER USE"; "ROJO is connected". Use CLI and Studio MCP only.
- Latest user authorization: **"Commit and approvals are granted - just expedite working and delivery to moonlight"**.
  Recorded in brief45 at e10376e0. Do not ask further routine commit/push/delivery approval questions. Keep the
  required correctness/freshness gates; this is not permission to bypass gates or alter geometry/design.
- The user chose a fresh Codex playtest runner in place of unavailable Sonnet and specified GPT-6.1 Sol. Current
  delegates use `gpt-6.1-sol`, explicit `reasoning_effort: high`, `fork_turns: none`. This records configuration,
  not independently verified runtime effort. Every Play run still needs a fresh runner.
- Main brief/evidence commit: **b61ef84d**, pushed to origin/main. Production code remains at the preceding
  f3c5a13d state; no precomputation implementation is landed yet. Main is ad729d33 with the committed
  stadium investigation report and raw evidence under docs/detail-notes/45-precomputed-shows/.
- Builder **b1**, canonical agent `/root/b1`, owns the club-show phase. Worktree
  `/private/tmp/moonlight-show-precompute`, branch `show-precompute-45`, created at b61ef84d. Implementation was
  released after the brief push. Four helpers are active: `/root/b1/families`, `/root/b1/runtime`,
  `/root/b1/export`, `/root/b1/parity`, all GPT-6.1 Sol/high. Their worktrees are
  `/private/tmp/moonlight-show-{families,runtime,export,parity}`, with matching branches
  `show-precompute-{families,runtime,export,parity}-45`. Parent owns briefs, ROADMAP, this file, all Rojo serves
  and served checkout moves.
- Other completed agents: `/root/seoul_measurements` found stale TestPlace; `/root/moonlight_measurements`
  measured current MOONLIGHT and restored Edit; `/root/explain_show_warmup` traced the compiler. They are not
  holding Studio or writing code. No Studio write/Play release is currently active.
- Both Studio instances are open and in Edit: MOONLIGHT104997607967276 and TestPlace135283198056591. Both
  `ServerStorage.__Rojo_SessionLock` values were verified set to Players.notnorminal by the reader after the
  user confirmed connection. Both HTTP endpoints answered200.
- Director-owned Rojo: port34872, PID48203, main checkout; port34874, PID48204, existing
  `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-testplace`, detached at d869ef0d after a checked forward-only move from f3c5a13d (ancestor, no deletes/renames,
  no project changes or new symlinks). Both endpoints still answer200; do not restart either serve.
  TestPlace's untracked testplace.project.json was regenerated with its own place ID before startup.
  Logs/PID files are `/private/tmp/moonlight-director/rojo-<port>.log` and `.pid`.
- Director-owned auto-pull: PID48925, `/private/tmp/moonlight-director/autopull.py`, log `autopull.log`,
  PID file `autopull.pid`. It fetches origin/main and fast-forward merges every15seconds. Automatic review
  initially rejected the combined push/loop action; the user then explicitly selected **Approve both** for
  pushing the brief/evidence and starting this persistent loop. Do not restart or duplicate existing processes.
- Computer Use was attempted once to find Rojo controls, denied, then explicitly prohibited by the user.
  No UI action occurred. No further Computer Use is allowed.

### Measurement facts and limits

- Current MOONLIGHT Seoul BuildVersion **bf189b50a5df**: **175,940 parts / 182,306 instances / 1,434 models /
  1,236 lights**, including complex/section roots. Rig is Atomic:5,851 parts /7,802 instances /747 models /168 heads.
  Exact current section counts and classes are committed under
  `docs/detail-notes/45-precomputed-shows/baseline/edit-census.json`.
- A current-client isolated cold RaveRigVenue session prepared **34 songs in91.061464seconds**:
  **90.651958seconds inside synchronous prepare calls**,0.409507seconds between calls;
  individual0.502868–4.713834seconds, median2.734320. Session setup0.006448seconds.
  `compile-data.json` and the temporary `compile-probe.luau` are committed in the baseline directory.
- All34 songs are valid Hanmadang repertoire:24 Stadium and ten ECLIPSE tracks. Do not present removing the
  latter as eliminating unused work. They consumed63.034733 and27.617224seconds respectively.
- This proves expensive client preparation, not that precisely91seconds of a natural published-game arrival
  comes from it. A client-only held teleport did not update the server avatar position; its geometry-arrival
  timing is confounded and must not be a benchmark. Normal spawn already had all63,996 Persistent tower parts.
- The runtime probe cloned only RaveRigVenue in Play, measured prepare calls, and did not replace the natural
  session or build a second rig. Probes removed, avatar hold restored, Play stopped and Edit verified. No save,
  publication, Edit source/geometry/settings change occurred during measurement.
- TestPlace geometry is **obsolete**: BuildVersion ad75bcc6c21b, only Stadium+Production,72heads, and originally
  missing the new runtime modules. Updating its served code has not rebuilt its geometry. Do not use that rig
  to claim current full-world verification. No geometry rebuild is authorized by brief45.

### Current implementation and delivery checkpoint

- Builder b1 integration: `/private/tmp/moonlight-show-precompute`, branch `show-precompute-45`;
  latest reported candidate **d6bf4feb**, containing main's documentation through ad729d33. The four original
  helper worktrees remain. Do not write their code or regenerate their artifacts from the director.
- The first complete serialized show was30,738,826bytes/98modules; preserved as an immutable oracle at
  `/private/tmp/moonlight-prepared-oracle-45-a87f1c81`. It is NOT the shipping architecture or package.
- One tool-free Sol/high Harness Advisor consultation recommended measuring CPU versus payload size before
  packing. Parent accepted a bounded experiment, not a general codec. Advisor accounting: automatic1/3,
  same-family1, user-requested0, epoch1; route codex/sol→sol/high/explicit-user/fresh-review. No follow-up
  consultation. Tool-free behavior was instruction-enforced; runtime effort/cache metrics were not verified.
- Original34 offline profile:82.236078seconds; six numerical family preparations78.544247seconds (95.5107%).
  These are OFFLINE timings, separate from the91.061464-second live baseline. Profile evidence and the original
  part investigation report are committed in ad729d33. Parent independently checked the arithmetic.
- Shipping boundary: saved **scene-numerics** only, immutable family numerical constants; existing authoritative
  compiler constructs cheap requested-track cues/transitions/room data and binds fresh mutable session state.
  No eager34-track warm-up, no second choreography implementation, no old full-payload shipping mode. Required
  shipped data is checked offline for exact inputs, keys/stages and inventory; clients check explicit versions.
  Development fallback is requested-track only with diagnostics. Live BASELINE remains live.
- First actual compact artifact:14/0 parity including external full oracle. Cold registry0.427ms + payload17.378ms
  + requested prepare72.836ms =90.641ms offline; first-force max79.136ms, re-entry74.266ms. All family.prepareData
  calls0; cheap planning remains and must not be described as zero compilation.
- Full production artifact: **68 mapped modules /47,823,810 formatted source bytes**,44venue/track pairs,
  704scene stages,141canonical dependencies. ECLIPSE10roots1,171,867B; Hanmadang34roots42,086,698B;
  shared22modules4,558,595B; Index+Freeze6,650B. These are source bytes, NOT measured network payload.
  Exact directory inventory rejects obsolete/unlisted files, missing files, directories/symlinks and altered hashes.
  Regeneration cannot silently delete mapped files. The saved-data reflow only accepts unchanged numerical inputs.
- Independent reviewer `/root/precompute_review` completed with no open source findings. Report:
  `/private/tmp/moonlight-precompute-review.md`. Independently verified all68artifact hashes/bytes and141dependency
  hashes. Resolved findings: obsolete VenueStep warm gate (19518685 / integrated14c985b1), old full-data parity
  dependency (42e36e62 /7947449c), exact generated inventory (eade13ce), external-tmp measurement suite header
  (d869ef0d), and legacy Rave fake-module map missing the REAL PreparedTracks dependency (ffb1e020).
  Reviewer did not rerun heavy suites or observe live acceptance.
- Earlier `/root/family_review` found nested mutable centres in four raw prepareData outputs; copied/frozen
  centres and direct assertions repaired that API contract. Published graphs were already recursively frozen.
- Focused verification reported:20targeted suites PASS; actual shipping package14parity+2ECLIPSEevents+44keys
  PASS60/0; real VenueStep begin→frame current/next/cache/comfort/force/seek/NoData integration13/0;68generated
  per-file checks0. No threshold/baseline raising, any escape casts or gate skips authorized.
- Initial legacy Rave run failed63pass/33fail at its old fake module loader (`require nil`); it is NOT a pass.
  Adapter now imports real PreparedTracks and verifies actual frozen ECLIPSE data. Calibration1/0 and independent
  source review passed. **The single full required suite/gate is RUNNING**, owned by b1, on d6bf4feb:
  `/private/tmp/moonlight-final-full-suite.log`, exec23478. It includes the one meaningful full97-test Rave rerun.
  Do not start another full run/Rave or kill owned jobs to hand off. Old separate failed Rave exec91738 is done.

### TestPlace completed; MOONLIGHT still pending

- Director moved TestPlace to **d869ef0d985801cebac6134ff6ca58c40f54a3b2** after all forward-move checks.
  A fresh Sol/high runner performed isolated current168-plan tests only; actual TestPlace rig remains72heads.
  No rebuild or live168-fixture acceptance. One Start/Stop, cleanup verified Edit + nonnil Rojo lock, no probes.
- Results `/private/tmp/moonlight-testplace-play-45.md`, `-raw.json`, `-console.txt`: explicit34 envelope6.643300s,
  prepare sum6.379773s, min70.655ms/median186.174ms/max286.205ms; cloned-source cost9.266ms, code requires44.699ms,
  registry0.262ms, first payload30.063ms separate. These are **contended diagnostics during the full suite**,
  not a controlled loading-speedup claim. Expensive family.prepareData calls0,34ShowCompile/Transitions/Room
  calls and34loadergets. Fresh first/current/next, seek60→10, comfort, forced API and re-entry returned168outputs
  and room. Re-entry112.832ms. Production only prepares the requested current track.
- Probe cue counter was incomplete because p.compile captures its original prepareCue. It must be corrected
  offline for MOONLIGHT, or explicitly labeled not measured. Do not restart TestPlace solely for that counter.
- TestPlace procedure misses: runner's full README output was truncated, and it made prohibited mirror-source
  signatures. Record honestly; no repeat test solely for process. Fresh MOONLIGHT runner MUST read full README
  in bounded chunks and use package presence/version/sourceDigest metadata plus released Rojo identity, NEVER
  mirror checksums/signatures. All Play tests still use a fresh Sol/high agent, no Computer Use.
- Exact TestPlace console contained Loading:69 nil subtraction, DataStore blocks and missing geometry/services.
  No pre-run console baseline exists; origins are UNKNOWN, not proven pre-existing. Current/f3 checked-in Loading
  wrapper has2lines; LoadingScreen:69 is a name constant, so the error does not map to that source. No prepared
  module/probe errors occurred. This does not establish a generally clean TestPlace.
- **Next:** let b1's required full suite/gate complete, resolve concrete failures without bypassing checks, then
  release main integration/push (already user-authorized) and verify Rojo. Fresh MOONLIGHT runner uses the prepared
  `smoke_ready_{sequence,server,client}.luau` scripts with corrected counters: real current168rig, server-confirmed
  character arrival, current/next/seek, temporary LOCAL ReduceMotion toggle/restore, forced API (stadium has no
  forced UI), and natural stream-out/re-entry only if actually observed. Never force unload/reparent/geometry.
  Isolated fresh34 timing must run AFTER heavy jobs finish and be reported separately from natural arrival.
  Cleanup probes/attributes, Stop and leave Edit. No save/publish through tools; user saves/publishes after delivery.
- No main/MOONLIGHT implementation release yet. Both places are Edit and no current Studio write/Play release.
  Persistent Rojo/auto-pull processes stay on through compaction; on explicit close/pause/stop, settle workers and
  stop owned serves/loop last. Recheck exact PIDs/ownership, never restart existing processes unnecessarily.

## Live state (2026-11-04, brief 43 session, closed up): read this first

The user: "close out". Both builders had finished and written their area files (b1: s1-s4 at f9e13da9; b2: b6-club.md
at c3d093a1); nothing is running. The director stopped both Rojo serves (34872 MOONLIGHT, 34873 TestPlace2) and the
main auto-pull at close-up.

**To resume (next director):** run /moonlight-director, confirm MOONLIGHT, ask which test places are open (TestPlace2's
checkout is at b2-44 0b853837, behind main only by docs), start the serves and the auto-pull, ask the reconnect question.
Then ask the user whether to start pass two (the area files' lists; 24 plan FAIL lines, 10 Seoul context suites failing)
and the cones' look (FACE_AXIS in StadiumCones if edge-on). Spent worktrees to prune: b1-43, -roof, -rings, -int,
-main; b2-44 kept for follow-ups.


- **Done:** brief 43 live from main d837fd3b (b1's MOONLIGHT turn, area files f9e13da9); brief 44 live from main dd53a924
  through Rojo (b2, b6-club.md c3d093a1). Open: the user's look at the cones (FACE_AXIS in StadiumCones if edge-on); pass
  two (now 24 plan FAIL lines; b1's 10 Seoul context suites failing as on main). TestPlace2's checkout is at b2-44 0b853837.

- **Scope:** brief 43 (`docs/prompts/43-stadium-part-cleanup.md`, answers 1-6): the stadium's lossless part cleanup
  (about 3,600 of 117,314 plan-row parts), then its own DalbitSeoul rebuild. The user keeps every roof fastener and
  shingle and wants no streaming changes. Pass two isn't started (ask the user before starting it).
- **Rojo:** 34872 MOONLIGHT (main + auto-pull, scripts and logs in this session's scratchpad); 34873 TestPlace2 at main
  a6e61592 (moved from 0245cedc before its serve started). Both reconnected by the user.
- **Builders:** b1 (TestPlace2) holds every Seoul section's generator for brief 43: generator change and checks, trial
  build, release request, then one moonlight-writer turn. Brief 43 grew: the roof lowered (answers 7-12), three more
  LED rings and every ring three times as thick (13-15), all in the same rebuild.
- b2 (offline, club area from b6-club.md) holds brief 44 (`docs/prompts/44-stadium-beams.md`): the stadium's bolder
  lasers, 3D lamp cones to the floor with floor patches, haze, and the new rings' heads' show wiring (agreed with b1).
  Its Play run uses TestPlace2 in a window the director coordinates with b1.

## Live state (2026-11-04, end of the stadium session, closed up): read this first

The user: "Please cancel work and close up. Document to resume next session." Every builder and helper is stopped and
nothing is running. The director stopped every Rojo serve (34872 MOONLIGHT, 34874 TestPlace) and the main
auto-pull at close-up, so the next session starts them again.

- **Live and published:** main aebe847b in MOONLIGHT, with brief 42's first pass (ROADMAP 6g) and brief 41 item 20
  (ROADMAP 6f). Main has moved on since then with docs and the merged speed-ups only (Python and offline tooling,
  nothing the place reads): plan-perf, district-perf and anim-perf, all byte-identical (1a302f9e).
- **Area files, all current on main:** s1.md (2c8c0f71), s2.md and s3.md (391fde63), s4.md and s4-interiors.md
  (a6395141), s5.md (ddb3d034), b6-club.md (7f70666b). Each has its area's pass-two list.
- **The open check results**, saved from scratch: `docs/detail-notes/seoul/pass-two-open.md` (the plan's 30 FAIL lines
  and the failing suites).

**To resume (next director):**
1. Run /moonlight-director. Confirm MOONLIGHT through the MCP, ask the user which test places are open (TestPlace is
   the only one kept; TestPlace2-5 were closed), start Rojo for each plus the main auto-pull (docs/ops/rojo.md), and
   ask the reconnect question.
2. Ask the user whether to start pass two and in what order. Don't start it unasked. Pass two is the list in "after the
   first-pass publish" below, plus the area files. By owner area:
   - **roof** (s2/s3): the 29 roof and towers FAIL lines, no zero-size row plus its check, the four roof test files,
     the deferred nits (ribs in the crown gaps, deck over member tops, the ribs_layout split);
   - **towers** (s4): 7 seoul_towers_test FAILs, raft and lobby tests, slot/soffit/shoe lines;
   - **core** (s1): the gate's 13 new files at 0 by a downward --rebaseline, the fit_all test, the exit-band constants
     module, rerunning the two timed-out suites, deleting the DalbitDistrict_Pre5o backup;
   - **club** (b6-club): merge club-test-perf 4f0937be (rave.sh as five side-by-side suites, all 96 pass, about 846 s
     CPU against 1,676), then brief 41 answer 28's compiled-show cache (not started).
3. Also waiting on the user:
   - the part-merging investigation in the stadium ("quite laggy to load"), options to the user before building;
   - whether the code-quality gate's retokenizing (27 of its 34 s) may be fixed, since the gate script can't be changed
     without the user's yes;
   - pruning the spent worktrees: about 230 are registered, including the perf ones (plan-perf, district-perf,
     anim-perf, club-test-perf, plan-profile, slow-scout, b6-cache, b5-close) and scratch basewt entries that
     `git worktree prune` clears once the scratch is gone.
4. Start builders by area from the area files (docs/builders/README.md). The ids from this session are dead.
5. Process rules to keep, from this session: BUILDER.md delivery mode 6-8 (check once, spend fewer tokens, start what's
   ready); DIRECTOR.md "Start every step whose inputs are final"; deploy first and defer issues when the user says ship
   (brief 42 answers 146-149); perf timings in CPU time, not run alongside heavy jobs.

## Live state (2026-11-03, stadium session, after the first-pass publish): read this first

- **Brief 42 first pass is LIVE and PUBLISHED** (the user, "Published"): main aebe847b; DalbitSeoul 176,027 parts
  (roof 49,896, towers 64,563), Workspace 376,813 of ~500k, locks 0/0, 0 unanchored, 9 LiftLobbies; district swap
  107,453. Shipped with checks deferred (answers 146-149). The SeoulRowsRead fix builds a non-positive size at the engine's
  least size with one warning (only Roof row 49458, SeoulPlanRoof8).
- **Brief 41 item 20 + Haze/Blasts live on main 1cc0c6ce** (ROADMAP 6f).
- **Rojo:** only 34872 MOONLIGHT (main + auto-pull) and 34874 TestPlace (b85a6588) are served; TestPlace2-5 closed (the user, 2026-11-03: "Please close all testplace except for \"TestPlace\""), serves 34873/34875/34876/34877 stopped.
- **Pass two (the post-delivery list):**
  - b1 roof: the 29 FAIL lines in scratchpad/b1/ship/gen.log (skin laps and spine/skin self-overlaps, skin head joints
    and 25 uncovered samples, Needle-Gust mouth crown 182.36 vs 182.30, roof contact at the tower seats and primary
    hangers, SKY GATE's spine heel 4.59 in its recess, deck misfits); the generator writing no zero-size row plus a roof
    check that every row's sizes are above zero; deferred nits: ribs in the crown gaps (visible from below), the deck
    over member tops, the seoul_roof_ribs_layout.py split; HeadRest.Tilt; Beams values for b6.
  - b4 towers: SKY GATE and Needle slot/soffit lines, Gust's spine shoe seat, spine envelope .081 vs facade row 16600,
    one recess/seat cell overlap; roof_bands duplicating roof_keepouts; facade_recess at 963 lines; RIG_TRUSSES_PENDING.
  - b5: the Site's exit-band constants into a module free of district_plan; the gate and remaining suites' results
    (running after the swap).
  - b6: nothing open; rave.sh 96/0 on 65f7dd2b.
  - **b5's post-swap run on aebe847b:** rave.sh 96/0 and 262 suites 262/0 stand; of the remaining 130, 119 passed and
    11 failed. Gate: no existing count rose; 13 new files aren't in the baseline (SeoulRoof, SeoulPlanRoof, SeoulPlanRoof1-8,
    SeoulPlanTowers3, SeoulPlanBelow4, sky/client/DryZone) and need a downward --rebaseline at 0, which refuses any
    non-zero file (owners b1, b4, b2). Roof tests: deck overlaps 1702, 8 loose rib ends, plate 11704, 281 skin parts off S,
    25 uncovered samples, head joint 3.026. Towers: seoul_towers_test 7 FAILs, raft_test check_rafts with no slots,
    lobby_test "NEEDLE's slot doesn't meet its raft". Site: a test for fit_all. seoul_plan_check and
    seoul_production_plan timed out at 1800 s on the loaded pool (rerun). DalbitDistrict_Pre5o is kept until pass two.
  - **Investigate part merging in the stadium** (the user, 2026-11-03: "log a task to investigate part merging in
    stadium - it's quite laggy to load"). Owner: b1 (stadium, roof), with b4 for the towers. Find where adjacent pieces
    with the same material and colour could be built as fewer, larger parts, such as deck boards, shingles, slab
    strips and repeated rib pieces. Count the parts each would save and the detail it costs, then bring the options to
    the user before building anything (detail over low poly is the user's rule). Investigation only.
- **Speed-ups merged to main (1a302f9e), each with byte-identical output:** the Seoul plan generator (plan-perf:
  memoized roof envelopes, skin, lattice and deck; numpy and bearing prefilters; forked per-section checks), a full run
  1188 -> 225 s wall and 1186 -> 356 s CPU, pages and FAIL/WARN set identical (verified by a separate Sonnet run);
  district_plan's own checks 19.0 -> 6.4 CPU-s (district-perf); the animation builder about 72 s -> 8 CPU-s
  (anim-perf, 135 outputs identical). In flight: the club test script (rave.sh), profiling and coverage-keeping speed-ups on
  branch club-test-perf; proposals that trade coverage go to the user. The code-quality gate's retokenizing (34 s) is a
  note for the user only, because the gate script can't be changed.
- **Rules added this session:** BUILDER.md delivery mode 7 (spend fewer tokens: one regenerate per round, no per-fix
  checks, reports to files, one message per event, waits that end when the pid is gone) and 8 (start what's ready),
  DIRECTOR.md "Start every step whose inputs are final"; rave.sh never blocks the MOONLIGHT turn (answer 147).

## Live state (2026-11-03, stadium session, before compaction): read this first

- **Scope:** brief 42 (Seoul 2100 stadium, `docs/prompts/42-seoul-2100.md`, answers to 145) to ONE MOONLIGHT delivery
  with the roof (answer 141: no look rounds or capture approvals); brief 41 answer 27 (club item 20 + Haze/Blasts, no Play).
  Post-delivery bug logged below (duplicated underground door signs; a Sonnet fix joins only if green in time).
- **Rojo (all connected; auto-pull rewrites BuildVersion.txt):** 34872 MOONLIGHT main; 34874 TestPlace b85a6588 (unused
  now); 34873 TestPlace2 0245cedc (unused); 34875 TestPlace3 58ec4dce (unused); 34876 TestPlace4 da213637 (unused);
  34877 TestPlace5 d9a21768 (b5's trial place). Moves only by the four checks. Serves started from the session
  scratchpad (logs `rojo-<port>.log`, auto-pull `autopull.sh`): gone after this session.
- **Builders (message by id; peers know each other):**
  - b1 `af640a058bb8a04fc` (TestPlace): stadium shell + production + the ROOF (critical path). ~400k tokens. Running:
    roof integration + crease fix, oak deck, and four roof-vs-towers fixes (the face_band/rig_envelopes data cycle,
    SKY GATE's spine point SHOE_DEPTH out on beam 002 and clear of the recess soffit, edges on outline_at/edges_at, the
    envelopes vs GUST shoes and spine.023). Then roof + b1-dryroof 360d3dd8 + slab 3fa42952 to b5.
  - b2 `a08e3230a22fee3b0` (new, replaced at 400k): below the street (s5). Done (s5-int, s5-walk, s5-112 bffef6a1, all
    in the train). Running: one Sonnet implementer, seoul-s5-signs (duplicate door signs), sha to b5 if green in time.
  - b4 `ab3cbf600c30c0c31` (TestPlace4): towers, interiors and the towers' final fold (b3 retired at 427k, its file
    s4.md f6446483). Running: s4-towers fold (terracedoor, terrace aba6c9bd, s4-fold2 16713e9a, origin/seoul) one run
    then to b5; s4-recessfix (SKY GATE's recess soffit raised for the roof); the RAFT_HOSTS fix (12 rig vs raft FAILs).
  - b5 `aaab05d02d19c1e51` (new, replaced at 400k; TestPlace5): plan core, site, the `seoul` merge train, the trial,
    the delivery turn. `seoul` 4e6f2ce6; train seoul-train-below afb61c9e (Below, heads2, rig, b6 drop/render/crowd/
    switch-on, s5-walk, s5-112, walkcut, cutskip, b3-42). TestPlace5 shake-out build on d9a21768 clean (265,880 parts,
    locks 0/0). Running: seoul-s1-nehead (NE head + 195 plate-cut points). Turn prep in
    docs/detail-notes/seoul/s1-handover/ (expected diff, budget ~360-380k of 500k with the 48-50k roof, RUNBOOK).
  - b6 `afcd3b571b1853acc` (no place): club. Item 20 candidate b6-20i 93ede79c: one rave.sh run (running), then it
    fast-forwards main (live in MOONLIGHT via Rojo) and sends me the sha: tell the user to save, update ROADMAP 6f row
    (b6's wording: every ECLIPSE room family runs through the show core behind its own Kit switch, all on). Then it
    merges main into the train and resolves the club conflicts for b5.
- **Delivery sequence:** towers (b4) + roof/dryroof/slab (b1) + nehead (b5) + signs if in time + b6's main merge into
  the train → b5: regenerate, --check, full suite + gate, rave.sh alone, ONCE → I move TestPlace5 to the train sha →
  whole-project build + ONE combined functional playtest (lifts below, lobbies, sky seats, rain under the roof, stage
  gates, stadium show, b3-42 CROWD/teleport rows) → b5's release request → I release → b5's moonlight-writer turn →
  the user saves → close-out (area files, this file).
- **Rules set this session (in BUILDER.md / memory):** merge train owned by b5 (heavy runs item 7); long runs as
  run_in_background jobs, not under a 30-min Monitor; delivery mode (helpers only on critical path, one combined trial,
  reports five lines only when the director must act, area files at close-out, check once at the end, rave.sh only on
  the final train); no look rounds; 400k replacement only when real work remains (b3's leftover went to b4 instead).
  I can't kill other agents' processes (permission check); ask the owner to TaskStop.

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

- **Bug logged 2026-11-06, found during brief 46, not in its scope; owner `studio/sky`, not started:** rain probably
  isn't kept out from under the stadium roof. Found by a code read and an offline run on the real plan, not seen in
  Play. `DryZone.fromPlan` (`studio/sky/client/DryZone.luau`) rejects `SeoulShowPlan` with "polygon 1 isn't convex": 17
  of the 147 polygons have rounding dents of up to 0.0009 stud. Likely fix: a small tolerance in `fromPlan`. Check in
  Play that rain stops under the roof.

- **Bug logged 2026-11-04 (the user), brief 44's stadium overhead lamps (b2's area, b6-club):** "the stadium overhead
  light ... its way too strong and just washes out everything." The user's screenshot
  (`docs/bug-captures/2026-11-04-stadium-cones-washout.png`, local only) looks across the bowl from a pylon deck
  during the show: the ring heads' cones form a solid white wall from the rings down to the floor, the far side and
  the stage are lost in it (one avatar barely shows through), and the floor is white with overlapping patches. Not
  yet investigated. Candidates, all brief 44: the cone ribbons (Kit `Beams.ConeBeams` 6 per head across the 168
  heads, each at `ConeT` = `Kit.Detail.BEAM_T`, now running all the way to the floor at 35 degrees, so they stack);
  the floor patches (`PatchT`, `PatchHaloT`, `PatchHaloScale`); and the haze (StadiumHaze, the venue's Haze values)
  adding on top. The fix should bring back a readable bowl with distinct cones, keeping answers 2-5 (cones reach the
  floor, 35 degrees, ring of beams, patches). One look from the user decides it (no capture rounds).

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
