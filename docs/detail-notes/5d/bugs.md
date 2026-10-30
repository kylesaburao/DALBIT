# 5d: the user's three sound bugs, diagnosed offline

b3, 2026-10-30. From the code on main (49dbe30) and read-only Edit-mode reads of the place (b1's
window: no writes, no Play, no camera moves). The fix for bugs 1 and 3 is on branch `5d` (cbd5ec0);
it is untested in Play until b3 holds the place.

## What the reads showed

- SoundService: `AcousticSimulationEnabled` true, `DefaultListenerLocation` Camera.
- The seven ECLIPSE emitters (`Building.Sound.Sound_Eclipse`, world): (230,5,−170) DJ, (176,5,−134),
  (214,5,−134), (176,5,−206), (214,5,−206) the DANCE corners, (186,5,−104) VIP ledge, (156.5,5,−209)
  service bar.
- ClubMuffle's box as built: (144,0,−240) to (240,20,−80), that is world Y 0 to 20.
- Under the portal over the club, a ray down meets Turf (20.6), MainSlab (19.8), CeilingEclipse (16.2),
  then the emitter (5): every piece has AudioCanCollide true; no opening.
- The dance pit's floor top is Y −2.0 (`Floor[DancePit]`, Marble); every floor finish checked (pit,
  HWA, main floor tiles, portal turf) is CanCollide, CanQuery and AudioCanCollide true, so the camera's
  Popper keeps the camera above them.
- From the club's SW corner (150,5,−86), the rays to the VIP emitter and the pit's SW emitter are clear;
  the ray to the service-bar emitter crosses the vestibule walls and the coat check.
- The partition's opening at x 150–156 is UMBRA's bookcase door from ECLIPSE, parked open in Edit
  (DoorSwing closes it at runtime).

## Bug 1: the club heard in the open-air portal, a floor up

The user's spot (corrected 2026-10-30): the wind portal and its terrace, x 144–200 on the main floor,
directly over the west half of ECLIPSE.

- **Cause.** ClubMuffle had three states, Inside, Open and Closed, and every listener outside its box
  got Open or Closed by the flush door. A listener in the portal (camera at Y ≈ 25–30) is outside the
  box (`studio/build/Build/ClubMuffle.client.luau:17-24` before the fix), so it got Closed: 0.35 volume,
  400 Hz low-pass. Distance doesn't help: the portal camera stands 20–25 studs over the DANCE-corner and
  VIP emitters, inside their `near` of 35 (`studio/build/Kit.luau`, `Kit.Sound.Zones.Eclipse`), so they
  reach it at full level before the muffle. What's left is the club's 0.8 techno at 0.35 under a 400 Hz
  cut: a bass thump, against the portal's wind (0.4) and leaves (0.3). The acoustic simulation's loss
  through the slab is not dependable (5b window 2: −1.6 dB and −20 dB in two rounds of the same sealed
  box), and outdoors there's no wall to add to it. 5b's "−14 dB to the main floor" was the DJ emitter
  heard at north dining, 155 studs away, not this spot.
- **Fix (on 5d).** A fourth state, Above: a listener over the club box's top (the lower ceiling) hears
  the set at `Kit.Sound.Muffle.Above` (volume 0 as proposed, question 2). Kit.luau `Kit.Sound.Muffle.Above`;
  Build.luau `Systems.Sound` sets its attributes; ClubMuffle tests `p.Y > hi.Y`.
- **Test once b3 holds the place.** Play, one listener per spot, others muted locally, the analyzer
  method of 5b (listener/source RMS): the portal over the pit (176,26,−134) and over the VIP ledge
  (186,26,−104), the terrace grills, the east wing over the club, north dining; each the set off
  (fader volume 0 read on the client) and the portal's own sounds unchanged. Add the portal spots to
  the walk-listen.

## Bug 2: ECLIPSE's silent south-west corner

The room's SW corner: plan x 146–166, y 82–100, west of the VIP ledge, with the wall ledge and the
high-tops (156,92) and (156,106).

- **Cause: coverage.** Nothing plays near it. Its nearest emitter, the VIP ledge's centre (186,104), is
  about 40 studs away at ear height (past `near` 35, toward `far` 80); the pit's SW emitter (176,134) is
  about 55; the service-bar emitter is behind the vestibule walls and the coat check. Everywhere else in
  the club three to five emitters overlap within `near`, so the corner is markedly quieter than the floor
  the player just left. 5b's evenness check (README §14, "within about 4 dB") measured the DANCE
  rectangle's SW corner (176,134), not the room's; the room's corner was never measured. No occlusion:
  the rays to the VIP and pit emitters are clear.
- **A second, intermittent cause:** the camera mute (bug 3) applies here too, and a camera pressed
  against the wall ledge or the floor in a corner is the case the user describes.
