# Stadium parity with ECLIPSE (read-only sweep, 2026-11-06)

Read at `origin/main` **a5f54020** (`a5f540207b37ffe57dfa58a5c9909b76dc80d439`), exported with `git archive` so every
line below comes from that tree. Main moved twice during the review (7b5a0c1c, 85b7e290, a5f54020). The last two moves
changed no runtime logic I rely on: 85b7e290 changed comments, the Kit values of item 46 and docs; a5f54020 changed only
the brief. `PreparedNumerics` is excluded. Paths are relative to `studio/`.

The question: brief 42 answer 143 says the stadium's show is live "on ECLIPSE's settings". For each system that serves
ECLIPSE, does it run for the venue `hanmadang`?

**Verdicts.** SAME: runs for the stadium through the shared code or a delivered equivalent. DIFFERENT-BY-DECISION: differs
and a recorded answer says so. MISSING: ECLIPSE has it, the stadium doesn't, no decision and no branch. PARTIAL: part of it
runs. IN-FLIGHT: on a `b2-46-*` or `b3-*` branch, or a brief 46 item 36 to 47 not yet on main. N/A: nothing for it to act
on in the stadium, or unused in both venues (an extra verdict, so that a door leak isn't reported as a gap).

**Brief 46 items 36 to 47 already on main are marked SAME, not IN-FLIGHT:** 36, 37, 40, 41, 42 (less THROW and the
breath), 47. Still open: 38 (`b2-46-cues`), 39 and 46's colour (`b2-46-rows`, `b2-46-scan`), 45 (uncommitted in the
`b3-throw` worktree). Item 49 is recorded (a5f54020) with no branch I could find; rows it covers are marked IN-FLIGHT and
say so.

**The structural cause.** ECLIPSE's rig runs `RaveRigSession` plus `ClubRig` and about twenty `ClubRig*` and `RaveRig*`
parts. A rig with no ClubRig script runs `VenueRigSession` instead (`club/client/RaveRig.client.luau:200-211`), a separate
renderer that picks up each feature only when someone wires it. Every gap in the table has that shape: the show core
computes the value and `RaveRigSession` carries it to a part, but `VenueRigSession` has no line for it.

## Counts

| Verdict | Rows |
|---|---|
| SAME | 58 |
| DIFFERENT-BY-DECISION | 13 |
| MISSING | 13 |
| PARTIAL | 7 |
| IN-FLIGHT | 7 |
| N/A | 8 |
| **Total** | **106** |

## Dropped outputs: computed, and nobody reads them for the stadium

This is the bug shape behind lasers barely moving, white lasers, dark strips and no blasts. Fields are enumerated from
`RaveBuses.Bus` (`club/client/RaveBuses.luau:21-44`), `VenueShow.Frame` (`club/client/VenueShow.luau:92-105`),
`RoomShow.RoomOutput` (`club/client/Show/RoomShow.luau:115-126`), `RoomRow` (`club/client/Show/RoomTypes.luau:44`), the laser
and arch frames, and the rave level's values.

### Show frame and room output

