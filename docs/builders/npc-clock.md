# npc-clock: NPC animation on each client's clock (brief 61 item 242)

Live state only. Builder npc-clock, started by director dir2 (2026-11-14), resumed by dir3 the same day.
Test place: TestPlace (placeId 135283198056591, port 34874), served checkout `../k-bbq-roblox-testplace` at 2c161ba74
(moved by npc-clock with `places.sh move`, size compare clean; the leftover `DalbitClub.SeoulLookData` is deleted).
The player spawn there has no floor under it: Play briefs teleport the player onto the building.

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
- **D, in progress:** an integration branch stacks slots, stick, reroutes, then club, then runner (the runner needs
  club's VenueHeard); README lines (section 13 MOTION; section 14 SOUND: the clients' play behind ClientAnim,
  PairTurn, DanceBounce on VenueHeard, DanceTempo.heard/steerHeard; the glowstick throw paragraph; the DalbitHouse
  HostLine paragraph); the paused-song check (C(b) and C(c) disagree; the call is to match the legacy path, where the
  loop keeps moving); confirm the runner keeps no reference to VenueHeard's refilled table across frames; eclipse_proofs.sh and
  rave_golden.sh once on the tip; then, after b6's sha, the numerics steps above, land, the TestPlace move, size compare
  and the main Play. Check whether the numerics generator loads NpcBody behind a fake env (it would need venuestage's
  additions).
- **Known differences from legacy, accepted for this pass (dir3):** during a BRAKE wind-down dancers slow with the
  music (legacy ignores the wind-down; matching it needs the deck's set speed through MixOnAir, ClubMusic.Source and
  VenueHeard); while paused a nudged-tempo deck plays the loop at 1.0, not the set speed; a delayed pair move or moment
  published during a pause waits for the resume; while paused the runner plays a flat rate where legacy steers.
- **E:** once that Play passes, delete the legacy path and the switch, regenerate once, land, short check Play.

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
holds runner and the integration worktree. Every branch is pushed; work from the pushed branches if a scratchpad is gone.

## First action next session
Continue D from the integration branch `npc-clock/integ` (pushed).
