# Brief 80: the sky car's HEIGHT readout

## The user's report (2026-11-16)

"There's currently an existing bug where the sky car height readout seems stuck at 240m. I suspect it may be related to
game part streaming in Roblox"

## Owner

Interviewed by the interviewer session for the director (k-bbq-roblox-4e). Area: the player sky car's pilot HUD and
flight readout (brief 69; `ReplicatedStorage.DalbitSkyCar`: SkyCarProbe, SkyCarPilot, SkyCarFlight, SkyCarPilotHudView,
SkyCarHudPanel), builder sky-car.

## The cause (the interviewer's reading of the code, not reproduced in Play)

- The client's height is a ray straight down from Root (`SkyCarProbe`, line ~114), `Kit.SkyCar.Flight.HeightProbe`
  (800 studs) long; with no hit it returns `HeightProbe` itself.
- The HUD turns studs to metres at `MetersPerStud` 0.3 (`Kit.ClubLife.Show.MetersPerStud`, read by the sky car's
  screen values), so a miss reads 800 x 0.3 = 240 m.
- A miss happens whenever nothing collidable lies within 800 studs below the client's copy of the world: over open air
  at junction height (about 2,000 studs over the street) the street is out of reach, and with streaming the surface
  below may simply not be streamed in on the client. Both read as a stuck 240 M.

## The user's answer (2026-11-16)

1. **What HEIGHT shows:** "Altitude above the street (Rec)". HEIGHT is the car's height above street level, from the
   city's published street height (`SkyCarFlightNames.Attr.Street` on the cars' folder, already read into
   `env.street`), with no ray, so streaming cannot break it and it reads true at any height. When a surface below is
   within reach and found, a second line shows the clearance to it (for example 4 M BELOW) for landing; with no hit,
   that line is hidden.

## Build items

2. HEIGHT from Root's height over the street; the clearance line from the existing probe, shown only on a hit. Words
   from Kit (upper case, English, Kit.Display spacing); the clearance line's wording and when it shows are Kit values.
3. The flight logic that reads the client's probe height (the low, stopped and landed flags, `SkyCarFlight.classify`)
   keeps the probe, but a miss must not read as "high above ground" when the ground is merely not streamed: the
   builder checks how streaming affects those flags (for example, near the street the ground is inside the streaming
   radius) and reports; the server's own probe (`SkyCarPilotProbe`, which sees the whole world) stays the authority
   for EXIT and set-down.
4. **The metre scale** (the user, 2026-11-16: "The house's avatar scale" (Rec)): the car's HEIGHT, clearance and speed
   readouts use the house's scale, `Kit.HallGear.StudsPerMetre` (Plan.AVATAR_H over 1.75 m, about 3.14 studs a metre,
   0.318 m a stud), derived from it rather than copied, instead of `Kit.ClubLife.Show.MetersPerStud` (0.3), which the
   stadium's show values keep. Readings rise about 6%.
5. Offline tests for the altitude and the clearance line (hit and miss); a Play check flying from the junction down to
   the street and back, on desktop and a phone, with streaming on: HEIGHT changes smoothly and never sticks.
