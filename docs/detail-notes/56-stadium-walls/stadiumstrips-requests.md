# Brief 56 items 53 and 57: StadiumStrips changes requested for d1 (b2's files)

Written by w1's implementer M4 against StadiumStrips and RigStadium as of origin/w1-56-wall d5aa8ae0; main has moved since
(brief 57), so the line numbers are indicative. w1 edits neither file.

## Between shows (items 57 and 64): what the towers' lines do, and the StadiumStrips change it needs

Found (READ ONLY, studio/club/client/RigStadium.luau and StadiumStrips.luau): with no music, RigStadium's rest(dt) calls
roomOff -> StadiumStrips.rest(strips), which puts every bound part back at its built Transparency and Color. The
towers' lines (and the forks) are built Neon Tower white (Kit.SeoulTowers.Finish.TowerWhite), so between shows they sit
STEADY at full light, day and night: no breathing, no dusk gating. (With music but no energy step the ring patterns
idle; that is in-show, not between shows.) So item 57's slow breathing from dusk needs new runtime behaviour, and item 64
routes it to d1 first. Not edited.

Proposed change (for d1, then b2 who owns StadiumStrips/RigStadium):
- StadiumStrips.luau, a new call, allocation-free, writing only on a step change:
  ```lua
  --   StadiumStrips.breathe(s, keys, level): between shows, each bound part of a wall whose key is in keys at level
  --     (0 dark to 1 its built light), stepped by look's breath steps: Transparency built + (1 - built) * (1 - level),
  --     written only when the step changes; other parts as rest left them
  function StadiumStrips.breathe(s: Strips, keys: { [string]: boolean }, level: number)
  	for part, b in s.bound do
  		if keys[b.wall.key] == true then
  			local t = b.built + (1 - b.built) * (1 - level)
  			if part.Transparency ~= t then
  				part.Transparency = t
  			end
  		end
  	end
  end
  ```
  (with the level quantised by the caller to Kit's step count, so the compare skips most writes.)
- RigStadium.luau rest(dt): after the once-only block, each frame:
  `if strips ~= nil and deps.dusk() then StadiumStrips.breathe(strips, breathKeys, breath(clock)) end`, and on
  leaving rest (music back) the existing write path takes over; at dawn one StadiumStrips.rest.
  breathKeys: the stadium wall's domain keys (Production.ArchDomains rows with group seoul_show_runs.STADIUM_GROUP,
  i.e. SeoulNames/RoomNames' stadium group), built once in RigStadiumSetup. Whether the towers' own lines breathe too is
  the user's call (item 64 says "uses whatever the show system already does for the towers' lines", and that is
  steady); as proposed only the wall's lines breathe.
  breath(clock): Low + (High - Low) * (0.5 - 0.5 cos(2 pi clock / Period)), on the shared clock (workspace
  DistributedGameTime) so every client breathes together.
  deps.dusk(): the sky's lit rule (sky/client/SkyLit over SkyRead's Sun) at the garden uplights' OnAt hour
  (Kit.Atmosphere.DayNight.kinds.GardenUplight), the same "from dusk" the forks' uplights use; injected by
  RigStadiumSetup so the club code doesn't require sky internals.
- Kit (studio/build, merges with its scripts since no Build reads it): Kit.ShowVenues.hanmadang.Show.Breath =
  { Period, Low, High, Steps }. Values for d1 to propose to the user (I set none).
- Tests: stadium_render_leds (breathe writes only keyed walls, only on a step change, rest restores) and
  stadium_render_session (no music + dusk breathes; no music + day stays built).

## Item 53 (white only): the lines DO change colour in a show today (a second StadiumStrips change for d1)

Found (READ ONLY): StadiumStrips.write ends with writeColours(s, share, accent) (StadiumStrips.luau 444-454), which steps
EVERY held wall's panels toward the accent: RigStadium.stripsWrite passes share = TINT_FULL whenever the frame has a
room row, and accent = VenueColours.stripTint(colours, frame.accent) (VenueColours.luau 177: Kit.LightColorLed's hit
tint on a hit, else the room's accent). The walls are every Tag.Fixture run of the venue, so the towers' lines, the
forks and now the wall's 40 runs all take the show's colours during a show; only with no room row (share nil) do they
keep their built Tower white. So the towers' lines are not "white only" today, and item 53 ("Every line is Tower white,
like the forks and the towers' edges: it pulses and chases, and never changes colour") isn't met by the existing
system. Proposed (for d1, then b2):
```lua
-- deps.white: the wall keys that keep their built colour (level only), nil: none
local function writeColours(s: Strips, share: number?, accent: string?)
	local bound, steps, colours, white = s.bound, s.deps.colorSteps, s.deps.accents, s.deps.white
	for _, wall in s.walls do
		if white == nil or white[wall.key] ~= true then
			for _, q in wall.panels do
				...as today...
			end
		end
	end
end
```
with deps.white built once in RigStadiumSetup from the domain rows whose group is the stadium group (the forks and the
wall's lines; plus the towers' groups if the user wants item 53's "like the towers' edges" made true for the towers
too). A question for the user through d1: should the towers' own lines go white only as well?

