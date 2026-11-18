--!strict
-- Offline tests for ECLIPSE's rave, one part of the set rave.luau's header names: Normal beside today's ClubRig (the
-- template), the hook's hand-over at Rave and Club, the strobes' beat flashes and FlashBoost, on the mock rig
-- (RaveRoblox and RaveMock) through RaveSuite's runner. Run from the repo root:
--     sh studio/club/tests/rave_hook.sh
-- It prints one line per test and ends with its totals; it exits with an error when a test fails.
local RaveSuite = require("./RaveSuite")
local RaveMock = require("./RaveMock")
local RaveRoblox = require("./RaveRoblox")

local suite = RaveSuite.new(...)
local mock = RaveMock.new(suite)
local test = suite.test
local truthy = suite.truthy
local near = suite.near
local CLIENT = suite.CLIENT
local data = RaveRoblox.data
local TRACK_CLUB = mock.TRACK_CLUB
local TRACK_HARD = mock.TRACK_HARD
local RIG_ATTRS = mock.RIG_ATTRS
local DT = mock.DT
local writes = mock.writes
local baseWrites = mock.baseWrites
local offHaze = mock.offHaze
local offStick = mock.offStick
local offLens = mock.offLens
local onHazeEmitter = mock.onHazeEmitter
local hazeWrites = mock.hazeWrites
local once = mock.once
local sameLogs = mock.sameLogs
local withHeads = mock.withHeads
local byFrame = mock.byFrame
local isLoop = mock.isLoop
local targetFilter = RaveRoblox.targetFilter
local targetsOf = RaveRoblox.targetsOf
local lineHead = RaveRoblox.lineHead
local keepAny = RaveRoblox.keepAny
local keepAll = RaveRoblox.keepAll

-- a pit patch's rate writes, a beam end's position writes and the first strobe's brightness writes
local onPatchRate = RaveRoblox.onTarget("%.HazePatch%.Rate$")
local onBeamEnd = RaveRoblox.onTarget("Target%.Position$")
local onStrobe = RaveRoblox.onTarget("Strobe_1%.Lens%.SpotLight%.Brightness$")
-- the targets each of the runs below reads: the rest of the haze (the field's emitters, the patches' other writes) is
-- never formatted. A Normal run's base is read off the haze and through hazeWrites; its hooked run off the haze, the
-- lens and the stick and through hazeWrites and onPatchRate; the handlers-reversed run off them alone
local NORMAL_READ = keepAll(offHaze, offLens, offStick)
local KEEP_NORMAL_BASE = keepAny(offHaze, onHazeEmitter)
local KEEP_NORMAL = keepAny(NORMAL_READ, onHazeEmitter, onPatchRate)
local KEEP_STROBE = keepAny(onStrobe)
-- the runs more than one test reads as they are: the hard track at its tempo and today's ClubRig at Club
local HARD_TEMPO = { track = TRACK_HARD, tempo = 120 }
local hardTempo = once(function()
	return writes(HARD_TEMPO, { "ClubRig", "RaveRig" })
end)
local clubBase = once(function()
	return baseWrites({ track = TRACK_CLUB })
end)

