# Director handoff

## Private Residence 1, 1 January 2027

### Apartment blackout curtains

**Pending — [Brief 93, item 117](prompts/93-residence-detail.md).** Extend blackout coverage to every exterior apartment window. From inside the room, verify the black sheer is closest to the room and the blackout curtain sits **behind it**, between the sheer and the glass. Check each opening against the sheer inventory, including narrow sidelights and both conservatory levels. Verify that the two layers operate independently.

### Apartment playback defaults

**Pending — Brief 93.** The owner requested “Set default ON for: Piano, listening room vinyl music”.
In a future session, set the piano and the listening room vinyl player to
start on. Keep both controls available so players can switch them off.
The owner requested documentation only for this session.

### Apartment mirrors

**Open — Brief 93, item 11.** The owner reported “Also, mirrors don’t actually reflect anything.”
The affected locations and cause are unconfirmed. An earlier check found
that an avatar replica moved, but that alone does not establish what the
player could see in the glass.

In the next Play session, stand in front of a vanity, dressing mirror and
the full-height mirror near the lift. Move sideways and check whether the
avatar and nearby surroundings appear and move correctly from the player’s
view. Record which mirrors are blank and any limits of the simulation.

### Manual door opening

**Open — Brief 93, items 96 and 106.** The owner reported “open manual door looks janky. It jump animates to full speed instead of having some sort of animation tween or ramp”

In the next Play session, use the Open prompt on a fully closed private
door. Watch the first movement. The door should accelerate smoothly from
rest to its normal travel speed. The cause has not been verified.

### Apartment door audio

**Open — Brief 93, item 65.** The owner clarified “I noticed door audio but its extremely quiet. I have to use max OS volume to hear it.”
Playback is confirmed by the owner. The cause of the low volume is unknown.

In the next Play session, keep OS volume at a normal listening level.
Check whether the motor and latch are clearly audible over room ambience
from a normal doorway approach. Compare the Effects mix, door gains,
distance attenuation and privacy filtering before adjusting levels.
Verify that closed partitions still muffle sounds from other rooms.

### Apartment attendant movement

The owner said “Also dont bother with robot collision with players, just let them move through and walk through.”
Keep the three attendants nonblocking and let them continue through players
without pausing or detouring. The published version still yields to players.
Apply this change in the next session. Preserve docking and obstacle clearance.

### Apartment installation and rack comparison

[Brief 93 items 64–108](prompts/93-residence-detail.md) landed at
`3910f2cb8` with 173 selected suites passing. The [attendant](reviews/93-apartment-robots.md)
correction `73b6248de` and the NARAE comparison landed through
`4a6f68826` with 87 suites passing. Both quality gates passed.
The owner confirmed saving and publishing, then closed Roblox.

The [sixteen exchanges](builders/b1.md) on Workspace.Dalbit.Residence
took the prior 84,720 rows to 88,200, checksum 249272857. The follow-up
for items 109–111 matched the gym glazing, centred the fireplace at
the front of the seating area and reinstated the two level cinema rows.
See the [movement review](reviews/93-apartment-movement.md).
Item 112 places all seven [charging stations](reviews/93-apartment-stations.md)
against permanent walls. Preserve every journal and recover in reverse
installation order. Do not repeat installed work.

The prior Edit verification reached 88,143 rows, checksum 364135349, 33
journals and 665 live references, all intact. The owner confirmed a save
at that point. The Suite 01 lounge then moved 3.40 m toward the curtain.
A 2.00 by 0.72 m rectangle remains clear on the carpet facing the window.
At close the writer confirmed Edit, 88,143 rows, checksum 858873125,
35 journals and 14,533 preserved references. The final delivery at
`fbacbcc66` passed 25 selected suites and the quality gate. The director
sent a new save notification.
The owner said “Defer playtest to later session”. Minor follow-ups are also deferred.


[Brief 91 item 43](prompts/91-data-centre.md) has
[comparison modules](reviews/91-rack-distance.md) only on main.
Automatic startup `d54df3344` remains separate. No live timing yet.
Use a fresh playtester with the three scratch chunks compare.luau,
warm.luau and cancel.luau in /private/tmp/narae91-probe.TWqXX9.
Measure fixed and moving cameras at 152 with the controller off, on
and off again. Discard mismatched views or streamed populations.
Check cleanup and console logs. No changes to HttpEnabled or HTTP code.

