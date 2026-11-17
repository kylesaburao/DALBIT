--!strict
-- Offline tests for the pilot HUD's words (ReplicatedStorage.DalbitSkyCar.SkyCarPilotHudView; brief 69, the boards
-- docs/ui-spec/player-sky-car/Pilot.dc.html) on Kit's own words and keys. They catch: a state word that doesn't follow
-- what is held (CLIMB, DESCEND, BOOST over both) or reads CRUISE for a car that hovers; a readout in studs where the
-- boards read whole metres; a desktop cap on UP, DOWN or BOOST (item 54 drops them) or a missing L and SPACE cap on a
-- keyboard, B on a gamepad, any cap on touch; an EXIT that is live up high or dim when low (item 53); touch buttons
-- missing on touch or drawn on desktop; an indoor marker that doesn't read the distance in metres; a toast that shows TURN BACK over TOO HIGH or neither; and a passenger panel
-- that carries pilot controls or a state word (Parts section 7).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pilot_hud_view.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Kit = require("../../../../player/tests/kit_arg").load(...)
local HousePromptRules = require("../../../../player/client/HousePromptRules")
local SkyCarPilotHudView = require("../SkyCarPilotHudView")

local W = Kit.SkyCar.Screen.Words
local MPS = Kit.SkyCar.Screen.MetersPerStud
local REACH = Kit.SkyCar.Screen.ClearanceReach
local KEYS = Kit.SkyCar.Flight.Keys
local PREFIX = HousePromptRules.Name.GamepadPrefix
local Input = SkyCarPilotHudView.Input
local State = SkyCarPilotHudView.Look

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function check(cond: boolean, message: string)
	if not cond then
		error(message, 2)
	end
end

local function readout(over: { [string]: any }): SkyCarPilotHudView.Readout
	local r = {
		speed = 0,
		height = 0,
		altitude = 0,
		clearance = nil,
		limit = false,
		low = false,
		stopped = true,
		locked = false,
		up = false,
		down = false,
		boost = false,
	}
	for k, v in over do
		r[k] = v
	end
	return r
end

test("the state word follows what is held, BOOST over a climb, a hover only at rest", function()
	local function word(over: { [string]: any }): string
		return SkyCarPilotHudView.state(readout(over), W)
	end
	check(word({}) == W.Hover, "rest reads " .. word({}))
	check(word({ up = true, stopped = false }) == W.Climb, "UP reads " .. word({ up = true }))
	check(word({ down = true }) == W.Descend, "DOWN reads " .. word({ down = true }))
	check(word({ up = true, boost = true }) == W.Boost, "BOOST doesn't win")
	check(word({ stopped = false }) == W.Cruise, "moving reads " .. word({ stopped = false }))
	check(word({ up = true, down = true }) == W.Hover, "UP and DOWN together don't cancel")
	check(word({ up = true, down = true, stopped = false }) == W.Cruise, "UP and DOWN while moving")
end)

test("the state slot reserves every state word", function()
	local seen: { [string]: boolean } = {}
	for _, w in SkyCarPilotHudView.states(W) do
		seen[w] = true
	end
	for _, w in { W.Hover, W.Climb, W.Descend, W.Cruise, W.Boost } do
		check(seen[w] == true, "the reserve misses " .. w)
	end
end)

test("speed and height read whole metres, never negative, in the units' format", function()
	local studs = 100 / MPS
	check(
		SkyCarPilotHudView.speed(studs, W, MPS) == string.format(W.SpeedFormat, 100),
		"speed " .. SkyCarPilotHudView.speed(studs, W, MPS)
	)
	check(SkyCarPilotHudView.height(studs, W, MPS) == string.format(W.HeightFormat, 100), "height")
	check(SkyCarPilotHudView.speed(-5, W, MPS) == string.format(W.SpeedFormat, 0), "a negative speed shows")
end)

test("key caps: L and SPACE on a keyboard, B alone on a gamepad, none on touch, never UP, DOWN or BOOST", function()
	local kb = SkyCarPilotHudView.caps(KEYS, Input.Keyboard, PREFIX)
	check(kb.lock == "L" and kb.exit == "SPACE", "keyboard caps " .. tostring(kb.lock) .. " " .. tostring(kb.exit))
	local pad = SkyCarPilotHudView.caps(KEYS, Input.Gamepad, PREFIX)
	check(pad.lock == nil and pad.exit == "B", "gamepad caps " .. tostring(pad.lock) .. " " .. tostring(pad.exit))
	local touch = SkyCarPilotHudView.caps(KEYS, Input.Touch, PREFIX)
	check(touch.lock == nil and touch.exit == nil, "touch draws a cap")
	local c = SkyCarPilotHudView.controls(readout({}), Input.Keyboard, W, kb)
	check(c.up == nil and c.down == nil and c.boost == nil, "desktop draws UP, DOWN or BOOST")
end)

