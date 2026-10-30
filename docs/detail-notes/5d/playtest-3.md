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

## Play-test 4 results (2026-10-30)

b3 ran sound tests 1 to 3 (the flush door half). A Sonnet subagent ran the rest in the same Play session, on the
client and server views only, with no Edit writes. The method is the one above. Faders were read on the client and
points are plan (x, y). Afterwards Cue is Cycle, RainCue Auto, no door has HoldOpen, every AudioPlayer is unmuted, and
Studio is back in Edit.

### Sound

| Test | Result | Key numbers |
|---|---|---|
| 1 HWA's field (b3) | Mostly even; 4 low points | −28 to −34 dB at most points. Low: the lower lift lobby −41, A1 −39, the NE room corner −37, the dip (8,225) −42. The lift lobby and A1 are 7 to 9 dB under the median, outside "about 6 dB". BarWalla is about 13 dB under the music (asked: about 7). |
| 2 Club, doors shut (b3) | Pass | All 22 HWA points and UMBRA's 3 points are silent with the character in HWA or UMBRA; the pit reference is as before |
| 3 Flush door (b3) | Pass | Fader 0.79 / 0.53 / 0.27 / 0 / 0 at 0, 8, 16, 24 and 32 studs west; RMS −22, −33, −47, then silent; UMBRA 0 with the flush door open |
| 3 Bookcase, south from (153,79) | Pass | Fader 0.74 / 0.47 / 0.21 / 0 / 0 at 0, 8, 16, 24 and 32; cut-off 2500; RMS −9, −16, −23, silent, silent. The opening is `Door_Bookcase_Eclipse.At`, at plan y 80.8 and Y 5, so 79 is about 1.8 studs (3D) from it, and 1 − 1.8/24 × 0.8 = 0.74 (asked: 0.8 / 0.53 / 0.27) |
| 3 Bookcase open, character in HWA (98,135) | Pass | Club fader 0; all 27 HWA points from test 1 silent |
| 4 One zone per spot | Pass | All 8 DJ spots: Dj 1, Dining 0. All 7 dining spots: Dj 0, Dining 1 (2 s after arriving) |
| 4 Grids | Pass | Character in the hall (68,100): the MusicDining grid is silent everywhere. In north dining (86,200): the MusicDj grid is silent everywhere (grids below) |
| 4 Walks (16 studs/s) | Pass | Hall → north dining at x 60: 1.00 s fade, (60,174) to (60,190). North dining → hall: 1.00 s. Portal → wing at y 111: 0.97 s. Wing → portal: 1.00 s. Dj + Dining is never over 1.00, and the other fader is 0 afterwards |
| 5 No music across floors | Pass | In HWA, UMBRA, the pit and the lower lift lobby: Dj and Dining faders 0; the MusicDj grid at Y 5 is silent (all 100 points), with the character in HWA and then in the lower lift lobby. In the hall and the portal over the pit (176,134): Lower, Umbra and Eclipse faders 0; the MusicLower, MusicUmbra and MusicEclipse grids at Y 25 are silent |
| 6 The stair | Pass, with a lag | Walking down the west flight, the landing and the east flight: Dj + Lower is 1.00 all the way. Dj is 1 down to head Y 19.6, 0.52 at 16.4, 0.20 at 15.8 and 0 from 15.8 on the landing (head Y 15.4 to 15.8, all HWA). The fader follows the head about 0.3 s late (Interval 0.2 s plus a 0.2 s tween) |
| 7 Track change | **Fail (intermittent)** | NextAsset is set 19.7 s before the end. TrackStart is within 6 ms of the last TrackStart + length. The preload is gone within 10 ms of the change. **In 2 of 14 changes, the client's player stopped and stayed silent for the whole track** (see below). The fix is written (MusicSync restarts a stopped player inside its track window) and awaits a Play re-check |

The MusicDj and MusicDining grids (Y 25, each player soloed):

```
x       6  30  54  78 102 126 150 174 198 222
MusicDj, character in the hall (68,100)
y222    .   .   .   .   .   .   .   .   .   .
y198    .   .   .   .   .   .   .   .   .   .
y174  -63 -50 -47 -47 -49 -58   .   .   .   .
y150  -41 -35 -38 -37 -34 -40 -45 -62   .   .
y126  -35 -30 -33 -33 -30 -34 -38 -39 -57   .
y102  -32 -25 -26 -25 -27 -27 -30 -37 -43   .
y 78  -28 -24 -24 -24 -24 -26 -32 -35 -39 -49
y 54  -24 -21 -21 -21 -21 -23 -27 -32 -36 -43
y 30  -22 -20 -19 -19 -20 -22 -26 -31 -35 -41
y  6  -22 -20 -19 -19 -20 -22 -25 -31 -34 -40
MusicDining, character in north dining (86,200)
y222  -58 -42 -41 -45 -42 -46 -53   .   .   .
y198  -50 -37 -37 -44 -37 -38 -48   .   .   .
y174  -60 -45 -45 -52 -44 -44 -61   .   .   .
y150    . -80   .   . -78 -77   .   .   . -57
y126    .   .   .   .   .   .   .   . -65 -33
y102    .   .   .   . -56 -48 -55   . -53 -46
y 78    .   .   . -62 -44 -39 -44   .   . -58
y 54    .   .   . -61 -43 -34 -44 -64   .   .
y 30    .   .   . -96 -52 -47 -57   .   .   .
y  6    .   .   .   .   . -99   .   .   .   .
```

The MusicDining grid with the character in the hall and the MusicDj grid with it in north dining are silent at every
point. MusicDining reads about 9 dB under Play-test 3's grid. That grid was taken on another track, and each track
plays at its own Kit.Sound.Assets volume (DiningQuietJazz is 0.30).

