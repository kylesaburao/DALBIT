-- Offline tests for the shared work props' rules (brief 61 item 88, mech-design.md sections 2 and 3, slice 1):
-- WorkPropsRules from a snapshot of the jobs' state to the props wanted (the rail's slips and pass tickets, a cook's clip
-- and dish, the pass's plates and slots, the bell, the trays, the racks and the tables), THE LINE's held cues and FLIP's
-- look, against WorkConfig and LineConfig. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitWork/tests/workpropsrules.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local LineConfig = require("../../DalbitLine/LineConfig")
local WorkConfig = require("../WorkConfig")
local WorkGearConfig = require("../WorkGearConfig")
local WorkGearNames = require("../WorkGearNames")
local WorkPropsConfig = require("../WorkPropsConfig")
local WorkPropsRules = require("../WorkPropsRules")
local WorkKit = require("./WorkKit")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source (see the header)")
local Kit, Plan = WorkKit.load(planSrc, kitSrc)
local W = WorkConfig.build(Kit, Plan)

local R, C = WorkPropsRules, WorkPropsConfig
local Kind, Stage, Target = C.Kind, C.Stage, WorkGearNames.Target

-- Kitchen.STATE's shape: each state's name is its value
local STATES: { [string]: string } = {}
for _, s in { "Held", "Rail", "Cooking", "Ready", "Plating", "Plated" } do
	STATES[s] = s
end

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
local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-6 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local ctx = {
	work = W,
	states = STATES,
	names = { Bulgogi = "BULGOGI", KimchiJjigae = "KIMCHI JJIGAE" },
	cookSeconds = function(_dish: string?): number?
		return 20
	end,
}

local function snapshot(over: { [string]: any }): any
	local s: { [string]: any } = {
		rail = {},
		cooks = {},
		lamps = {},
		called = {},
		carries = {},
		slots = {},
		railLine = { from = { 0, 10, 0 }, along = { 1, 0, 0 }, length = 30 },
		railFacing = { 0, 0, 1 },
		stations = { Range = { top = { 5, 4, 5 }, along = { 1, 0, 0 }, facing = { 0, 0, 1 } } },
		plates = { from = { 0, 4, 0 }, along = { 1, 0, 0 }, length = 30 },
		trays = { from = { 30, 4, 2 }, along = { -1, 0, 0 }, length = 30 },
		trayPitch = 2.5,
	}
	for k, v in over do
		s[k] = v
	end
	return s
end

local function byKey(props: { any }): { [string]: any }
	local out = {}
	for _, p in props do
		assert(out[p.key] == nil, "a key twice: " .. p.key)
		out[p.key] = p
	end
	return out
end

test("the rail's slips: words, order, pick boxes and pitch", function()
	local props = byKey(R.wanted(
		snapshot({
			rail = {
				{ id = 1, state = STATES.Rail, dish = "Bulgogi", number = 12 },
				{ id = 2, state = STATES.Held, dish = "Stew" },
				{ id = 3, state = STATES.Cooking, dish = "Bulgogi" }, -- an NPC cook's: stays, no box
			},
		}),
		ctx
	))
	local a, b, c = props["Slip:1"], props["Slip:2"], props["Slip:3"]
	eq(a.words[1], "BULGOGI", "the dish's MENU word")
	eq(a.words[2], string.format(W.Client.TableFormat :: string, "12"), "the table")
	eq(b.words[1], W.ClassWords.Stew, "a class's word")
	eq(a.target, Target.Slip, "a Rail slip is COOK's")
	eq(a.targetId, "1", "its id")
	eq(b.target, nil, "a Held slip takes no press")
	eq(c.target, nil, "an NPC's Cooking slip takes no press")
	near(a.at[1], C.Slip.Pitch * 0.5, "the oldest at the left")
	near(b.at[1] - a.at[1], C.Slip.Pitch, "at the slip pitch")
	near(a.at[2], 10 - C.Slip.Drop - C.Slip.Height / 2, "hung under the rail")
	eq(props[Kind.Bell].target, Target.Bell, "the bell")
end)

