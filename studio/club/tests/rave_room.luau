--!strict
-- Offline tests for ECLIPSE's rave, one part of the set rave.luau's header names: the hand-offs, the lasers' accent and
-- lenses, the silhouette haze, the room's scenes and families, and the venue runner, on the mock rig (RaveRoblox and
-- RaveMock) through RaveSuite's runner. Run from the repo root:
--     sh studio/club/tests/rave_room.sh
-- It prints one line per test and ends with its totals; it exits with an error when a test fails.
local RaveSuite = require("./RaveSuite")
local RaveMock = require("./RaveMock")
local RaveRoblox = require("./RaveRoblox")
local ClubRave = require("../client/ClubRave")
local ClubLightsNames = require("../client/ClubLightsNames")
local EclipseShowNames = require("../client/EclipseShowNames")
local RoomLights = require("../client/RoomLights")
local RoomNames = require("../client/Show/RoomNames")
local ShowNames = require("../client/Show/ShowNames")
local VenueNames = require("../client/VenueNames")
local RaveBuses = require("../client/RaveBuses")
local PreparedTracks = require("../client/PreparedTracks")

local suite = RaveSuite.new(...)
local mock = RaveMock.new(suite)
local rigSrc = suite.rigSrc
local raveSrc = suite.raveSrc
local test = suite.test
local truthy = suite.truthy
local near = suite.near
local Kit = suite.Kit
local CLIENT = suite.CLIENT
local data = RaveRoblox.data
local methods = RaveRoblox.methods
local new = RaveRoblox.new
local v3 = RaveRoblox.v3
local TRACK_CLUB = mock.TRACK_CLUB
local TRACK_HARD = mock.TRACK_HARD
local RIG_ATTRS = mock.RIG_ATTRS
local LED_WHITE = mock.LED_WHITE
local BUILT_BLUE = mock.BUILT_BLUE
local BUILT_LENS = mock.BUILT_LENS
local withShow = mock.withShow
local ROOM_OFF = mock.ROOM_OFF
local ROOM_ON = mock.ROOM_ON
local world, run = mock.world, mock.run
local DT, play = mock.DT, mock.play
local FRAMES = mock.FRAMES
local writes, once = mock.writes, mock.once
local sameLogs = mock.sameLogs
local withHeads = mock.withHeads
local byFrame = mock.byFrame
local isLoop = mock.isLoop
local targetFilter, keepAny = RaveRoblox.targetFilter, RaveRoblox.keepAny
local targetsOf, lineHead = RaveRoblox.targetsOf, RaveRoblox.lineHead
local memoTarget = RaveRoblox.memoTarget
-- a pit patch's rate writes, ClubRig and RaveRig's beam colours, and RaveRig's Rave_Own asks
local isPatchRate = memoTarget(function(target: string): boolean
	return string.find(target, "%.HazePatch%.Rate$") ~= nil
end)
local onBeamColour = RaveRoblox.onTarget("%.Lasers%..-%.Beam%.Color$")
local OWN_MARK = "@" .. CLIENT.Rave_Own
local onOwn = targetFilter(function(target: string): boolean
	return string.sub(target, -#OWN_MARK) == OWN_MARK
end)
local openLog = mock.openLog
local closeLog = mock.closeLog
local envFor = mock.envFor

-- This calibration uses the shipping loader and data, not a mocked numerical payload.
test(suite.IMPORT_CHECK, function()
	local w = world({ track = TRACK_CLUB })
	local env = envFor(w, w.scripts.RaveRig)
	local facade = env.require("./PreparedTracks")
	truthy(facade == PreparedTracks, "the real loader is not registered in the mock")
	local venue = env.require("./RaveRigVenue")
	truthy(type(venue.start) == "function", "the sourced venue dependency chain failed")
	local payload = facade.get(Kit.ShowVenues[VenueNames.Default].Id, TRACK_CLUB)
	truthy(payload ~= nil and payload.trackKey == TRACK_CLUB, "the real shipping track did not load")
	truthy(table.isfrozen(payload) and table.isfrozen(payload.scenes), "published numerics are not immutable")
	truthy(next(payload.scenes) ~= nil, "published numerical scenes are empty")
end)

-- the laser lenses follow their beams (brief 19 item 12): a check of world w's units as they stand at a frame's end (run
-- as play's `each`, so from frame 3, once RaveRig's ask is answered): a unit with no beam on is at Dim; else it is lit as
-- its brightest beam shows (its transparency between 1 and a full beam's, the rig's LaserT or the level's); lit or not,
-- it is in the lens colour the heads pair with its beams' light colour (its lit beams', or all of them with none lit;
-- the accent's where they differ). Counts the unit frames lit and dark, and the lit ones' colours.
local function lensCheck(w: any)
	local a, life = RIG_ATTRS, data[w.life].attrs
	local tone = life.Rave_ClubLaserTone
	local lensOf = {}
	local function pair(light: any, lens: any)
		lensOf[tostring(light)] = lens
	end
	pair(BUILT_BLUE.color, BUILT_LENS)
	pair(a.White, a.LensWhite)
	for _, accent in { { a.WashA, a.LensA }, { life.Rave_RedLight, life.Rave_RedLens } } do
		pair(accent[1], accent[2])
		pair(a.White:Lerp(accent[1], tone), a.LensWhite:Lerp(accent[2], tone))
	end
	local fulls = { a.LaserT, life.Rave_Rave_LaserT, life.Rave_Event_LaserT }
	local seen = { dark = 0, lit = 0, colours = {} }
	return function(f: number)
		if f < 3 then
			return
		end
		for _, l in w.rig.Lasers:GetChildren() do
			local lens, shares, light, any = l.Lens, {}, nil, nil
			for _, b in lens:GetChildren() do
				if b.ClassName == "Beam" then
					local col = b.Color.color
					if b.Enabled then
						for k, full in fulls do
							shares[k] = math.max(shares[k] or 0, (1 - b.Transparency.value) / (1 - full))
						end
						if not light or tostring(light) == tostring(a.White) then
							light = col
						end
					end
					if not any or tostring(any) == tostring(a.White) then
						any = col
					end
				end
			end
			local what = "frame " .. f .. " " .. l.Name .. "'s lens"
			local want = lensOf[tostring(light or any)]
			truthy(
				want and tostring(lens.Color) == tostring(want),
				what .. " " .. tostring(lens.Color) .. " with its beams " .. tostring(light or any)
			)
			if not light then
				near(lens.Transparency, a.Dim, what .. " with its beams off")
				seen.dark += 1
			else
				local match = false
				for _, v in shares do
					match = match or math.abs(lens.Transparency - a.Dim * (1 - math.min(v, 1))) < 1e-9
				end
				truthy(match, what .. " at " .. lens.Transparency .. ", not as its beams show")
				seen.lit += 1
				seen.colours[tostring(want)] = true
			end
		end
	end,
		seen
end

test(
	"hand-offs Club, Rave, Event, Normal: never two writers in a frame, the loop's colours restored exactly",
	function()
		local w = world({ track = TRACK_CLUB, tempo = 120, violet = 0.6 })
		run(w, "ClubRig", rigSrc)
		run(w, "RaveRig", raveSrc)
		local glows = {}
		for _, d in methods.GetDescendants(w.rig) do
			if
				(d.Name == "Glow" and d.ClassName == "Part")
				or (d.ClassName == "SurfaceLight" and d.Parent.Name == "Carrier")
			then
				table.insert(glows, d)
			end
		end
		local function violetSeen()
			for _, g in glows do
				if g.Color ~= LED_WHITE then
					return true
				end
			end
			return false
		end
		local function allWhite(what: any)
			for _, g in glows do
				truthy(rawequal(g.Color, LED_WHITE), what .. ": " .. tostring(g) .. " " .. tostring(g.Color))
			end
		end
		openLog()
		local steps: { any } = {
			{ "Club" :: any, function() end },
			{
				"Rave" :: any,
				function()
					data[w.music].attrs.Track = TRACK_HARD
				end,
			},
			{
				"Event" :: any,
				function()
					data[w.sky].attrs.Event = true
				end,
			},
			{
				"Club again" :: any,
				function()
					data[w.sky].attrs.Event = false
					data[w.music].attrs.Track = TRACK_CLUB
				end,
			},
			{
				"Normal" :: any,
				function()
					data[w.lp].attrs[CLIENT.ReduceMotion] = true
				end,
			},
		}
		local seg = 8 * 60
		local check, seen = lensCheck(w)
		for k, step in steps do
			step[2]()
			play(w, (k - 1) * seg, seg, false, check)
			if step[1] == "Rave" or step[1] == "Event" then
				truthy(violetSeen(), step[1] .. ": the loop never took the accent")
			elseif step[1] ~= "Normal" then
				allWhite(step[1] .. ": the halo at Club")
			end
		end
		allWhite("after Normal")
		for _, l in w.rig.Lasers:GetChildren() do
			for _, b in l.Lens:GetChildren() do
				if b.ClassName == "Beam" then
					truthy(b.Width0 == 0.05 and b.Width1 == 0.05, "beam width " .. b.Width0)
					truthy(rawequal(b.Color, BUILT_BLUE), "a beam's built colour not restored")
				end
			end
			truthy(rawequal(l.Lens.Color, BUILT_LENS), "a laser lens's built colour not restored")
		end
		truthy(
			seen.lit > 0 and seen.dark > 0,
			"the lenses lit " .. seen.lit .. ", dark " .. seen.dark .. " unit frames"
		)
		local lines = closeLog()
		-- the room's colours, frame by frame (every coloured fixture's last write): never violet and red together, and no
		-- blue before Normal
		local hue = {}
		local function kind(text: string): string?
			local r: any, g: any, b: any = string.match(text, "RGB%(([^,]+),([^,]+),([^)]+)%)")
			r, g, b = tonumber(r), tonumber(g), tonumber(b)
			if not r then
				return nil
			elseif r > 0.97 and g > 0.97 and b > 0.97 then
				return "white"
			elseif r >= b then
				return "red"
			elseif r - g > 0.03 then
				return "violet"
			end
			return "blue"
		end
		local frames, normalFrom = {}, (#steps - 1) * seg
		local isColour = memoTarget(function(target: string): boolean
			return string.find(target, "%.Color$") ~= nil
		end)
		local written = targetsOf(lines)
		for i, line in lines do
			local target = written[i]
			local f: any, _, valueAt: any = lineHead(line, target)
			if isColour(target) then
				hue[target] = kind(string.sub(line, valueAt))
			end
			frames[tonumber(f)] = table.clone(hue)
		end
		local reds, violets = 0, 0
		for f: any, hues: any in frames do
			local has = {}
			for _, h in hues do
				has[h] = true
			end
			if has.violet and has.red then
				local parts = {}
				for t, h in hues do
					table.insert(parts, t .. "=" .. h)
				end
				error("frame " .. f .. ": violet and red at once: " .. table.concat(parts, " "))
			end
			-- (the first frames hold the build's colours while RaveRig's ask is answered)
			truthy(f >= normalFrom or f < 3 or not has.blue, "frame " .. f .. ": blue before Normal")
			reds += has.red and 1 or 0
			violets += has.violet and 1 or 0
		end
		truthy(reds > 0 and violets > 0, "the run showed red " .. reds .. " and violet " .. violets .. " frames")
		for f, targets in byFrame(lines) do
			for target, who in targets do
				truthy(not (who.ClubRig and who.RaveRig), "frame " .. f .. ": both wrote " .. target)
			end
		end
		-- the flashes across it all: at most FLASH_CAP_RATE a second
		local last, lit = -math.huge, false
		local onStrobe = RaveRoblox.onTarget("^%S-Strobe_1%.Lens%.SpotLight%.Brightness$")
		for _, line in onStrobe(lines) do
			local f: any, v: any = string.match(line, "^(%d+) %S+ %S-Strobe_1%.Lens%.SpotLight%.Brightness=(%S+)")
			if f then
				local on = tonumber(v) > RIG_ATTRS.StrobeBrightness * 0.5
				if on and not lit then
					truthy(
						(tonumber(f) :: number - last) * DT >= 1 / Kit.Detail.FLASH_CAP_RATE - 1e-9,
						"flash at frame " .. f
					)
					last = tonumber(f) :: number
				end
				lit = on
			end
		end
		truthy(data[w.rig].attrs[CLIENT.Rave_Own] == false, "RaveRig stopped asking at Normal")
	end
)

test("Club: the lasers take the phrase's accent, toned, never blue, changing only with it", function()
	local function rgb(text: any)
		local r: any, g: any, b: any = string.match(text, "RGB%(([^,]+),([^,]+),([^)]+)%)")
		return tonumber(r), tonumber(g), tonumber(b)
	end
	local accentAt, accentKind, beamWrites = {}, nil, 0
	local onAccentOrBeam = targetFilter(function(target: string): boolean
		return string.find(target, "@" .. CLIENT.Rave_AccentAttr .. "$") ~= nil
			or string.find(target, "Beam%.Color$") ~= nil
	end)
	local lines = writes({ track = TRACK_CLUB, tempo = 128 }, { "ClubRig", "RaveRig" }, nil, onAccentOrBeam)
	for _, line in onAccentOrBeam(lines) do
		local f: any, target: any, value: any = string.match(line, "^(%d+) %S+ ([^=]+)=(.*)$")
		f = tonumber(f)
		if string.find(target, "@" .. CLIENT.Rave_AccentAttr .. "$") then
			local r: any, _, b: any = rgb(value)
			accentKind = r and (r >= b and "red" or "violet")
			accentAt[f] = true
		elseif string.find(target, "Beam%.Color$") then
			beamWrites += 1
			local r: any, g: any, b: any = rgb(value)
			truthy(accentAt[f] or accentAt[f - 1], "a laser recoloured off the accent's change at frame " .. f)
			if not (r > 0.97 and g > 0.97 and b > 0.97) then
				truthy((r >= b and "red" or "violet") == accentKind, "a laser off the accent at frame " .. f)
				-- toned: short of the accent's full colour
				truthy(g > 0.2, "a laser at the full accent at Club, frame " .. f)
			end
			truthy(r >= b or r - g > 0.03, "a blue laser at frame " .. f)
		end
	end
	truthy(beamWrites > 0 and next(accentAt) ~= nil, "no colour written")
end)

test("no hook: RaveRig writes the lasers and the loop after today's ClubRig each frame, past HookWait", function()
	local onLoopName = targetFilter(function(target: string): boolean
		return string.find(target, "@") == nil
			and (string.find(target, "Halo") ~= nil or string.find(target, "Corona") ~= nil)
	end)
	for _, reversed in { false, true } do
		local lines = writes({ track = TRACK_HARD }, { "Base", "RaveRig" }, reversed, onLoopName)
		-- the last writer of each loop and beam property in each frame past HookWait is RaveRig
		local last = {}
		for _, line in onLoopName(lines) do
			local f: any, who: any, target: any = string.match(line, "^(%d+) (%S+) ([^=]+)=")
			last[f .. " " .. target] = who
		end
		local after = math.ceil(CLIENT.Rave_HookWait / DT) + 2
		local raveLast = 0
		for key, who in last do
			if tonumber(string.match(key, "^%d+")) > after then
				truthy(who == "RaveRig", key .. " last written by " .. who)
				raveLast += 1
			end
		end
		truthy(raveLast > 0, "RaveRig wrote the loop")
	end
end)

test(
	"no track: RaveRig runs with the set's Track unset (its onset clock made all the same), then takes a track",
	function()
		local w = world({})
		run(w, "ClubRig", rigSrc)
		run(w, "RaveRig", raveSrc)
		play(w, 0, 5 * 60)
		data[w.music].attrs.Track = TRACK_HARD
		play(w, 5 * 60, 5 * 60)
	end
)

test(
	"Rave to Club: the beams get their built widths and ClubRig takes the lasers back; RaveRig keeps the loop",
	function()
		local w = world({ track = TRACK_HARD })
		run(w, "ClubRig", rigSrc)
		run(w, "RaveRig", raveSrc)
		play(w, 0, 10 * 60)
		-- the next track is a club track
		data[w.music].attrs.Track = TRACK_CLUB
		openLog()
		play(w, 10 * 60, 10 * 60)
		local lines = closeLog()
		local clubLasers = false
		local isRaveClubWrite = memoTarget(function(target: string): boolean
			return string.find(target, "@") ~= nil
				or isLoop(target)
				or string.find(target, "Beam%.Color$") ~= nil
				or string.find(target, "Lens%.Color$") ~= nil
		end)
		local targets = targetsOf(lines)
		for i, line in lines do
			local target = targets[i]
			local f: any, who: any = lineHead(line, target)
			if who == "RaveRig" and tonumber(f) > 10 * 60 then
				truthy(isRaveClubWrite(target), "RaveRig wrote " .. target .. " in frame " .. f)
			end
			clubLasers = clubLasers or (who == "ClubRig" and string.find(target, "Lasers") ~= nil)
			truthy(not (who == "ClubRig" and isLoop(target) and tonumber(f) > 10 * 60 + 1), "ClubRig wrote the loop")
		end
		truthy(clubLasers, "ClubRig ran the lasers again")
		for _, l in w.rig.Lasers:GetChildren() do
			for _, b in l.Lens:GetChildren() do
				if b.ClassName == "Beam" then
					truthy(b.Width0 == 0.05 and b.Width1 == 0.05, "beam width " .. b.Width0)
				end
			end
		end
		truthy(data[w.rig].attrs[CLIENT.Rave_Own] == CLIENT.Rave_OwnLoop, "RaveRig asks the loop alone")
	end
)

-- a run of the hooked ClubRig with RaveRig, the lenses checked every frame; its log the lens colours alone
local onLensColour = RaveRoblox.onTarget("%.Lasers%.%S-%.Lens%.Color$")
local function lensRun(opts: any, reversed: boolean?)
	local w = world(opts)
	run(w, reversed and "RaveRig" or "ClubRig", reversed and raveSrc or rigSrc)
	run(w, reversed and "ClubRig" or "RaveRig", reversed and rigSrc or raveSrc)
	local check, seen = lensCheck(w)
	openLog(onLensColour)
	play(w, 0, FRAMES, false, check)
	local lines = closeLog()
	return seen, lines, w
end

test(
	"the laser lenses follow their beams: Normal's blue, Club's colour, Rave's and Event's white or accent, else Dim",
	function()
		local blue, white = tostring(BUILT_LENS), tostring(RIG_ATTRS.LensWhite)
		for _, reversed in { false, true } do
			for _, case in
				{
					{ "Normal", { track = TRACK_CLUB, calm = true } :: any },
					{ "Normal", { track = TRACK_HARD, cue = "Scan" } :: any },
					{ "Normal", { track = TRACK_HARD, cue = "Hold" } :: any },
					{ "Club", { track = TRACK_CLUB, tempo = 128 } :: any },
					{ "Club", { track = TRACK_CLUB, violet = 0.5 } :: any },
					{ "Rave", { track = TRACK_HARD, tempo = 120 } :: any },
					{ "Event", { track = TRACK_CLUB, event = true } :: any },
				}
			do
				local look: any, opts: any = case[1], case[2]
				local what = look .. " " .. (opts.cue or "") .. (reversed and " reversed" or "")
				local seen, lines = lensRun(opts, reversed)
				truthy(seen.lit > 0, what .. ": no lens lit")
				if look == "Normal" then
					-- the built blue lens, never recoloured
					truthy(
						seen.colours[blue] and next(seen.colours, (next(seen.colours))) == nil,
						what .. ": not the built blue"
					)
					for _, line in onLensColour(lines) do
						truthy(
							not string.find(line, "%.Lasers%.%S-%.Lens%.Color="),
							what .. ": a lens recoloured at Normal: " .. line
						)
					end
				else
					truthy(not seen.colours[blue], what .. ": a blue lens")
					truthy(seen.dark > 0, what .. ": no lens dark")
				end
				if look == "Rave" or look == "Event" then
					local accent = false
					for c in seen.colours do
						accent = accent or c ~= white
					end
					truthy(seen.colours[white] and accent, what .. ": white and the accent not both lit")
				end
			end
		end
	end
)

test("the silhouette haze: its patches lit at Club, Rave and Event, never violet and red together", function()
	-- a colour's accent: red where it leans to red, violet where it leans to blue (white, even, neither)
	local function family(r: number, b: number): string?
		return r > b + 1e-6 and "red" or b > r + 1e-6 and "violet" or nil
	end
	local isWashColour = memoTarget(function(target: string): boolean
		return string.find(target, "%.Wash%.[^=]*%.Color$") ~= nil
	end)
	local HAZE_RUNS: { any } = {
		{ track = TRACK_CLUB, tempo = 128 },
		{ track = TRACK_HARD, tempo = 120 },
		{ track = TRACK_CLUB, event = true },
	}
	for _, opts in HAZE_RUNS do
		local what = opts.track .. (opts.event and " event" or "")
		local lines = writes(opts, { "ClubRig", "RaveRig" }, nil, keepAny(isWashColour, isPatchRate))
		local now: any, seen, lit, last = {}, {}, false, nil
		local function check(f: any)
			local fam = {}
			for _, c in now do
				local k = family(c[1], c[2])
				if k then
					fam[k], seen[k] = true, true
				end
			end
			truthy(not (fam.red and fam.violet), what .. ": violet and red together in the haze at frame " .. f)
		end
		local written = targetsOf(lines)
		for i, line in lines do
			local f: any, target: any, r: any, b: any
			if isWashColour(written[i]) then
				f, target, r, b =
					string.match(line, "^(%d+) %S+ ([^=]*%.Wash%.[^=]*)%.Color=CSRGB%(([^,]+),[^,]+,([^%)]+)%)")
			end
			local f2 = lineHead(line, written[i])
			if last and f2 ~= last then
				check(last)
			end
			last = f2
			if f then
				now[target] = { tonumber(r), tonumber(b) }
			end
			if isPatchRate(written[i]) then
				local rate: any = string.match(line, "%.HazePatch%.Rate=(.*)$")
				lit = lit or (rate ~= nil and tonumber(rate) > 0)
			end
		end
		check(last)
		truthy(lit, what .. ": no patch lit")
		-- the mist in the haze's colour too (checked with it above)
		local mistTinted = false
		for target, c in now do
			mistTinted = mistTinted or (string.find(target, "%.Mist$") ~= nil and family(c[1], c[2]) ~= nil)
		end
		truthy(mistTinted, what .. ": the mist kept its white under an accent")
		truthy(
			opts.track ~= TRACK_CLUB or opts.event or (seen.red and seen.violet),
			what .. ": Club's accents not both seen"
		)
	end
end)

test(
	"the silhouette haze's field: full over the pit, thinning with distance from it into the room, the vestibule left out",
	function()
		local H = Kit.ClubLife.Rave.Haze
		local pit, skip = { -19, -36, 19, 36 }, { 40, 60, 60, 80 }
		local cells = ClubRave.hazeField(-60, -80, 60, 80, pit, H.Cell, H.Spread, skip)
		truthy(#cells > 0, "no field")
		local function dist(c: any)
			local dx, dz = math.max(pit[1] - c[1], 0, c[1] - pit[3]), math.max(pit[2] - c[2], 0, c[2] - pit[4])
			return math.sqrt(dx * dx + dz * dz)
		end
		local far = 0
		for _, a in cells do
			truthy(
				not (a[1] > skip[1] and a[1] < skip[3] and a[2] > skip[2] and a[2] < skip[4]),
				"a column in the vestibule"
			)
			truthy(dist(a) > 0 or a[5] == 1, "a column over the pit under full")
			for _, b in cells do
				truthy(dist(a) >= dist(b) or a[5] >= b[5], "a nearer column thinner than a farther one")
			end
			far = math.max(far, dist(a))
		end
		-- the room's far corner thinner, but never cut off: e-folded over Spread
		for _, a in cells do
			if dist(a) == far then
				truthy(far > H.Spread, "the room within one Spread of the pit")
				near(a[5], math.exp(-far / H.Spread), "the far corner's weight")
			end
		end
	end
)

-- ---------------------------------------------------------------- the room's lasers and loop (brief 41 item 20)
-- The scene comes from the heads' show (sceneShow forces one); the families from Kit.ClubLife.Show.Families
local ROOM_FRAMES = 20 * 60
local ROOM_LEVELS = {
	{ track = TRACK_CLUB },
	{ track = TRACK_HARD, tempo = 120 },
	{ track = TRACK_CLUB, event = true },
}
local function roomRun(base: any, families: any, scene: string?, frames: any, keep: any?)
	local opts = table.clone(base)
	opts.kit, opts.scene, opts.frames = withShow({ Families = families }), scene, frames
	local w = world(opts)
	run(w, "ClubRig", rigSrc)
	run(w, "RaveRig", raveSrc)
	openLog(keep)
	play(w, 0, ROOM_FRAMES)
	local out = closeLog()
	return out, w
end
-- the lines on the lasers or the loop
local lasersAndLoop = targetFilter(function(target: string): boolean
	return isLoop(target) or string.find(target, "%.Lasers%.") ~= nil
end)
-- the families-off runs several tests read: BASELINE whole, and any other scene's lasers, loop and asks
local READ_SCENE = keepAny(lasersAndLoop, onOwn)
local roomOff = once(function(base: any, scene: string)
	return roomRun(base, ROOM_OFF, scene, nil, if scene == ShowNames.SceneId.Baseline then nil else READ_SCENE)
end)
-- whether RaveRig asked a scope (the Rave_Own attribute's value) in the lines
local function asked(lines: { string }, scope: string): boolean
	for _, line in onOwn(lines) do
		if string.find(line, "@" .. CLIENT.Rave_Own .. "=" .. scope, 1, true) then
			return true
		end
	end
	return false
end

test("room: BASELINE with the families on is today's code, write for write, at Club, Rave and Event", function()
	for _, base in ROOM_LEVELS do
		local off = roomOff(base, ShowNames.SceneId.Baseline)
		local on = roomRun(base, ROOM_ON, ShowNames.SceneId.Baseline)
		sameLogs(on, off, "BASELINE, " .. base.track .. (if base.event then ", Event" else ""))
	end
end)

test("room: with the families off the lasers and the loop are today's in any scene", function()
	for _, base in ROOM_LEVELS do
		local baseline = roomOff(base, ShowNames.SceneId.Baseline)
		local orbit = roomOff(base, ShowNames.SceneId.Orbit)
		sameLogs(lasersAndLoop(orbit), lasersAndLoop(baseline), "families off, " .. base.track)
	end
end)

test(
	"room: a scene with a row drives the lasers and the loop; at Club RaveRig asks Rave_OwnAll and never flashes",
	function()
		for _, base in ROOM_LEVELS do
			local flashMark = "@" .. CLIENT.Rave_Flash
			local onFlash = targetFilter(function(target: string): boolean
				return string.sub(target, -#flashMark) == flashMark
			end)
			local today = roomOff(base, ShowNames.SceneId.Orbit)
			local room = roomRun(base, ROOM_ON, ShowNames.SceneId.Orbit, nil, keepAny(READ_SCENE, onFlash))
			local a, b = lasersAndLoop(room), lasersAndLoop(today)
			local same = #a == #b
			for i = 1, math.min(#a, #b) do
				same = same and a[i] == b[i]
			end
			truthy(not same, base.track .. ": the room's lasers and loop are today's")
			truthy(asked(room, CLIENT.Rave_OwnAll), base.track .. ": Rave_OwnAll never asked")
			if base.track == TRACK_CLUB and not base.event then
				truthy(
					asked(today, CLIENT.Rave_OwnLoop) and not asked(today, CLIENT.Rave_OwnAll),
					"Club today: not the loop"
				)
				for _, line in onFlash(room) do
					local value: any = string.match(line, "@" .. CLIENT.Rave_Flash .. "=(%S+)$")
					truthy(value == nil or value == "false", "a beat flash at Club")
				end
			end
		end
	end
)

test(
	"room: at Club a scene's turn to and from BASELINE moves the lasers between ClubRig and RaveRig, the cones held",
	function()
		local function scene(t: number): string
			return if t >= 6 and t < 14 then ShowNames.SceneId.Orbit else ShowNames.SceneId.Baseline
		end
		local opts = { track = TRACK_CLUB, kit = withShow({ Families = ROOM_ON }), scene = scene }
		local w = world(opts)
		run(w, "ClubRig", rigSrc)
		run(w, "RaveRig", raveSrc)
		local onBeamEnabled = RaveRoblox.onTarget("%.Lasers%..-%.Beam%.Enabled$")
		openLog(keepAny(onOwn, onBeamEnabled))
		local bus, on, dropped = ClubRave.bus, false, 0
		play(w, 0, ROOM_FRAMES, false, function()
			if bus.active then
				on = true
			elseif on then
				dropped += 1
			end
		end)
		local lines = closeLog()
		truthy(on, "the cones never on the bus")
		truthy(dropped == 0, "the cones dropped " .. dropped .. " frames at a scene's turn")
		truthy(asked(lines, CLIENT.Rave_OwnAll), "Rave_OwnAll never asked")
		local rave, clubAfter = 0, 0
		for _, line in onBeamEnabled(lines) do
			local f: any, who: any = string.match(line, "^(%d+) (%S+) ")
			local t = tonumber(f) :: number * DT
			if who == "RaveRig" and t >= 6 and t < 14 then
				rave += 1
			elseif who == "ClubRig" and t >= 15 then
				clubAfter += 1
			end
		end
		truthy(rave > 0, "RaveRig never drove the lasers in the scene")
		truthy(clubAfter > 0, "ClubRig's fan never back after the scene")
	end
)

test("room: at Club a scene with a row but no room intent from the session keeps ClubRig's fan, never held", function()
	-- the track withheld from Show/TrackData (the Play check's attribute) plays BASELINE alone, so the session's room
	-- has no row all song while the heads' scene source says ORBIT, as a track does while it still compiles
	local opts = { track = TRACK_CLUB, kit = withShow({ Families = ROOM_ON }), scene = ShowNames.SceneId.Orbit }
	local w = world(opts)
	data[w.ws].attrs[EclipseShowNames.Attr.NoData] = TRACK_CLUB
	run(w, "ClubRig", rigSrc)
	run(w, "RaveRig", raveSrc)
	openLog(onOwn)
	play(w, 0, ROOM_FRAMES)
	local lines = closeLog()
	local withheld, held = false, false
	for _, message in w.warns do
		withheld = withheld or string.find(message, EclipseShowNames.Attr.NoData, 1, true) ~= nil
		held = held or string.find(message, "the beams hold", 1, true) ~= nil
	end
	truthy(withheld, "the track wasn't withheld: the test proves nothing")
	truthy(not asked(lines, CLIENT.Rave_OwnAll), "Rave_OwnAll asked with no room intent")
	truthy(asked(lines, CLIENT.Rave_OwnLoop), "Rave_OwnLoop never asked")
	truthy(not held, "the lasers held")
end)

-- fake frames for the seam: unit k's odd rays lit (ray 1 the accent's role, the rest base) at the middle of the tilt,
-- the even ones invalid, the frame's brightness FAKE_BRIGHT; every loop sample at FAKE_LEVEL, white
local FAKE_BRIGHT, FAKE_LEVEL = 0.5, 0.5
local function fakeFrames(_h: any, c: any)
	local lasers = {}
	for k, l in c.lasers do
		local rays = {}
		for i = 1, #l.beams do
			local lit = i % 2 == 1
			table.insert(rays, {
				x = 0,
				y = 0.5,
				intensity = if lit then 1 else 0,
				role = if i == 1 then RoomNames.ColourRole.Accent else RoomNames.ColourRole.Base,
				valid = lit,
			})
		end
		table.insert(
			lasers,
			{ projectorId = RoomLights.Id.Projector .. k, rays = rays, width = 1, brightness = FAKE_BRIGHT }
		)
	end
	local counts = {}
	for _, e in c.loop do
		counts[e.ring] = (counts[e.ring] or 0) + 1
	end
	local arch = {}
	for ring, n in counts do
		table.insert(arch, { domainId = ring, levels = table.create(n, FAKE_LEVEL), accentShares = table.create(n, 0) })
	end
	return lasers, arch
end

test(
	"room: a beat flash on when the level drops from Rave to Club while the room holds the lasers ends, and stays off",
	function()
		-- LASER SWEEP lifts the club set to Rave; the room's scene (ORBIT, fed frames) keeps Rave_OwnAll at both levels.
		-- On the first frame the flash flag is a number, the sweep goes off, so the level drops to Club inside the window
		local opts = { track = TRACK_CLUB, kit = withShow({ Families = ROOM_ON }), scene = ShowNames.SceneId.Orbit }
		opts.frames = fakeFrames
		local w = world(opts)
		local sweep = ClubLightsNames.Player.Sweep
		data[w.lp].attrs[sweep] = true
		run(w, "ClubRig", rigSrc)
		run(w, "RaveRig", raveSrc)
		openLog(onOwn)
		local dropped: number? = nil
		local stuck = 0
		play(w, 0, ROOM_FRAMES, false, function(f: number)
			local flag = data[w.rig].attrs[CLIENT.Rave_Flash]
			if dropped == nil then
				if type(flag) == "number" then
					dropped = f
					data[w.lp].attrs[sweep] = false
				end
			elseif f > dropped + 1 and type(flag) == "number" then
				stuck += 1
			end
		end)
		local lines = closeLog()
		truthy(dropped ~= nil, "the flash never came on at Rave: the test proves nothing")
		truthy(asked(lines, CLIENT.Rave_OwnAll), "Rave_OwnAll never asked")
		truthy(stuck == 0, "the flash flag stayed on " .. stuck .. " frames at Club")
		-- the room kept the lasers at Club: no hand-back to Rave_OwnLoop after the drop
		local after = false
		for _, line in onOwn(lines) do
			local f = tonumber(string.match(line, "^(%d+) "))
			if
				f ~= nil
				and dropped ~= nil
				and f > dropped
				and string.find(line, "@" .. CLIENT.Rave_Own .. "=" .. CLIENT.Rave_OwnLoop, 1, true)
			then
				after = true
			end
		end
		truthy(not after, "the scope fell back to Rave_OwnLoop at Club: the test doesn't hold the lasers")
	end
)

test(
	"room: frames fed through the seam reach LaserSystem's and RaveRigLoop's writes, white or the one accent",
	function()
		for _, base in ROOM_LEVELS do
			local lines, w = roomRun(base, ROOM_ON, ShowNames.SceneId.Orbit, fakeFrames, keepAny(onBeamColour, onOwn))
			local what = base.track .. (if base.event then ", Event" else "")
			local white = "CS" .. tostring(RIG_ATTRS.White)
			for _, unit in w.rig.Lasers:GetChildren() do
				local beams = {}
				for _, b in unit.Lens:GetChildren() do
					if b.ClassName == "Beam" then
						beams[data[b].props.Attachment1:GetAttribute("Index")] = b
					end
				end
				for i, b in beams do
					truthy(b.Enabled == (i % 2 == 1), what .. ": beam " .. i .. " lit as its ray")
					if i % 2 == 1 then
						-- the frame's brightness times the beams' values: the level's (Event's through a peak drop), Club's own
						local ratio, ok = b.Brightness / FAKE_BRIGHT, false
						for _, v in
							{
								Kit.ClubLife.Show.RoomClub,
								Kit.ClubLife.Rave.Levels.Rave,
								Kit.ClubLife.Rave.Levels.Event,
							}
						do
							ok = ok or math.abs(ratio - v.LaserBrightness) < 1e-9
						end
						truthy(ok, what .. ": beam " .. i .. " brightness off the frame's")
					end
				end
				truthy(tostring(beams[3].Color) == white, what .. ": a base ray not white")
				truthy(tostring(beams[1].Color) ~= white, what .. ": the accent ray white")
			end
			local dim = RIG_ATTRS.Dim
			for _, model in { w.rig.Halo, w.rig.Corona } do
				for _, g in model:GetDescendants() do
					if g.Name == "Glow" then
						local scale = if model == w.rig.Corona then RIG_ATTRS.CoronaGlow else 1
						near(g.Transparency, dim * (1 - FAKE_LEVEL * scale), what .. ": a glow off its sample")
					end
				end
			end
			-- every laser colour written is white or the accent the room shows that frame, never two accents at once
			local valuesAt = {}
			for _, line in onBeamColour(lines) do
				local f: any, who: any, _, value: any = string.match(line, "^(%d+) (%S+) ([^=]+)=(.*)$")
				if who == "RaveRig" then
					valuesAt[f] = valuesAt[f] or {}
					valuesAt[f][value] = true
				end
			end
			for f, values in valuesAt do
				local n = 0
				for value in values do
					if value ~= white then
						n += 1
					end
				end
				truthy(n <= 1, what .. ": two accents on the lasers in frame " .. f)
			end
			truthy(asked(lines, CLIENT.Rave_OwnAll), what .. ": Rave_OwnAll never asked")
		end
	end
)

-- ---------------------------------------------------------------- the venue runner (brief 41 item 21)
-- RaveRig runs one session per show rig (RigSession), each writing only its venue's bus (RaveBuses.of its id)
test("venues: two rigs of two venues run two sessions on two buses; unknown and dormant venues run none", function()
	local VENUE_B, VENUE_D, VENUE_NONE = "venue_b", "venue_d", "venue_none"
	local base = withHeads(false)
	local venues = setmetatable({
		[VENUE_B] = { Id = VENUE_B, Show = base.ClubLife.Show, Rave = Kit.ClubLife.Rave },
		-- the dormant venue's smallest Show (venues.md section 1): no Rave
		[VENUE_D] = { Id = VENUE_D, Show = { Heads = false, Families = {} } },
	}, { __index = base.ShowVenues })
	local w =
		world({ track = TRACK_HARD, tempo = 120, kit = setmetatable({ ShowVenues = venues }, { __index = base }) })
	-- a second venue's rig in its own zone, tagged, with its own ClubRig script, the same set and one par; and two
	-- tagged rigs whose venues run nothing
	local function rigIn(zoneName: string, venue: string)
		local rig = new("Model", "Rig", new("Folder", zoneName, w.rig.Parent.Parent))
		data[rig].attrs[VenueNames.Attr.Venue] = venue
		local cs = new("Script", "ClubRig", rig)
		for k, v in RIG_ATTRS do
			data[cs].attrs[k] = v
		end
		new("ObjectValue", "Music", cs, { Value = w.music })
		new(
			"SpotLight",
			"SpotLight",
			new("Part", "Lens", new("Model", "Par_1", new("Model", "Pars", rig)), { Position = v3(0, 12, 0) })
		)
		return rig
	end
	local rigB, rigNone, rigD = rigIn("Second", VENUE_B), rigIn("Third", VENUE_NONE), rigIn("Fourth", VENUE_D)
	w.tagged[VenueNames.Tag.Rig] = { rigB, rigNone, rigD }
	local busA, busB, busD = RaveBuses.of(VenueNames.Default), RaveBuses.of(VENUE_B), RaveBuses.of(VENUE_D)
	for _, bus in { busB, busD } do
		bus.active = false
		table.clear(bus.pars)
	end
	run(w, "RaveRig", raveSrc)
	-- each rig's ClubRig answers its own ask (as the hook does)
	local function answer()
		for _, rig in { w.rig, rigB } do
			data[rig].attrs[CLIENT.Rave_Yield] = data[rig].attrs[CLIENT.Rave_Own]
		end
	end
	local own = { [w.rig] = {}, [rigB] = {} }
	for _, rig in { w.rig, rigB } do
		for _, par in rig.Pars:GetChildren() do
			own[rig][par.Lens] = true
		end
	end
	local bothActive = 0
	play(w, 0, 10 * 60, false, function()
		answer()
		if busA.active and busB.active then
			bothActive += 1
		end
		for lens in busA.pars do
			truthy(own[w.rig][lens], "ECLIPSE's bus carries a par of another rig")
		end
		for lens in busB.pars do
			truthy(own[rigB][lens], "venue B's bus carries a par of another rig")
		end
	end)
	truthy(bothActive > 0, "the two venues' buses never both driven")
	truthy(next(busB.pars) ~= nil, "venue B's bus never carried its par")
	truthy(not busD.active and next(busD.pars) == nil, "the dormant venue's bus written")
	truthy(
		data[rigNone].attrs[CLIENT.Rave_Own] == nil and data[rigD].attrs[CLIENT.Rave_Own] == nil,
		"a rig whose venue runs nothing asked ClubRig"
	)
	local unknown, dormant = 0, 0
	for _, message in w.warns do
		if string.find(message, VENUE_NONE, 1, true) then
			unknown += 1
		elseif string.find(message, VENUE_D, 1, true) then
			dormant += 1
		end
	end
	truthy(unknown == 1 and dormant == 1, "warnings: unknown " .. unknown .. ", dormant " .. dormant)
	-- venue B's rig untagged: its session stops and hands back (its bus cleared); ECLIPSE's runs on
	for _, h in w.tagRemoved.handlers do
		if not h.off then
			h.fn(rigB)
		end
	end
	truthy(not busB.active and next(busB.pars) == nil, "venue B's bus after its rig's untagging")
	play(w, 10 * 60, 60, false, answer)
	truthy(busA.active, "ECLIPSE's bus after venue B's rig left")
	truthy(not busB.active, "venue B's bus written after its rig left")
end)

suite.finish()