The track changes. "Client" is the zone's player on the one client: IsPlaying 1 s after the TrackStart change.

| Zone, time (server ...) | NextAsset before the end | TrackStart − (last + length) | Client |
|---|---|---|---|
| Dining 516.16 | 19.70 s | +2 ms | Playing. RMS has no silent window: the old track's tail fades to −62 dB and the new one starts at −39 dB within 0.25 s |
| Dj 578.03 | 19.73 s | +6 ms | **Stopped: IsPlaying false, TimePosition 0, silent for 14 s and on.** The server's player was playing at 36.8 s. A client-side `Play()` recovered it at once, with TimePosition within 0.1 s of the server's |
| Umbra 591.58, Eclipse 620.55, Lower 621.31, Dining 681.13, Dj 711.52, Dining 778.72, Umbra 788.98, Dj 845.56, Eclipse 848.44, Lower 975.07, Dining 2041.92 | about 20 s each | under 10 ms | Playing, TimePosition within 0.05 s at +1 s and +3 s |
| Umbra 1991.78 | 20.0 s | under 10 ms | **Stopped: IsPlaying false, TimePosition 0 at +1 s and +3 s, still stopped 99 s later** |

The console shows no "didn't load" warnings.

The likely cause of the failures:

1. `studio/sound/Playlists.luau` lines 110 to 127 start the next track at exactly start + length. `play()`, at lines
   99 to 108, calls `Stop()`, sets the Asset and calls `Play()` in one frame. The server's IsPlaying therefore goes
   true → true, which replicates as no change.
2. The client's copy runs about 0.03 to 0.09 s behind the server. It reaches the old track's end at about the same
   moment and stops itself. When that local stop lands before the new Asset arrives, nothing tells it to play again.
3. `studio/sound/client/MusicSync.client.luau` line 17 returns early when `not player.IsPlaying`, and the TrackStart handler
   (line 46) never calls `Play()`. A stopped client player therefore loads the new asset and stays silent until a
   later change happens to restart it.

Suggested fix: in MusicSync, when TrackStart changes (and on IsReady), call `Play()` if the player is ready and not
playing while the server time is inside the track, then seek. The server could also start each next track a few
hundred ms before the end, so the swap reaches clients before their copy ends. This race may also explain Play-test
3's silent club minute.

### Sky

| Test | Result | Key numbers |
|---|---|---|
| 1 Panel | Pass | Capture: `docs/detail-captures/5d-panel.jpg`. STAFF with 하늘 SKY on the right. TIME has SUNRISE NOON GOLDEN, then SUNSET BLUE NIGHT, then CYCLE across the full 188 px row. RAIN has ON OFF AUTO in one row. Chips are 59 px, and each row is the panel's 188 px content width. No HOLD or RESUME. All 18 texts have TextFits true. The Studio viewport is 1115×331, so UIScale is 0.700, which is MinScale, so this is the phone scale. The panel was opened by setting it Visible, so the disc rim shows its resting colour. The panel is centred on the disc, and its top is 24 px above the GUI inset: at 331 px tall it sits under the top bar. On a short phone viewport it could too |
| 2 Header state | Pass, partly by code | At join, TIME reads Cycle and only CYCLE is lit. After the Night request (the panel's remote), TIME reads Night and only NIGHT is lit. ClockTime eased from 8.40 to 19.25 over 20 s (Night's key) and held. `/sky hold` and `/sky resume`: chat `SendAsync` hung execute_luau, so this was not run live. The remote with "Hold" and "Resume" changed nothing, and the server's command matches only known cues |
| 3 CYCLE rejoins the day | Pass | Shared position 1164.8 s. ClockTime eased from 19.25 to 17.36 over 20 s, then followed the cycle's per-segment linear hour within 0.01 (17.36, 17.40, 17.44, 17.48 at +20 to +26 s). CycleStart is unchanged. No second client, as Play had one |
| 4 Rain (setup only) | Squash correct | With `On`: 18 VelocityParallel emitters at Squash −3 (streak and portal), 54 at 0 → −0.6 (drops) and 9 FacingCamera. Set back to Auto; the rain level reads 0 |
| 5 Sunrise | Pass by eye, two items unjudged | Capture: `docs/detail-captures/5d-day-sunrise-2.jpg` (ClockTime 6.05, Brightness 2.0). A rose and mauve haze, cooler than the sunset capture's gold, not the flat grey of `5d-day-sunrise.jpg`. In this framing the sun sits behind a mullion, so only a small gold glint shows. The cloud deck isn't drawn (particles), so its pink tops can't be judged |

### Console

Only the known `rbxassetid://203785492` lines (not the place's), plus one error from the subagent's own probe
(AssistantCommand). No script errors from the place.

## Track-change re-check (2026-10-30, after the MusicSync fix)

One client, about 650 s watched (Sonnet subagent for b3). MusicSync now restarts a tagged player that isn't playing
while the server clock is inside its track window, then seeks it.

| Check | Result |
|---|---|
| Forced stops (local `Stop()` mid-track, 4 rounds over the 5 zones) | 20 of 20 playing again within 0.5 s (first play 0.005 to 0.011 s after the stop); seek error within the 0.5 s Tolerance, worst −0.35 s |
| Track changes | 14 (12 natural: Dining 3, Umbra 3, Dj 2, Eclipse 2, Lower 2; 2 by `Playlists.skip`); no window over 0.1 s with a player stopped inside its track; error 1.5 s after each change −0.02 to −0.09 s |
| Console | no script errors |

The end-of-track race (the client's copy stopping before the new track's attributes arrive) didn't occur in this run,
so the restart path is shown by the forced stops. Test 7: pass.
