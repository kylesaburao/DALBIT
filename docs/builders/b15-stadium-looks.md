# b15: the stadium's look fixes (brief 46 items 34, 56, 69, 78, 83)

Area: the stadium's floor pools, the white on hits, the CO2 jets and the peak puffs, as they read to the eye. Files in play: `Kit.ShowVenues.hanmadang.Beams` (Patch values) and `.Blasts`, `StadiumBlasts`, `StadiumBlastsPlan`, `ClubBlasts`, `VenueColours`. Off limits: `MomentRing` and related (b4), the laser looks (b5, b14), Bloom, Palette, Lighting. Earlier state: `b6-club.md`, `b6-cones.md`.

Closed: no worktree.

## Live on main
- Item 83: `PatchT` 0.45 (c949aca4). The show compiler and the movement data don't read it; the client does, at runtime (`VenueBeams`, `RigStadiumSetup`, `StadiumCones`).
- Item 78's puff: `Rave.Haze.Emission` on the puff emitter and `Blasts.Fog.PuffShare` 0.5 (4af479cf). In Play X, forced and at a real peak, no white core and the far side stays visible.

## Findings, read offline at main 7e37ec5e (a probe over RoomShow.evaluate and the real VenueColours and RoomWash)
- Heads, cones and pools share one colour, `VenueColours.head`: white while any lit ray is impact_white, else the wash. PeakTime's heads are white 3.4% of the time, BigRoom's 2.8%, longest run 0.583 s. A white wash can't occur.
- `b12v-pool-eye.jpg` (BigRoom, paused at 110.00) is a correct white hit, 40 lit white rays, held by the Pause.
- `b12u-low.jpg` and the blob at PeakTime 101.71 aren't a head colour (no hit at either time, accent_a) and no jet fires near either (today's jets at 224.63 and 239.40, the show's own events none). The leading source is the stadium's peak puff: 48 puffs from each of the 18 points, 24 to 48 studs across, additive (the `Haze.Emission` 1), life 8 to 16 s, fading in over a quarter of it. It hasn't been isolated live.
- Jets: 10 on the parapet ring (r 39.27 by `Blasts.ParapetR`, about 25 studs apart along it), 8 at r 175.5. The forced raised capture `b12v-jets.jpg` keeps a glow that the forced floor capture `b12v-jets-eye.jpg` doesn't; whether jets or puffs make it is open.

## Play W, MOONLIGHT, song paused, captures local in `docs/46-captures/b12w-*`
- Puffs alone at a peak's count make the white-violet glow over the stage, from about 3 s after the force until before 22 s. A floor view at 10.8 s washes out the far side and leaves the stage a silhouette.
- Jets alone, three or four forces: no glow, and no columns seen from either view, at ages 2.0 and 1.2 s. Whether the jets were showing wasn't read.
- `LightEmission` 0.3 on the puffs: no white, a violet haze, but about 65% of the frame across from the floor. The sky had darkened by then, so those captures aren't like for like.

## Closed (the user asked to close this up)
- Item 78's jets: `Blasts.Co2` `Size` {2, 8}, `Brightness` 1, `LightInfluence` 0.2, and `Rate` is ECLIPSE's (cf2567b0). In a Play run stopped early: 18 of 18 on at `Rate` 90, no columns from the raised view and four small puffs on the stage wall from the floor (reported by the playtest; images not opened).
- Item 83: a floor pool at a full level was never captured. The closest read was T 0.648, a faint red wash at night.
- The moment stays as it is, by the user's choice.