### Installed work before this pass
Items 60–61 start from the published floor revision below. The director
holds MOONLIGHT. The residence builder coordinates the third detail pass
and pickup removal. Keep fixed equipment controls, the wardrobe and all
lighting unchanged. The independent HUD change is [brief 88 item 15](prompts/88-hud.md).

[Brief 93](prompts/93-residence-detail.md) is installed in MOONLIGHT Edit.
The second pass at `559339382` matched 86,472 snapshot rows and checksum
35864597 before the separate receiving-room insert. Preserve every
recovery journal from `ServerStorage.Residence93_PreFitout_518244c78`
through `Residence93_PreMatchedFloors_a3e4f507c`. At `ada4fe330` the receiving insert
added 290 parts. Two successive reads returned 86,762 rows and checksum
352047745. At `3f35bfe7e` the final foliage, wardrobe lights and spa
surfaces measured 86,798 rows and checksum 468372688 with 86,183 anchored
parts, 371 seats and 615 lights. See the
[installation instructions](detail-notes/93/install.md) and [builder record](builders/b1.md).
Do not reapply the installation or move the residence as a whole.
The owner accepted the wardrobe appearance under item 57. Leave the lights
and casework as installed. The pool tint remains uneven from some angles.

Do not call the monument recovery module. The owner reported publication of items 58–59
after its Play run stopped. No published server was tested.
Use GPT-6.3 Astra Extra High for all Brief 93 implementation and review agents.

Item 63 requires owner confirmation of saving before this delivery’s Play. Item 56 authorized
autonomous MOONLIGHT Play for the earlier installation. Use a fresh player for each run. Keep the
[interaction review](reviews/93-runtime.md), [lift review](reviews/93-lifts.md)
and [interior review](reviews/93-interior.md) separate from live evidence.