test("Normal: reduce motion and staff cues write exactly what today's ClubRig writes, with RaveRig running", function()
	local NORMAL_RUNS: { any } = {
		{ track = TRACK_CLUB, calm = true },
		{ track = TRACK_CLUB, tempo = 128, calm = true },
		{ track = TRACK_HARD, calm = true },
		{ track = TRACK_CLUB, event = true, calm = true },
		{ track = TRACK_CLUB, cue = "Scan" },
		{ track = TRACK_HARD, cue = "Hold" },
		-- every show family switch off: Off and Strobe Normal, as Scan and Hold
		{ track = TRACK_HARD, event = true, cue = "Strobe", kit = withHeads(false) },
		{ track = TRACK_HARD, cue = "Off", kit = withHeads(false) },
		{ track = TRACK_CLUB, tempo = 128, cue = "Strobe", kit = withHeads(false) },
		-- a switch on: reduce motion keeps Normal under the leases
		{ track = TRACK_HARD, cue = "Strobe", calm = true, kit = withHeads(true) },
		{ track = TRACK_HARD, cue = "Off", calm = true, kit = withHeads(true) },
		-- and Scan and Hold (no lease)
		{ track = TRACK_HARD, cue = "Scan", kit = withHeads(true) },
		{ track = TRACK_HARD, cue = "Hold", kit = withHeads(true) },
	}
	for _, run0 in NORMAL_RUNS do
		local opts: any = table.clone(run0)
		opts.floorCap = true
		local what = (opts.track or "-")
			.. (opts.tempo and " tempo" or "")
			.. (opts.event and " event" or "")
			.. (opts.calm and " calm" or "")
			.. (opts.cue and " " .. opts.cue or "")
			.. (opts.kit and (if opts.kit.ClubLife.Show.Heads then " shows" else " no shows") or "")
		local base = baseWrites(opts, KEEP_NORMAL_BASE)
		truthy(#base > 0, "the base wrote nothing")
		local baseOff = offHaze(base)
		local lines = writes(opts, { "ClubRig", "RaveRig" }, false, KEEP_NORMAL)
		sameLogs(offStick(offLens(offHaze(lines))), baseOff, what)
		sameLogs(
			offStick(offLens(offHaze(writes(opts, { "ClubRig", "RaveRig" }, true, NORMAL_READ)))),
			baseOff,
			what .. ", handlers reversed"
		)
		-- the pit's haze: today's, its rate Base of today's and its glow Glow of today's, and no patch lit
		local was, now = hazeWrites(base), hazeWrites(lines)
		for key, v in was do
			if string.find(key, " Rate$") then
				near(tonumber(now[key]), tonumber(v) * CLIENT.RaveHaze_Base, what .. ": haze rate at " .. key)
			elseif string.find(key, " Brightness$") then
				near(tonumber(now[key]), tonumber(v) * CLIENT.RaveHaze_Glow, what .. ": haze glow at " .. key)
			else
				truthy(now[key] == v, what .. ": haze " .. key .. " " .. tostring(now[key]) .. " vs " .. v)
			end
		end
		for _, line in onPatchRate(lines) do
			local rate: any = string.match(line, "%.HazePatch%.Rate=(.*)$")
			truthy(not rate or tonumber(rate) == 0, what .. ": a patch lit at Normal: " .. line)
		end
	end
end)

test("Rave with the hook: RaveRig drives the lasers and the loop once ClubRig yields; never both in a frame", function()
	for _, reversed in { false, true } do
		for _, opts in { { track = TRACK_HARD }, HARD_TEMPO, { track = TRACK_CLUB, event = true } } do
			local lines, w
			if opts == HARD_TEMPO and not reversed then
				lines, w = hardTempo()
			else
				lines, w = writes(opts, { "ClubRig", "RaveRig" }, reversed)
			end
			local raveLoop, raveBeam = 0, 0
			for f, targets in byFrame(lines) do
				for target, who in targets do
					truthy(not (who.ClubRig and who.RaveRig), "frame " .. f .. ": both wrote " .. target)
					if who.RaveRig and string.find(target, "Halo") then
						raveLoop += 1
					elseif who.RaveRig and string.find(target, "Beam") then
						raveBeam += 1
					end
					if who.ClubRig and tonumber(f) > 2 * 60 then
						truthy(
							not string.find(target, "Ring_")
								and not string.find(target, "Corona")
								and not string.find(target, "Lasers"),
							"ClubRig wrote " .. target .. " in frame " .. f
						)
					end
				end
			end
			truthy(raveLoop > 0 and raveBeam > 0, "RaveRig drove the loop " .. raveLoop .. ", beams " .. raveBeam)
			-- every beam end at or above its lens (the mock's lenses are level): never below level
			for _, line in onBeamEnd(lines) do
				local y: any = string.match(line, "Target%.Position=%(%S-,(%S-),")
				truthy(not y or tonumber(y) >= 0, "a beam below level: " .. line)
			end
			truthy(data[w.rig].attrs[CLIENT.Rave_Yield] == CLIENT.Rave_OwnAll, "ClubRig yields all")
		end
	end
end)

test("Rave with the hook: the strobes flash on the beats after a drop, never faster than FLASH_CAP_RATE", function()
	local function flashes(lines: any, prefix: any): any
		local starts, lit = {}, { on = false }
		local pattern = "^(%d+) %S+ " .. prefix .. "Strobe_1%.Lens%.SpotLight%.Brightness=(%S+)"
		for _, line in onStrobe(lines) do
			local f: any, v: any = string.match(line, pattern)
			if f then
				local on = tonumber(v) > 0
				if on and not lit.on then
					table.insert(starts, tonumber(f))
				end
				lit.on = on
			end
		end
		return starts
	end
	local prefix = "game%.Workspace%.Dalbit%.Building%.Eclipse%.Rig%.Strobes%."
	local base = flashes(baseWrites({ track = TRACK_HARD }, KEEP_STROBE), prefix)
	local rave = flashes((hardTempo()), prefix)
	truthy(#rave > #base, "flashes: rave " .. #rave .. ", today " .. #base)
	for k = 2, #rave do
		truthy(
			(rave[k] - rave[k - 1]) * DT >= 1 / suite.Kit.Detail.FLASH_CAP_RATE - 1e-9,
			"flashes at frames " .. rave[k - 1] .. " and " .. rave[k]
		)
	end
end)

test("FlashBoost: the beat flashes RaveRig starts are brighter; a drop's own flashes and Normal's are not", function()
	local strobe =
		"game%.Workspace%.Dalbit%.Building%.Eclipse%.Rig%.Strobes%.Strobe_1%.Lens%.SpotLight%.Brightness=(%S+)"
	local base = RIG_ATTRS.StrobeBrightness
	local boost = CLIENT.Rave_Rave_FlashBoost
	-- the test map's first drop is at 4 s: ClubRig's own drop flashes run DropTime from it, RaveRig's beat flashes on
	-- through FlashBeats beats at the 120 BPM grid
	local ownTo = (4 + RIG_ATTRS.DropTime) * 60
	local raveTo = (4 + CLIENT.Rave_Rave_FlashBeats * 60 / 120) * 60
	local own, rave = 0, 0
	for _, line in onStrobe((hardTempo())) do
		local f: any, v: any = string.match(line, "^(%d+) %S+ " .. strobe)
		f, v = tonumber(f), tonumber(v)
		if f and v > 0 and f >= 4 * 60 then
			if f < ownTo then
				near(v, base, "a drop's own flash at frame " .. f)
				own += 1
			elseif f == ownTo then
				-- the drop ends DropTime after it starts: at this frame the end is a tie that the clock's
				-- floating-point sums decide, so a flash lit here is the drop's own or RaveRig's first beat flash
				truthy(
					math.abs(v - base) <= 1e-9 or math.abs(v - base * boost) <= 1e-9,
					"a flash at the drop's end, frame " .. f .. ": " .. v
				)
			elseif f < raveTo then
				near(v, base * boost, "a beat flash at frame " .. f)
				rave += 1
			end
		end
	end
	truthy(own > 0 and rave > 0, "flash frames: own " .. own .. ", rave " .. rave)
	-- at Normal every flash stays at the strobes' own brightness
	for _, line in onStrobe((clubBase())) do
		local v = tonumber((string.match(line, strobe)))
		truthy(not v or v == 0 or v == base, "Normal flash " .. tostring(v))
	end
end)

local function isRaveAttribute(target: string): boolean
	return string.find(target, "@" .. CLIENT.Rave_Own, 1, true) ~= nil
		or string.find(target, "@" .. CLIENT.Rave_Yield, 1, true) ~= nil
end
-- the lines that are not the rave's rig attributes, and those that are not the loop's either
local offRaveAttributes = targetFilter(function(target: string): boolean
	return not isRaveAttribute(target)
end)
local offLoop = targetFilter(function(target: string): boolean
	return not isLoop(target) and not isRaveAttribute(target)
end)
-- the colour writes the accent changes at Club: the wash's (the heads', the haze's, the pars'), the lasers', the hook's
-- attribute; the pars' levels stay today's ClubRig's (Kit.ClubLife.Rave.Cones.Enabled off)
local function colourWrite(target: string): boolean
	return (
		string.find(target, "%.Color$") ~= nil
		and (
				string.find(target, "%.Wash%.")
				or string.find(target, "%.Pars%.")
				or string.find(target, "%.Heads%.")
				or string.find(target, "%.Lasers%.")
			)
			~= nil
	) or string.find(target, "@" .. CLIENT.Rave_AccentAttr, 1, true) ~= nil
end
-- the lines that are not the cones' (the pars': with Kit's Cones.Enabled RaveRig sets their levels and colours)
local offCones = targetFilter(function(target: string): boolean
	return string.find(target, "%.Pars%.") == nil
end)
local offColour = targetFilter(function(target: string): boolean
	return not colourWrite(target)
end)
-- the loop's own writes (its attributes aside), and the beat flash's attribute
local onLoopWrite = targetFilter(function(target: string): boolean
	return isLoop(target) and string.find(target, "@") == nil
end)
local onFlash = targetFilter(function(target: string): boolean
	return string.find(target, "@" .. CLIENT.Rave_Flash, 1, true) ~= nil
end)
-- what the Club test reads: the base off the loop, colour, cones and haze; the hooked runs off those, the lens and the
-- stick too, and their loop writes and flashes
local KEEP_CLUB_BASE = keepAll(offLoop, offColour, offCones, offHaze)
local KEEP_CLUB = keepAny(keepAll(KEEP_CLUB_BASE, offLens, offStick), onLoopWrite, onFlash)

test(
	"Club: every write off the loop is today's ClubRig's; the loop is RaveRig's (HaloShow), never ClubRig's",
	function()
		for _, opts in
			{
				{ track = TRACK_CLUB, floorCap = true },
				{ track = TRACK_CLUB, tempo = 128, floorCap = true },
				{ track = TRACK_CLUB, violet = 0.5, floorCap = true },
			}
		do
			local baseOff = offHaze(offCones(offColour(offLoop(baseWrites(opts, KEEP_CLUB_BASE)))))
			for _, reversed in { false, true } do
				local lines, w = writes(opts, { "ClubRig", "RaveRig" }, reversed, KEEP_CLUB)
				sameLogs(
					offStick(offLens(offHaze(offCones(offColour(offLoop(lines)))))),
					baseOff,
					"Club, off the loop, the accent's colours and the cones" .. (reversed and ", reversed" or "")
				)
				local raveLoop = 0
				local loopLines = onLoopWrite(lines)
				local loopTargets = targetsOf(loopLines)
				for i, line in loopLines do
					local target = loopTargets[i]
					local f: any, who: any = lineHead(line, target)
					if who == "RaveRig" then
						raveLoop += 1
					else
						truthy(tonumber(f) <= 1, "ClubRig wrote " .. target .. " in frame " .. f)
					end
				end
				truthy(#onFlash(lines) == 0, "RaveFlash at Club")
				truthy(raveLoop > 0, "RaveRig lit the loop")
				truthy(data[w.rig].attrs[CLIENT.Rave_Yield] == CLIENT.Rave_OwnLoop, "ClubRig yields the loop")
			end
		end
		-- a ClubRig without the hook keeps its own show at Club
		sameLogs(
			offRaveAttributes(writes({ track = TRACK_CLUB }, { "Base", "RaveRig" }, false, keepAny(offRaveAttributes))),
			clubBase(),
			"Club, no hook"
		)
	end
)

suite.finish()
