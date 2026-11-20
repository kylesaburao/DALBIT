# npc-clock: NPC animation on each client's clock (brief 61 item 242)

Live state only. Builder npc-clock, started by director dir2 (2026-11-14), resumed by dir3 the same day.
Test place: TestPlace (placeId 135283198056591, port 34874), served checkout `../k-bbq-roblox-testplace` at fb4c7b7cb
(moved by npc-clock with `places.sh move`, size compare clean; the leftover `DalbitClub.SeoulLookData` is deleted).
The player spawn there has no floor under it: Play briefs teleport the player onto the building.

## Live state (dir6, 2026-11-19)
- Landed: skycar-desk 9541169b1 (greet spot in front of the bay stand; positions PASS in sky-car's TestPlace2 Play; the
  host greet is one item of the next MOONLIGHT Play). batch1 (this landing): F4-06 lent star returns after
  Kit.Celeb.LentLimit; NPC bites/sips call FoodBus.npcBite (food's side lands later on food-72-npcbite, its 72 Play has
  the live check); F4-05 ArriveRules lift/walk limits (Kit.Npc.ArriveCars 3 and ArriveBuildWait 15 s, director: keep,
  internal limits); F4-07 Kitchen.canSplit; B3 staff walkers on one shared tick (LifeWalkerTick); npc debt part 1.
  Numerics regenerated in the batch. batch1 Play (TestPlace, playtest sonnet): bites with nil npcBite, staff and arrivals
  PASS; F4-06/F4-07 wiring not reachable from execute_luau (landed on offline tests; watch if it happens). Use quality's
  PlayKit server tools (q70-pk) for running server state in later Plays.
- Dropped from batch1: B2 (`npc-clock/b2` e4c844260, PlanMemo): it also serves ECLIPSE crowd walks (beyond the house
  scope) and a club rebuild doesn't clear it. Redo: scope the memo to house walks. The B2 redo landed in batch2.