Items 58–59 landed at `2594895b3`. The writer verified the two installed
floor models at 82,292 residence rows and checksum 544918339. Restore
the matched floors journal before Canopy. See the [floor record](builders/b1.md#matching-floors-and-client-work)
and [independent offline review](reviews/93-optimizations.md). The installed
planters, furniture and lighting are unchanged.

The [efficiency review](reviews/93-efficiency.md) separates counts and proposals.
See the [Play record](reviews/93-play.md) for observed results and remaining checks.

For future large capture sets, precompute camera frames and paths. Run
one serial MCP loop per group. Move immediately after each capture,
copy and check the previous file while lighting settles for two seconds,
then capture again. Restore the original camera on group exit or error.
Resume with the first missing view.

### Repeatable player checks

- Call the passenger lift at 151 and ride to 167. Watch the door seam
  and cabin transfer, then pan deliberately. Approach pocket doors
  straight on, diagonally and from a stop beside the jamb.
- Open, reverse and close a cabinet and drawer repeatedly. Try a blind,
  a shower leaf and the cinema screen. Look for jumps and drifting pulls.
- On a double bed try Sit, Sleep, Sit Up, a quick reversal, jump and
  re-entry. Repeat on the upper retreat divan. Check head, hips and feet
  from the side. Capture prompts in the desktop and 844 × 390 layouts.
  At the bench press check both sitting and lying with feet toward the
  open end. Walk from all four guest bedrooms to their washrooms.
- Check lighting presets and brightness, ordinary WC seating, mirrors
  and both single and paired showers from the side. Try the spa jets.
  Verify the low roofs with jumps.
- Reach the bar from the piano. Mix a drink and put it away. Check the
  karaoke TV and queue control from the end seats. Start the vinyl,
  walk through both listening groups to the rear glass, jump, then
  compare the entrance with both doors shut. Check deck cue and sync.
- Check idle quiet inside the residence. Verify thunder suppression
  there and in the data centre, with exterior sound restored on exit.
  Check the garden waterline and roof joins in daylight.

## NARAE follow-up, 29 December 2026

**Explicit owner approval required.** Keep NARAE's visual representation
local and outside served paths until explicitly approved for the relevant
use. See [the approval decision](DECISIONS.md#brief-91-gust-construction-28-december-2026).

See [brief 91 items 32–42](prompts/91-data-centre.md). The owner requires
test places to match MOONLIGHT lighting. See [place setup](ops/place.md#approval-and-saving).
Keep global Lighting unchanged. Preserve the dim spotlight design.
The dry Night Play at 19.25, quality 5 (rendering 10), camera (1383,109.5,-153)
toward (1372.3,108.2,-156.9) at 70 degrees showed nearly black cabinet faces
in MOONLIGHT and clear detail in TestPlace2. Ambient was 37/34/32 versus
70/70/70 and style Realistic versus Soft. Both had 206 enabled lights and
matching Lights, Decks and Partitions snapshots. Eleven of twelve new sill
centres lie outside the 128 spot cones. This does not prove wall occlusion.

The lighting operator matched 53 fields on TestPlace2 and TestPlace3 to
MOONLIGHT Edit including Realistic, sky, atmosphere and post effects. Both
have five Lighting children and no Terrain Clouds. Disabled DepthOfField
is retained in ServerStorage. The TestPlace3 builder added only DataCentre
and matched its eight snapshot rows, including 14 doors and 206 lights.
The test changes have no confirmed save.

TestPlace2 retained a brighter floor in Play after matching global lighting.
The lighting operator then matched 100 GUST lights on 52 carriers around
NARAE. The final matched Play showed the same dark rack faces, wall and
floor as MOONLIGHT. Individual light contributions were not isolated.
Other parts of the tower have ten fewer lights than MOONLIGHT. TestPlace3
lacks the corresponding tower assemblies. Use it for doors only.

Door controls landed at 6c99695a8. All 84 selected suites and the gate
passed. See [review](reviews/91-door-distance.md) for local clearance
during a delayed sprint restart. Remote observer appearance remains untested.
TestPlace3 Play showed the Operations threshold holding for 11 seconds,
a clear single-leaf sprint and a stair pause over eight seconds. The owner
ended testing and selected targeted rack and crossing light in MOONLIGHT.

Brief 91 construction is published. See [Building notes](builders/b1.md).
The owner confirmed “Saved” after the door and lighting work. No new
publication confirmed. The lighting graft at d2916b154 added 99 RackCable
and 11 PartitionSill beams. Both trial pages matched, all 569 moves passed,
the sky mask passed its deep check and both backups were removed. Snapshot
8826c854d records 137884 entries and Lights 476/553644562. The B04 night
view shows additional cable detail and floor light while the gaps stay dim.

The [human staff](builders/routines.md) at d7eef3635 have 18 visits per
role and remember seven recent visits. The twelve [robot inspectors](reviews/91-robot-sol.md)
at 73da41e08 have 18 jobs each.
Gestures repeat within a programme. Only roots and Humanoids replicate for
robots. Check visible shells nearby on the client. Staff are atmospheric.
The two changes passed 10 and 11 landing suites respectively.
At 1362afb66 the robot turns in 1.36 seconds each way with a 0.55-second
glance. The 12 programmes now run 261.49 to 273.50 seconds. Five landing
suites passed. Sol checked the live appearance before the motion change
and reviewed the revised turn and offline results.

The [three sand tables](reviews/91-tables.md) use fixed relief views of
Operations and the network, west cooling supply and east power B. The
command map includes the lobby and stair links at fef393a2b. No live
service reporting or AI interaction is installed.

Use a2dbc3848 for the next Building comparison. All 570 Building moves matched the trial. Rooms gained 168 entries
including 29 unions, reaching 3475/153933851. Building is 138052/46502868.
The installed centre Trace width is 2.035665 studs. The sky mask passed
its deep check at 5b2d9af1 with no stale rows. The installed world has
487,687 parts excluding Terrain.

MOONLIGHT Play confirmed 12 robot Humanoids and three humans, no staff
prompts, and noncolliding player and staff groups on server and client.
The technician changed stops. The robot reached into the cabinet view.
The badge was too dim to judge. All three raised maps were accessible
with small, legible legends from standing height at 1862 by 1080.
No game script errors. Both table backups were removed with snapshots
unchanged. The owner confirmed saving the tables and staff before the
faster robot turns. No new publication confirmed.
The second Play confirmed all three robots per hall. At B10 the head,
torso and hips turned together and the head finished first. The full
sequence took 3.27 seconds across the client observation. The technician
walked 9.33 studs and paused with elbows bent and head yaw between
−4 and 15 degrees. No game script errors. Continuous full-body clearance
and a return after streaming out remain unverified. Play stopped in Edit.
The owner was notified to save the faster turn.

Studio closed. All agents finished. Rojo, auto-pull and the dashboard
are stopped. Restart the assigned services and verify sync before editing.
Existing untracked NARAE study scripts, audit reports and skydive captures
were left alone. The older audit priorities below remain separate.


## Brief 91 delivery

MOONLIGHT Edit has [NARAE](prompts/91-data-centre.md) at 152.
The owner confirmed saving and publishing the four grounded zones and 12
crossings, including four at rack level. Use `ec2ed46f3` for the next Towers
comparison. Building was then at `86d074747`. The installed world had 487,408
built parts excluding Terrain. The graft and sky mask checks passed and
both backups were removed. See [Towers](builders/b2.md) and [Building](builders/b1.md).
The owner canceled Play before any crossing checks. The permanent walls
have no matched performance result. TestPlace2 received `c151489c4`.

### Before the zone walls

The [visual review](reviews/91-grade-10.md) found a partly obscured optical
tray legend at A06 and B06. Rack numbers remain readable. Wide Edit views
still cost 56–68 ms per frame in short camera samples. These measurements
do not establish player performance. Keep global lighting unchanged.
AI and drink interactions are outside phase one.

MOONLIGHT Play passed from 151 in car 3 to 152, through operations, down
the local lift to aisle B10 and back up the stair. Play stopped in Edit.
The first startup logged engine texture packing errors. The second run
showed no game script errors or obvious missing materials. See the
[night review](reviews/91-grade-main.md) for the dark rack faces at the
lower lift. The tester walked around console seats after automatic
navigation caught on them twice. No player frame timings were collected.
The owner confirmed publication after the writer removed all three
backups. The earlier build corresponds to runtime `07e6c8554`.
Commit `6b777b0bc` records the snapshot and reviews. The walkthrough
ran in Studio. No public-server test was performed.

## Priority one for the next session

The user put the [26 December engineering audit](reviews/astra-persistent-4437a1708-20261226T054101Z/summary.md)
ahead of the older open items below. [Brief 90](prompts/90-audit.md) is active.
Use the [finding register](reviews/astra-persistent-4437a1708-20261226T054101Z/remediation.tsv)
for decisions and evidence. A plan reference alone does not close a finding.
The accounts, operations and gameplay plans reference all 43 High findings
and all 362 bug and reliability rows. The follow-ups cover lower severities.
Read [independent validation](reviews/astra-persistent-4437a1708-20261226T054101Z/plan-validation.md)
before releasing a change. Keep settlement off. The one gate exception in
brief 90 was used for the formatter repair at 96f3c98b1.

The owner confirmed MOONLIGHT publication through runtime 201517c62. The fourth batch
landed at 9c074c017 with 89 suites and the gate passing. The DJ listener
follow-up landed at aa60d88fc with 12 suites and the gate passing. Queue
position searches remain unchanged. MOONLIGHT matched all mapped sizes.
Live server behavior has not been independently verified. Keep settlement and
goal migration disabled. No production data changes were authorized.
See [validation](reviews/astra-persistent-4437a1708-20261226T054101Z/validation-fourth.md),
[reviews and Play](reviews/astra-persistent-4437a1708-20261226T054101Z/code-review.md#fourth-batch-at-03de76171),
[grant replay](reviews/astra-persistent-4437a1708-20261226T054101Z/grant-replay.md) and
[comparisons](reviews/astra-persistent-4437a1708-20261226T054101Z/performance-ideas.md).
No live performance measurement.

The updated register covers 525 consolidated rows. High has 39 fixed and
four partial. Medium has 21 fixed and four partial. Low has three fixed.
Performance overlaps these counts with nine fixed, five partial and 85
untouched. Keep the impact ranking ahead of severity alone. Continue
the unresolved grant retry protocol, compatible rollback and DJ ballot
settlement work. Preserve known payments and the decision to honor
incomplete legacy progress once on legitimate completion. The refusal
guard only applies while evidence survives. Do not activate either driver.

The director coordinated b1 accounts, b2 motion and b3 dining. Rojo 7.8.1
and auto-pull started in command session 39055. TestPlace disconnected
and its server stopped. TestPlace2 and TestPlace3 disconnected. Automatic approval review
refused stopping their servers on 34873 and 34875. Verify live processes on resume.
TestPlace2 has sky-car infrastructure and a mask. TestPlace3 has neither,
lacks DalbitFoodMeshes and has six extra ScratchNeedle modules. Their road
plans differ from MOONLIGHT. The preceding approved order metadata is
unchanged. TestPlace has the Building only.

The user said “Set a standing rule to default to the newest ROJO version.”
See docs/ops/rojo.md. Verify all processes, versions and Studio locks on resume.
Start with the [verification record](reviews/astra-persistent-4437a1708-20261226T054101Z/verification.md)
and summary sections 6, 14 and 15. Recheck findings against current main since
the audit baseline was `4437a1708`. Track decisions and verification evidence
by original finding ID across the 525 consolidated findings. Distinguish
confirmed defects from cases that still need live evidence or profiling.

## Shut down (2026-11-27; the user: "shutdown session")

- Brief 86 items 1 to 7 all landed; nothing in flight, no branch unlanded. Builders sound, meshes and g4 stopped at
  safe points; area files on main (sound b3975e783, meshes 7e10d6ba7, mb4 10c4a3b15). Every Rojo serve and the main
  auto-pull stopped (`places.sh stop`). MOONLIGHT: saves were asked after items 1 and 4/5; confirm on resume.
- Next director: new builders from the area files (no builder survives its session); open items in the section below.

## Live: brief 86 bug fixes, items 1 to 7 done (2026-11-27)

- Serves up: 34872 MOONLIGHT (+ auto-pull), 34873 TestPlace2, 34874 TestPlace, 34875 TestPlace3 (at 8c9bbcb93);
  all connected. Builders sound (`sound.md`), meshes (`meshes.md`), g4 (`mb4.md`), all idle, nothing in flight.
- Items 1 to 5 as before (hall music, table meshes turned, music slider, cosmetics turned, 15 uploads); MOONLIGHT
  writes for 1 and 4/5 done, saves asked. Item 6 (take the decks on the first press, pending outline) 83c75d688;
  item 7 (one refusal-notice path, the DJ role ends on leaving its venue, one leave path, items 7.1 to 7.8)
  10c4a3b15; both runtime, no MOONLIGHT write.
- Open, not briefed: the DECKS header notice never captured; LEAVE THE DECKS FIRST not reached live; the LEAVE THE
  DECKS? confirm takes no keyboard/gamepad focus; TestPlace3 hangs Play after each run (the user won't press Play or
  click: BUILDER.md); TestPlace2's sound settings; ContentId console lines.

## Live: brief 85 round 2 LIVE in MOONLIGHT and saved (2026-11-25; the user: "saved")

- Landed on main 1b9bf87ee (squash of lasers-85-r2 at 33dffa2c9; flags on, item 26). Plays: reruns at 18d6d0977 PASS
  at both venues (ECLIPSE TestPlace, HANMADANG TestPlace2), 0 console errors.
- MOONLIGHT Part 2 by writer-85: ClubRig unit grafted (Pan 180, Tilt 135), rows 58559 / 306959542, locks PASS, counts
  equal, Building SwapStamp d8572f61-8e47-4809-9070-701b1356b91e, sky mask sums unchanged, backups removed. Saved by the user.
- Rojo: two Rojo plugins were loaded in MOONLIGHT and doubled every add (61 duplicates, removed); serve 34872 restarted
  on the user's word, reconnected through one plugin (rojo.md quirk added).
- Builder lasers stopped at 416k tokens; its state and open items: docs/builders/lasers.md. Test place serves stopped;
  the user was asked to close TestPlace and TestPlace2.

## Close-up: brief 85 fix session (2026-11-25; the user: "I want to start close-up now.")

The user: "Begin work on the fixes for lighting and lasers. Current scope is only to resolve those issues, and deploy
the new set of lighting and lasers to MOONLIGHT." Rojo serves and the main auto-pull are stopped (`places.sh stop`, ps clean). TestPlace2 is at 0eb986b00, TestPlace at
4c4fb0f97; neither moved. MOONLIGHT unchanged, no save due.
- Fable reviews done (9660ca26e): docs/reviews/85-review-{eclipse,hanmadang,verification}.md. They refute close-out
  leads 3 and 6 in part: the settings hook took, RUNWAY lasers and ECLIPSE's 0 pools were recipe faults, the LED strips
  were driven (CANOPY's 0.3 hold). Proven engine faults: one look per laser by plan order (CAROUSEL 12 of 32 beams),
  REDUCE MOTION's reduced forms never drawn (ECLIPSE gets no pattern), the ring-head cap under patterns.
- The user's rulings: items 26 (live with both flags on), 27 (patterns own all ring heads), 28 (ring lasers ride).
- Fix plan sent to lasers (one branch: flags-on offline harness red first, recipes calibrated on it, frame resolved
  once in the session step, looks by membership, a per-renderer contract; no fix for unproven causes). Then parallel
  Plays (ECLIPSE on TestPlace, HANMADANG on TestPlace2), then the MOONLIGHT turn (85-turn-expected.md beside the repo).
- **Paused at close-up:** lasers-85-r2 at 97c6f3b29 (pushed; no runtime code changed yet). Steps 1 and 2 are WIP: the
  ECLIPSE harness is RED on REDUCE MOTION, the reduced lasers, the black beat, the hit, drop flashes and head lag; the
  stadium harness world runs, with no suite yet. The recipes are built, with calibration open. Step 3 is not started.
  Pause record and first resume action: docs/builders/lasers.md on lasers-85-r2. Play brief draft:
  k-bbq-roblox-lasers/85-r2-play-brief.md.
- **Next director, first action:** restart builder lasers from that area file (on lasers-85-r2) to finish the harnesses,
  then step 3. Open item to settle: ECLIPSE landing is 16 lights by spec (12 heads + 4 pars); LandingRig lights heads
  only (build to the spec).
- To tell the user before landing: the regenerated head numerics change today's non-pattern head motion (verification
  finding 12); the Play covers one stretch of it.

## Close-out (2026-11-25, director session; brief 85's final Play FAILED)

The user's standing order, relayed by the lasers builder and confirmed by the user ("I have given a standing request
to lasers regarding close-out. Please follow it"): "If the playtest reports as FAIL, report back to main session to
request closeout. First action of next director is complete code review through Fable agents to identify faults.
"Step back from the issues and stop attempting patches on observed issues, and focus on the wider picture.""

- **Next director, first action:** a complete code review of brief 85 (branch `lasers-85` at 4ff37e394, against
  `docs/prompts/85-coordinated-firing.md` items 1 to 25 and the accepted spec `docs/detail-notes/85-coordinated-firing/`)
  through Fable agents, to find faults. No patching of observed Play failures first; look at the wider picture (the
  lasers builder's reading: the coord layer's live wiring (rig scripts, settings, streaming, sampling) is weakly covered
  offline).
- **The final Play** (TestPlace2 at 0eb986b00, playtest on Opus, 15 recipes): 9 PASS; FAIL eclipse/hanmadang
  kick_wave aims_still, eclipse riser_burst black_beat, eclipse_landing; NOT RUN eclipse_reduce_motion (the client's
  Setting_ReduceMotion stayed false: the settings hook didn't take, so hanmadang's REDUCE MOTION pass is unproven) and
  hanmadang_runway; the stadium LED strips are on the client but not driven. Every line is in `docs/builders/lasers.md`
  "Closeout (2026-11-25 ...)".
- **Nothing landed; MOONLIGHT unchanged** (no studio/ change on main since 2026-11-21; no write turn ran; no save due).
  `lasers-85` 4ff37e394 and `lasers-85-play` 0eb986b00 are pushed. The drafted ECLIPSE turn (`k-bbq-roblox-lasers/
  85-turn-expected.md`, `85-writer-brief.md`) must add ClubRig.client commits 9948cd1c2, a1f401216, f6d02d3a4.
- **Session rules in force:** every subagent at least Opus ("All subagents for this session at minimum are Opus 5.5");
  BUILDER.md "A pre-Play review" and "Play recipes follow the architecture" (both new).
- **Landed this session (docs and tooling only):** brief 85 and its spec; docs/ops/setup.md, onboarding.md and the
  `/moonlight-developer-install` and `/moonlight-onboarding` skills; the README's Developer setup; playtest rules (still
  the sky, the 4000-character cut); rojo.md's narrower size compare; accepted users in studio-mcp.md.
- TestPlace2 is at 0eb986b00, rebuilt, unsaved, in Edit. Rojo serves and the auto-pull are stopped at this close-out.
- **Possible leads for the Fable review** (the director's reading at close-out, unverified; the user asked them
  recorded as leads, not findings):
  1. *Intent produced, not applied.* Most live faults sit where the coord layer hands off to the existing renderers
     (REDUCE MOTION not reaching ECLIPSE's rig, strobes read from the wrong layer, heads in the session colour,
     moments taking the heads, LED strip rings present but undriven, landing lights with no pool, stadium RUNWAY lasers
     dark). No contract says, per renderer and venue, what the layer writes, what the renderer reads, and who wins
     against moments, staff cues, REDUCE MOTION and streaming. ECLIPSE is hit hardest: its ClubRig is a Building
     template, one more path.
  2. *Tests proved "nothing broke", not "it works".* Package suites ran on mocks; proofs and golden were SAME with the
     flags off. No offline run drives the real rig modules with the flags on and asserts the spec's observables per beat
     (black beat dark, 72 heads white), so each Play found only the next fault.
  3. *Recipes written against an imagined game.* Four recipe faults each cost a Play (fresh Playlists copy, backup rig by
     tag, server-written client setting, wrong clock); recipes were never first run against known-good behaviour, so a
     broken recipe looked like a broken engine. The settings hook not taking in the final Play suggests it persists.
  4. *The spec was checked against an idealised rig.* The designer's checker missed head speeds, tilt, headroom and the
     strip rings, giving about 15 mid-build rulings (brief 85 items 10 to 25).
  5. *Process amplified it:* Sonnet integration early, five parallel fix branches merged, a builder handover mid-build,
     and a patch per observed failure.
  6. *The open failures fit:* ECLIPSE's 12 lit in the black beat (12 heads, 12 lasers: one family ignoring it);
     12 landing lights with 0 pools; KICK WAVE beam ends moving (engine clearance clipping or smoothing the spec never
     modelled); REDUCE MOTION and RUNWAY not running (intent never applied).
  Suggested review order: the hand-off contract per renderer and venue; an offline flags-on harness over the real rig
  modules with recipes calibrated on known behaviour; one integration owner; the spec rechecked against the real
  manifests and Kit before more build work.

## Earlier states

Every earlier live state, pause and close-up is in `DIRECTOR-HANDOFF-history.md` (newest first).
- Uploads are automatic (2026-11-20, `docs/ops/rules.md`): the 9 brief 72 textures and 5 animations (WorkShake,
  WorkPoint, SkyStep, Float, FireworkCheers; ids in `USER_REQUIRED_ACTIONS.md` Done) uploaded by the director. Not
  wired yet: the work gestures (`WorkGearConfig` Anim) and the premium emote and dances. Cosmetic folders still with
  blank ids (agents' job now, check before uploading, some rows reuse earlier ids): cosmetics-new 14, -shop-tongs 25,
  one each in -premium, -shop-chopsticks, -shop-face, -shop-hand. Approved upload dirs: `uploads/pass2-images`,
  `k-bbq-roblox/studio/anim/out` (others go to the user).
- Brief 72 pass 2 live and saved in MOONLIGHT (2026-11-20, main 13ec58374, area file afeb34adb): templates 594/594/572; Play
  passed 5 of 5 (service tray by live state, its capture too dark). 18 bulk-import leftover Models removed from
  Workspace's root (the user's yes). Untraced: console `rbxassetid://203785492` type mismatch (predates the turn).
- Brief 84 done through item 10 (main c9e57f4ea, 2026-11-20): the Windows desktop runs a visible Claude in WSL2 Ubuntu,
  e.g. session `windows` this time (sessions can start on any machine: `docs/ops/two-machines.md`), set up by `docker/wsl-setup.sh` (ALL PASS there), Studio MCP direct via
  `cmd.exe /c mcp.bat`, TestPlace4 served on 34876 and connected; TestPlace5 open there, not served. The Mac keeps
  MOONLIGHT and TestPlace1-3 (`docs/ops/two-machines.md`). 
- Brief 83 item 5 landed by the desktop (windows/recipes, main 1dad04a8a): 7 food play recipes PASS in TestPlace4
  (food.finish NOT RUN, needs a Profile grant), with the live glass-noodle held-bite fix (FoodMeshModels.meshedIn);
  MOONLIGHT saved after it. wsl-setup profile fix d3a382bd2 applied on the desktop.
- Shut down 2026-11-20 (the user: "Shut down"): Mac serves and auto-pull stopped (`places.sh stop`, ps clean); the
  desktop asked to stop its 34876/34877 serves. No builder or job running. Still unlanded: rust-land-trim/rust-watch,
  rust-83-script d6371d109 (keys 7bb7fa6cb). Next candidates: wire the 5 uploaded animations, the cosmetic
  blank ids, brief 83 item 6, brief 72's parked items.
