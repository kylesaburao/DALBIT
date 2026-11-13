-- Offline tests for the street's hand-off of the house's leaving guests (studio/streets/StreetGuests.luau): room says
-- no until the Streets script runs and no past Kit.Streets.GuestMax on the street, hand counts and queues a guest, take
-- returns the queued guests in hand-over order and clears the queue (the count stays), stepOut gives a guest's step out
-- once, out counts one out and never below zero, reset sets whether the street runs and clears the queue and count,
-- and the module table is frozen.
-- StreetGuests is a server module: its source is passed in as text and loaded in a shim environment, its `game`,
-- `script` and `require` stand-ins serving the real StreetNames and a stub Kit holding only Streets.GuestMax, read from
-- the real Kit (Plan.luau and Kit.luau loaded as studio/club/tests/halo.luau's). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/streets/tests/streetguests.luau studio/build/Plan.luau kit \
--         studio/streets/StreetGuests.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The guests are the
-- tests' own stand-in tables.
local N = require("../StreetNames")

local planSrc, kitSrc, guestsSrc = ...
assert(planSrc and kitSrc and guestsSrc, "pass Plan.luau, Kit.luau and StreetGuests.luau source (see the header)")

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
local function vector(x, y, z)
	return { X = x or 0, Y = y or 0, Z = z or 0 }
end
local modules = {}
local function loadKit(src, name)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r, g, b)
				return { R = r, G = g, B = b }
			end,
		},
		Enum = enumProxy("Enum"),
		Vector3 = { new = vector },
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = loadKit(planSrc, "Plan")
local RealKit = loadKit(kitSrc, "Kit")
local GUEST_MAX = RealKit.Streets.GuestMax
assert(type(GUEST_MAX) == "number" and GUEST_MAX >= 2, "Kit.Streets.GuestMax is a number of at least 2")
local KIT = table.freeze({ Streets = table.freeze({ GuestMax = GUEST_MAX }) })

-- ---------------------------------------------------------------- StreetGuests, offline
local SERVER_STORAGE = "ServerStorage" -- the Roblox service StreetGuests finds Kit under
local namesMarker = { marker = N.Module.Names }
local kitMarker = { marker = N.Module.Kit }
local build = {
	WaitForChild = function(_, name)
		assert(name == N.Module.Kit, "Build:WaitForChild(" .. tostring(name) .. ") is not " .. N.Module.Kit)
		return kitMarker
	end,
}
local serverStorage = {
	WaitForChild = function(_, name)
		assert(name == N.Module.Build, "ServerStorage:WaitForChild(" .. tostring(name) .. ") is not " .. N.Module.Build)
		return build
	end,
}
local guestsEnv = setmetatable({
	game = {
		GetService = function(_, name)
			return if name == SERVER_STORAGE then serverStorage else { Name = name }
		end,
	},
	script = { Parent = { [N.Module.Names] = namesMarker } },
	require = function(m)
		if m == namesMarker then
			return N
		elseif m == kitMarker then
			return KIT
		end
		error("StreetGuests required an unexpected module: " .. tostring(m))
	end,
}, { __index = _G })
local guestsChunk = assert(loadstring(guestsSrc, "StreetGuests"))
setfenv(guestsChunk, guestsEnv)
local StreetGuests = guestsChunk()

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function guest(k: number)
	return { id = k }
end

-- the first test runs on the module as loaded, before any reset
test("there is no room until the Streets script runs", function()
	eq(StreetGuests.room(0), false, "room(0) before reset")
	eq(StreetGuests.room(1), false, "room(1) before reset")
	StreetGuests.reset(true)
	eq(StreetGuests.room(1), true, "room(1) after reset(true)")
end)

