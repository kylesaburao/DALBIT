# npc-clock: NPC animation on each client's clock (brief 61 item 242)

Live state only. Builder npc-clock, started by director dir2 (2026-11-14); the session closed the same day at the user's
word ("Begin shutting down. get all work documented then close the session"), with no TestPlace move and no Play.
Test place: TestPlace (placeId 135283198056591, port 34874), served checkout `../k-bbq-roblox-testplace` at 6c6aa18ad;
the director moves it with `places.sh move` on request, and a size compare runs before any Play there. TestPlace holds a
leftover `DalbitClub.SeoulLookData` from mb2: clear it before the first Play.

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

## The plan and where each step stands
- **A, the skeleton:** landed (above).
- **B, the spike Play: not run.** One Sonnet playtest on TestPlace with pasted prototype code, nothing landed. It checks
  (1) one client-played dance on a server body with the server playing nothing, and (2) one anchored body moved by a
  client CFrame on RenderStepped against server replication, for jitter. It decides how the client runner moves
  anchored bodies (C(b)) and the Path writes in C(c). Ask dir2 for the TestPlace move first (6c6aa18ad to main is a
  fast-forward; the folder check printed nothing for 6c6aa18ad..02862f395).
- **C(a), the server slot model and the house NPCs:** WIP f17d45bea on `npc-clock/slots` (pushed). It holds
  `studio/npc/NpcAnimSlots.luau` (API: register, forModel, play, shot, stop, isPlaying, endsAt, onPlayed, path,
  clearPath, seed, record, enabled; switch off plays the track as today, on publishes the record) and the pure
  `NpcAnimSlotBook.luau`. Left:
  1. four luau-lsp errors in NpcAnimSlots (line 144 a pcall result typed `AnimationTrack | boolean`; 185, 259, 272
     `~= nil` on a non-optional: type `s.tracks[slot]` as `AnimationTrack?`), and `studio/npc/tests/npcanimslots.luau`;
  2. NpcBody: spawn adds `NpcAnimNames.Tag.Body`, Atomic, `NpcAnimSlots.register`; gait uses NpcGait; setAction to Act,
     setWalk to Walk; with the switch on, setBase and animate keep state and play nothing;
  3. LifeBodies: overlay and overlayAsset to Over, wholeTrack to Act, watch via onPlayed, busy and stopStrays via
     isPlaying, kindOf by slot and record id. Check: switch on, onPlayed fires at once where AnimationPlayed fired a
     little later, and LifeBodies' pose handling leans on that delay;
  4. callers: LifeWalkers 281 (`npc.overlay.IsPlaying`), LifeCelebParty 415-427 (Visit.pose and Visit.gesture),
     LifeStaff 484, LifeClock, LifeParties; Life.server publishes the switch once at start;
  5. `studio/club/tests/venuestage.luau`: add the new NpcBody requires to its map, and AddTag plus ModelStreamingMode
     to its fake model;
  6. tests and the gate; no regeneration until the A+C landing.
- **C(b), the client runner: not started; briefed after B.** `NpcAnimPlayer.client.luau` with a track cache per
  Animator: finds bodies by `NpcAnimNames.Tag.Body`, runs the gait, plays the slots placed by NpcAnimPlace, runs the
  beat lock (moved from `DanceCrowd.lock`, through `DanceTempo.steer`), moves anchored bodies from Path records.
