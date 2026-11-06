# Stadium gaps: the combined list (2026-11-06)

Four methods, one list. Sources, all in this folder:
- `2026-11-06-stadium-gaps-answers.md`: a row for all 336 items in briefs 42 to 46 and the venue items of 41, read at 7b5a0c1c.
- `2026-11-06-stadium-gaps-parity.md`: ECLIPSE against the stadium, 106 rows, read at a5f54020.
- `2026-11-06-stadium-gaps-built.md`: every built kind and attribute, and a visitor's walk, read at 7b5a0c1c.
- `2026-11-06-stadium-gaps-census.md`: what changed in Play, 246 families over 6 scenes, before the laser rig 2d6c1cfc.

Everything but the census comes from reading code and offline runs. The census measures change, not whether a look is right. This
list isn't proof of completeness: a look can be wrong while every row here passes.

## Why these keep appearing

A rig with no ClubRig script runs `VenueRigSession`, not `RaveRigSession` (`studio/club/client/RaveRig.client.luau:200-211`). It's a
separate renderer, so a feature reaches the stadium only when someone wires it. Show outputs nobody reads for the stadium fail silently.

## Show behaviour
- Glowsticks stay purple; brief 46 item 35 promised them the blue, and the crowd isn't scanned (`StickColor.client.luau:31,62,186`).
- No strobes on drops: `room.strobe` has no reader, and the 24 LedBar ClubStrobe lights never fire (`VenueRigSession.luau`, census).
- No special moments (circle, fan, eight) on peak drops (`VenueHeadLevels.luau:56,177`).
- The show level ignores the stadium's event (`VenueHeadLevels.luau:174`).
- Laser looks ignore Rave and Event levels: hard tracks get a club track's weight and sweep (`VenueRigSession.luau:201-215`).
- Head flashes land softer: level held to 1, no FlashBoost (`FixturePose.luau:93-94`).
- Lasers dark in BASELINE phrases (`StadiumRig.luau:326-331`). BASELINE's share is unmeasured; an earlier survey had about 9% of time dark.
- Supernova washes the view to near white in the census's captures (`docs/46-captures/census-supernova-*.jpg`), before item 49.

## Lit parts that never respond
- 180 white Neon points stay lit through dark scenes: 72 head lenses, 72 head Displays, 24 monitor lenses, 12 sensor lenses.
- 72 laser lenses never follow their beams (brief 46 item 11 lists it; `LaserFan.luau:5`).
- 139 roof uplights and 51 terrace bollards stay lit at noon, though answer 126 says "glows at night".

## DJs and crowd
- DJ gear doesn't animate: no mix, filter twist or drop action; screens are static (`DjGear.client.luau:48,302,536`).
- No DJ front light (`RaveRigSession.luau:276`).
- 120 dancers stand rooted, with no drift or push-back (`club/VenueStage.luau:324`).
- The crowd doesn't throw on peaks (`club/ClubLifeDancer.luau:486-506`).

## Smaller
- Bowl haze stays white while cabinets and puffs tone (`StadiumHaze.luau:96`).
- LED lift follows section energy, not each hit (`VenueRigSession.luau:552`).
- Full thunder and wet steps under the roof (`sound/client/WeatherSoundConfig.luau:100,102,132-133`).
- MOON EVENTS tab shows OFF during a stadium event (`player/client/MoonEventsTab.luau:51,61`).
- VISIT stamp has no stadium area (`build/Kit.luau:9805`).
- The stadium has no off switches of its own: `Show = CL.Show` is ECLIPSE's table (`build/Kit.luau:8414`).

## Open pending the user's look
- Floor pool: no pool visible in the census's frames. `PatchT` 0.7 and `PatchHaloT` 0.88 came from the director's go, not a user answer.
- Moving heads on the roof (brief 42 answers 126 and 140): the user decides after seeing the lasers there (item 39).
- Ladder climbing: only Play can show it.

## Parked or ideas (not defects)
- Parked by the user: sky bars taking orders (item 43). Sky floors also have no NPCs or music.
- Ideas no answer asks for: guest sets and celebrity DJs, food, public toilets, concourse seats, a route to the roof, walkers and cars on
  the approach, visible staff, big screens (the design notes say to avoid relying on them; `CityScreens` is a working pattern).

## Unread data, no player effect
12 of 22 attribute or tag names have no runtime reader, including brief 42 answer 39's `SourceObjectId`, `SemanticGroup`, `ComponentType`
and `PlacementGroup`. See the built report.