- Floor-150 dancer stuck: not reproduced on main (dir6, 2026-11-19). The 2026-11-06 log's 44 floor-150 Stuck lines are
  spread over the club floor (no single waypoint); most are DanceStint.walkBack spot walks (reach 1.5) giving up 1.6-6
  studs short. Its "0 bodies within 4" is always 0 for the club (ECLIPSE's cfg has no CrowdFolders), so the log can't
  show crowding. Evidence Play (playtest sonnet, TestPlace 20ae7a8ea, 5 min, 18-29 dancers): 0 floor-150 Stuck lines,
  no stalled dancer. Closed; reopen with a live read (root Anchored, MoveDirection, parts within 3 studs) if it recurs.
- batch2 landed 7b43d1cb9 (dir5, 2026-11-17; record in "batch2" below): f4-89, f4-1012, npcdebt2, skycar-join and the
  B2 redo. Their branches and worktrees are spent. test-budget landed at b61979a71 (dir6 checked it on main).
  ledge-open is on main; no-flip is folded in by food (GrillAnim.flip gone, FoodBus.GrillSeam on main).
- B3 follow-ups (lift guests, sky car guests, club and streets threads) and A1 are parked by the director.
- Worktrees live beside the repo: k-bbq-roblox-npc-<name>.

## Pause record (2026-11-18 00:20, form: closeout; dir5, the user ordered closeout)
- Landed this session: skycar-desk 9541169b1, batch1 bb0fbeb07, batch2 7b43d1cb9 (records below).
- Handed to food, not landed by me: `npc-clock/ledge-open` 079814a8e (FoodTablets.clearOpen takes Tables.setDownKeys()
  via TableWatch.clearKeys; food lands it with npcbite); `npc-clock/no-flip` 95cc6f10e (brief 74 items 34-35, npc side:
  FoodBus GrillSeam without turn, GrillAnim.flip gone, place ChopsticksPick, StaffAct.GrillFor PlateClear; food folds it
  in; c5d60929e on top is a comment edit food does not use).
- In flight: `npc-clock/test-budget` b39a9e055 (worktree k-bbq-roblox-npc-budget), the test budget (DECISIONS: suites over
  5 s cut). Measured alone, CPU s before -> after: servespot 7.2 -> 0.02 (pure reach rules kept, mock Building and
  servespot_harness.luau deleted); towerrun.py about 5.3 -> 2.1 (runs towerrun.luau only; the parkrun case and
  parkrun.luau deleted, parkgeometry and parkcab remain; README park row updated); floorspots 2.35, streetguests 0.61,
  runtime.py 3.73 already within budget (floorspots restored to main's). Gate --check-new ALL PASS. land.sh was stopped
  before any push at closeout.
- Resume: (1) in k-bbq-roblox-npc-budget, `git fetch && git rebase origin/main`, then `tools/land.sh
  npc-clock/test-budget` as a background job with a log (check with the director first if a Play is running);
  (2) send the director the landed sha and the times above; (3) confirm food landed ledge-open and no-flip, then remove
  those worktrees (k-bbq-roblox-npc-ledge, -noflip) with plain `git worktree remove`.
- Next pass (director's list): B3 follow-ups (lift guests, sky car guests, club and streets threads); A1 parked. MOONLIGHT check items in
  batch2's record.
- Transient changes in places: none (TestPlace Building rebuilds identical to their old ones; nothing saved).

## batch2 (dir5, 2026-11-17)
- Landing: F4-08 (leader ignores its own members), F4-09 (BuildRetry, Kit.Npc.BuildRetry), F4-10/11/12 (PoseHold,
  BoardSpots, Machine.abandon), npc debt part 2 (LifeWarm, LifeDeps casts), B2 redo (PlanMemo opt-in, house walks only),
  SkyCarBodies.join per house body (SkyCarJoin). Numerics check current (BuildRetry not a scene input). TestPlace Play
  (playtest sonnet): start clean, all 73 house models in Characters, leader pace about 7.2, planHits 7, noPath 0.
- Next MOONLIGHT check Play items: the sky car bay host greets a car party (no NoPath from the greet spot); house walks out
  to the street: none stuck near plan (1600,-5) on floor G (TestPlace has no ground district).
- Watch list: Gun+Kenji oscillating within 3 studs at (1586,14,-208) at speed 2-4 in the batch2 Play (unexplained).
- Next pass: B3 follow-ups; A1 parked (floor-150 dancer stuck closed, not reproduced; see Live state).

## Pause record (2026-11-17, form: pause; dir4, the user: "Begin closing up this session")
- Phase / step: brief 61 item 242 (E) done and landed (51d7f9929), checked on MOONLIGHT and accepted (dir4 (a)). Three
  branches in flight, each pushed, none landed, none played:
  - `npc-clock/skycar-desk` 3464c6a55 (on 51d7f9929): the sky car host-desk bug (the user: guests stand BEHIND the
    check-in table). Cause from code: `LifeSkyCar.greetWalk` put the greet spot at post + GreetGap 5 = AisleGap 3 +
    stand depth 2, on the stand's front face. Fix: pure `SkyCarPartyRules.greetSpot` measures from the stand's front
    face (derived from `HostDesks.point`) plus AgentRadius + SpotReach; no new Kit key. skycarlife 12/12, lsp, selene,
    stylua clean; `--check-new` NOT run (killed queued at the pause).
  - `npc-clock/f4-06` aaa141529 (1 behind main): `Kit.Celeb.LentLimit = 600` (brief 70 item 5), `Visit.lend` records
    `at = os.clock()`, `Visit.reclaim` returns a body lent past the limit through `Visit.back`, called from
    LifePartyStep in Stay; pure `HouseRules.lentOver`; life 56/0. Gate NOT run; the reclaim wiring has no test.
  - `npc-clock/npc-bites` ff4474dbd: brief 72 item 17. New pure `LifeBites.pick`; LifeWalkers `guestIdle` calls
    `FoodBus.npcBite(model, SeatPart, "bite"|"sip")` once per eat/drink act (false on eat ends as "no food" does);
    `N.Anim.Drink`; the FoodBus field is typed with `any` params (tighten to Model/Seat before landing). lifebites 7/0
    by luau directly; run_suites and the gate NOT run. Food fills `FoodBus.npcBite` on its side (agreed with builder
    food: `npcBite(character: Model, seat: Seat, kind) -> boolean`; food chooses the dish); send meshes the sha when
    it lands (their item 16 Play covers an NPC table).
- HEAD: main f32407eed at writing; the three branches above pushed; no uncommitted work in any worktree.
- Place: MOONLIGHT at main 51d7f9929+ (E checked; the user saved it, brief 61 item 244). TestPlace served at 3464c6a55
  (skycar-desk), probe remedy applied by the director; the desk Play never started (Studio in Edit).
- Transient changes left in the place: none (every switch and runner paste reverted and hash-checked; no saves).
- Done this phase: E's tests and rebase; fix3 (stream-in re-place, `NpcAnimSlotRun.checkPlace`); README passages; E
  landed with one regeneration and stamp; FAIL 1 not reproduced (closed); MOONLIGHT check accepted.
- Half done: the three branches above (each needs: rebase, `--check-new`, then one TestPlace Play where named).
- Waiting on: builder food's `FoodBus.npcBite` landing (for item 17's live check); sky-car's message that
  sky-car-70-caveats landed (for `SkyCarBodies.join`).
- Resume: (1) skycar-desk: rebase, `--check-new`, ask for a TestPlace move, one Play watching natural sky car arrivals
  (every guest on the guest side, about bay z 174, front face z 170), land; (2) f4-06: rebase, add a reclaim wiring
  test, gate, land (Kit.Celeb merges with the script; no Play unless cheap); (3) npc-bites: tighten the FoodBus type,
  suites and gate, land once food's side is in, then tell meshes; then the rest of the queue below.

## The area
One client-played animation system for every NPC body (club dancers and DJs, the stadium's crowd and DJs, restaurant
guests and staff, celebrity parties, street walkers, keepers and performers), behind one switch, all at once. The spec is
the user's eight answers in `docs/detail-notes/npc-listener-clock/questions.md` "The user's answers"; the rest of that
file is background. Records of the earlier owners: `b1.md` (NPCs and animation), `b4.md` and `b6-club.md` (ECLIPSE).

Files owned for this item: `studio/npc` and `studio/club`. The director (dir2, R4) also routed these outside edits to this
item, each a reroute at the call site with no other behaviour change: the additive Kit keys (`studio/build/Kit.luau`;
they merge with the scripts), `DalbitFood` Toast and its Eat callers, `studio/player/TipsyTracker.server.luau`'s NPC
branch, `DalbitWork/FrontJobs.luau` `nod`, and the `studio/streets` animate calls.

## Findings that shape the contract (surveys 2026-11-14, read-only)
- **Two clocks today.** On the server `DanceTempo`'s clock is `ListenerClock.now` (`studio/club/client/DanceTempo.luau:246`),
  so every crowd controller's `music()` runs at server time minus 0.2 s, while `ClubLifeMusic.playingOf`, the cue clock,
  the drop signal, the DJ loops and B2B run on raw server time; the stadium Jump mixes the two. The contract: the server
  decides on raw server time and publishes server-time stamps or song seconds (never `os.clock`); each client compares
  against its own `ListenerClock` (the DJ's buffer is 0, a listener's 0.2 s).
- **The lag seed** (`npc.name`, from `look.name`, plus `#index` at the stadium) never reaches the model, so it is
  published per body (Seed slot).
- **Sticks:** no catch, pickup or prompt exists; the server reads floor sticks only for `MaxOnFloor` (shared with players'
  sticks), and `StickColor.client` tints them.
- **Server logic reads track state** (`LifeBodies` watch/busy/stopStrays, `LifePoses`, `LifeWalkers` 281 `guestIdle`), so
  the server keeps its own slot model.
- **Base gait** runs on the client from replicated root velocity, `Humanoid.Sit`, `HipHeight` and the tipsy attribute.
  Anchored DJ walks (ECLIPSE `djWalk`, the B2B stand-aside, the stadium swaps' Heartbeat `PivotTo`) have zero velocity
  and need a published Path record.
- **Club bodies lack `NpcNames.Tag.Npc`**, and five food and bar scripts (Setting, EatWorld, SeatServe, Bars, HandScene)
  read that tag as house or street bodies, so the runner uses its own tag `NpcAnimNames.Tag.Body`.
- **Counts:** ECLIPSE 40 dancers plus 3 DJs at Full, the stadium 120 plus 7; move changes about 2.9 and 8.6 a second.
  The house has up to 47 guests and about 27 staff; 32 street walkers.

## Decisions so far
- Director's answers (dir2, 2026-11-14): R1 the pair's turn stays on server time (answer 2's "not tied to the beat") and
  the pair's move is stamped to start once the turn ends; R2 NPC models get `ModelStreamingMode = Atomic`; R3 (dir3) the phone
  cost is not measured: no runner timing hook and no frame time (BUILDER.md "No FPS, frame-time or MicroProfiler
  checks"); the real device is the user's own check; R4 the outside edits above are this item's.
- An NPC's thrown stick is client-only (accepted under answer 3, "left to the build"): released on each client's own
  throw track at its Release marker; players' sticks stay shared.
- **The skeleton (on main, landed 02862f395, gate ALL PASS, 9 new files at 0):** `studio/npc/NpcAnimNames.luau`,
  `NpcAnimRecord.luau`, `NpcAnimPlace.luau`, `NpcGait.luau` (a standalone copy of `NpcBody.gait`, parity-tested; NpcBody
  doesn't use it yet), `studio/npc/client/NpcAnimSwitch.luau`, `Kit.Npc.ClientAnim = false`, tests
  `studio/npc/tests/npcanim.luau` and `npcgait.luau`.
  - Slots (`NpcAnimNames.Slot`), each a string attribute on the NPC model (`SlotAttr`): Act (whole-body action), Over
    (upper-body overlay or seated pose), Shot (one-shot), Walk (walk loop override), Path (anchored walk), Seed (lag seed).
  - Record, packed with `,`: `Version, id, clock, start, rate, looped, name, lag, beats, weight, priority, fade, seq`,
    e.g. `1,102599872092043,music,312.5,1.25,1,Shuffle,0.12,8,,Action,0.2,3`. Clocks: `music` (song seconds on the
    listener's clock) and `server` (`GetServerTimeNow()`). Path: `Version, clock, start, duration, from x,y,z,yaw, to
    x,y,z,yaw`. Numbers use `tostring`, so a stamp near 1.8e9 round-trips exactly.
  - The switch: `Kit.Npc.ClientAnim`, mirrored by the server onto `ReplicatedStorage.DalbitNpcs`'s attribute
    `NpcAnimNames.Attr.ClientAnim` (`NpcAnimSwitch.publish` / `enabled`). Off is today's path exactly.
- **The symlink rule:** shared modules live as real files in `studio/npc/X.luau`, with `studio/npc/client/X.luau ->
  ../X.luau` (the DalbitShared direction; the offline luau CLI can't require through a symlinked file). Offline-tested
  code requires the real `studio/npc` file. The four skeleton symlinks landed on main while TestPlace's serve runs:
  docs/ops/rojo.md "A new symlink doesn't sync under a running serve" applies, so after the TestPlace move check that
  ReplicatedStorage.DalbitNpcs has NpcAnimNames, NpcAnimRecord, NpcAnimPlace and NpcGait, and use the probe-file remedy
  there if not. No new symlinks after these.
- **Numerics batching** (dir2): `NpcBody.luau` is a saved-numerics input (`numerics_manifest.json`), so every NpcBody
  edit waits for one batch: one `generate_numerics --plain` regeneration for the A+C landing and one at E. b6 (numerics
  owner) knows the order and is told before that landing.

- **dir3 calls (2026-11-14):** R3 drops all cost measuring (no timing hook, no cost line). b6's Rust numerics check lands
  BEFORE A+C; the A+C landing rebases onto it and runs Python `generate_numerics --plain`, `--verify-reads`, then
  `tools/rs/bin/numerics stamp`, commits the stamped manifest and Index.luau, then `tools/rs/bin/numerics check --plain`
  (Python `--check`/`--from-saved`/`--verify-reads` fail on a stamped manifest). P7 (no restart for renames) settled.
- **npc-clock's calls (2026-11-14):** the client drives anchored bodies from a stamped Path record and the server writes
  only the start and end poses (spike B); clients place `server`-clock and Path records on `ListenerClock.now()`; a
  seventh slot Pose (celebrity Visit.pose, beside the gait and Over; the gait is suppressed only by a live Act record);
  `NpcAnimNames.Attr.Venue`; NpcAnimRecord v2 carries the track (the `Kit.Sound.Assets` key) and a client holds a music
  record until its clock reaches that track; `Kit.ClubLife.PairTurn` (additive); throw option (iii): new
  `studio/club/client/ClubThrowFlight.luau` holds the flight and floor values moved out of ClubThrowConfig/Rules (no
  renames), NPC sticks are a client pool capped at MaxOnFloor apart from players'; `VenueHeard` (C(c)'s, DanceBounce on
  it); no Walk slot for path walks; the umbrella walk is on Over (LifeParties.handOver clears the overlay first).

## The plan and where each step stands
- **A, the skeleton:** landed 02862f395.
- **B, the spike Play: done** (playtest, sonnet, TestPlace): a client-played dance on a server body tracks the clock
  within 1.03 ms and the server sees 0 tracks; client-only path drive is smooth, an end-point server write arrives
  0.067 studs off with no pop, a per-frame server PivotTo overwrote the client 96 of 96 frames.
- **C(a), slots and the house NPCs: done**, `npc-clock/slots` 46a560949 (cea38288e Pose, 44ced6119, 8431a9d3a,
  46a560949 the server reads Kit.Npc.ClientAnim once, the attribute is the clients' mirror). Gate ALL PASS. LifeBodies'
  pose handling leaned on AnimationPlayed's deferral, kept with `task.defer`. `NpcAnimSlots.useSwitch` for tests.
- **C(b), the client runner: done**, `npc-clock/runner` 9593efa5c (merged slots cea38288e and club 03fc387e1):
  NpcAnimPlayer plus NpcAnimBody, NpcAnimSlotRun, NpcAnimBase, NpcAnimPathRun, NpcAnimLock in studio/npc/client
  (real files, injected deps), test npcanimrun (24). Its README line for section 13 MOTION goes in at D.
- **C(c), club and stadium publishers: done**, `npc-clock/club` 6b10216c7 (on slots 46a560949). New ClubAnim,
  DanceRecord, VenueHeard; 73 of 74 suites (prepared_freshness waits for the regeneration); its gate FAILs are the two
  hype-arity calls that stick clears. The 45 procedure doesn't apply; its only numerics input is Kit.luau (PairTurn).
- **C(d), stick and shout: done**, `npc-clock/stick` 4a0cd43a0 (5caad5415 shout, 364d6f585 throw). StaffSpeech.say/send
  and `ClubLifeSpeech.hype(venue, npc, action?, at?)` take a server-time stamp; HouseClient waits for ListenerClock.
- **C(e), the outside reroutes: done**, `npc-clock/reroutes` 5d8e0cde7 (on slots 8431a9d3a).
- **D: landed.** `npc-clock/integ` landed e90ee2f7e (land.sh --director after the show data was cleared: generate
  --plain, verify-reads, stamp 2e6546056433, check --plain PASS; eclipse_proofs and rave_golden against origin/main SAME;
  89 suites, gate ALL PASS). fix1 landed eac8f6523: a streamed-in body's placing counts as landed only once the track
  reads at its place, else it is snapped again (NpcAnimSlotRun; npcanimrun 28).
- **The main Play (playtest, sonnet, TestPlace at e90ee2f7e) and the follow-ups (dir4, 2026-11-16, TestPlace at
  fb4c7b7cb, switch pasted on and reverted):** 200 bodies, 0 server tracks; house, ECLIPSE and stadium bodies animate on
  the client; dancers within 4.2 ms (ECLIPSE) and 45 ms (stadium); the hype Jump Shot on the client clock. FAIL 1 (stadium
  DJ offsets) did not reproduce: all 7 DJs within 46 ms, Speed equal to the record's rate; closed. Stream-in: fix1 and
  fix2 did not hold; the trace showed the engine stepping a landed track short through stream-in hitches. fix3
  (`NpcAnimSlotRun.checkPlace`: a placed playing track off its place by more than jump x rate is placed again each step)
  converges by s5 (s1 9% of samples over 50 ms, 0% from s6); the hitch-frame transient in the first 4 s was accepted
  (dir4, brief 61 item 243). Snap churn: 1 re-place in 28 s over 90 hyped bodies, 0 in 34.6 s over 97 hype-off.
  NOT RUN, left to the MOONLIGHT check: throw, shouts, moment and cheer, swap and B2B walk, reduce motion, guestIdle,
  umbrella, pair partner, BRAKE observation, player-DJ repeat.
- **Known differences from legacy, accepted for this pass (dir3):** during a BRAKE wind-down dancers slow with the
  music; while paused a nudged-tempo deck plays the loop at 1.0, not the set speed; a delayed pair move or moment
  published during a pause waits for the resume; while paused the runner plays a flat rate where legacy steers.
- **E: landed** at 51d7f9929 (stamp b695810f2654, proofs SAME, suites 241/0, gate ALL PASS). MOONLIGHT check Play
  (playtest, sonnet, 2026-11-17, nothing saved): size compare 0 differ (after the director's probe remedy for the
  symlinked NpcAnimNames, whose target alone E edited); every body type animates on the client (house 77/77, ECLIPSE
  22/22, Hanmadang 97/97); 0 server tracks on 203 Animators; console clean. Street walkers NOT COVERED (DalbitStreets
  empty in that run). Stream-in and snap churn missed the metric with the Studio client at 2-28 fps (tracks 25-75 ms
  behind, re-places from the engine's per-frame step cap); accepted by the director (a): below what a dance shows,
  and TestPlace at a normal frame rate showed 0%. The user saves MOONLIGHT.

## The main Play checklist (one Sonnet playtest, TestPlace)
Clear `DalbitClub.SeoulLookData`, size compare. Switch on: every body type animates on the client, and the server's
`GetPlayingAnimationTracks` is empty on every NPC Animator. Listener against DJ (the same client before and after taking
the decks): each dancer's TimePosition within about 50 ms of its expected place on `ListenerClock`; DjGear, DjHandsUp and
DanceBounce still work over client-played loops. A moment and the good-blend cheer on the listener's clock; hype DJ drop
moves and the shout on the client clock; an NPC throw releases at the client track's marker. A B2B or stadium swap walk
timed on the client with no jitter. Late join by a stream-out and back mid-move, landing on the beat. Reduce motion:
dances unchanged, bounce off. Switch off: the legacy path.
Also: an unloaded one-shot's Length must not leave a guest busy (LifeWalkers 281); the street umbrella on Over; DanceBounce
under reduce motion over client-played tracks; an NPC's cloned stick flies without its weld, StickColor tints it, and
it leaves at the runner's throw track marker; a pair partner on republish takes its own beat place, not the pair's
shared offset (accepted for this pass: note what it looks like).
Observation only, not pass/fail: dancers slowing through a BRAKE wind-down (a known difference).

## Worktrees and branches
Old scratchpad `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/4fb6bad3-3607-424f-9b67-f923f88368fb/scratchpad/npcclock/`
holds slots, club, stick, reroutes; dir3's scratchpad
`/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/f78d1241-21a3-4c84-becd-477c4da75d65/scratchpad/`
holds runner, integ, pause, fix1 and e (all landed or merged once E lands). Every branch is pushed; work from the pushed branches if a scratchpad is gone.

## First action next session
E is done. In flight: the sky car host-desk fix, `npc-clock/skycar-desk` (greet spot measured from the bay stand's front
face; Play on TestPlace next). Then the queue from dir4, in order: F4-06 (a celebrity lent to the club returns after 10
minutes, a Kit value, `LifePartyStep.luau:138`); brief 72 item 17 (NPC food empties: NPC bites and sips call a food
server API agreed with builder food; send meshes the sha); the strict-typing and gate-baseline debt in `studio/npc`
(`docs/builders/quality.md` step 1 item 4); npc-efficiency A1, B2, B3 (same file, item 2); F4-05 (in batch1: Kit.Npc.ArriveCars = 3 and ArriveBuildWait = 15 s, director: keep, internal limits; arrival deadline split
into a lift-stage and a walk limit, `LifeArrive.luau:278`) and F4-07 (no split of a ticket with a filled tray,
`Kitchen.canSplit`); staff clearing on Ledge set-down spots (quality's q70-ledge hook); `SkyCarBodies.join` per NPC
body once sky-car-70-caveats lands (brief 69 item 73); answer food's Kitchen/FoodBus hook request if it comes.
