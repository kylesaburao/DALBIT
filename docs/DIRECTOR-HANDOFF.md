# Director handoff

**Session b10 began 2026-11-14** (the user: "Treat this point as the new session threshold"; chosen: fresh builders,
start the deferred work, end the session-only grants). Session b9's MOONLIGHT release and its recommended-option rule
have lapsed: the director asks every design question and every MOONLIGHT release again. b9's builders (sky-car, mb2,
b6) are stopped; new ones start from their area files. The user, 2026-11-14 08:30: "Try to limit work to end before 9:30 AM", then "extend deadline to 10am". The b10 answers
were: MOONLIGHT "Release for the Play only" (sky-car's read-only Play over brief 69 items 68 and 69, nothing saved);
deferred work started: "b6: register_songs port" and "Dancers and NPC animation: design notes" (questions for the user,
not built). The plate and end lamps turn waits. The user saved MOONLIGHT after b10 began (it serves main 0256ff605: brief 69 items 59-69 and brief 61 through 238 as runtime code).

**Session b10 end state (2026-11-14, about 9:10; builder area files hold the detail):**
- **sky-car** (`docs/builders/sky-car.md`, f6a6550e2): brief 69 items 68 and 69 are on main. MOONLIGHT read-only Play: replacement,
  summon on the deck and indoors, chase camera and centre rail pass. **FAIL:** at the deck's outer and side Guard the car rests
  on the top rail (item 68), held for next session because main serves MOONLIGHT live. Not run: the prompts on screen,
  camera occlusion, the indoor failure toast, the phone set. Key cap padding read 6 px against item 66's 8 px; check at
  the next capture. Then the plate and end lamps turn (item 64).
- **mb2** (`docs/builders/mb2.md`, 6c16732fe): brief 61 items 234-241 are on main (item 241 at 6c6aa18ad) and played in
  TestPlace (Plays 2-4). Open: LOAD pressed again with the list open, and gamepad B (no simulated input). The light-lag question is closed with no cue offset (item 239). TestPlace has a leftover
  `DalbitClub.SeoulLookData` to clear.
- **b6** (`docs/builders/b6.md`): register_songs and track_analysis are Rust (`registersongs`, `trackanalysis`), and both
  Python scripts are deleted (accb21303). which_suites skips docs tools no suite reads (f78c3d576). Queued: the numerics
  digest should ignore comment-only edits (ROADMAP).
- **NPC listener-clock answers:** in `docs/detail-notes/npc-listener-clock/questions.md` "The user's answers" (brief 61
  item 242). The scope is every NPC in the game, with each player seeing beat-timed motion on their own client.

## Session dir2 (2026-11-14, live)

Serves up: MOONLIGHT 34872 (auto-pull on), TestPlace2 34873 (4966944ca), TestPlace 34874 (6c6aa18ad); the user
connected all three. Release (brief 69 item 71): "Release all three (Recommended)"; "No end time (Recommended)".
Builders (this session): **sky-car** (TestPlace2; items 68 edge, 70 speed, 64 plate and lamps turn, one MOONLIGHT Play),
**npc-clock** (TestPlace; brief 61 item 242; new area file `docs/builders/npc-clock.md`; sends a plan first),
**b6** (offline; numerics digest ignores comment-only edits). Model rule: builder.md f64387bdc.

## Handoff to dir2 (2026-11-14, about 9:20; the user: "Handoff director to dir2 and shut your own serves down")

Director b10 has stopped. Its Rojo serves and the auto-pull are stopped (`places.sh stop`). dir2 runs
`/moonlight-director` "On taking the role": it confirms MOONLIGHT, asks the user which test places are open, starts the
serves with `places.sh serve`, and starts new builders from the area files. No builder from b10 is running.

**The user's work for dir2** (the user: "I want it to start NPC animations, show data check tooling, sky car plate and
end lamps, sky car landing at the deck edge. I also want user drivable skycar to be 1.5x faster in normal and boost
speeds"):
1. **NPC animations on each client's clock:** brief 61 item 242 and the answers file. The area is new, owner to be
   named by dir2 (it spans studio/npc, studio/club and NpcBody). Brief it from the answers: client-played animation
   for every NPC body behind one switch, the old path kept until a Play passes.
2. **Show data check tooling (b6):** the 45 numerics dependency digest ignores comment-only edits (ROADMAP "Numerics
   digest ignores comment-only edits").
3. **Sky car plate and end lamps (sky-car):** brief 69 item 64, a MOONLIGHT build turn that needs the user's release.
4. **Sky car landing at the deck edge (sky-car):** brief 69 item 68's FAIL. The car rests on the Guard top rail at
   the outer and side edges (`docs/builders/sky-car.md`), and the fix is checked in one MOONLIGHT Play, which needs
   the user's release.
5. **Player sky car 1.5x faster (sky-car):** brief 69 item 70, cruise and boost each 1.5 times. It goes into the same
   Play as item 4.
**Model choice** (the user, 2026-11-14: "The simpler implementation tasks can go to Sonnet", then "Prefer sonnet where
possible"): builder.md "How you work" makes Sonnet the default for implementers and helpers, with Opus only where the
work needs it.

## Pause (2026-11-13 to 14, full stop; the user: "begin coordinating close out after I save the car feature")

**No builder survives its session** (the user: "are you assuming that your builders will come back in the next
session? That's not how claude works"). Every builder named below is history. A new director runs DIRECTOR.md
"Taking the role", asks the user which work to pick up, and starts new builders from the area files (PAUSE.md
"Resume"). Rojo serves and the auto-pull are stopped (`places.sh serve` restarts them; the user reconnects).

**MOONLIGHT, live and saved:** brief 66's turns, the rain mask, the plant turn, the tower-foot ground (brief 64 item 37,
turn64-37_Site) and the sky car (brief 68, turn68_Towers + DalbitSkyCarTemplate; rebuilt 2026-11-14 from main 29f967d5d with item 93's stools and item 97's precise hull, saved). ServerStorage holds DalbitBuild,
DalbitContext, DalbitAnims, DalbitSkyCarTemplate, DalbitDistrict_Pre5o (the user's optional removal) and
__Rojo_SessionLock; no backups. Checkouts at the stop: MOONLIGHT main, TestPlace2 bba709526, TestPlace bbc274f05,
TestPlace3 afa67a72c (its ECLIPSE rig lacks PitSize: RigCache:133 at Play start; rebuild before its next Play). TestPlace2 holds an
unsaved rebuilt DalbitSkyCarTemplate. Leftovers: 33 older worktrees from earlier builders (g2, g4, b5) under dir1's
session scratchpad (on refs, outside the main checkout; remove next session after a look), and b6's k-bbq-roblox-b6-*
package worktrees (its record lists the removable ones). sky-car's record: d6b6907ae.

**dir-1's areas (area files hold each pause record and first action):**
- **MOON and HUD** (`docs/builders/mb2.md`, dc313babb): brief 61 item 197 (six board gaps, accepted for now), then
  the boxOf key-width and FIRST NIGHT pill nits; item 198 landed, not yet played.
- **Rust facades and tooling** (`docs/builders/b6-rust-facades.md`, 413781a43): first the slow-test package (WIP
  609be9aaf: one test program with the towers built once, an optimized test profile, measure.sh; the user: "Next
  session"), then which_suites' Kit line map ("Kit line 2026 is past Kit's last statement"), then the suites' own
  proven-tree skip (the car's suite ran twice on one tree: 641 then 642).
- **NPC walks** (`docs/builders/gust-sky.md`, f79baad15): closed or watch-only; Haewon's Stuck on G for the streets owner.
- **Sky Garden** (`docs/builders/skygate-sky.md`, af6e69c6e): brief 68 item 81's lounger spots (a design question),
  `skygate-sky-mask-cancel` 0ba8f5259 not landed, brief 67's next pass.

**dir1's areas (its lines):**
**Brief 68, the sky car (dir1; builder sky-car, historical).** Items 1-90 in docs/prompts/68-sky-car.md. The turn (Towers graft with BAYS On plus the car template in ServerStorage) is LIVE AND SAVED (turn68_Towers at main 2033e11c8: 19 units exactly as expected, Towers 94,378 to 95,554; DalbitSkyCarTemplate in ServerStorage, 36 unions and 116 parts; sky mask sums 1fbeac90a; the one-minute error check clean); the squash is sky-car-68-final 8530004e4, proved by check.sh on c19dd7eac (191/191). Area file docs/builders/sky-car.md (pause record sky-car-68-record 303eaf79a). Resume: the next-session Play list in brief 68 (items 85 and 90): both bays built with a car on each Home pad; BOARDING with RIDE TO + E and RIDE NOW's cap at desktop and phone; one flight landing LANDED with prompts back; the gate walk; then brief 68's 7 follow-ups (boxOf for the key width, the jump/RUN gate while seat-locked, the onError nit, SkyCarBuild.missing, REDUCE MOTION, the uncaptured HUD states, the bays' own Play).
**New bug, before the follow-ups** (the user, 2026-11-13): the car's parts come apart in flight on mobile and desktop.
The likely cause is that the server and each client both pivot the anchored car. The client's relative
`Model:PivotTo` keeps the stale per-part poses that replication delivers, and only the rig parts are re-placed
absolutely. The diagnosis, the confirming Play and the fix directions are in `docs/ROADMAP.md` "Queued". It is not yet
reproduced.
**New feature request** (the user, 2026-11-13): player-controllable sky cars, separate from the fleet. The user will
elaborate next session, so the next director asks the user for it before writing a brief (ROADMAP "Queued").
**Brief 64 item 37** (dir1's hm-ground diagnosis, dir-1's Site turn): LIVE and saved. Next-session Play: two tower feet. Follow-ups: NEEDLE's 0.5 strip at x 1977, Gust's kerb-line slivers, clusters #3 (the dock ramp mouth) and #18 (mid-stadium). New rule: a Towers turn that changes footprints carries the Site.
**Brief 65 items 7-8** (HANMADANG lighter): LIVE as runtime Kit values (79c10fd7a, then 0186d5f1d pushed with the user's permission, no gate).
**Brief 61 DJ fixes** (dir1; dj-stadium, historical): on main. Deck JOIN/TAKE prompt afa67a72c; item 198's OPEN DECKS 859f7afbb; DECKS turntable icon 5be04dc6c. Next-session Play: JOIN and TAKE from the platform, OPEN DECKS, the icon on the rail, whether a TAKE button draws when called up (clue: a "not queued" LEAVE; the WORK chip's JOIN DJ LINE always joins the hall's line), ConsoleDeck's reach from the stage edge.
**Follow-ups for tooling:** which_suites misplaces a Kit edit ("Kit line 2026 is past Kit's last statement"); TestPlace3's ECLIPSE rig lacks PitSize (RigCache:133).
**Rules added today (dir1):** the director judges waste unasked; final checks overlap (Heavy runs 3c); a switch flip's scoped rerun, one full check.sh feeding --prove; advance release; a word change gets no Play of its own; session-progress run blocks; zsh `${v}:path`.

**Items 64 and 66 (brief 68)**, the touch prompts' 44 px target and 12 px text, landed at 1a3d0a0e0; their touch
captures are on the next-session Play list.

**Next-session Play list (one Play, the user picks when):** brief 68 items 85 and 90 (car on each pad, BOARDING and
RIDE NOW caps desktop and phone, one flight, the gate walk, the updraft on the decks; in that flight, log a body
part's offset from Root under replication lag, per ROADMAP's sky car bug), two tower feet (item 37), the DJ
items (JOIN/TAKE at HANMADANG, OPEN DECKS, the turntable icon, TAKE button, ConsoleDeck reach).

**Rules written today (all in the docs):** a patch stays a patch; Delivery mode 6-7; a builder lives only in its
session; no stray jobs; a resumed agent checks main first; a proven tools/rs tree skips check.sh (`land.sh --prove`);
the director judges waste unasked; a fresh tree replaces the cached KitPalette (build.md); PAUSE resumes with new
builders.

## Earlier states

Every earlier live state, pause and close-up is in `DIRECTOR-HANDOFF-history.md` (newest first).
