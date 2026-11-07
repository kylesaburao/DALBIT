# b15: the stadium's look fixes (brief 46 items 34, 56, 69, 78, 83)

Area: the stadium's floor pools, the white on hits, the CO2 jets and the peak puffs, as they read to the eye. Files in play: `Kit.ShowVenues.hanmadang.Beams` (Patch values) and `.Blasts`, `StadiumBlasts`, `StadiumBlastsPlan`, `ClubBlasts`, `VenueColours`. Off limits: `MomentRing` and related (b4), the laser looks (b5, b14), Bloom, Palette, Lighting. Earlier state: `b6-club.md`, `b6-cones.md`.

Worktree: `<session scratchpad>/b15/wt`, branch `b15-looks`.

## Live on main
- Item 83: `PatchT` 0.45 (c949aca4). The compiler doesn't read it. Not seen in Play at this value.

## Findings, read offline at main 7e37ec5e (a probe over RoomShow.evaluate and the real VenueColours and RoomWash)
- Heads, cones and pools share one colour, `VenueColours.head`: white while any lit ray is impact_white, else the wash. PeakTime's heads are white 3.4% of the time, BigRoom's 2.8%, longest run 0.583 s. A white wash can't occur.
- `b12v-pool-eye.jpg` (BigRoom, paused at 110.00) is a correct white hit, 40 lit white rays, held by the Pause.
- `b12u-low.jpg` and the blob at PeakTime 101.71 aren't a head colour (no hit at either time, accent_a) and no jet fires near either (today's jets at 224.63 and 239.40, the show's own events none). The leading source is the stadium's peak puff: 48 puffs from each of the 18 points, 24 to 48 studs across, additive (the `Haze.Emission` 1), life 8 to 16 s, fading in over a quarter of it. It hasn't been isolated live.
- Jets: 10 on the parapet ring (r 39.27 by `Blasts.ParapetR`, about 25 studs apart along it), 8 at r 175.5. The forced raised capture `b12v-jets.jpg` keeps a glow that the forced floor capture `b12v-jets-eye.jpg` doesn't; whether jets or puffs make it is open.

## Open
- One Play run to isolate puffs and jets, awaiting the director's release.
- Candidate, not made: stadium-own `Blasts.Fog` values for the puff (Emission, Burst), read in `StadiumBlasts`. `Rave.Haze` is ECLIPSE's table, and `Haze.Emission` is the ambient cells' too.
