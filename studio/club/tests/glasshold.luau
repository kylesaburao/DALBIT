-- Offline tests for a drink in hand while dancing (the pure module studio/club/client/GlassHold.luau, phase 6b2,
-- decision 22) with the real Kit.Bars and stub tracks: when the arm override is wanted, that it loads once, plays and
-- stops only on a change, and loads again after a reset. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/glasshold.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim (beside this test) loads Kit behind those stubs. It
-- prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local GlassHold = require("../client/GlassHold")

local B = Kit.Bars

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- a stub AnimationTrack logging its plays, stops and destroys
local function track(log)
	local t = {}
	function t:Play(fade)
		table.insert(log, "play " .. tostring(fade))
	end
	function t:Stop(fade)
		table.insert(log, "stop " .. tostring(fade))
	end
	function t:Destroy()
		table.insert(log, "destroy")
	end
	return t
end

test("Kit: the override is uploaded and plays above the dances' Action priority", function()
	eq(B.GlassHold.Anim, Kit.Celeb.Anim.GlassHold, "the uploaded id")
	eq(B.GlassHold.Anim ~= 0, true, "uploaded")
	eq(B.GlassHold.Priority, "Action2", "above Action")
	eq(B.HeldKind, "Glass", "the glass kind")
end)

test("wants: dancing, in ECLIPSE and a glass in the hand, all three", function()
	local k = B.HeldKind
	eq(GlassHold.wants(true, true, k, k), true, "all three")
	eq(GlassHold.wants(false, true, k, k), false, "not dancing")
	eq(GlassHold.wants(true, false, k, k), false, "outside ECLIPSE")
	eq(GlassHold.wants(true, true, nil, k), false, "an empty hand")
	eq(GlassHold.wants(true, true, "Card", k), false, "a photocard")
end)

test("holder: loads once, plays and stops only on a change, fades as given", function()
	local log, loads = {}, 0
	local h = GlassHold.new(function()
		loads += 1
		return track(log)
	end)
	h.sync(false, 0.2)
	eq(loads, 0, "not loaded until wanted")
	h.sync(true, 0.2)
	h.sync(true, 0.2)
	h.sync(false, 0.2)
	h.sync(false, 0.2)
	h.sync(true, 0.2)
	eq(loads, 1, "loaded once")
	eq(table.concat(log, ","), "play 0.2,stop 0.2,play 0.2", "one play and one stop per change")
end)

test("holder: a reset stops and drops the track; the next want loads a new one; no track is no play", function()
	local log, loads = {}, 0
	local h = GlassHold.new(function()
		loads += 1
		return track(log)
	end)
	h.sync(true)
	h.reset()
	eq(table.concat(log, ","), "play nil,stop nil,destroy", "stopped and destroyed")
	h.sync(true)
	eq(loads, 2, "loaded again")
	local none = GlassHold.new(function()
		return nil
	end)
	none.sync(true)
	eq(none.on, false, "nothing loaded, nothing on")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
