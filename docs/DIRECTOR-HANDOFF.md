# Director handoff

## Live, session dir4 (2026-11-16)

Serves running (`places.sh serve 34872 34874 34873 34875`, the user connected all four), auto-pull up. The user picked
all three test places and the work: "npc-clock (Recommended), sky-car (Recommended), Check for other deferred code
review or quality tasks". Builders started: **npc-clock** on TestPlace (34874, from docs/builders/npc-clock.md),
**sky-car** on TestPlace2 (34873, from docs/builders/sky-car.md; item 72 night capture first; MOONLIGHT release must be
asked again), **quality** on TestPlace3 (34875, new: read-only survey of deferred review and quality items into
docs/builders/quality.md; the user picks what to fix).
Since: item 72 accepted (brief 69 items 75-76); sky-car idle on TestPlace2 (item 73 caveats and cleanup unpicked).
quality's surveys landed (d73393ca7); the user's picks are brief 70 (99850f0b7): fixes F6-06, F3-05, F1-16, dead and
duplicate code, and all eight PlayKit tools synced into every place. quality is building both.
"Do all cleanups now" (brief 70 items 4-5, 2b9b4167b): sky-car does its item 73 caveats and cleanup, then typing debt
outside studio/npc; quality the rest of the survey plus F5-01 and the scrap spots (F1-17, "Build them"); npc-clock,
after its in-flight work, F4-06, the npc debt and npc-efficiency; new builder **rust** (no place) the brief 62
rewrites; a Sonnet helper removes merged worktrees and branches. Gate unchanged (the user's word).
Housekeeping done (worktrees 393 to 172, branches 1519 to 441); it removed the testplace4/5/8 checkouts, recreated
at main (rule in rojo.md, 4278e45b6). The **interviewer** peer session interviews the user on new requests and
messages briefs (DIRECTOR.md "Who does what"). Brief 71 (order-progress row) went to new builder **food** on
TestPlace4 (34876, served and connected). Rust scope: brief 70 item 7.
Briefs 72 (table meshes) and 73 (grill capacity; bug first) from the interviewer: 73 to food, 72 to new builder
**meshes** on TestPlace5 (34877, served and connected). Mesh exception in rules.md and DECISIONS Q2 (8e6f6b1fa).
Briefs 74 (eating depth) to food, 75 (sky car exit) to sky-car, 76+77 (laser patterns, stadium brightness) to new
builder **lasers** on TestPlace6 (34878, connected). npc-clock E released (brief 61 item 243): landing, then a MOONLIGHT
check Play, then ask the user to save. quality's integration Play on TestPlace3 at 1d15d3b93. meshes' open questions
1, 3, 8 are with the interviewer. Rules added: rojo.md test-place checkouts kept, stale Buildings rebuilt before Play;
rules.md proven-identical refactors land early (b2826532b); implementer logs per branch.
Later: quality replaced at 400k (new builder took over from quality.md at aea280eb8); brief 74 answers (feeding
cancelled, DECISIONS 32b88c591) and brief 76 answers (3ca896c89) relayed; host-desk bug (sky car arrivals stand
behind the desk) queued to npc-clock after E's check Play; rust's Production guard (option B) unblocks sky-car's C7.
Then: the interviewer wrote briefs 71-81 and their answer rounds and shut down at the user's request (no questions
pending); builder questions now come to the director. New builder **gust** (no place; briefs 79, 81). E landed at
51d7f9929; its MOONLIGHT check Play reruns after a symlink probe fix (rojo.md d2a8d076a); then the user saves; then
gust's tuning Play (released). TestPlace2 at sky-car's 361bbd95b (caveats, 75, 80); TestPlace4 at food's a9ff5c826
(71+73 Play passed bar Reduce Motion); TestPlace6 at lasers' 832daf710 (77+78, Seoul being built).

## Close-up, session dir3 (2026-11-14; the user: "Shutdown session now")

MOONLIGHT saved by the user after the sky car turn and the lamp fix. No builder survives; serves and auto-pull stopped
(`places.sh stop`). Checkouts at the stop: MOONLIGHT main, TestPlace e90ee2f7e, TestPlace2 24e6635c1, TestPlace3 afa67a72c.


