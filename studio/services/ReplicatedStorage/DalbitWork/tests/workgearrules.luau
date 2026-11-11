-- Offline tests for the work tools' rules and config (brief 61 item 88, mech-design.md sections 2 and 3):
-- WorkGearRules (a press's tool, a chip's kit, a target's key, the aim's pick) against WorkConfig's chips and cook
-- methods, and WorkGearConfig's keys against Kit. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitWork/tests/workgearrules.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local WorkConfig = require("../WorkConfig")
local WorkGearConfig = require("../WorkGearConfig")
local WorkGearNames = require("../WorkGearNames")
local WorkGearRules = require("../WorkGearRules")
local WorkNames = require("../WorkNames")
local WorkKit = require("./WorkKit")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source (see the header)")
local Kit, Plan = WorkKit.load(planSrc, kitSrc)
local W = WorkConfig.build(Kit, Plan)

local Tool, Target = WorkGearNames.Tool, WorkGearNames.Target
local Offer, Request, Verb = WorkNames.Offer, WorkNames.Request, WorkNames.Verb
local R = WorkGearRules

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
local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end
local function list(t: { string }): string
	return table.concat(t, ",")
end
local function has(t: { string }, v: string): boolean
	return table.find(t, v) ~= nil
end

local function chip(id: string)
	for _, c in W.Chips do
		if c.id == id then
			return c
		end
	end
	error("no chip " .. id)
end

-- catches: a LINE step with no tool (a cook could never press it), a step tool off the design's table, or a stale
-- entry in Steps that no method has (a renamed step or method in WorkConfig)
test("every LINE step names its tool, as the design's table", function()
	local design = {
		Meat = { Slice = Tool.Knife, Plate = Tool.Chopsticks },
		Stew = { Add = Tool.Chopsticks, Simmer = Tool.Ladle, Ladle = Tool.Ladle },
		Fry = { Fry = Tool.Spatula, Flip = Tool.Spatula, Plate = Tool.Spatula },
		Cold = { Assemble = Tool.Chopsticks },
		Rice = { Scoop = Tool.Ladle },
		Egg = { Whisk = Tool.Chopsticks, Steam = Tool.Ladle },
		Tea = { Brew = Tool.Ladle },
	}
	for method, entry in W.Cook.Methods do
		for _, step in entry.steps do
			local tool = R.toolFor(Offer.Step, step, method)
			assert(tool ~= nil, method .. " " .. step .. " has no tool")
			eq(tool, design[method][step], method .. " " .. step)
		end
	end
	for method, steps in WorkGearConfig.Steps do
		local entry = W.Cook.Methods[method]
		assert(entry ~= nil, "Steps has a method WorkConfig lacks: " .. method)
		for step in steps do
			assert(has(entry.steps, step), "Steps has a step " .. method .. " lacks: " .. step)
		end
	end
end)

-- catches: one table for PLATE across methods (Meat's PLATE is CHOPSTICKS, Fry's SPATULA)
test("a step's tool depends on its method", function()
	eq(R.toolFor(Offer.Step, "Plate", "Meat"), Tool.Chopsticks, "Meat PLATE")
	eq(R.toolFor(Offer.Step, "Plate", "Fry"), Tool.Spatula, "Fry PLATE")
	eq(R.toolFor(Offer.Step, "Plate", nil), nil, "no method")
	eq(R.toolFor(Offer.Step, "Nope", "Meat"), nil, "an unknown step")
end)

-- catches: slice 1's verbs naming the wrong tool, or a free verb (COOK, CALL) naming one, so a press is refused
test("slice 1's verbs name the design's tools", function()
	eq(R.toolFor(Offer.Run), Tool.Tray, "RUN")
	eq(R.toolFor(Offer.Carry), Tool.Tray, "TAKE TRAY")
	eq(R.toolFor(Offer.Deliver), Tool.Tray, "DELIVER")
	eq(R.toolFor(Request.Match), Tool.Cloth, "MATCH")
	eq(R.toolFor(Offer.Cook), nil, "COOK takes any tool")
	eq(R.toolFor(Request.Call), nil, "CALL takes any tool")
	eq(R.toolFor(Offer.Grill), nil, "tableside is not converted in slice 1")
	eq(R.toolFor(Offer.TakeCoat), nil, "the front roles are not converted in slice 1")
end)