- **Fix (a question: point and fitting).** An eighth club emitter with a visible speaker in the club's
  design. Proposed: a wall speaker on the west wall (`Club.wallSpeaker`, as `BarSpeaker` at
  `Plan.CLUB_BAR_SPEAKER` (146, 209) does for the service bar) at about (146, 99), between the high-tops,
  at `CLUB_RIG_MIN_Z`, aimed east; its emitter at the aim point, about (158, 99), at ear height. The
  point is a new `Plan` constant (`CLUB_SW_SPEAKER`), so it goes through `render_plan.py` and
  `export_luau.py` (not b3's to edit; whoever holds render_plan.py). Systems.Sound adds it to
  `points.Eclipse`.
- **Test.** Walk-listen at (150,5,−86), (156,5,−99) and (160,5,−120) against the pit centre: within the
  club's 4 dB. Add the corner to the walk-listen.

## Bug 3: the music mutes with the camera against the floor

"Especially noticeable in the club and the dance floor."

- **Cause 1, the dance pit (certain).** The muffle's box started at Y 0 (`Kit.world(..., zL)`,
  `studio/build/Build.luau` Systems.Sound before the fix), but the pit's floor is at Y −2
  (`Plan.PIT_DEPTH` 2). The listener is the camera; a camera lowered onto the pit floor sits between
  −2 and 0, outside the box, so ClubMuffle switched the set to Closed (0.35, 400 Hz) on the dance floor
  itself. ClubLife's `ClubMin..ClubMax` already ran from the pit floor (its comment called it
  "ClubMuffle's box"), so the two club boxes had drifted apart.
- **Cause 2, everywhere (likely, to confirm in Play).** With `DefaultListenerLocation` Camera the
  listener follows the camera onto the floor's surface. The floors are collidable, so the camera
  stays just above them, but the acoustic simulation then traces paths from a point grazing an
  AudioCanCollide floor, and it can read as occluded. The simulation runs for every zone, so this is
  the "in general" part, loudest where the music is loudest.
- **Fix (on 5d).** One club box, `Kit.clubBox()`, from the pit floor to the lower ceiling, used by
  ClubMuffle's build and by ClubLife (the same box ClubLife published before, now from one owner). ClubMuffle
  reads the listener where SoundService puts it: the character's head under `Character`, else the camera.
  For cause 2, question 1: `DefaultListenerLocation` Character takes the listener off the floor everywhere.
- **Test.** In Play, for each zone and on ECLIPSE's floor, in the pit and on its step: the camera zoomed
  down onto the floor and tilted up; the listener RMS against the same spot with the camera at head
  height; ClubMuffle's state read on the client. Add it to the walk-listen.

## Edge cases found on the way (5d scope, "muffle edge cases")

- **UMBRA's bookcase door from ECLIPSE** (partition x 150–156) wasn't in ClubMuffle: UMBRA always got
  Closed, even with that door open. Fixed on 5d: every door into the club is an ObjectValue on ClubMuffle
  with the room it opens onto (`Kit.lowerRoom`: the flush door HWA, the bookcase UMBRA); a listener in a
  room whose door is open gets Open. The UMBRA zone adds the bookcase's reference (it is built after
  Systems.Sound).
- **Respawn:** handled by the listener's fallback to the camera while there's no character.

## Play-test 2 results (2026-10-30)

- **Bug 1 passes.** ClubMuffle reads Above (fader 0, bass 0) at the portal over the pit and over the VIP
  ledge, on the terrace, in the east wing and in north dining. At the portal over the pit the club is
  silent (RMS 0 after the fader's ramp).
- **Bug 3 passes.** A scripted camera on the pit floor (Y −1.6 to −1.8) and on its step: the fader holds
  1.00 and the cut-off 20000. `DefaultListenerLocation` is Character.
- **Doors.** Flush door open: HWA reads Open and UMBRA Closed. Bookcase open: UMBRA reads Open and HWA
  Closed. Both shut: both rooms read Closed.
- **Bass.** In UMBRA (190,−45) the bass sits 5 to 11 dB under the pit's own bass band, a thump through
  the wall as designed (Bass_11 and Bass_12 about 9 studs away). At HWA's (100,119) it's effectively
  inaudible, because the nearest carrier is 35.5 studs away against `far` 45.
- **Bug 2 is still open.** Levels against the pit centre, from four listeners measured at once (±0.5 dB),
  with the SW emitter at its built point (156,99):

  | Spot | Level |
  |---|---|
  | (150,86) | −7.7 dB |
  | (156,99) | −4.4 to −4.9 dB |
  | (160,120) | −2.1 dB |

  The candidates (152,90), (150,92) and (154,94) moved the corner by 2 dB at most. Even an emitter
  standing on the corner reaches only −5 dB there. Removing the SW emitter leaves (150,86) no quieter,
  likely because its path and the VIP emitter's partly cancel there. One emitter can't match the 4–5
  that overlap over the pit, so the emitter stays where it was built. A second emitter or a louder SW
  path is the remaining option, untested.
- **Ruled out:** the club rig's invisible HazeWash boxes, which blocked sound. Turning them off made no
  difference; they're built without sound collision now all the same.
