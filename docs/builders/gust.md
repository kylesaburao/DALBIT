# gust: GUST's junction storey hall and park, and its light (brief 79)

Started 2026-11-16 by dir4 as gust-hall's successor (gust-hall's file, `gust-hall.md`, keeps that area's history and
open items, which this area now owns). No test place of its own: offline work; Studio is lent by the director.

## The area

- **Owns:** everything `gust-hall.md` owned (J's interior hall and park, brief 66 answer 21; the hall package
  `tools/rs/seoul-facades/src/game/hall/`, its data and `Kit.Hall`), plus brief 79: the park's light (an interior zone
  entry for the park in `Kit.Atmosphere.Interiors`, warm night lights, the ceiling's hidden light).
- **Contacts:** director dir4 (`main`); rust owns `tools/rs` conventions and is porting generators (message it before
  changing `seoul-facades`); sky-car is splitting Kit (message it before touching Kit.Hall or Atmosphere structure);
  lasers owns the Interiors entries it changed for brief 77 (agree a new entry's shape with it).

## Worktrees and branches

- `k-bbq-roblox-gust` on `gust-park-light` (from main 32af5800c): brief 79.
- gust-hall's worktrees are listed in `gust-hall.md`.

## Live state

As `gust-hall.md` "Live state"; brief 79 has nothing live yet.

## In flight (brief 79)

- Item 4 (confirm the cause): the director released one read-only Play in MOONLIGHT (after npc-clock's E check); waiting
  on its go.
- Survey (2026-11-16): hall and park are one volume (J's inner volume, slab 2,001 to the ceiling, MOONLIGHT's plate
  inside, J frame x -227..227, z -161..161; world through Kit.Building's yaw). The park already has night-only lights
  through Kit.Atmosphere.DayNight: 34 GardenBollard, 47 GardenUplight (15 under trees), 8 GardenLantern, 11
  GardenStep; the ceiling's hidden light is 28 hall + 61 junction Kit.Light.Soffit, always on and shared. A zone part
  comes from an Interiors row (`seoul-core` writer `interior`, as the lift lobbies' `Hook::LiftLobby`); the hall has no
  zone hook yet.
- Agreed: lasers, a `Park` entry with AmbientScale over 1 and Scale on Lighting (Brightness, the Environment scales);
  sky-car, add to Kit.luau in place with plain Kit.Hall values, gust lands first.

## Open items

- gust-hall's open items 1 to 5 (`gust-hall.md`).