test("EXIT looks Unavailable up high and Rest when low; LOCK is Lit and reads LOCKED when on", function()
	local caps = SkyCarPilotHudView.caps(KEYS, Input.Keyboard, PREFIX)
	local high = SkyCarPilotHudView.controls(readout({ low = false }), Input.Keyboard, W, caps)
	local low = SkyCarPilotHudView.controls(readout({ low = true }), Input.Keyboard, W, caps)
	check(high.exit.state == State.Unavailable and low.exit.state == State.Rest, "EXIT's look doesn't follow low")
	check(high.exit.cap == "SPACE", "EXIT's cap goes with it")
	local locked = SkyCarPilotHudView.controls(readout({ locked = true }), Input.Keyboard, W, caps)
	check(locked.lock.text == W.Locked and locked.lock.state == State.Lit, "LOCKED isn't lit")
	check(high.lock.text == W.Lock and high.lock.state == State.Rest, "LOCK at rest")
end)

test("touch carries UP, DOWN and BOOST, Lit exactly while held", function()
	local caps = SkyCarPilotHudView.caps(KEYS, Input.Touch, PREFIX)
	local c = SkyCarPilotHudView.controls(readout({ up = true }), Input.Touch, W, caps)
	check(c.up ~= nil and c.down ~= nil and c.boost ~= nil, "a button is missing")
	if c.up ~= nil and c.down ~= nil and c.boost ~= nil then
		check(c.up.state == State.Lit and c.down.state == State.Rest and c.boost.state == State.Rest, "held look wrong")
		check(c.up.text == W.Up and c.down.text == W.Down and c.boost.text == W.Boost, "words wrong")
		check(c.up.cap == nil, "a touch button has a cap")
	end
end)

test("the toast: TOO HIGH answers EXIT, TURN BACK stands at a limit, otherwise none", function()
	check(SkyCarPilotHudView.toast(false, false, W) == nil, "a toast with nothing to say")
	check(SkyCarPilotHudView.toast(true, false, W) == W.TurnBack, "no TURN BACK at a limit")
	check(SkyCarPilotHudView.toast(false, true, W) == W.TooHigh, "no TOO HIGH")
	check(SkyCarPilotHudView.toast(true, true, W) == W.TooHigh, "TURN BACK hides the answer to a press")
end)

test("the indoor marker reads the car's distance in whole metres", function()
	check(
		SkyCarPilotHudView.marker(42 / MPS, W, MPS) == string.format(W.MarkerFormat, 42),
		"marker " .. SkyCarPilotHudView.marker(42 / MPS, W, MPS)
	)
end)

test("the passenger panel: title, the pilot's name in its own case, speed and height, nothing more", function()
	local p = SkyCarPilotHudView.passenger(
		readout({ speed = 31 / MPS, altitude = 310 / MPS, clearance = 4 / MPS }),
		"Dragonfly_Hanwoo_99x",
		W,
		MPS,
		REACH
	)
	check(p.title == W.Title and p.pilot == "Dragonfly_Hanwoo_99x", "title or name changed")
	check(
		p.speed == string.format(W.SpeedFormat, 31) and p.height == string.format(W.HeightFormat, 310),
		"readouts wrong"
	)
	check(p.clearance == string.format(W.ClearanceFormat, 4), "clearance line wrong: " .. p.clearance)
end)

test("the metre scale is the house's, derived from Kit.HallGear.StudsPerMetre", function()
	check(math.abs(MPS * Kit.HallGear.StudsPerMetre - 1) < 1e-9, "MetersPerStud is not 1 over StudsPerMetre")
	check(MPS ~= Kit.ClubLife.Show.MetersPerStud, "the sky car still reads the stadium's scale")
end)

test("HEIGHT is Root's height over the street and never reads the probe", function()
	check(SkyCarPilotHudView.altitude(2000, 1500) == 500, "altitude over the street")
	check(SkyCarPilotHudView.altitude(1400, 1500) == -100, "below the street is negative")
	check(SkyCarPilotHudView.altitude(300, nil) == 300, "an unknown street reads the zero plane")
	-- a probe miss (clearance nil) and a hit leave the same altitude, so HEIGHT never sticks at a probe's reach
	local miss = SkyCarPilotHudView.passenger(readout({ altitude = 500 }), "", W, MPS, REACH)
	local hit = SkyCarPilotHudView.passenger(readout({ altitude = 500, clearance = 40 }), "", W, MPS, REACH)
	check(miss.height == hit.height, "the clearance changed HEIGHT")
	check(miss.height == string.format(W.HeightFormat, SkyCarPilotHudView.metres(500, MPS)), "HEIGHT words")
	check(
		miss.height ~= string.format(W.HeightFormat, SkyCarPilotHudView.metres(Kit.SkyCar.Flight.HeightProbe, MPS)),
		"HEIGHT stuck at the probe's reach"
	)
end)

test("the clearance line: shown on a hit within reach, hidden on a miss or beyond reach", function()
	local hit = SkyCarPilotHudView.clearance(4 / MPS, W, MPS, REACH)
	check(hit == string.format(W.ClearanceFormat, 4), "hit: " .. hit)
	check(SkyCarPilotHudView.clearance(nil, W, MPS, REACH) == "", "a miss shows a line")
	check(SkyCarPilotHudView.clearance(REACH, W, MPS, REACH) ~= "", "hidden at the reach")
	check(SkyCarPilotHudView.clearance(REACH + 1, W, MPS, REACH) == "", "shown beyond the reach")
	check(string.upper(hit) == hit and not string.find(hit, "\u{B7}"), "not upper case or has a middle dot")
end)

print(passed .. " passed, " .. #failed .. " failed")
if #failed > 0 then
	error("tests failed: " .. table.concat(failed, ", "))
end
