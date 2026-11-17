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

- Item 4 (confirm the cause), 2026-11-16: two read-only Plays in MOONLIGHT (the first stopped on my height error: the
  park's slab is world Y ~1, the ceiling's beam undersides Y 88; heights "2,001" are above the street at Y -2,000). The
  rerun measured but its captures rendered blank. Sunset's sun is 0.7 degrees up (direction -0.970, 0.013, 0.242), so it
  can't strike the beams' undersides directly, and rays toward it meet other beams. Every park light is Enabled at night
  (34 bollards 0.6/10, 47 uplights 1/36, 8 lanterns, 11 steps, 89 Soffits 0.6/52 always on, all 255,196,140); the oak
  beams are Wood (150,104,58). Cause unconfirmed; the candidates are the sunset sky's diffuse and outdoor-ambient light
  and the always-on Soffits. Views that work: A camera (1325.5, 10, -288.9) at (1356.3, 87, -340.3); B (1218.3, 12,
  -236.5) at (1388.0, 30, -344.6); C (1621.3, 40, -286.5) at (1352.0, 5, -342.9). The cue is SkySync's Cue attribute.
- Survey (2026-11-16): hall and park are one volume (J's inner volume, slab 2,001 to the ceiling, MOONLIGHT's plate
  inside, J frame x -227..227, z -161..161; world through Kit.Building's yaw). The park already has night-only lights
  through Kit.Atmosphere.DayNight: 34 GardenBollard, 47 GardenUplight (15 under trees), 8 GardenLantern, 11
  GardenStep; the ceiling's hidden light is 28 hall + 61 junction Kit.Light.Soffit, always on and shared. A zone part
  comes from an Interiors row (`seoul-core` writer `interior`, as the lift lobbies' `Hook::LiftLobby`); the hall has no
  zone hook yet.
- Agreed: lasers, a `Park` entry with AmbientScale over 1 and Scale on Lighting (Brightness, the Environment scales);
  sky-car, add to Kit.luau in place with plain Kit.Hall values, gust lands first.

- Item 4 result (third MOONLIGHT Play, 2026-11-16, captures under docs/gust79-captures/, local only): the orange,
  slatted ceiling is the always-on Soffit SurfaceLights over the park (0.6/52, shadows on): at sunset, switching them
  off removed the flood and the slat shadows, while zeroing the sky's diffuse, cutting the outdoor ambient and the sun
  (Brightness 0) changed nothing; the night view A looks the same as sunset. Not the low sun: stopped for the user's
  decision. Tuning seen: ambient x2 with exposure +0.3 and night garden lights (bollard 1.5/16, uplight 2/48, lantern
  1.5/18, step 1/8) give a lit evening garden from view C; noon reads as an even atrium; sunset needed ambient x3.5 with
  the sun halved; the pond is flat black in every view; Soffits 1.2 make the ceiling worse, 0.3 still orange and slatted.
  Captures work with the Studio window in front, camera set Scriptable, 2.5 s, screen_capture with no camera argument.

## Open items

- gust-hall's open items 1 to 5 (`gust-hall.md`).