test("a crowded rail closes up to its length", function()
	local rail = {}
	for i = 1, 50 do
		table.insert(rail, { id = i, state = STATES.Rail })
	end
	local props = byKey(R.wanted(snapshot({ rail = rail }), ctx))
	near(props["Slip:2"].at[1] - props["Slip:1"].at[1], 30 / 50, "closed up")
	assert(props["Slip:50"].at[1] < 30, "the last inside the rail")
end)

test("a player's cook: the clip and the dish at the station", function()
	local props = byKey(R.wanted(
		snapshot({
			rail = { { id = 4, state = STATES.Cooking, dish = "KimchiJjigae", number = 3 } },
			cooks = { { ticket = 4, method = "Stew", i = 2, dish = "KimchiJjigae", holdAt = 100, stepAt = 90 } },
		}),
		ctx
	))
	eq(props["Slip:4"], nil, "the slip left the rail")
	local clip, dish = props["Clip:4"], props["Dish:4"]
	eq(clip.words[1], "KIMCHI JJIGAE", "the clip's dish")
	eq(#clip.lines, 3, "the stew's three steps")
	eq(clip.lines[1].word, W.Cook.Words.Add .. " " .. WorkGearConfig.Tools.Chopsticks.word, "ADD CHOPSTICKS")
	eq(clip.lines[1].state, C.Line.Done, "done struck")
	eq(clip.lines[2].state, C.Line.Lit, "current lit")
	eq(clip.lines[3].state, C.Line.Ahead, "ahead")
	near(clip.at[2], 4 + C.Clip.Lift, "over the station")
	eq(dish.target, Target.Food, "the Food box")
	eq(dish.targetId, "4", "by ticket")
	eq(dish.stage, Stage.Hold, "SIMMER is a hold")
	eq(dish.holdAt, 100, "the hold's begin")
	eq(dish.stepAt, nil, "no gap time on a hold")
end)

test("two cooks on one station stand apart", function()
	local props = byKey(R.wanted(
		snapshot({
			rail = { { id = 5, state = STATES.Cooking }, { id = 6, state = STATES.Cooking } },
			cooks = { { ticket = 6, method = "Rice", i = 1 }, { ticket = 5, method = "Tea", i = 1 } },
		}),
		ctx
	))
	near(props["Dish:6"].at[1] - props["Dish:5"].at[1], C.Dish.Gap, "apart by the gap")
	near((props["Dish:6"].at[1] + props["Dish:5"].at[1]) / 2, 5, "centred on the station")
end)

test("the stages follow the step", function()
	eq(select(2, R.stage("Meat", 1, W)), Stage.Slab, "SLICE: the slab")
	eq(select(2, R.stage("Meat", 2, W)), Stage.Dish, "PLATE: the strips")
	eq(select(2, R.stage("Fry", 1, W)), Stage.Raw, "FRY: beside the griddle")
	eq(select(2, R.stage("Fry", 2, W)), Stage.Griddle, "FLIP: on the griddle")
	eq(select(2, R.stage("Cold", 0, W)), Stage.Vessel, "an unknown step reads as the first")
	eq(R.stage("Nothing", 1, W), nil, "an unknown method")
	for method, m in W.Cook.Methods do
		for i, step in m.steps do
			assert(C.StepStage[step] ~= nil, method .. "'s " .. step .. " has a stage")
			eq(select(1, R.stage(method, i, W)), step, method .. " step " .. i)
		end
	end
end)

test("the pass: plates at their slots, pass tickets boxed while Ready", function()
	local snap = snapshot({
		rail = {
			{ id = 7, state = STATES.Ready, dish = "Bulgogi", perfect = true },
			{ id = 8, state = STATES.Plating },
			{ id = 9, state = STATES.Ready },
		},
		slots = { [7] = 3, [8] = 1 },
	})
	local props = byKey(R.wanted(snap, ctx))
	local pitch = WorkGearConfig.Pass.SlotPitch
	near(props["Plate:7"].at[1], 2.5 * pitch, "slot 3")
	eq(props["Plate:7"].target, Target.Plate, "a Ready plate's box")
	eq(props["Plate:7"].perfect, true, "a PERFECT dish")
	eq(props["Plate:8"].target, nil, "a plate being plated takes no press")
	eq(props["Plate:9"], nil, "no slot, no plate")
	eq(props["PassTicket:7"].target, Target.Ticket, "its ticket's box")
	eq(props["PassTicket:8"].target, nil, "plating: none")
	eq(props["PassTicket:9"].target, nil, "waiting past the slots: a slip with no box")
end)

test("the plate slots stay put: a plate added or matched moves no other", function()
	local s = R.slots({}, { 9, 4, 7 }, 12)
	eq(s[9], 1, "the order's first in the first free slot")
	eq(s[4], 2, "the second")
	eq(s[7], 3, "the third")
	-- a fresh shuffle with a new plate: the placed ones keep their slots, the new one takes the first free
	local added = R.slots(s, { 7, 5, 9, 4 }, 12)
	eq(added[9], 1, "9 stays")
	eq(added[4], 2, "4 stays")
	eq(added[7], 3, "7 stays")
	eq(added[5], 4, "the new plate in the first free slot")
	-- 4 matched: its slot frees, nobody moves, and the next new plate takes it
	local matched = R.slots(added, { 5, 7, 9 }, 12)
	eq(matched[4], nil, "the matched plate leaves")
	eq(matched[9], 1, "9 stays")
	eq(matched[7], 3, "7 stays")
	eq(matched[5], 4, "5 stays")
	local refill = R.slots(matched, { 8, 5, 7, 9 }, 12)
	eq(refill[8], 2, "a new plate takes the freed slot")
	eq(refill[5], 4, "and moves no other")
	eq(next(R.slots(s, {}, 12)), nil, "an empty pass")
end)

test("past the pass's slots plates wait, then fill slots as they free", function()
	local full = R.slots({}, { 1, 2, 3 }, 2)
	eq(full[1], 1, "the first")
	eq(full[2], 2, "the second")
	eq(full[3], nil, "past the count it waits")
	local freed = R.slots(full, { 3, 2 }, 2)
	eq(freed[2], 2, "2 stays")
	eq(freed[3], 1, "the waiting plate takes the freed slot")
	local shrunk = R.slots({ [5] = 13 }, { 5 }, 12)
	eq(shrunk[5], 1, "a slot past the count is not kept")
end)

test("the trays from the hot end, called, and capped", function()
	local lamps = {}
	for i = 1, 20 do
		table.insert(lamps, { id = i })
	end
	local props = byKey(R.wanted(snapshot({ lamps = lamps, called = { [2] = true } }), ctx))
	near(props["Tray:1"].at[1], 30 - 1.25, "the first at the hot end")
	eq(props["Tray:1"].target, Target.PassTray, "TAKE TRAY's box")
	eq(props["Tray:1"].targetId, "1", "by ticket")
	eq(props["Tray:2"].called, true, "the called tray glows")
	eq(props["Tray:1"].called, nil, "the rest do not")
	local most = math.floor((30 - 2 * C.Bell.Radius - C.Tray.Gap) / 2.5)
	assert(props["Tray:" .. most] ~= nil and props["Tray:" .. (most + 1)] == nil, "capped clear of the bell")
	near(props[Kind.Bell].at[1], 30 - (30 - C.Bell.Radius), "the bell at the row's far end")
end)

test("the racks and the delivery tables", function()
	local props = byKey(R.wanted(
		snapshot({
			rackLoad = { 1, 2, 3 },
			carries = { { key = "T1", at = { 4, 5, 6 } }, { key = "T1", at = { 4, 5, 6 } } },
		}),
		ctx
	))
	local load = props[Kind.Rack .. C.Sep .. C.RackId.Load]
	eq(load.target, Target.LiftRack, "the load rack's box")
	near(load.at[2], 2 + C.Rack.Lift, "at the car's rack")
	eq(load.tray, nil, "151's rack shows no tray")
	eq(props[Kind.Rack .. C.Sep .. C.RackId.Pickup], nil, "no arrived tray, no pickup rack")
	local t = props["Table:T1"]
	eq(t.target, Target.Table, "the table's box")
	eq(t.targetId, "T1", "by key, once")
	local lower = byKey(R.wanted(snapshot({ rackPickup = { 0, 0, 0 } }), ctx))
	eq(lower[Kind.Rack .. C.Sep .. C.RackId.Pickup].tray, true, "the pickup's tray shows")
end)

test("no rail, no stations: nothing breaks", function()
	local snap = snapshot({
		stations = {},
		rail = { { id = 1, state = STATES.Rail } },
		cooks = { { ticket = 1, method = "Stew", i = 1 } },
	})
	snap.railLine, snap.plates, snap.trays = nil, nil, nil
	local props = R.wanted(snap, ctx)
	eq(#props, 0, "nothing to place")
end)

test("a held step's cues", function()
	local band = LineConfig.Holds.Simmer
	local start = R.holdCues(band, 0)
	eq(start.ramp, 0, "no boil at the begin")
	near(start.rampLeft, band.greenFrom, "builds to greenFrom")
	eq(#start.events, 3, "rattle, steam and hiss to come")
	eq(start.events[1].cue, C.Cue.Rattle, "the rattle first")
	near(start.events[1].after, band.greenFrom, "at greenFrom")
	near(start.events[3].after, band.amberTo, "the hiss at amberTo")
	eq(start.thick, false, "thin steam")
	local late = R.holdCues(band, band.greenTo + 0.1)
	eq(late.ramp, 1, "full boil")
	eq(late.thick, true, "thick past greenTo")
	eq(#late.events, 1, "only the hiss left")
	eq(late.events[1].cue, C.Cue.Hiss, "the hiss")
end)

test("FLIP's piece browns with the grill's stages", function()
	local stage0 = R.flipLook(10, 10, 20)
	eq(stage0, "raw", "raw at the FRY")
	local s1, _, share1 = R.flipLook(10, 10 + 20 * LineConfig.FlipShares.DoneAt + 0.01, 20)
	eq(s1, "done", "done at DoneAt")
	local _, _, share0 = R.flipLook(10, 10, 20)
	assert(share1 > share0, "the sizzle sharpens as it browns")
	local _, _, burnt = R.flipLook(10, 1000, 20)
	eq(burnt, 1, "burnt: the sharpest")
end)

test("cook seconds and dish words", function()
	local food = Kit.Food
	local classOf = { Bulgogi = "MeatThin" }
	local kc = food.Table.KitchenClass.MeatThin
	eq(R.cookSeconds("Bulgogi", classOf, food), food.Kitchen.Classes[kc].cook, "by the menu class")
	eq(R.cookSeconds(nil, classOf, food), nil, "no dish")
	eq(R.dishWord("Bulgogi", ctx.names, W), "BULGOGI", "a name")
	eq(R.dishWord("Nope", ctx.names, W), nil, "nothing for an unknown key")
end)

test("an NPC class ticket's dish resolves to a menu item of its kitchen class", function()
	local kc = Kit.Food.Table.KitchenClass
	local classOf = { Zeta = "MeatThin", Alpha = "MeatThin", Soup = "Stew" }
	local reps = R.representatives(classOf, kc)
	eq(reps[kc.MeatThin], "Alpha", "the first key by sort")
	eq(reps[kc.Stew], "Soup", "a lone item")
	eq(reps[kc.Drink], nil, "a class with no menu item stays unresolved")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("workpropsrules tests failed: " .. table.concat(failed, "; "))
end