| Field | Computed by | ECLIPSE reader | Stadium reader | Status |
|---|---|---|---|---|
| `frame.heads`, `headCount` | VenueShow | `RaveShow.fill` | `StadiumRig.render` | read |
| `frame.accent` | VenueShow | none on the frame (RaveFrame keeps its own accent) | `VenueColours.frame` (`VenueRigSession.luau:550`), strips (`:439`), cabinets (`StadiumFixtures.luau:272`) | read |
| `frame.energy` | VenueShow | none on the frame (`RaveRigRoom.energyOf` has its own) | haze, blasts, strips' level, cabinets (`VenueRigSession.luau:541-552`) | read |
| `frame.puffs` | Atmosphere | `RoomHaze.luau:353` | `StadiumBlasts.frame` (`VenueRigSession.luau:546`) | read |
| `frame.room.lasers` | Lasers | `LaserAims.writeRoom` | `LaserFan.write` | read, less `ray.y` |
| `LaserRay.y` | Lasers | `LaserAims.writeRoom` | **none**: `LaserFan.luau:20-21` "the ray's y is not read" | **DROPPED, IN-FLIGHT** (item 39, `b2-46-scan`) |
| `LaserRay.role` | Lasers | LaserAims | `VenueColours.ray` | read (item 46's share is in flight) |
| `LaserRay.intensity`, `valid` | Lasers | LaserAims | `FixturePose.rayLevel` (`LaserFan.luau:132`, `FixturePose.luau:107-108`) | read |
| `LaserFrame.width`, `brightness` | Lasers | LaserAims | `LaserFan.luau:148-149` | read |
| `frame.room.arch` (`levels`, `accentShares`) | ArchFields | `RaveRigLoop`, `RoomLed` | `RoomLed` and `StadiumStrips` (`VenueRigSession.luau:436-439`) | read (items 36, 47) |
| `frame.room.wash`, `hasWash` | ArchFields | `RoomWash` | `RoomWash` (`VenueRigSession.luau:548`) | read |
| `frame.room.strobe` | ArchFields.strobe | `RoomStrobe` (`RoomBus.luau:96`), then `ClubRigLook.luau:77-78` | **none**: no `RoomBus` or `RoomStrobe` in `VenueRigSession` | **DROPPED, MISSING** |
| `frame.room.atmosphere`, `hasAtmosphere`, `RoomRow.atmosphere` | Atmosphere | `RoomHaze.luau:336-340` | **none**: `SeoulRoom.luau:211` passes `zones = {}` | dropped by decision (brief 44 answers 6, 8); see the haze rows |
| `frame.events` | VenueShow | none | none | dropped in **both**: blasts take events through `blastsSource` (`VenueShow.luau:370, 392`) |
| `frame.allAccent`, `frame.headsHeld` | VenueShow | none | none | dropped in **both** (only `VenueShow.luau` touches them) |
| `frame.row`, `frame.roomShow` | VenueShow | `VenueStep` | `VenueStep`, `RoomWash`, `RoomLed` | read |

### Rave level values and the moment

| Field | ECLIPSE reader | Stadium | Status |
|---|---|---|---|
| `L.LaserT`, `L.LaserBrightness`, `L.LaserWidth`, `L.SweepScale` | `RaveRigRoom.luau:274-281` switches to the level's values at Rave and Event | `VenueRigSession.luau:201-215` always reads `venue.Show.RoomClub`; `b2-46-scan`'s header (`:42`) still does | **DROPPED, MISSING** |
| The Event level | `RaveRigSession.luau:401-409` reads SkySync's event | `VenueHeadLevels.luau:174`: `ClubRave.level(trackKey, deps.hard, false, nil, false, nil, nil)`, event hard-coded false | **DROPPED, MISSING** |
| The moment's shape and aim (`momentAim`, `MomentSpeed`) | `RaveRigCones.luau:143, 281` | `VenueHeadLevels` computes only the moment's levels: `OWN_LAP` (`:56`) is commented "the lap moves aims, never a level", and `f.forced` is nil (`:177`). No aim is ever applied | **DROPPED, MISSING** |
| `bus.headDown`, `bus.headBoost`, `L.FlashBoost` | `RaveRigCones.luau:220-221`, then `ClubRigHeads.luau:194` | no writer, no reader; `FixturePose.level` holds intensity to 0..1 (`FixturePose.luau:93-94`) | **DROPPED, PARTIAL** |

### Bus fields

| Field | ECLIPSE | Stadium | Status |
|---|---|---|---|
| `heads`, `headWhite` | ClubRig | written by `VenueHeadLevels`, read by the BASELINE light and `StadiumRig` | read |
| `wash` | ClubRig | `RoomWash`, read by `VenueColours` | read |
| `led` | ClubRig | the session's own `LedBus` (`VenueRigSession.luau:399`) | read |
| `aim`, `speed`, `open`, `openRange`, `accel`, `blend`, `shaft`, `active` | ClubRig's hook | none: no ClubRig. Aims come from `frame.heads`, shafts from the drawn cones | not a gap by itself; the moment above is what's lost |
| `pars`, `parWhite` | `ClubRigPars` | none: `StadiumFixtures` drives the washes directly | delivered another way (item 41) |
| `strobe` | `ClubRigLook` | none | see `room.strobe` |
| `vip` | `ClubRigInlay` | none, no inlay | N/A |
| `haze` | `ClubRigHaze` | none: `StadiumHaze` | see the haze rows |

## Light families and fixture roles

| Feature | ECLIPSE | Stadium, with file and line | Verdict | A player notices |
|---|---|---|---|---|
| Moving heads: aim through scenes | Show core over `EclipseManifest` | Same core over `SeoulManifest`; `StadiumRig.render`. Own floor areas by brief 46 items 30, 32 | SAME | Heads move through the same scenes, spread apart |
| Heads: beam look | Built beams, SpotLights | Drawn cones, narrow, SpotLights off (`Kit.luau` hanmadang `Beams`; `StadiumHeads.luau`) | DIFFERENT-BY-DECISION (brief 44 answer 4; brief 46 items 29, 34) | Narrow drawn beams and soft pools |
| Heads: colour | White, violet, red, blue by the room | `VenueColours.head`, today about 35% coloured by the director's count | IN-FLIGHT (item 49, recorded, no branch found) | Heads read whiter than ECLIPSE's |
| Heads: beat flash and drop flash | `headDown`, `headBoost`: `FlashBoost` times as bright, in place (`RaveRigCones.luau:220-221`) | Level stops at 1 (`FixturePose.luau:93-94`); nothing writes either field. `bus.heads` reaches only BASELINE's light | PARTIAL | Hits and drops land softer; heads don't punch |
| Heads: special moments | On each peak drop every head aims together in a circle, fan or eight, moving in black first (`RaveRigCones.luau:143, 281`; `RaveMoments.luau`) | No aim path. `VenueHeadLevels.luau:177` sets `f.forced` nil and its levels feed only BASELINE's light; `StadiumRig` takes `frame.heads` aims | MISSING | The biggest drop has no formation |
| Heads: hard tracks at Rave | `ClubRave.level` on the hard list | Same rule on the venue's hard list (`VenueHeadLevels.luau:174`) | SAME | Hard tracks drive the head levels |
| Show level at Event | Event level from SkySync (`RaveRigSession.luau:401-409`) | `event` hard-coded false (`VenueHeadLevels.luau:174`), though the stadium has its own event (brief 42 answer 50) | MISSING | A stadium event fills the floor and changes the music; the lights don't go up a gear |
| Pars (room wash) | `ClubRigPars.pars` | 24 drum washes (`StadiumFixtures.write`, `VenueRigSession.luau:555`) | SAME (item 41) | Drum washes light with the show |
| Strobes | Fire on drops (`ClubRigPars.strobes`) and on `room.strobe` (`ClubRigLook.luau:77-78`); `Families.Strobes` on (`Kit.luau:7855`) | No Strobe family in `SeoulShowPlan` (72 Head, 72 Laser, 30 LedStrip, 24 LedBar, 24 Wash, 10 Reveal, 8 Haze, 124 Speaker); `room.strobe` unread. `b2-46-cues` adds only the STAFF burst, on the heads | MISSING | No strobe hit on any drop |
| Wash colour (one colour at a time) | `RoomWash`, `ClubRigLook` | `RoomWash` into `VenueColours` (`VenueRigSession.luau:548-550`) | SAME | Same blue, violet, red logic |
| LED walls | `ClubRigLed.walls` | Overhead strips and tower lines through `ClubRigLed.show` (`StadiumStrips.luau`) | SAME (items 36, 47) | Strips animate and tint |
| LED bars | LED wall path | 24 bars on the strips' path (`SeoulRoom.fixtures`) | SAME (item 36) | Bars animate |
| LED strips and bars: colour share | Accent shares | Same `accentShares`, about 22% coloured by the director's count | IN-FLIGHT (item 49, recorded, no branch found) | Strips read whiter |
| LED level source | Live loudness through ClubRig's analyser (`ClubRigLevels`), so the lift follows the kick | `VenueLevel.step` of `frame.energy`, a per-section value (`VenueRigSession.luau:552`) | PARTIAL | Strips move through their patterns but lift by section, not on each hit |
| Console LED faces | `LedFace`, a wall on the console (`RaveBuses.luau` `LED.Face`) | 10 platform reveals animate (`SeoulRoom.keys`). The consoles' screens are static `LedWhite` parts (`context/seoul_stadium_stage.py:109`) with no fixture row | PARTIAL | The counters' fronts play; the gear's screens never change |
| Glass lines | `ClubRigLed.glass` | `led.Glass = {}` (`SeoulRoom.luau:190`); the towers' lines fill the role as LED domains | SAME | Tower lines play with the show |
| Door leak | `ClubRigLed.leak`, light under the flush door | `led.Leak = {}` (`SeoulRoom.luau:190`); no such door | N/A | Nothing |
| VIP inlay | `ClubRigInlay` | No inlay, no vip fixture (`SeoulRoom.luau:27-28`) | N/A | Nothing |
| Halo and corona | `RaveRigLoop`, `HaloShow` on the arch frames | No halo. Ring strips take the arch frames as LED domains | SAME | Rings play the arch fields |
| Light cast from LED parts | Corona lights, wall lights | "these have none" (`VenueRigSession.luau:63`): strips are drawn only | N/A | Strips don't light what's near them (they have no lights built) |
| Arch fields | `ArchFields` over the halo's domains | `ArchFields` over `SeoulRoom.domainsOf`; rings, paths, bars, reveals | SAME | Same fields |
| Lasers: motion | Sweep and pitch through `LaserAims` | Yaw only; y unread (`LaserFan.luau:20-21`) | IN-FLIGHT (item 39, `b2-46-rows`, `b2-46-scan`) | Lasers stay in a fixed cone until it lands |
| Lasers: colour | Accent roles | `VenueColours.ray`; `a48a273c` adds mostly colour | IN-FLIGHT (item 46, `b2-46-rows`; main has its brightness only, `94213610`) | Mostly white until it lands |
| Lasers: Rave and Event looks | `L.LaserT`, `LaserBrightness`, `LaserWidth`, `SweepScale` (`RaveRigRoom.luau:274-281`) | Always `RoomClub` (`VenueRigSession.luau:201-215`), also on `b2-46-scan` | MISSING | Hard tracks and events get the same laser weight and sweep as a club track |
| Lasers in BASELINE phrases | At Club `LaserAims.writeClub` and ClubRig's fan on bursts, at Rave `LaserAims.write` (`RaveRigSession.luau:328, 335`) | Dark: `VenueStep.lasers` gives nil, `LaserFan.dark` (`StadiumRig.luau:326-331`); the same on `b2-46-scan` | MISSING | Lasers go out for whole phrases where ECLIPSE's keep firing |
| Laser hit test and stops | `LaserSystem` | `LaserSystem` with `StadiumLaserStops` | SAME (brief 46 items 3, 6, 10, 11) | Beams stop at roof and towers |
| Laser lens follows its beams | `LaserSystem` lens colour and level (`RaveRig.client.luau:46-51`) | `LaserFan.luau:5` "No lens writes", also on `b2-46-scan`; brief 46 item 11 lists the lens under the one system | MISSING | Up close, projector lenses stay as built while beams fire |
| Haze: density | `RoomHaze` zones on scene presets | `StadiumHaze`, thin plus energy | DIFFERENT-BY-DECISION (brief 44 answers 6, 8) | Haze thickens with energy, not by scene |
| Haze: colour | Takes the accent toned from white, with accent patches (`ClubRigHaze.luau`) | Fixed `Kit.LightColorLed` (`StadiumHaze.luau:96`; `Kit.luau` hanmadang `Haze.Color`). Brief 44 settles density and level, not colour; cabinets and puffs do tone (`StadiumFixtures.write`) | PARTIAL | The bowl's haze stays white while everything else takes colour |
| Haze cabinets | `RaveRigHaze`, machines | 8 cabinets (`StadiumFixtures`) | SAME (item 41) | Cabinets run |
| Puffs on drops and scenes | `RaveRigHaze.puff` | `StadiumBlasts.frame` over `frame.puffs` from every fog point | SAME (item 37) | Fog puffs |
| CO2 jets | `ClubBlasts`, `RoomBlasts` | Same modules, 18 jets (`StadiumBlastsPlan`) | SAME (item 37) | Jets fire on big moments |
| Confetti | Event peaks | Same gates, the stadium's own event (`StadiumBlasts`) | SAME (item 37) | Confetti on event peaks |
| Sparks | "ECLIPSE has no sparks" (`EclipseRoom.luau:13`) | "no sparks" (`SeoulRoom.luau:23`) | SAME | Neither has them |
| DJ front light | `RaveRigDj.drive` (`RaveRigSession.luau:276`) | No DJ light driven; only task strips | MISSING | DJs aren't picked out; the accent never reaches them |
| Rig cues Scan and Hold | ClubRig reads them; `ClubLightsRig` never sets them | None | N/A | Nothing, unused in both |

## DJ features

| Feature | ECLIPSE | Stadium, with file and line | Verdict | A player notices |
|---|---|---|---|---|
| DJ cast and looks | Hina, B2B pair | Seven festival looks (`Kit.luau` `STADIUM_CAST`) | DIFFERENT-BY-DECISION (brief 42 answers 33, 41) | Different DJs |
| DJ placement | One booth, handovers | Counters, 4 on stage, swaps | DIFFERENT-BY-DECISION (brief 42 answer 33; brief 46 item 25) | Four DJs round the ring |
| Server act on the beat | `ClubLifeDj.djLoop`, ClubDance | `VenueDance.enlist`, `perform` on `ShowBeatDjs` (`VenueStage.luau:26`) | SAME (items 22, 40) | They dance on the beat |
| Gear animations | `DjGear.client`: mix into `NextStart`, fader and EQ, filter through builds, drop action, idle chain, crate dig, upcoming DJ's prep | `DjGear.client.luau:48` reads `ClubLife`; `:302` `ClubBeatPlace.source(VenueNames.Default)`; `:536` the crowd folder of ClubLife alone. The stadium's consoles are built with two media players and a mixer (`context/seoul_stadium_stage.py:19`). On no branch | MISSING | DJs never touch the gear: no mix, no filter twist, no hit on the drop |
| Hype drop move | `ClubLifeMusic` drop listener | `VenueDjs.luau:406-417`, `VenueDance.dropMove` | SAME | Hype DJs react on drops |
| Headliner's hands-up | `ClubShake`, `DjHandsUp` | Per venue (`ClubShake.client.luau:143`) | SAME (item 42) | Hands up on peaks |
| DJ lines | `ClubLifeSpeech.hype` and `setEnd` (`ClubLifeMusic.luau:60`, `ClubLifeBooth.luau:108`) | No speech in `VenueStage` or `VenueDjs` | MISSING | Stadium DJs never say a line |
| B2B at events | Two more DJs walk in, handovers | Own swaps; no event trio | DIFFERENT-BY-DECISION (brief 42 answer 33; brief 46 item 25) | No extra DJs at a stadium event |
| Entrance | Service lift, scripted legs | Stairs and green room (`DjSwapWalk`, `DjSwapRoute`) | DIFFERENT-BY-DECISION (brief 46 items 25, 27) | DJs swap by the stairs |
| Guest sets, celebrity DJ | `GuestSet`, `ClubLifeGuest`, ECLIPSE's booth only | None | MISSING | No star plays the stadium. No answer asks for it |

## Crowd

| Feature | ECLIPSE | Stadium, with file and line | Verdict | A player notices |
|---|---|---|---|---|
| Crowd level and counts | `ClubLifeLevel`, AUTO and staff | `VenueCrowd`, 60, 90, 120 (`Kit.luau` hanmadang `Crowd.Counts`) | SAME (brief 42 answers 32, 34, 50) | Crowd follows the level |
| Looks | Black club wear | `SeoulLookData`, 24 festival looks | DIFFERENT-BY-DECISION (brief 42 answer 42) | Casual festival wear |
| Dance on the beat, moves, drop lift | `ClubDance` | Same controller through `VenueDance`; `ShowBeat` true (`Kit.luau:7385-7389`, hanmadang `:8416`) | SAME (item 40) | On the beat |
| Crowd moments and pairs | `DanceCrowd` | Same controller (`VenueStage.luau:16-17`) | SAME (item 40) | Moments happen |
| Clubbers' move weights | `ClubberShare` | `VenueDance.luau:161` | SAME | Same mix |
| Held glowsticks | `ClubDance.sticks` | Same shares (`VenueStage.luau:17`) | SAME | Sticks held |
| Beat bounce | `DanceBounce` | Per venue (`DanceBounce.client.luau:90, 179-189`) | SAME (item 42) | Hard tracks bounce |
| Glowstick colour follows the room | `StickColor`: sticks take the wash inside the club, own colour outside (brief 27) | `StickColor.client.luau:62` scans ClubLife's `CrowdFolder` only; `:186` tests ClubLife's `ClubMin`, `ClubMax` only; the wash is written only by `ClubRigLook.luau:164`. The stadium's crowd isn't scanned and a player there counts as outside. Brief 46 item 35 speaks of the wash "in both venues and on glowsticks". On no branch | MISSING | Every stick in the stadium stays purple while the room changes colour |
| Crowd throws sticks on a peak | `ClubLifeDancer.throwOnDrop` (`:486-506`, called `ClubLifeSetup.luau:209`) | No `throwFrom` in `VenueStage`, `VenueDance`, `VenueCrowd` | MISSING | No sticks fly on stadium peaks |
| Drift between spots and shuffle back | `ClubLifeDancer.luau:119, 136-149`: every `DriftGap` a walk to a nearby spot, shuffle back after a push | One walk to one spot (`VenueStage.luau:324`); `VenueDance.step` changes moves only. Brief 42 answer 29 asks for the shared consumers, and nothing decides against drift | MISSING | 120 dancers stand rooted; one pushed off its spot stays there |
| Sit and dance cycle | Dancers go to sit between stints | No seats on the floor; dances until it leaves | DIFFERENT-BY-DECISION (brief 42 answer 29: "dancers onto the floor") | Nobody sits |
| VIP floor | `VipDancers` | No VIP | N/A | Nothing |
| House guest parties | `Life` sends parties (`npc/Machine.luau:48` `club`) | No party routes to the stadium | N/A | Nothing: no tables or service there (item 43 parks the bars) |
| Arrivals out of sight, exits | `ClubLifeExit`, lift front | `CrowdFlow`, entrances and exits | SAME | People walk in and out |

## Player features

| Feature | ECLIPSE | Stadium, with file and line | Verdict | A player notices |
|---|---|---|---|---|
| Emotes and wheel | Global | No venue read in `Emotes.server`, `EmoteWheel` | SAME | Same |
| Dances follow the venue's beat | `DancePlay` | `venue.beat`, `venue.music` (`DanceHud.client.luau:143-150`) | SAME (item 42) | On the stadium's beat |
| DANCE HUD, shake slider | `DanceHud` | `inClub` is any venue (`DanceHud.client.luau:135-137, 350`) | SAME (item 42) | Slider shows |
| DANCE HUD breath | Swell on the rig | `DanceHudLook.luau:90` still reads `inClubAttribute` | IN-FLIGHT (item 45, uncommitted in `b3-throw`) | Disc doesn't breathe yet |
| THROW | `ClubThrow` | `ClubThrow.luau:232-242, 298` tests ClubLife's box; `DanceHudLook.luau:199-200` hides the chip | IN-FLIGHT (item 45, uncommitted in `b3-throw`) | No THROW in the stadium yet |
| Glowsticks tool | Global | `ClubStickTool` has no zone check | SAME | Can carry them |
| Camera shake | `ClubShake` | Per venue, `VenueHere` (`ClubShake.client.luau:143`) | SAME (item 42) | Shake on the floor |
| Photo mode | Global | No venue read; composes after the shake | SAME | Same |
| Sprint, updraft | Global | No venue read | SAME | Same |

## Audio

| Feature | ECLIPSE | Stadium, with file and line | Verdict | A player notices |
|---|---|---|---|---|
| Zone music, own shuffle | `Playlists` | Placed zone (`sound/Playlists.luau:27-36`; `Kit.luau:1064`) | SAME (brief 42 answers 25, 40) | Own set |
| Music sync | `MusicSync` by tag | Same tag | SAME | In sync |
| Mixer | `Mixer` over Wires, `MusicTag` | Same; the placed player is tagged and feeds its AudioEmitters (`context/SeoulProductionSound.luau:14`) | SAME | Music slider works |
| Heard from outside | `MusicRooms`: low-pass through doors | 18 emitters on a roll-off (`Kit.luau:1067-1078`) | DIFFERENT-BY-DECISION (brief 42 answer 25's own zone; `Kit.Sound.Placed`) | Fades across the plaza |
| Crowd murmur | `Kit.Sound.Walla.zones` has no ECLIPSE (`Kit.luau:726-728`) | None | SAME | Neither has one |
| Crowd cheers | No cheer sound on drops in `studio/sound`; "cheer" is only an emote | None | SAME | Neither has them |
| Footsteps | Material groups | `BlackStone` Slate, `Stone` Limestone (`KitPalette.luau:16, 21`), both in `Crisp` (`Kit.luau:842`) | SAME | Crisp on the floor |
| Weather sound indoors | `Eclipse` area: thunder `REACH.None` (`sound/client/WeatherSoundConfig.luau:100`) | No stadium area, so `outside`: thunder full (`:102`), wet steps `outside = true` with a 30-stud roof ray (`:132-133`) that can't reach a roof at 180-plus | PARTIAL | Full thunder and wet-sounding steps on the dry floor under the roof |

## STAFF controls

| Feature | ECLIPSE | Stadium, with file and line | Verdict | A player notices |
|---|---|---|---|---|
| MUSIC section | `PanelMusic` | Zone `Hanmadang`, label STADIUM (`Kit.luau:1105-1106`) | SAME (brief 42 answer 34) | Own row |
| CROWD row | `PanelCrowd` | `PanelVenueCrowd`, AUTO OFF LOW NIGHT FULL | SAME (brief 42 answers 34, 50) | Own row |
| EVENT | House event | Own event (`Sky.server.luau:148-149`) | DIFFERENT-BY-DECISION (brief 42 answer 50) | Separate control |
| FOG BLAST, CONFETTI | `ClubLights` | Goes to the venue the staff stands in (`club/ClubLights.luau:108`) | SAME (item 37) | Fires at the venue |
| BLACKOUT, STROBE, SWEEP, AUTO | `ClubLightsRig` | "every other kind has no stadium receiver" (`club/ClubLights.luau:11`) | IN-FLIGHT (item 38, `b2-46-cues`) | Pressed in the stadium, they fire in ECLIPSE until it lands |
| Forced scene | `show.forcedScene` | `VenueRigSession.luau:531-536` | SAME | Play runs only |
| VISIT row | `PanelVisit`, ECLIPSE's guest set | ECLIPSE only | N/A | Follows the guest-set row |

## Events

| Feature | ECLIPSE | Stadium, with file and line | Verdict | A player notices |
|---|---|---|---|---|
| Event nights | Every third night | Never touch the stadium (`Sky.server.luau:150`) | DIFFERENT-BY-DECISION (brief 42 answer 50) | Stadium stays as staff set it |
| Scenes, Supernova | `ScenePlan`, `SceneRules` | Same core | SAME | Supernova plays |
| Event music, crowd | Party list, full club | Own event: its party list, FULL under AUTO | SAME (brief 42 answer 50) | Event fills it |
| MOON EVENTS tab | House event, schedule, crowd | `MoonEventsTab.luau:51` reads `SkyEvent.on`; `:61` `Kit.Npc.Crowd`'s attribute. A stadium event doesn't show | PARTIAL | The tab says OFF while the stadium has its event |

## Food, drink, seating

| Feature | ECLIPSE | Stadium, with file and line | Verdict | A player notices |
|---|---|---|---|---|
| Bar and tablet ordering | Place `Eclipse` (`Kit.luau:12131-12132`) | No place | DIFFERENT-BY-DECISION (brief 46 item 43, parked) | No ordering at the sky bars |
| Holding a drink while dancing | `GlassHold.wants` with `inClub` | Any venue (`DanceHud.client.luau:135-137`) | SAME | Works |
| Sit prompts | `SeatPrompts` | `DalbitSeoul` is a seat root (`Kit.luau:11285`) | SAME | Built seats sit |
| Tablets | Tablet places | None | N/A | Follows the ordering row |

## Lifts, doors, signs, loading, teleports

| Feature | ECLIPSE | Stadium, with file and line | Verdict | A player notices |
|---|---|---|---|---|
| Lifts | `Kit.Lifts` banks | Towers and below through `SeoulBanks` | SAME | Lifts run |
| Stage lift | n/a | Removed | DIFFERENT-BY-DECISION (brief 46 item 27) | Stairs only |
| Swing doors | `Walls.swing`, `DoorSwing` | Same through `context/SeoulRows.luau:368` | SAME | Doors swing |
| Crowd holding doors | `ClubLifeDoors`, `DoorHold` | Green room's door held for a swap (`VenueStage.luau:528-559`) | SAME | Door opens for the DJ |
| Signs and displays | Kit.Display rows | `SeoulRows` signs read Kit.Display fonts (`context/SeoulRowsRead.luau:594`) | SAME | House look |
| VISIT stamp | `Kit.Profile.VisitAreas` includes `Eclipse` | No stadium area (`Kit.luau:9805`) | PARTIAL | The profile's VISIT doesn't count the stadium |
| Loading screen | `studio/first` | No venue read in either; lazy show data | SAME | Same |
| Staff teleports | Moonlight floors | Towers, Below, the pit stop (`sky/SkyTeleports.luau`; `context/seoul_below_base.py:227`) | SAME (brief 46 item 28) | Chips there |

## Reduced motion and settings

| Feature | ECLIPSE | Stadium, with file and line | Verdict | A player notices |
|---|---|---|---|---|
| Heads | Steady glow | `VenueHeadLevels.luau:167-171` (calm holds the Glow), comfort (`VenueRigSession.luau:527-529`) | SAME | Nothing flashes |
| Strips and bars | Steady | `STILL_TIME`, steady (`VenueRigSession.luau:439`) | SAME | Still |
| Washes, cabinets | Low | `StadiumFixtures.write` calm | SAME | Low |
| Blasts | `ReduceShare` | Same (`StadiumBlasts` header) | SAME | Reduced |
| Shake | Scale 0 | Same script | SAME | None |
| Haze | Breathes with the swell | Eases with energy, no calm input (`VenueRigSession.luau:543`), no flash | SAME | Slow change either way |

## What I verified

- `git archive origin/main` at a5f54020, read from that tree. `git diff --stat 85b7e290 a5f54020` shows only the brief.
- Fixture families, a count over `SeoulShowPlan.luau`: 72 Head, 72 Laser, 30 LedStrip, 24 LedBar, 24 Wash, 10 Reveal, 8 Haze,
  124 Speaker, and no Strobe or Par family.
- Greps across `club`, `player`, `sound`, `sky`, `npc`, `first`, `lifts`, `display` and `services` for
  `VenueNames.Default`, `ClubNames.Inst.ClubLife`, `ClubFixtures`, `CrowdFolder`, `clubBox`, `ClubMin`, `throwFrom`,
  `Speech`, `RaveRigDj` and each frame and bus field, then read each hit's module.
- Branches: `git log origin/main..<branch>` and `git show <branch>:<file>` for `b2-46-cues`, `b2-46-rows`, `b2-46-scan`. No
  commit on an in-flight branch changes `DjGear`, `StickColor` or `RaveRigDj`. `ClubLifeDancer` and `VenueHeadLevels` appear only in
  `bfa37680`, a test-split merge whose tree matches a5f54020 for both files. `git log --all` on
  `ClubThrow.luau` has nothing new; `git status` in the `k-bbq-roblox-b3-throw` worktree shows item 45's edits uncommitted.
- Corrections to the earlier sweep (`2026-11-06-undelivered-promises.md`): its findings 1, 2 and 4 are delivered at this sha,
  except THROW, the breath, the Event level and the gaps above.
- `stadium_render` offline on the pinned export, with its header's command: exit 0, ALL PASS. It covers the renderer's wiring
  (including washes, cabinets, strips and blasts), not whether a player sees it.

## What I couldn't trace

- **Anything in Play:** no Studio, by the brief. Every "a player notices" is a reading of the code.
- **How often BASELINE plays in the stadium:** the plan is compiled per track, so the share of phrases with dark lasers is
  unknown. The code path is verified.
- **Prepared events and puffs for the stadium's tracks:** `PreparedNumerics` is excluded. I read `VenueShow`'s source for them,
  not the data, and `HanmadangStadiumRave.luau` holds no literal jet rows, so I can't say how many fire per track.
- **The rain bed under the roof:** thunder and wet steps are verified; I didn't trace `Kit.Sound.Rain`'s faders against
  `DryZone`.
- **NPC ray exclusions:** `Kit.Seats.BodyFolders` (`Kit.luau:11310`) lacks `HanmadangCrowd`, while `VenueRigSession.bodiesOf` adds
  it for beams. I didn't trace `NpcCast` far enough to give a failure, so it isn't a finding.
- **The sky bars' seats and signs row by row**, and the one-row and margin rule on Seoul's signs: not compared to `Kit.Display`
  beyond the font check. The middle dot "·" appears only in test and stub files in `studio/`, no game text.
- **`b3-rave`, `b3-words`:** test and wording work by their subjects; not read for parity.
