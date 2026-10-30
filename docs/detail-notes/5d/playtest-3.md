# 5d Play-test 3 (b3, 2026-10-30): the day, the SW corner, and the user's sound items

The place was b2's 5c3 swap built from main e73f08f (with the second SW corner speaker). The grids are
AudioListener -> AudioAnalyzer RMS in dB (20 log10 RMS), averaged over 3 s, each source alone (every other
AudioPlayer muted locally), listeners every 24 studs at ear height (main floor Y 25, lower floor Y 5). Columns are plan
x, rows plan y. "." is silent (under -100 dB) or not streamed.

## The day (Lighting test window, Edit; restored, 48 values exact)

- Sunrise 6.000 at bearing 104.00, sunset 18.000 at 256.00, noon altitude 76.00 at 12.00: the path is exactly symmetric
  about noon (`Kit.Atmosphere.Sun`).
- The moon always stands opposite the sun. At the measured moonrise switch (19.20 to 19.23) the moon is already 17.5
  degrees up, so the engine switches the light by the sun's altitude (about -17.5 to -17.9 degrees); that altitude
  recurs at 4.77 to 4.80, the moonset bracket.
- In Play: Noon (Brightness 3, disc 21), Sunset, Night (2000 stars) and Sunrise reach their keys; Brightness is 0 from
  4.77 to 4.80 with the fades either side. Captures: `docs/detail-captures/5d-day-{noon,sunset,night,sunrise}.jpg`.

## ECLIPSE's SW corner with the second speaker (four listeners at once, two 4 s windows)

| Spot | Against the pit centre |
|---|---|
| (150,86) | -2.7 / -3.2 dB |
| (156,99) | -1.0 / -1.2 dB |
| (160,120) | 0.0 / -0.1 dB |

Within the club's 4 dB, and no spot louder than the pit.

## Main floor music (before the hand-over)

```
x       6  30  54  78 102 126 150 174 198 222
MusicDj
y222    .   .   .   .   .   .   .   .   .   .
y198    .   . -89 -78   . -68   .   .   .   .
y174  -57 -47 -44 -44 -46 -54 -68 -84   .   .
y150  -39 -33 -35 -35 -33 -38 -43 -56   .   .
y126  -33 -29 -31 -31 -28 -32 -36 -37 -53   .
y102  -30 -25 -25 -24 -25 -25 -29 -35 -41 -61
y 78  -28 -23 -23 -23 -23 -28 -30 -32 -37 -46
y 54  -23 -21 -20 -20 -20 -22 -28 -30 -34 -41
y 30  -25 -20 -19 -18 -19 -24 -27 -30 -33 -39
y  6  -25 -20 -19 -17 -18 -23 -26 -29 -32 -38
MusicDining
y222  -49 -33 -33 -38 -33 -38 -43   .   .   .
y198  -40 -30 -28 -35 -29 -29 -40   .   .   .
y174  -51 -37 -36 -44 -37 -37 -53   . -95 -74
y150    . -79 -78   . -69 -69   . -75   . -51
y126    .   .   .   .   .   .   . -92 -58 -25
y102    . -59 -76 -69 -46 -40 -48 -97 -47 -39
y 78    . -70 -76 -53 -35 -29 -36 -84   . -53
y 54  -61 -50 -48 -49 -34 -26 -35 -57   .   .
y 30  -61 -49 -46 -46 -42 -38 -49   .   .   .
y  6  -94 -60 -65 -56 -62 -92 -86   . -80   .
```

## Lower floor music (before)

```
x       6  30  54  78 102 126 150 174 198 222
MusicLower (HWA)
y198    .   .   . -79 -42 -40 -71   .   .   .
y174    .   .   . -43 -29 -27 -38   .   .   .
y150    .   .   . -42 -26 -21 -35 -72   .   .
y126    .   .   .   . -30 -36 -47   .   .   .
y102    .   . -64 -31 -19 -20 -32 -76   .   .
y 78    .   .   . -26 -11 -11 -24 -50   .   .
y 54    .   . -51 -24 -11 -11 -23 -51   .   .
y 30    .   .   . -39 -21 -21 -31 -76   .   .
y  6    .   .   . -72 -38 -42 -55   .   .   .
MusicUmbra
y 78    .   .   . -77 -64 -64 -72 -59 -47 -41
y 54    .   .   .   . -67 -61 -38 -29 -27 -28
y 30    .   .   .   . -79 -73 -30 -22 -26 -34
y  6    .   .   .   .   . -72 -32 -26 -31 -56
```

## The club outside ECLIPSE (MusicEclipse alone, both doors shut; before)

