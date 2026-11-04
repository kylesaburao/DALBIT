# b6-club: the ECLIPSE club's show

b6's durable state for the club-show area (`docs/builders/README.md`). Started 2026-11-03 by the director, offline
(no test place). Earlier state: `docs/builders/b1.md` (club show integration, ClubRig, the venue runner) and
`docs/builders/b2.md` (the show core, scenes); `docs/builders/b6.md` is another area's.

- **Area:** `studio/club` (ServerScriptService.DalbitClub + ReplicatedStorage.DalbitClub), the show core
  `studio/club/client/Show/`, ClubRig (`studio/build/Build/ClubRig.client.luau`, a Build file: build turn only) and its
  `ClubRig*` modules, the venue session (RaveRigSession, RaveBuses, VenueStep) and `Kit.ClubLife.Show` (runtime-only:
  merges with its scripts).
- **Peers:** the director `main`; brief 42's b1 `af640a058bb8a04fc` (stadium shell and production; owns the hanmadang
  `Kit.ShowVenues` entry), b2-b5 (Seoul areas, no shared files).

## Brief 41 answer 27 (item 20's ClubRig families, Haze and Blasts on; no Play run)

Spec: `docs/prompts/41-show-control.md` answers 16, 19, 27 and item 20; `docs/reviews/41-show-control-review.md`
findings 1 and 2.

**Contract.** The venue session (RaveRigSession, the bus's only writer) writes each frame, from the session frame
(`VenueShow.Frame`: `room` the RoomShow output, `row` the cue's room row):
- `bus.strobe` = `room.strobe > 0` (module RoomStrobe), switch `Families.Strobes`;
- `bus.wash` = `{ from = ROLE.Wash, to = RoomRoles.of(room.wash.role), mix = room.wash.mix }` (RoomWash), `Families.Wash`;
- `bus.led[LED.Wall|LED.Face]` per panel `(row - 1) * cols + col` from the led_wall/led_face column samples,
  `bus.led[LED.Glass]` by line Order, `bus.led[LED.Leak][1]` (RoomLed), switches `Families.LedWalls`, `Glass`, `Leak`;
- `bus.vip` by tile (RoomVip), `Families.Vip`.
Each field nil (ClubRig's own) with its switch off, with no room row (BASELINE, answer 19) or its family's has* flag
false, and under `RoomBus.calm`: the Normal level (reduce motion, Hold, Scan) or the staff Off lease, so the staff cues
keep winning (answer 14). RoomBus holds the four writers; RaveRigSession builds it beside RoomHaze, writes it each frame
under DRIVE.OWN and turns it off in `cones(false)`. The domain-to-bus-key map and the walls' rows/cols come from the
venue's Room module (`EclipseRoom.fixtures`, through RaveRigVenue's handle); a venue with no Room module gets no LED or
VIP writers. ClubRigInlay indexes tiles by position (`InlayTiles.index`, the Build's order), not child order.
ClubBlastsWire starts from the existing session. `Families.Haze = true`, `Blasts = true`.

Branches (worktrees `../k-bbq-roblox-<branch>`), all folded into **b6-20i** (the merge candidate): b6-20-kit (Kit),
b6-20-sw (RoomRoles, RoomStrobe, RoomWash), b6-20-led (RoomLed, RoomVip, EclipseRoom.fixtures), b6-20-wire (RoomBus and
the session wiring), b6-20-fix (InlayTiles, the wire's start), b6-reach (below). Every touched suite passed on its
branch. rave.sh hits run_suites' 1800 s suite limit on the loaded pool, so it runs pooled with no limit
(scratchpad `b6/pooled.py`).

## Brief 42 answer 140 (the stadium's beam reach and tilt, per venue)

Agreed with b1 2026-11-03: `Beams = { HeadRange, HeadTiltMax, LaserRange }` in the hanmadang `Kit.ShowVenues` entry
(studs, degrees from straight down with 90 level, studs; each optional, absent for eclipse). b6 owns the whole hanmadang
entry edit (answer 143) with placeholders equal to today's; b1 sends the three roof values. The reader: `VenueBeams`
(RaveRig, RaveRigVenue, RaveRigCones, RaveRigSession), ECLIPSE unchanged. ClubRig's own limits stay rig attributes;
the stadium rig has no ClubRig.

## Brief 42 answer 143 (the stadium's show live at delivery)

On origin/seoul for b5's merge train, not main: b6-143 (SeoulManifest in the venues test, hanmadang's entry filled from
ECLIPSE's values by reference, Beams placeholders) and b6-143-drop (a track with no detected drop takes its loudest
section as the drop).

## Open items
- ROADMAP 6f row: corrected only if the director asks.