Serves running (`places.sh serve 34872 34874 34873 34875`, the user connected all four). Builders started this session
from their area files: **npc-clock** on TestPlace (34874; critical path: move to main, symlink check, spike Play B, then
C), **sky-car** on TestPlace2 (34873; land edge+speed, then plate; the MOONLIGHT release has expired, so ask the user
again when its turn is ready), **b6** on TestPlace3 (34875; offline numerics Rust port; its regeneration lands after
npc-clock's A+C landing). The user picked all three areas and all three test places.
Since: b6 landed the numerics Rust check (58f565553) and was wound down on the user's word ("Wind b6 down"); 27 spent b6
worktrees removed on the user's yes (k-bbq-roblox-b6-20 kept: untracked docs/builders/b6-club.md). seat-fix (sonnet
helper) owns the user's sky car lobby armchair bug (landing branch seat-fix-armchairs). sky-car's plate landing waits for
npc-clock's A+C landing; then one MOONLIGHT turn (car template + Towers page) needs the user's release.
**Stopped at usage 98% (the user: "Please do not further expand scope").** npc-clock: A+C landed e90ee2f7e, fix1
eac8f6523; switch still off; next steps in docs/builders/npc-clock.md (FAIL 1 stadium DJ offset open, E WIP d06eab4c1).
sky-car: turn69-74 swapped into MOONLIGHT (template +48, 4 armchair Seats); Play PASS except item 72 lamps dark
fixed at 1e031c2dc on the user's word ("make the one line fix and just deliver without playtest"; synced into
MOONLIGHT, unplayed). Next: a night capture of the lit plate and lamps for item 72's acceptance. Next: docs/builders/sky-car.md (5d322a4c5).

## Close-up, session dir2 (2026-11-14; the user: "Begin shutting down. get all work documented then close the session")

**No builder survives the session.** sky-car, npc-clock and b6 are stopped; each closed at a safe point with no helper
or job running. A new director runs `/moonlight-director` "On taking the role", asks the user which work to pick up and
starts new builders from these area files. Rojo serves and the auto-pull are stopped (`places.sh stop`). Checkouts at the
stop: MOONLIGHT main, TestPlace 6c6aa18ad, TestPlace2 4966944ca. Nothing was written to MOONLIGHT this session and it
needs no save; main at the stop syncs only the switched-off npc-clock skeleton into it.

**The user's answers this session:** brief 69 item 71 (MOONLIGHT release for the sky car: "Release all three
(Recommended)"; "No end time (Recommended)"; the release was for this session, so ask again) and item 72 (plate and
lamps); ROADMAP numerics digest: "Full Rust rewrite of the check"; brief 61 item 242 carries dir2's calls on npc-clock's
plan. New rule: BUILDER.md, numerics-input edits ride the step that needs them, sharing one regeneration (d1f179f07).

**Areas (each area file holds the branches, what's left and the first action):**
- **sky-car** (`docs/builders/sky-car.md`, 5d364b137; design `docs/detail-notes/68/item64-design.md`): branches
  sky-car-edge 5f1d0fd3d (item 68 deck edge, Blockcast footprint; tests and gate pass) and sky-car-speed 0fb53385b
  (item 70, CruiseShare 1.5; tests and gate pass), unmerged, to land together; sky-car-plate has no code (items 64/72
  plus item 36's belly light). Then the rebuild turn and one MOONLIGHT Play (needs the user's release again). Open for
  the user: with all four pads past the Guard, should the car steer back to the deck; should anyone or anything under
  the hull hold the car off; how a fleet car looks dark (design note point 8, recommended: lit parts transparent, lights
  off).
- **npc-clock** (`docs/builders/npc-clock.md`, ebc29f194): brief 61 item 242. Step A landed (02862f395 baseline,
  a738d3e28; switch `Kit.Npc.ClientAnim = false`). First action: move TestPlace to main, check ReplicatedStorage.DalbitNpcs
  has the four new symlinked modules (NpcAnimNames, NpcAnimRecord, NpcAnimPlace, NpcGait; docs/ops/rojo.md symlink
  remedy), and check MOONLIGHT the same way; then the spike Play (B). WIP: npc-clock/slots f17d45bea (4 type errors),
  npc-clock/reroutes 132828cb4 (mostly done, untested). C(b), C(c), C(d) not started; C(d) has one technical choice in
  the area file.
- **b6** (`docs/builders/b6.md`, deff2265a): numerics check Rust port on b6-numcheck 19d0e8c2a, parity proven on the
  unmodified tree; the comment-blind digest, stamp subcommand and switch-over are left. Its regeneration lands after
  npc-clock's A+C landing.

## Earlier states

Every earlier live state, pause and close-up is in `DIRECTOR-HANDOFF-history.md` (newest first).