The muffle state follows the character, so the grid is taken with it in HWA (Closed: main fader 0.35, bass 0.5), in
UMBRA (the same), and in the pit (Inside: main 1, bass 0) for reference.

```
x       6  30  54  78 102 126 150 174 198 222
character in HWA
y222    .   .   .   . -37 -23 -17 -15 -15 -21
y198    .   .   . -98 -35 -21 -17 -15 -14 -15
y174    .   .   . -81 -29 -22 -20 -13 -11 -14
y150    .   .   . -59 -25 -19 -17 -13 -13 -14
y126    .   .   .   . -31 -22 -12 -11 -12 -16
y102    .   .   . -40 -20 -14 -11 -11 -12 -19
y 78    .   .   . -32 -11 -10 -14 -13 -16 -22
y 54    .   .   . -30 -12 -11 -14 -12 -12 -14
y 30    .   .   . -52 -22 -20 -13  -7 -12 -18
y  6    .   .   .   . -66 -44 -17 -11 -16 -37
character in the pit (reference)
y222    .   .   .   . -41 -15  -7  -7  -6 -17
y198    .   .   . -96 -30 -12  -8  -5  -5  -5
y174    .   .   .   .   . -58 -12  -3  -2  -4
y150    .   .   .   . -59 -26 -10  -4  -3  -4
y126    .   .   .   . -57 -23  -3  -1  -3  -7
y102    .   .   . -62 -23  -7  -2  -2  -2 -10
y 78    .   .   . -49 -18 -10  -6  -4  -9 -19
y 54    .   .   . -94 -30 -17  -9 -15 -25 -47
y 30    .   .   .   . -64 -35 -25 -50 -59   .
y  6    .   .   .   .   .   .   .   .   .   .
```

HWA's lounge (x 102 to 126, y 54 to 102) reads -10 to -14 dB of club with the doors shut, louder than HWA's own music
there, and UMBRA (x 150 to 222, y 6 to 54) -7 to -20 dB: the bass copy's carriers stand at HWA's lounge groups and
UMBRA's chandeliers. The character's position doesn't change the lower floor's listeners much, since the grid's
listeners hear every path.

## Rain

The streak and portal emitters (client, `Camera.Weather`) are VelocityParallel with Squash 3 (Drop: Squash 0 to 0.6).
The user sees the streaks fall horizontally. `screen_capture` in Play draws no particles (a bright 1-stud test emitter
in front of the camera didn't show), so the rain can't be captured.

## Playlists

The club was silent for over a minute in Play, then a new track started: the next track is only probed once the
current one has ended (`studio/sound/Playlists.luau`, `advance`'s `task.delay(length, ...)`), so every change waits for
the load.

## Play-test 4, sky (to run)

Checks for DECISIONS 5d-30 to 5d-32 (branch `5d-sky`), in Play as staff (the owner or a member of group 802018614);
F9 for script errors first.

1. **The panel (capture).** Open the 하늘 SKY disc and capture the panel: STAFF over 하늘 SKY; TIME with SUNRISE NOON
   GOLDEN, then SUNSET BLUE NIGHT, then CYCLE alone across the full row; RAIN with ON OFF AUTO in one row. Every row
   is the panel's width, with no empty column or space on the right; no HOLD or RESUME; no text clipped (also at the
   phone scale).
2. **The header state.** At join TIME's heading reads Cycle and the CYCLE chip is lit. Tap NIGHT: the heading reads
   Night, only NIGHT is lit, and the sky eases there over 20 s and stays. `/sky hold` and `/sky resume` do nothing.
3. **CYCLE rejoins the day.** From the held Night, note the shared position, (GetServerTimeNow() - SkySync's
   CycleStart) % 1200 in the command bar, then tap CYCLE: the sky eases over 20 s to that hour of the automatic day
   (not to Night, not to Golden) and runs on; a second client shows the same hour, and CycleStart has not changed.
4. **The rain by eye** (`screen_capture` draws no particles). `/rain on`: the streaks past the façade and in the
   portal's ends fall as long thin lines, near-vertical with a slight slant toward the east (about 10 degrees past the
   façade, 12 in the portal), not horizontal dashes; the drops on the glass stretch downward as they slide.
5. **The sunrise (capture).** `/sky sunrise`, wait the 20 s ease, and capture from world (228, 27, -130) facing east
   (bearing 104): a rose haze with gold round the sun low in the east, cooler than the sunset capture
   (`docs/detail-captures/5d-day-sunset.jpg`), not flat grey; the cloud deck's tops pink.

## Play-test 4, sound