test("room holds while count + n is at most GuestMax and not past it", function()
	StreetGuests.reset(true)
	eq(StreetGuests.room(GUEST_MAX), true, "room(GuestMax) on an empty street")
	eq(StreetGuests.room(GUEST_MAX + 1), false, "room(GuestMax + 1) on an empty street")
	local k = 2
	for i = 1, k do
		StreetGuests.hand(guest(i))
	end
	eq(StreetGuests.room(GUEST_MAX - k), true, "room(GuestMax - k) with k on the street")
	eq(StreetGuests.room(GUEST_MAX - k + 1), false, "room(GuestMax - k + 1) with k on the street")
	for i = k + 1, GUEST_MAX do
		StreetGuests.hand(guest(i))
	end
	eq(StreetGuests.room(0), true, "room(0) with GuestMax on the street")
	eq(StreetGuests.room(1), false, "room(1) with GuestMax on the street")
end)

test("take returns the handed guests in order and clears the queue; the count stays", function()
	StreetGuests.reset(true)
	local a, b, c = guest(1), guest(2), guest(3)
	StreetGuests.hand(a)
	StreetGuests.hand(b)
	StreetGuests.hand(c)
	local taken = StreetGuests.take()
	eq(#taken, 3, "taken count")
	eq(taken[1], a, "first taken")
	eq(taken[2], b, "second taken")
	eq(taken[3], c, "third taken")
	eq(#StreetGuests.take(), 0, "a second take")
	eq(StreetGuests.room(GUEST_MAX - 3), true, "room(GuestMax - 3) after take")
	eq(StreetGuests.room(GUEST_MAX - 2), false, "room(GuestMax - 2) after take")
	local d = guest(4)
	StreetGuests.hand(d)
	local later = StreetGuests.take()
	eq(#later, 1, "a later take's count")
	eq(later[1], d, "a later take holds only the new guest")
end)

test("out counts one guest out and never goes below zero", function()
	StreetGuests.reset(true)
	StreetGuests.hand(guest(1))
	StreetGuests.hand(guest(2))
	StreetGuests.out()
	eq(StreetGuests.room(GUEST_MAX - 1), true, "room(GuestMax - 1) with one on the street")
	eq(StreetGuests.room(GUEST_MAX), false, "room(GuestMax) with one on the street")
	StreetGuests.out()
	StreetGuests.out()
	StreetGuests.out()
	eq(StreetGuests.room(GUEST_MAX), true, "room(GuestMax) after more outs than guests")
	eq(StreetGuests.room(GUEST_MAX + 1), false, "room(GuestMax + 1) after more outs than guests")
end)

test("reset sets whether the street runs and clears the queue and count", function()
	StreetGuests.reset(true)
	for i = 1, GUEST_MAX do
		StreetGuests.hand(guest(i))
	end
	StreetGuests.reset(false)
	eq(StreetGuests.room(0), false, "room(0) after reset(false)")
	eq(#StreetGuests.take(), 0, "take after reset(false)")
	StreetGuests.hand(guest(1))
	StreetGuests.reset(true)
	eq(#StreetGuests.take(), 0, "take after reset(true)")
	eq(StreetGuests.room(GUEST_MAX), true, "room(GuestMax) after reset(true)")
end)

test("a guest's step out is handed with it and given once; reset forgets it", function()
	StreetGuests.reset(true)
	local a, b = guest(1), guest(2)
	local out = { "door line", "front row", "front point" } -- the tests' stand-ins for floor points
	StreetGuests.hand(a, out)
	StreetGuests.hand(b)
	eq(StreetGuests.stepOut(a), out, "a's step out")
	eq(StreetGuests.stepOut(a), nil, "given once")
	eq(StreetGuests.stepOut(b), nil, "b was handed without one")
	StreetGuests.hand(a, out)
	StreetGuests.reset(true)
	eq(StreetGuests.stepOut(a), nil, "reset forgets it")
end)

test("the module table is frozen", function()
	eq(table.isfrozen(StreetGuests), true, "StreetGuests frozen")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("streetguests: " .. #failed .. " failed")
end