- **C(c), the club and stadium publishers: not started** (`npc-clock/club` holds nothing past the skeleton). Brief as
  given 2026-11-14: DanceCrowd, ClubDance (the cheer stamped at the blend's music time), ClubLifeDj, ClubLifeMusic,
  ClubLifeDancer, ClubLifeTrip, VenueDance, VenueStageDjActs/VenueStageDjs, VenueStageSwaps' gait, LifeClub, DanceTempo's
  server clock in client mode; Music records carry song-second start, tempo rate, the dance name for steering, lag and
  beats; publish each dancer's seed; a client must know which venue's song a Music record is on (add the smallest name if
  location can't tell it). The Path writes wait for B. First reading: the 45 movement-data procedure doesn't apply
  (no stage, rig, fixture, song-analysis or playlist file changes); confirm.
- **C(d), the client-only stick and the stamped shout: not started** (`npc-clock/stick` holds nothing past the
  skeleton). Shout: `StaffSpeech.say` and the HostLine remote carry a server-time stamp; `HouseClient` shows the bubble
  when `ListenerClock.now()` reaches it; `ClubLifeSpeech.hype` takes it from C(c). Throw: blocked on a choice, because
  `ClubThrowConfig`, `ClubThrowRules` and `ClubStick` are server-only (only `ClubThrowNames` reaches clients) and no
  new symlink may be added. The options the implementer saw:
  - (a), its preference: `ClubThrow.start` publishes the throw values (Speed, Arc, Spin, HandOffset, Glow, FadeTime,
    MaxOnFloor, ReleaseTime, AnimId) as attributes on the floor folder beside `Gap`;
  - (b) move those modules to `studio/club/client/`, which changes requires in C(c)'s files;
  - (c) clone the stick in the thrower's hand.
  It wants `ClubThrowRules.overflow`, `velocity` and `aimToward` on the client too, so (b) for `ClubThrowRules` and
  `ClubThrowConfig` is the likely fit. Decide before briefing.
- **C(e), the outside reroutes:** WIP 132828cb4 on `npc-clock/reroutes` (pushed), on the skeleton, not rebased onto
  f17d45bea. Done: `Toast.gesture` (covers Toast.start's NPC branch and the Eat callers), TipsyTracker's `play`
  (HiccupHop, ChaserRelief), FrontJobs `nod`, StreetPerformers' GriddleFlip, each an NpcAnimSlots.shot for NPCs with the
  old path for others. Left: StreetUmbrellas (Over slot, looped at Action while moving, stopped when still and on
  undress, no server track when slotted), StreetKeepers and the busk (no change if NpcBody.setAction routes to Act),
  StreetWalk (no change if animate is routed); the rebase, per-file luau-lsp, selene and stylua checks, the suites and
  the gate. The street files require `ServerScriptService.DalbitNpcs.NpcAnimSlots` by path (StreetNames wasn't in scope).
- **D:** integrate C on one branch, one regeneration, land (land.sh prints "needs the director" for the show data), ask
  for the TestPlace move, size compare, then the main Play.
- **E:** once that Play passes, delete the legacy path and the switch, regenerate once, land, short check Play.

## The main Play checklist (one Sonnet playtest, TestPlace)
Clear `DalbitClub.SeoulLookData`, size compare. Switch on: every body type animates on the client, and the server's
`GetPlayingAnimationTracks` is empty on every NPC Animator. Listener against DJ (the same client before and after taking
the decks): each dancer's TimePosition within about 50 ms of its expected place on `ListenerClock`; DjGear, DjHandsUp and
DanceBounce still work over client-played loops. A moment and the good-blend cheer on the listener's clock; hype DJ drop
moves and the shout on the client clock; an NPC throw releases at the client track's marker. A B2B or stadium swap walk
timed on the client with no jitter. Late join by a stream-out and back mid-move, landing on the beat. Reduce motion:
dances unchanged, bounce off. Cost proxy (R3). Switch off: the legacy path.

## Worktrees and branches
Under `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/4fb6bad3-3607-424f-9b67-f923f88368fb/scratchpad/npcclock/`
(a scratchpad; it may be gone next session, so work from the pushed branches):
- `npc-clock/slots` f17d45bea (pushed), `npc-clock/reroutes` 132828cb4 (pushed): WIP as above.
- `npc-clock/club`, `npc-clock/stick`: local only, at the skeleton; nothing to keep.
- `npc-clock/skeleton`, `npc-clock/area`: landed.

## First action next session
Ask the director for the TestPlace move to main and run the spike Play (B). Meanwhile, finish C(a) from
`npc-clock/slots` (items 1 to 6 above), then rebase `npc-clock/reroutes` onto it and finish C(e). Decide C(d)'s throw
option, then brief C(c) and C(d). Brief C(b) once B reports.