-- catches: a wrong tool let through, the right one refused, or a nil offer tool refusing anything
test("the tool check: a wrong tool refused, a nil offer tool takes any", function()
	eq(R.toolOk(Tool.Knife, Tool.Knife), true, "the right tool")
	eq(R.toolOk(Tool.Knife, Tool.Ladle), false, "a wrong tool")
	eq(R.toolOk(Tool.Knife, nil), false, "no tool out")
	eq(R.toolOk(nil, Tool.Ladle), true, "any tool")
	eq(R.toolOk(nil, nil), true, "no tool named, none out")
end)

-- catches: a kit out of the design's order (the hotbar's slots follow it), a tool twice, or the DJ given tools
test("the kits follow the design", function()
	eq(list(R.kitFor("Cook", W)), "Knife,Spatula,Ladle,Chopsticks,Tongs", "COOK")
	eq(list(R.kitFor("Pass", W)), "Cloth,Tray", "PASS")
	eq(list(R.kitFor("Server", W)), "Tray,Tongs", "SERVER")
	eq(list(R.kitFor("Runner", W)), "Tray,Tongs", "RUNNER")
	eq(list(R.kitFor("GlassBar", W)), "Jigger,Shaker,BarSpoon,Tray", "GLASS BAR")
	eq(list(R.kitFor("VipHost", W)), "GuestList,Bottle", "VIP HOST")
	eq(list(R.kitFor("CoatCheck", W)), "Hanger", "COAT CHECK")
	eq(#R.kitFor("HallDj", W), 0, "the DJ")
	eq(pcall(R.kitFor, "Nobody", W), false, "an unknown chip")
end)

-- catches: a slice issuing a tool whose job is not worked with tools yet (TONGS before tableside, any tool to a
-- bartender before the bars), a chip outside the kitchen and the trays made live, or a live verb's tool left out
test("the live kits issue only this slice's tools", function()
	eq(list(R.liveKit("Cook", W)), "Knife,Spatula,Ladle,Chopsticks", "COOK: no TONGS until tableside")
	eq(list(R.liveKit("Pass", W)), "Cloth,Tray", "PASS")
	eq(list(R.liveKit("Server", W)), "Tray", "SERVER")
	eq(list(R.liveKit("Runner", W)), "Tray", "RUNNER")
	eq(#R.liveKit("GlassBar", W), 0, "GLASS BAR: the bars wait for slice 2")
	eq(#R.liveKit("EclipseBar", W), 0, "ECLIPSE BAR")
	eq(#R.liveKit("VipHost", W), 0, "VIP HOST")
	eq(#R.liveKit("CoatCheck", W), 0, "COAT CHECK")
	eq(#R.liveKit("HallDj", W), 0, "the DJ")
	eq(pcall(R.liveKit, "Nobody", W), false, "an unknown chip")
	local ids = {}
	for id in R.liveChips(W) do
		table.insert(ids, id)
	end
	table.sort(ids)
	eq(table.concat(ids, ","), "Cook,LowerServer,Pass,Runner,Server", "slice 1's live chips")
	for _, set in { WorkGearConfig.Live, WorkGearConfig.Beside } do
		for verb in set do
			local known = false
			for _, v in WorkNames.Verb do
				known = known or v == verb
			end
			assert(known, tostring(verb) .. " is no WorkNames.Verb")
			assert(WorkGearConfig.Live[verb] == nil or WorkGearConfig.Beside[verb] == nil, verb .. " is in both")
		end
	end
end)

-- catches: a chip verb WorkConfig gains with no kit, a slice 1 press whose tool the chip's kit lacks (a job no one
-- on the chip could do), or a kit over the hotbar's room
test("every chip's verbs are covered by its kit", function()
	local slice1 = {
		[Verb.Cook] = { Offer.Cook },
		[Verb.Plate] = { Request.Match, Request.Call },
		[Verb.Run] = { Offer.Run },
		[Verb.Carry] = { Offer.Carry, Offer.Deliver },
	}
	for _, c in W.Chips do
		local ok, kit = pcall(R.kitFor, c.id, W)
		assert(ok, c.id .. ": " .. tostring(kit))
		assert(#kit <= 5, c.id .. " has more than five tools")
		for _, verb in c.jobs do
			for _, press in slice1[verb] or {} do
				local tool = R.toolFor(press)
				assert(tool == nil or has(kit, tool), c.id .. " lacks " .. tostring(tool) .. " for " .. press)
			end
			if verb == Verb.Cook then
				for method, entry in W.Cook.Methods do
					for _, step in entry.steps do
						local tool = R.toolFor(Offer.Step, step, method) :: string
						assert(has(kit, tool), c.id .. " lacks " .. tool .. " for " .. step)
					end
				end
			end
		end
	end
	assert(has(chip("Server").jobs, Verb.Carry), "SERVER carries")
end)

-- catches: a tool with no word, part or gesture, a colour that is not a Kit.Palette key, or a gesture that is
-- neither Kit.Npc.Anim's nor a new slot (WorkGear would build nothing, or play nothing)
test("every tool's model, word and gesture resolve", function()
	for _, tool in WorkGearNames.ToolOrder do
		local spec = WorkGearConfig.Tools[tool]
		assert(spec ~= nil, tool .. " has no spec")
		assert(spec.word ~= "" and string.upper(spec.word) == spec.word, tool .. "'s word is not upper case")
		assert(#spec.parts > 0 or spec.kitModel ~= nil, tool .. " has no model")
		for _, part in spec.parts do
			assert(Kit.Palette[part.finish] ~= nil, tool .. ": no Kit.Palette." .. part.finish)
			eq(#part.size, 3, tool .. " size")
			eq(#part.at, 3, tool .. " at")
		end
		local g = spec.gesture
		assert(Kit.Npc.Anim[g] ~= nil or WorkGearNames.Anim[g] ~= nil, tool .. ": no gesture " .. g)
	end
	local words = {}
	for _, spec in WorkGearConfig.Tools do
		assert(words[spec.word] == nil, "two tools say " .. spec.word)
		words[spec.word] = true
	end
end)

local REACH, TOL = W.StationReach, WorkGearConfig.Aim.Tolerance
local ORIGIN = { 0, 2, REACH + 2 } -- the camera, behind the character and out of reach of what is near it
local FROM = { 0, 0, 0 } -- the character
local AHEAD = { origin = ORIGIN, dir = { 0, 0, -1 } }
local function opts(assist: boolean)
	return { assist = assist, tolerance = TOL, reach = REACH, from = FROM }
end

-- catches: the hit target lost to a nearer-centred one, or a far hit taken over a near one
test("the pick takes the hit target first", function()
	local cands = {
		{ key = "a", center = { 0.2, 2, -2 } },
		{ key = "b", center = { 3, 2, -3 }, hit = true },
	}
	eq(R.pick(cands, AHEAD, opts(true)), "b", "the hit, assisted")
	eq(R.pick(cands, AHEAD, opts(false)), "b", "the hit, touch")
	table.insert(cands, { key = "c", center = { 0, 2, -5 }, hit = true })
	table.insert(cands, { key = "d", center = { 0, 2, 1 }, hit = true })
	eq(R.pick(cands, AHEAD, opts(false)), "d", "of two hits, the nearer the origin")
end)

-- catches: the gamepad's assist taking a target off past the tolerance, behind the camera, or not the nearest
test("the gamepad's assist takes the centre nearest the ray", function()
	local cands = {
		{ key = "far", center = { 0.9, 2, -3 } },
		{ key = "near", center = { 0.3, 2, -4 } },
		{ key = "wide", center = { 1.5, 2, -1 } },
	}
	eq(R.pick(cands, AHEAD, opts(true)), "near", "nearest the ray")
	eq(R.pick({ cands[3] }, AHEAD, opts(true)), nil, "past the tolerance")
	-- in reach of the character, but behind the ray's origin
	local back = { key = "back", center = { 0, 2, REACH + 3 } }
	local backOpts = { assist = true, tolerance = TOL, reach = REACH, from = { 0, 2, REACH + 4 } }
	eq(R.pick({ back }, AHEAD, backOpts), nil, "behind the origin")
	local long = { origin = ORIGIN, dir = { 0, 0, -50 } }
	eq(R.pick(cands, long, opts(true)), "near", "a long dir")
	eq(R.pick(cands, { origin = ORIGIN, dir = { 0, 0, 0 } }, opts(true)), nil, "a zero dir")
end)

-- catches: a stray tap firing a step on the target nearest it (no assist on touch or mouse)
test("no assist on touch or mouse", function()
	local cands = { { key = "near", center = { 0.3, 2, -4 } } }
	eq(R.pick(cands, AHEAD, opts(false)), nil, "a tap that hits nothing")
end)

-- catches: reach measured from the camera, or a target past reach taken by a hit or the assist
test("out of reach picks nothing", function()
	local far = { key = "far", center = { 0, 2, -(REACH + 1) }, hit = true }
	eq(R.pick({ far }, AHEAD, opts(true)), nil, "a hit past reach")
	eq(R.pick({ { key = "far", center = { 0.2, 2, -(REACH + 1) } } }, AHEAD, opts(true)), nil, "an assist past reach")
	-- past reach from the camera, near the character: in reach
	eq(R.pick({ { key = "close", center = { 0, 2, -1 }, hit = true } }, AHEAD, opts(false)), "close", "reach from")
	eq(R.pick({ far, { key = "near", center = { 0.2, 2, -3 } } }, AHEAD, opts(true)), "near", "a hit past reach yields")
end)

-- catches: a key that does not round trip, an id with the separator cut at its last one, or a stray kind accepted
test("a target key round trips", function()
	for _, kind in Target do
		local k, id = R.parseTarget(R.targetKey(kind))
		eq(k, kind, "kind alone")
		eq(id, nil, "no id")
	end
	local offerId = string.format(WorkNames.OfferId.Step, "T7", 2)
	local k, id = R.parseTarget(R.targetKey(Target.Slip, offerId))
	eq(k, Target.Slip, "kind")
	eq(id, offerId, "an id with separators")
	local k2, id2 = R.parseTarget(R.targetKey(Target.Table, ""))
	eq(k2, Target.Table, "empty id kind")
	eq(id2, "", "an empty id")
	eq(R.parseTarget("Nowhere:1"), nil, "an unknown kind")
	eq(R.parseTarget(""), nil, "an empty key")
end)

-- catches: an id-less offer taking a pick box before the exact one, a key matched across kinds, an offer with no
-- target (a prompt) picked by a press, or a stray key taking an offer
test("a pick box's key finds its offer", function()
	local slip = { id = "cook", target = R.targetKey(Target.Slip) }
	local food7 = { id = "step7", target = R.targetKey(Target.Food, "T7") }
	local trays = { id = "carry", target = R.targetKey(Target.PassTray) }
	local tray7 = { id = "run7", target = R.targetKey(Target.PassTray, "T7") }
	local prompt = { id = "greet" }
	local offers = { prompt, slip, trays, food7, tray7 }
	local function idOf(key: string): string?
		local o = R.offerFor(offers, key)
		return if o ~= nil then o.id else nil
	end
	eq(idOf(R.targetKey(Target.Slip, "T3")), "cook", "any slip")
	eq(idOf(R.targetKey(Target.Food, "T7")), "step7", "the exact food")
	eq(R.offerFor(offers, R.targetKey(Target.Food, "T8")), nil, "another ticket's food")
	eq(idOf(R.targetKey(Target.PassTray, "T7")), "run7", "exact before id-less")
	eq(idOf(R.targetKey(Target.PassTray, "T9")), "carry", "id-less takes the rest")
	eq(R.offerFor(offers, R.targetKey(Target.Bell)), nil, "no bell offered")
	eq(R.offerFor(offers, "Nowhere:T7"), nil, "an unknown kind")
	eq(R.offerFor({ prompt }, R.targetKey(Target.Slip)), nil, "a prompt is never picked")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("workgearrules tests failed: " .. table.concat(failed, "; "))
end
