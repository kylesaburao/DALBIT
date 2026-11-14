# npc-clock: NPC animation on each client's clock (brief 61 item 242)

Live state only. Builder npc-clock, started by director dir2 (2026-11-14). Test place: TestPlace (placeId
135283198056591, port 34874); the director moves it with `places.sh move` on request, and a size compare runs before any
Play there. TestPlace holds a leftover `DalbitClub.SeoulLookData` from mb2: clear it before the first Play.

## The area
One client-played animation system for every NPC body (club dancers and DJs, the stadium's crowd and DJs, restaurant
guests and staff, celebrity parties, street walkers, keepers and performers), behind one switch, all at once. The spec is
the user's eight answers in `docs/detail-notes/npc-listener-clock/questions.md` "The user's answers"; the rest of that
file is background. Records of the earlier owners: `b1.md` (NPCs and animation), `b4.md` and `b6-club.md` (ECLIPSE).

Files owned for this item: `studio/npc` (NpcBody, Life*, NpcWalk, NpcDrive, StaffSpeech, HouseClient and the rest) and
`studio/club` (DanceCrowd, ClubDance, ClubLife*, Venue*, ClubThrow, the club clients). Outside files go through their
owners via the director: `studio/build/Kit.luau` (additive keys only), `DalbitFood` Toast and its Eat callers,
`studio/player/TipsyTracker.server.luau`, `DalbitWork/FrontJobs.luau`, `studio/streets` (StreetPerformers, StreetKeepers,
StreetUmbrellas, StreetWalk).

## Findings that shape the contract (surveys 2026-11-14, read-only)
- **Two clocks today.** On the server `DanceTempo`'s clock is `ListenerClock.now` (`studio/club/client/DanceTempo.luau:246`),
  so every crowd controller's `music()` already runs at server time minus 0.2 s, while `ClubLifeMusic.playingOf`, the cue
  clock, the drop signal, the DJ loops and B2B run on raw server time. The stadium Jump mixes the two. The new contract
  states one clock per side: the server decides on raw server time and publishes server-time stamps or song seconds (never
  `os.clock`); each client compares against its own `ListenerClock`.
- **The lag seed** (`npc.name`, from `look.name`, plus `#index` at the stadium) never reaches the model, so it must be
  published per body.
- **Sticks:** no catch, pickup or prompt exists; the server reads floor sticks only for `MaxOnFloor` (shared with players'
  sticks), and `StickColor.client` tints them.
- **Server logic reads track state** (`LifeBodies` watch/busy/stopStrays, `LifePoses`, `guestIdle`), so the server needs
  its own slot model once it stops playing.
- **Base gait** can run on the client from replicated root velocity, `Humanoid.Sit`, `HipHeight` and the tipsy attribute.
  Anchored DJ walks (ECLIPSE `djWalk`, stand-aside, stadium swaps) have zero velocity and need a published walk record.
- **Counts:** ECLIPSE 40 dancers plus 3 DJs at Full, the stadium 120 plus 7; move changes about 2.9 and 8.6 a second. The
  house has up to 47 guests and about 27 staff; 32 street walkers. NPC models use Default streaming mode.

## Plan (sent to dir2 2026-11-14; implementers start on its answer)
See the step report of 2026-11-14; modules, switch, owners and the Play checklist are recorded there and copied here once
answered.

## Worktrees and branches
- `scratchpad/npcclock/area` on `npc-clock/area` (this file).

## Open items
- The director's answers on the plan's recommendations (pair turns, Atomic streaming, the phone-cost proxy, outside owners).
