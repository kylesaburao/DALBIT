-- Offline tests for the stew pot (ReplicatedStorage/DalbitFood/Stew.luau; 6b3-C). Plan.luau and Kit.luau are passed in
-- as source text and loaded in a shim environment (as grill.luau's). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitFood/tests/stew.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below are
-- the tests' own (item 43's shape), so the expectations don't move when Kit is tuned. The last test checks the real
-- Kit.Food.Stew.
local Stew = require("../Stew")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source (see the header)")

-- ---------------------------------------------------------------- Kit, offline
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
-- a colour with the methods Kit's other sections call while loading
local function colour(r, g, b)
	return { R = r, G = g, B = b, Lerp = function(self)
		return self
	end }
end
local function vector(x, y, z)
	return { X = x or 0, Y = y or 0, Z = z or 0 }
end
local modules = {}
local function load(src, name)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return colour(r / 255, g / 255, b / 255)
			end,
			new = colour,
		},
		Enum = enumProxy("Enum"),
		Vector3 = { new = vector },
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Kit = load(kitSrc, "Kit")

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

local function near(actual: number, expected: number, what: string?)
	if math.abs(actual - expected) > 1e-6 then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local CFG = { Spoonfuls = 8, LossEvery = 60, WaterAdds = 2 }
local ST = Stew.STATE

test("boil-down: a spoonful a minute on the burner, scorched at 0", function()
	local pot = Stew.new(100, CFG)
	eq(Stew.spoons(pot, 100, CFG), 8, "full")
	eq(Stew.state(pot, 100, CFG), ST.Simmering, "simmering")
	eq(Stew.spoons(pot, 159.9, CFG), 8, "part-way into the first minute still serves 8")
	eq(Stew.spoons(pot, 160, CFG), 7, "one minute, one spoonful")
	near(Stew.fill(pot, 220, CFG), 6 / 8, "fill for the look")
	eq(Stew.scorchAt(pot, CFG), 580, "8 minutes on")
	eq(Stew.state(pot, 579, CFG), ST.Simmering, "nearly dry")
	eq(Stew.spoons(pot, 579, CFG), 1, "one left")
	eq(Stew.state(pot, 580, CFG), ST.Scorched, "runs dry: scorched")
	eq(Stew.spoons(pot, 600, CFG), 0, "nothing to take")
	eq(Stew.needsClear(pot, 580, CFG), true, "ClearPot due")
end)

test("water: +2 spoonfuls, capped at full; no help once scorched", function()
	local pot = Stew.new(0, CFG)
	eq((Stew.water(pot, 30, CFG)), true, "a splash")
	eq(Stew.spoons(pot, 30, CFG), 8, "capped at full")
	near(Stew.level(pot, 30, CFG), 8, "level capped")
	near(Stew.level(pot, 210, CFG), 5, "3 minutes later")
	Stew.water(pot, 210, CFG)
	near(Stew.level(pot, 210, CFG), 7, "+2")
	eq(Stew.scorchAt(pot, CFG), 210 + 7 * 60, "the scorch moves out")
	local dry = Stew.new(0, CFG)
	local ok, why = Stew.water(dry, 500, CFG)
	eq(ok, false, "too late")
	eq(why, Stew.REASON.Scorched, "scorched")
	eq(Stew.state(dry, 500, CFG), ST.Scorched, "stays scorched")
end)

test("spoon: takes one, refuses when empty or scorched; eaten to the bottom on the burner scorches", function()
	local pot = Stew.new(0, CFG)
	for i = 1, 8 do
		eq((Stew.spoon(pot, 1, CFG)), true, "spoonful " .. i)
	end
	eq(Stew.state(pot, 1, CFG), ST.Scorched, "nothing left on the burner")
	local ok, why = Stew.spoon(pot, 2, CFG)
	eq(ok, false, "none left")
	eq(why, Stew.REASON.Scorched, "scorched")
	-- spoonfuls and boiling share the level
	local p2 = Stew.new(0, CFG)
	Stew.spoon(p2, 90, CFG) -- level 6.5 -> 5.5
	eq(Stew.spoons(p2, 90, CFG), 6, "a part spoonful still serves")
	eq(Stew.scorchAt(p2, CFG), 90 + 5.5 * 60, "scorch from the new level")
	-- off the burner it holds; emptied there it is Empty, which also wants clearing
	local p3 = Stew.new(0, CFG)
	Stew.setBurner(p3, false, 120, CFG)
	eq(Stew.state(p3, 9999, CFG), ST.Off, "off its burner")
	eq(Stew.spoons(p3, 9999, CFG), 6, "holding")
	eq(Stew.scorchAt(p3, CFG), nil, "no scorch off the burner")
	for _ = 1, 6 do
		Stew.spoon(p3, 10000, CFG)
	end
	eq(Stew.state(p3, 10000, CFG), ST.Empty, "eaten empty off the burner")
	local _, why3 = Stew.spoon(p3, 10000, CFG)
	eq(why3, Stew.REASON.Empty, "empty")
	eq(Stew.needsClear(p3, 10000, CFG), true, "ClearPot due")
end)

test("step: ClearPot once when the pot needs clearing; encode and decode", function()
	local pot = Stew.new(0, CFG)
	eq(#Stew.step(pot, 100, CFG), 0, "simmering")
	local events = Stew.step(pot, 500, CFG)
	eq(#events, 1, "one event")
	eq(events[1].kind, Stew.EVENT.ClearPot, "ClearPot")
	eq(events[1].at, 480, "at the scorch")
	eq(#Stew.step(pot, 501, CFG), 0, "only once")
	local p2 = Stew.new(10, CFG)
	Stew.spoon(p2, 70, CFG)
	local back = Stew.decode(Stew.encode(p2)) :: any
	for _, t in { 70, 100, 400, 600 } do
		near(Stew.level(back, t, CFG), Stew.level(p2, t, CFG), "level")
		eq(Stew.state(back, t, CFG), Stew.state(p2, t, CFG), "state")
	end
	eq(Stew.decode({}), nil, "no attributes, no pot")
	for k in Stew.encode(p2) do
		eq(table.find({ Stew.ATTR.Level, Stew.ATTR.At, Stew.ATTR.On, Stew.ATTR.Scorched }, k) ~= nil, true, k)
	end
end)

test("Kit.Food.Stew: item 43's values", function()
	local K = Kit.Food.Stew
	eq(K.Spoonfuls, 8, "8 spoonfuls for the table")
	eq(K.LossEvery, 60, "a spoonful a minute")
	eq(K.WaterAdds, 2, "water adds 2")
	local pot = Stew.new(0, K)
	eq(Stew.spoons(pot, 0, K), K.Spoonfuls, "a new pot is full")
	-- the pot's portion count (brief 37 answer 142) is its spoonfuls, so a spoonful lifted off it runs out
	eq(Kit.Food.Eat.Portions.Dish.Stew, K.Spoonfuls, "the pot's portions are its spoonfuls")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
