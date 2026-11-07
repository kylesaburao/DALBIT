# b4-renderer: one renderer for both venues (brief 46 item 50)

b4's durable state for this area (`docs/builders/README.md`). `docs/builders/b4.md` is an older builder's file. The club
area as a whole is in `docs/builders/b6-club.md`; b9 holds the club and rig area now.

**Area:** `RigSession` and its two drives, `RigClub` (ECLIPSE) and `RigStadium` with `RigStadiumSetup` (the stadium);
`RigFamilies`; the runner's choice of drive in `RaveRig.client`; the proofs `rave_golden.sh`, `show/eclipse_proofs.sh` and
`stadium_render_*`. Peers change their own fixtures; a new show family's reader goes in `RigFamilies.Stadium` or `.Club`.

**What's live (all in `studio/club`, no `studio/build` change, no folder vanished):**
- e8819634 the tracked ECLIPSE proofs; f922eee1 `rave_golden.sh`; 6d7b2303 RigFamilies; 08d05153 RoomBus on the stadium,
  RigClub, StadiumStrobes; 746aa870 RigStadium; 4a3fda15 BASELINE lasers; 898dd60b special moments; 65254e41 RigSession;
  3d90c911 bar strobes on drops and beat flashes; 410dd45c the forwards deleted; 8ad5bef3, b1edba8e tests; 881da412 the DJ
  front lights' dark cue (`StadiumDjLights.dark`) and the README.; 472f071e a drop's strobes under a room row; d3b9e554
  item 80, a moment aims at floor level on a ring inside the floor's edge (hanmadang `Beams` `MomentRing` 0.7, `MomentAir` 0).
- The frame's order is `RigSession`'s: input, begin, heads, frame, step, RoomBus, render. Everything that differs between
  venues is a drive hook or data; `RigFamilies.check` warns one line at start for any family on with no module turning it
  into light, and for any `Show.Families` key it doesn't know.

**How to prove a session change:** `sh studio/club/tests/rave_golden.sh <ref>` compares ECLIPSE's bus fields, rig
attributes, writes and warnings over 19 rows times 2 handler orders on the real Kit, about 1.27 GB per dump, deleted on exit.
It isn't a suite. Both trees run their own harness, so a ref must be at or after f922eee1. `show/eclipse_proofs.sh <ref>`
compares show-core values. Blasts aren't in the mock's world: ClubBlastsWire is checked in Play. A stadium-only change
skips both (`docs/detail-notes/45-precomputed-shows/README.md`).

**Seen in Play** (a969bf13): stadium music is a startup state, not a miss. The player sits in `Production.Sound`, which
streams in only near the stadium; the warning fires once on a client away from it, then the show runs with song time
advancing. Lasers, strips, Swell and ECLIPSE's ask ran; no RigFamilies line; no script error.

**Seen in Play** (b12, 81a92085, `StadiumBigRoomHouseD`): bar strobes at 99.704-101.581 and 133.987-135.896, the room's flash at
103.117, at most 9 flashes in any second against the cap of 10; forced-baseline lasers lit 133.883-136.613; a moment's black
lead from 99.267 and lit from 99.704. Under a room row a drop's strobes fire in the stadium, where ECLIPSE's room row wins.

**Open items:**
- Item 80's separate pools (hanmadang `Beams` `MomentPools` 8, `MomentChain` 0.9, `MomentPoolWidth` 36, `MomentPatchT` 0.6) measured
  offline in `stadium_render_moment`: circle's edge gap 82.6 against a width of 36, eight's 38.5, fan's 8.3.
- Not yet seen live: item 80's separate pools, an ECLIPSE peak blast (by reading it can fire; its startup console lines aren't a break).
  A moment's beam can stop on what stands inside `InnerR` 40 for about 7.5% of the eight's samples. `Emit` isn't readable
  from a property, and `VenueShows.of` read from `execute_luau` returned nil while ECLIPSE's session ran, so that read can't
  prove the wire.
- ECLIPSE's rig hand-back on streaming out wasn't exercised in Play (the rig stayed present at distance); golden's
  transitions rows cover it offline.
- `rave_runner`'s no-Script rig is a stand-in drive, so the real stadium drive through the runner is Play-only.
- `dropping` is one rule written three times: `VenueHeadLevels.dropping` (public), and private copies in RaveRigCones and
  StadiumBaseLasers. A lift should use the public one; RaveRigCones' copy runs on ECLIPSE's path, so run the golden.
- Differences kept on purpose: the stadium's BASELINE lasers are dark under reduce motion where ECLIPSE's ClubRig fades them
  in on bursts; a Club-level burst comes from the heads' cue list, not loudness detection; no MomentForce in the stadium.
  Under a staff dark cue the stadium's DJ front lights go to Brightness 0; ECLIPSE's Off lease hands its light back as built,
  which is lit (the director has this as a decision).

**Worktrees and branches that can go:** `../k-bbq-roblox-b4-50`, `-b4-50-rows`, `-b4-50-fam`, `-b4-50-bus`, `-b4-50-strobe`,
`-b4-50-club`, `-b4-50-train`, `-b4-50-stad`, `-b4-50-base`, `-b4-50-moment`, `-b4-50-sess`, `-b4-50-del`, `-b4-50-play`,
`-b4-51-strobe`, `-b4-split`, `-b4-close`, with their branches.