What b3 measures after merging 5d's sound fixes and rebuilding (DECISIONS 5d-33 to 5d-36). The method is Play-test 3's
(AudioListener -> AudioAnalyzer RMS in dB over 3 s, each source alone with the others muted locally, ear height: main
floor Y 25, lower floor Y 5). MusicRooms sets every music fader on the client by where the character's head is, and a
grid listener hears through those faders, so each grid names where the character stands; read the faders' Volume on
the client alongside (`Building.Sound.Sound_<zone>.<key>Fader`; the club's filter `Sound_Eclipse.MusicEclipseFilter`).
Points are plan (x, y).

1. **HWA's field** (MusicLower alone; the character in HWA at (98, 135)). Every point within about 6 dB of the others
   and around the dining rooms' −26 to −35 (the model's median −29 to −33):
   - glass bar (54, 22), (78, 22); communal grill (60, 190), (100, 190); bar lounge (115, 57), (115, 75), (118, 156);
   - north private rooms (30, 225), (45, 212), (61, 212), (83, 212), (120, 212), (138, 228); west private rooms (20, 88),
     (20, 151), (20, 181);
   - walks and pockets: stair foot (82, 100), west of the core (40, 120), in front of the restrooms (40, 60), beside the
     cross (98, 135), by the flush door (138, 170), by the HWA bookcase (138, 30), the A1 pocket (28, 28), the A2 bay
     (30, 110), north of the west rooms (26, 199); the lower lift lobby (68, 134);
   - the model's one dip, the westmost north room's corner behind column A3 (8, 225): note it.
   Then BarWalla alone at the same points: under the music by about 7 dB everywhere, as even. Listen for phasing
   between neighbouring points (one player on 32 emitters) walking the bar lounge and the communal grill.
2. **The club with its doors shut** (MusicEclipse alone; both doors shut): the character in HWA (98, 135), then in
   UMBRA (190, 45): every HWA point above and UMBRA's (170, 20), (190, 45), (216, 58) silent (under −100 dB), the
   club fader 0. The character in the pit (195, 170): the club as before (reference).
3. **The spill by an open door**: the flush door held open (HoldOpen), the character walking west from its opening
   (145, 170) along y 170, stopping at 0, 8, 16, 24 and 32 studs: the club fader 0.8, 0.53, 0.27, 0 and 0, the cut-off
   2500, the head's RMS falling to silence at 24. The same in UMBRA from the ECLIPSE bookcase (153, 79) walking south.
   With the flush door open and the character in UMBRA, or the bookcase open and the character in HWA: silent.
4. **One music zone at each spot, main floor**: the character at each spot below, 2 s after arriving: exactly one of
   MusicDjFader and MusicDiningFader at 1, the other 0. The DJ: the hall (68, 30), (68, 100), the lift lobby (68, 134),
   the kitchen (20, 150), the restrooms' door (22, 92), core-side dining (121, 155), the portal (172, 120), the
   terrace (162, 64). Dining: north dining (44, 200), (86, 200), (114, 222), south dining (125, 60), (110, 40), the wing
   (220, 120), (220, 40). Then Play-test 3's MusicDj and MusicDining grids, once with the character in the hall
   (68, 100) (MusicDining silent everywhere) and once in north dining (86, 200) (MusicDj silent everywhere). Walk the
   hall into north dining at x 60 and through the wing's door: a 1 s crossfade, no doubled music after it.
5. **No music across the floors** (the director's addition, brief 13 item 16): the character in HWA (98, 135), in
   UMBRA (190, 45), in the pit (195, 170) and in the lower lift lobby (68, 134): MusicDj and MusicDining faders 0, and
   Play-test 3's MusicDj grid taken at the lower floor's Y 5 (x 6 to 222 by y 6 to 222, every 24) silent. The
   mirror: the character in the hall (68, 100) and in the portal over the pit (176, 134): the MusicLower, MusicUmbra
   and MusicEclipse faders 0, and the MusicLower and MusicUmbra grids at Y 25 silent.
6. **The stair**: walk down from the main floor to the lower floor, logging the head's Y with the MusicDj and
   MusicLower faders: the DJ at 1 and HWA at 0 with the head at Y 20 and above, the reverse at Y 16 and below (the
   landing and the lower flight), a straight crossfade between.
7. **A track change with no gap**, per zone: watch the player's attributes on the server. `NextAsset` is set about
   20 s before the end; the next `TrackStart` lands within a frame of the previous TrackStart plus its length; on the
   client the zone's RMS has no silent window over 0.5 s across the change, and MusicSync's preload player (a child of
   MusicSync) is gone once the new track plays. If a track warns "didn't load", the next still starts on time.
