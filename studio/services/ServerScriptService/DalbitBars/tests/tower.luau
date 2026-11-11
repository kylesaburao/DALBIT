-- Offline tests for the champagne tower's runner (Tower, phase 6b2, decisions 34, 73) with the real Kit.Bars.Tower and
-- a world of stand-ins: seats, their occupants, a clock, and logs of what is built, prompted, given, poured, toasted and
-- removed. Plan.luau and Kit.luau are passed in as source text and loaded in a shim environment (as
-- DalbitFood/tests/menu.luau's). Run from the repo root with studio/services/ServerScriptService/DalbitBars/tests/run.sh.
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Tower = require("../Tower")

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

local TW = Kit.Bars.Tower

-- ---------------------------------------------------------------- harness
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

-- ---------------------------------------------------------------- the world
-- a booth "VIP" with four seats, a seat "Elsewhere" with no booth; players are tables with a character
local function world()
	local w = { t = 0, occupants = {}, built = {}, removed = {}, given = {}, toasts = {}, pours = {}, prompts = {},
		refuse = {} }
	local booth = { "s1", "s2", "s3", "s4" }
	function w.now()
		return w.t
	end
	function w.boothOf(seat)
		if table.find(booth, seat) then
			return { id = "VIP", at = "table centre", seats = booth, vip = w.vip }
		end
		return nil
	end
	function w.keyOf(_seat)
		return "Eclipse_1"
	end
	function w.build(at)
		local tower = { at = at, n = #w.built + 1 }
		table.insert(w.built, tower)
		return tower
	end
	function w.prompt(tower, owner, onPress)
		w.prompts[tower] = { owner = owner, press = onPress }
	end
	function w.remove(tower)
		table.insert(w.removed, tower)
	end
	function w.occupant(seat)
		return w.occupants[seat]
	end
	function w.characterOf(player)
		return player.character
	end
	function w.give(character)
		if w.refuse[character] then
			return false
		end
		table.insert(w.given, character)
		return true
	end
	function w.poured(tower, n)
		table.insert(w.pours, { tower = tower, n = n })
	end
	function w.toast(origin, members, opts)
		table.insert(w.toasts, { origin = origin, members = members, opts = opts })
		return {}
	end
	return w
end

local function player(name: string)
	return { name = name, character = { name = name .. "'s character" } }
end

-- ---------------------------------------------------------------- tests
test("deliver: the tower at the seat's booth, its POUR prompt for the orderer; none where the seat has no booth", function()
	local w = world()
	local r = Tower.new(TW, w)
	local ana = player("Ana")
	eq(r.deliver("s2", ana), "VIP", "the booth's id")
	eq(#w.built, 1, "one tower built")
	eq(w.built[1].at, "table centre", "at the booth's place")
	eq(w.prompts[w.built[1]].owner, ana, "the prompt is the orderer's")
	eq(r.towers.VIP.key, "Eclipse_1", "the seat's table key")
	eq(r.deliver("Elsewhere", ana), nil, "no booth, no tower")
	eq(#w.built, 1, "nothing more built")
end)

test("pour: by the orderer only, once; a coupe to each seated member and the orderer; their toast, kind Tower", function()
	local w = world()
	local r = Tower.new(TW, w)
	local ana, ben = player("Ana"), player("Ben")
	r.deliver("s1", ana)
	w.occupants.s1 = ana.character
	w.occupants.s3 = "NPC Kim"
	w.occupants.s4 = ben.character
	local ok, why = r.pour("VIP", ben)
	eq(ok, false, "Ben did not order it")
	eq(why, "notOwner", "why")
	eq(#w.given, 0, "nothing given")
	-- the prompt's press is the pour
	w.prompts[w.built[1]].press(ana)
	eq(#w.given, 3, "three coupes: the seated, the orderer once")
	eq(#w.toasts, 1, "one toast")
	local t = w.toasts[1]
	eq(t.origin, ana.character, "from the orderer")
	eq(#t.members, 3, "with everyone holding a coupe")
	eq(t.opts.kind, TW.Kind, "kind")
	eq(t.opts.key, "Eclipse_1", "key")
	eq(w.pours[1].n, 3, "three coupes off the tower")
	eq((r.pour("VIP", ana)), false, "a second pour")
	eq(#w.toasts, 1, "still one toast")
end)

test("pour: one whose hand will not take a coupe is left out; with nobody to toast there is no pour", function()
	local w = world()
	local r = Tower.new(TW, w)
	local ana = player("Ana")
	r.deliver("s1", ana)
	w.occupants.s2 = "NPC Lee"
	w.refuse["NPC Lee"] = true
	w.refuse[ana.character] = true
	local ok, why = r.pour("VIP", ana)
	eq(ok, false, "no pour")
	eq(why, "nobody", "why")
	eq(r.towers.VIP.poured, false, "still to pour")
	w.refuse[ana.character] = nil
	eq((r.pour("VIP", ana)), true, "the orderer alone")
	eq(#w.toasts[1].members, 1, "one member")
end)

test("sweep: the tower goes once its seats have stood empty for Clear; a new one replaces the booth's", function()
	local w = world()
	local r = Tower.new(TW, w)
	local ana = player("Ana")
	r.deliver("s1", ana)
	w.occupants.s1 = ana.character
	w.t = 100
	r.sweep()
	eq(#w.removed, 0, "seated")
	w.occupants.s1 = nil
	r.sweep()
	w.t += TW.Clear / 2
	r.sweep()
	eq(#w.removed, 0, "empty, not yet Clear")
	w.occupants.s2 = "NPC Kim"
	r.sweep()
	w.occupants.s2 = nil
	w.t += TW.Clear / 2
	r.sweep()
	eq(#w.removed, 0, "a sitter reset the wait")
	w.t += TW.Clear
	r.sweep()
	eq(#w.removed, 1, "gone")
	eq(r.towers.VIP, nil, "forgotten")
	r.deliver("s1", ana)
	r.deliver("s2", ana)
	eq(#w.removed, 2, "the first replaced")
	eq(#w.built, 3, "three built in all")
end)

-- ---------------------------------------------------------------- the VIP host's stack and pour
test("host: a VIP booth's order waits unstacked while a host is on, is listed, and stack stands it as deliver does", function()
	local w = world()
	w.vip = true
	local r = Tower.new(TW, w)
	local ana = player("Ana")
	r.host(30)
	eq(r.deliver("s1", ana), "VIP", "the order's booth")
	eq(#w.built, 0, "not stacked yet")
	local open = r.open()
	eq(#open, 1, "one open order")
	eq(open[1].stacked, false, "pending")
	eq(open[1].at, "table centre", "at the booth's place")
	eq(r.stack("VIP"), true, "stacked")
	eq(r.stack("VIP"), false, "only once")
	eq(#w.built, 1, "one tower")
	eq(w.prompts[w.built[1]].owner, ana, "the prompt is still the orderer's")
	eq(r.open()[1].stacked, true, "now a stacked tower to pour")
end)

test("pour byHost: the VIP host pours a VIP booth's tower for its owner; another guest never does", function()
	local w = world()
	w.vip = true
	local r = Tower.new(TW, w)
	local ana, ben, host = player("Ana"), player("Ben"), player("Host")
	r.host(30)
	r.deliver("s1", ana)
	r.stack("VIP")
	w.occupants.s2 = ben.character
	eq(select(2, r.pour("VIP", ben)), Tower.WHY.NotOwner, "a guest is not the owner")
	eq(select(2, r.pour("VIP", host)), Tower.WHY.NotOwner, "a host without byHost is not the owner")
	eq((r.pour("VIP", host, true)), true, "the host pours")
	eq(w.toasts[1].origin, ana.character, "the toast is from the owner")
	eq(#w.toasts[1].members, 2, "the seated guest and the owner")
	eq(select(2, r.pour("VIP", host, true)), Tower.WHY.Poured, "once")
	eq(#r.open(), 0, "nothing left to pour")
end)

test("host: a tower nobody pours is never held back: the wait ends it, a host leaving stacks it, a booth that is not a VIP one never waits", function()
	local w = world()
	w.vip = true
	local r = Tower.new(TW, w)
	local ana = player("Ana")
	r.host(30)
	r.deliver("s1", ana)
	w.t = 29
	r.sweep()
	eq(#w.built, 0, "inside the wait")
	w.t = 31
	r.sweep()
	eq(#w.built, 1, "past the wait the house stacks it")
	r.deliver("s2", ana)
	eq(#w.built, 1, "waiting again")
	r.host(nil)
	eq(#w.built, 2, "the host leaving stacks what waited")
	eq(next(r.pending), nil, "none pending")
	r.deliver("s3", ana)
	eq(#w.built, 3, "no host: stacked on delivery")
	local w2 = world()
	local r2 = Tower.new(TW, w2)
	r2.host(30)
	r2.deliver("s1", ana)
	eq(#w2.built, 1, "not a VIP booth: stacked on delivery")
	eq(#r2.open(), 0, "and not the host's to pour")
	eq(select(2, r2.pour("VIP", player("Host"), true)), Tower.WHY.NotOwner, "byHost does not open an ordinary tower")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
