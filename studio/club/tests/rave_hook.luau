--!strict
-- Offline tests for ECLIPSE's rave, one part of the set rave.luau's header names: Normal's pit haze, the hook's hand-over at Rave and Club, the strobes' beat flashes and FlashBoost, on the mock rig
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
local once = mock.once
local withHeads = mock.withHeads
local byFrame = mock.byFrame
local isLoop = mock.isLoop
local targetFilter = RaveRoblox.targetFilter
local targetsOf = RaveRoblox.targetsOf
local lineHead = RaveRoblox.lineHead
local keepAny = RaveRoblox.keepAny

-- a pit patch's rate writes, a beam end's position writes and the first strobe's brightness writes
local onPatchRate = RaveRoblox.onTarget("%.HazePatch%.Rate$")
local onBeamEnd = RaveRoblox.onTarget("Target%.Position$")
local onStrobe = RaveRoblox.onTarget("Strobe_1%.Lens%.SpotLight%.Brightness$")
-- the targets each of the runs below reads: a Normal run is read through onPatchRate alone
local KEEP_NORMAL = keepAny(onPatchRate)
local KEEP_STROBE = keepAny(onStrobe)
-- the runs more than one test reads as they are: the hard track at its tempo and today's ClubRig at Club
local HARD_TEMPO = { track = TRACK_HARD, tempo = 120 }
local hardTempo = once(function()
	return writes(HARD_TEMPO, { "ClubRig", "RaveRig" })
end)
local clubBase = once(function()
	return writes({ track = TRACK_CLUB }, { "ClubRig" })
end)

test("Normal: reduce motion and staff cues light no haze patch", function()
	-- a sample of Normal's ways in: reduce motion, a staff cue, and the leases with the show switches off and on
	local NORMAL_RUNS: { any } = {
		{ track = TRACK_CLUB, calm = true },
		{ track = TRACK_HARD, cue = "Hold" },
		{ track = TRACK_HARD, event = true, cue = "Strobe", kit = withHeads(false) },
		{ track = TRACK_HARD, cue = "Strobe", calm = true, kit = withHeads(true) },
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
		local lines = writes(opts, { "ClubRig", "RaveRig" }, false, KEEP_NORMAL)
		for _, line in onPatchRate(lines) do
			local rate: any = string.match(line, "%.HazePatch%.Rate=(.*)$")
			truthy(not rate or tonumber(rate) == 0, what .. ": a patch lit at Normal: " .. line)
		end
	end
end)

test("Rave with the hook: RaveRig drives the lasers and the loop once ClubRig yields; never both in a frame", function()
	for _, reversed in { false, true } do
		for _, opts in { HARD_TEMPO } do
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
	local base = flashes(writes({ track = TRACK_HARD }, { "ClubRig" }, false, KEEP_STROBE), prefix)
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

-- the loop's own writes (its attributes aside), and the beat flash's attribute
local onLoopWrite = targetFilter(function(target: string): boolean
	return isLoop(target) and string.find(target, "@") == nil
end)
local onFlash = targetFilter(function(target: string): boolean
	return string.find(target, "@" .. CLIENT.Rave_Flash, 1, true) ~= nil
end)
-- what the Club test reads: the loop's writes and the beat flashes
local KEEP_CLUB = keepAny(onLoopWrite, onFlash)

test("Club: the loop is RaveRig's (HaloShow), never ClubRig's", function()
	local opts = { track = TRACK_CLUB, floorCap = true }
	for _, reversed in { false, true } do
		local lines, w = writes(opts, { "ClubRig", "RaveRig" }, reversed, KEEP_CLUB)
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
end)

suite.finish()
