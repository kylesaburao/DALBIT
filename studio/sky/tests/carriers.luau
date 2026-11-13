--!strict
-- Offline tests for the rain's carriers on the building frame (studio/sky/SkyCarriers.luau, SkyCarriers.rain): with Kit
-- as it is, every drop and portal carrier is its identity carrier carried by Kit.Building; at the identity frame every
-- drop and portal carrier stands where Kit.world's mapping puts its plan point; at a turned, raised frame (the test's
-- own) the rain is made without an assert (no streak falls over the plate above the deck bottom, each portal
-- streak ends on the main floor or within its slab), and every drop and portal carrier is its identity carrier carried
-- by the frame (its position, its axes turned, its Size, Rate, Speed and Lifetime unchanged), while the wind and the
-- fall stay the site's. Kit, BuildingFrame and SkyCarriers load in a shim environment with plain Vector3 and CFrame
-- arithmetic (no Roblox); the frame is passed in on a view of Kit, never written into it. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/sky/tests/carriers.luau studio/build/Plan.luau kit studio/build/BuildingFrame.luau studio/sky/SkyCarriers.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local SkyNames = require("../client/SkyNames")

local planSrc: string?, kitSrc: string?, frameSrc: string?, carriersSrc: string? = ...
assert(
	planSrc ~= nil and kitSrc ~= nil and frameSrc ~= nil and carriersSrc ~= nil,
	"pass Plan.luau, Kit, BuildingFrame.luau and SkyCarriers.luau source (see the header)"
)

-- ---------------------------------------------------------------- Vector3 and CFrame, plain numbers
local V3 = {}
V3.__index = V3
local function v3(x: number?, y: number?, z: number?): any
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end
V3.__add = function(a, b)
	return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V3.__sub = function(a, b)
	return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
V3.__unm = function(a)
	return v3(-a.X, -a.Y, -a.Z)
end
V3.__mul = function(a, b)
	if type(a) == "number" then
		return v3(a * b.X, a * b.Y, a * b.Z)
	elseif type(b) == "number" then
		return v3(a.X * b, a.Y * b, a.Z * b)
	end
	return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V3.__div = function(a, b)
	return v3(a.X / b, a.Y / b, a.Z / b)
end
V3.__eq = function(a, b)
	return a.X == b.X and a.Y == b.Y and a.Z == b.Z
end
function V3.Dot(a, b): number
	return a.X * b.X + a.Y * b.Y + a.Z * b.Z
end
function V3.Cross(a, b)
	return v3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
end
function V3.Min(a, b)
	return v3(math.min(a.X, b.X), math.min(a.Y, b.Y), math.min(a.Z, b.Z))
end
function V3.Max(a, b)
	return v3(math.max(a.X, b.X), math.max(a.Y, b.Y), math.max(a.Z, b.Z))
end
local V3_PROPS = {
	Magnitude = function(a): number
		return math.sqrt(a.X * a.X + a.Y * a.Y + a.Z * a.Z)
	end,
	Unit = function(a)
		local m = math.sqrt(a.X * a.X + a.Y * a.Y + a.Z * a.Z)
		return v3(a.X / m, a.Y / m, a.Z / m)
	end,
}
V3.__index = function(a, k)
	local prop = V3_PROPS[k]
	if prop ~= nil then
		return prop(a)
	end
	return rawget(V3, k)
end
local Vector3 = { new = v3, zero = v3(0, 0, 0) }

-- a CFrame as its position and its three columns (right, up, back), as CFrame.fromMatrix takes them
local CF = {}
local function cframe(pos, rx, ry, rz): any
	return setmetatable({ Position = pos, RightVector = rx, UpVector = ry, LookVector = -rz, back = rz }, CF)
end
CF.__index = {
	PointToWorldSpace = function(c, v)
		return c.Position + c.RightVector * v.X + c.UpVector * v.Y + c.back * v.Z
	end,
}
local CFrame = {
	fromMatrix = function(pos, rx, ry, rz)
		return cframe(pos, rx, ry, rz)
	end,
}

-- ---------------------------------------------------------------- the modules, loaded in the shim
local function enumProxy(path: string): any
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
local modules: { [any]: any } = {}
local BUILD = { Plan = "Plan", BuildingFrame = "BuildingFrame", Kit = "Kit" }
local SKY = { SkyNames = "SkyNames" }
local services = {
	ServerStorage = { DalbitBuild = BUILD },
	ReplicatedStorage = { DalbitSky = SKY },
}
local game = {
	GetService = function(_, name: string): any
		return assert(services[name], "no service " .. name)
	end,
}
local function load(src: string, name: string): any
	local env = setmetatable({
		script = { Parent = BUILD },
		game = game,
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r: number, g: number, b: number)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r: number, g: number, b: number)
				return { R = r, G = g, B = b }
			end,
		},
		Enum = enumProxy("Enum"),
		Vector3 = Vector3,
		CFrame = CFrame,
		warn = function() end,
	}, { __index = getfenv(1) })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
modules.SkyNames = SkyNames
local BuildingFrame = load(frameSrc, "BuildingFrame")
modules.BuildingFrame = BuildingFrame
local Kit = load(kitSrc, "Kit")
modules.Kit = Kit
local SkyCarriers = load(carriersSrc, "SkyCarriers")
local Plan = modules.Plan

-- Kit with another frame: a view whose Building is frame, Kit itself untouched
local function kitOn(frame): any
	return setmetatable({ Building = frame }, { __index = Kit })
end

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

local TOL = 1e-6 -- studs: the frame's float error at the move's site, far under a carrier's size
local function nearV(a, b, what: string)
	if (a - b).Magnitude > TOL then
		error(string.format("%s: expected (%g, %g, %g), got (%g, %g, %g)", what, b.X, b.Y, b.Z, a.X, a.Y, a.Z), 2)
	end
end
local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- the test's own turned, raised frame, kept apart from Kit so the turn is tested whatever Kit.Building holds
local TURNED = table.freeze({ plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 })
-- the identity frame (every field 0: no turn, no offset), the test's own: BuildingFrame names no identity value
local IDENTITY = table.freeze({ plateX = 0, plateY = 0, siteX = 0, siteY = 0, yaw = 0, y0 = 0 })
local KIND = SkyNames.Kind

local function ofKind(list, kind: string)
	local out = {}
	for _, c in list do
		if c.kind == kind then
			table.insert(out, c)
		end
	end
	return out
end

-- a world point at the identity frame carried onto frame, and a world direction turned with it
local function carry(frame, p)
	local x, y, z = BuildingFrame.toPlate(IDENTITY, p)
	return BuildingFrame.toWorld(frame, x, y, z)
end
local function turnDir(frame, d)
	local x, y, z = BuildingFrame.worldVectorToPlate(IDENTITY, d.X, d.Y, d.Z)
	return BuildingFrame.toWorldVector(frame, x, y, z)
end

local identity = SkyCarriers.rain(kitOn(IDENTITY), Plan)

test("Kit as it is: the rain is made on Kit.Building, each drop and portal carrier the identity one carried", function()
	local live = SkyCarriers.rain(Kit, Plan)
	eq(#live, #identity, "carriers")
	for _, kind in { KIND.Drop, KIND.Portal } do
		local a, b = ofKind(identity, kind), ofKind(live, kind)
		eq(#b, #a, kind .. " count")
		for i, c in a do
			nearV(b[i].CFrame.Position, carry(Kit.Building, c.CFrame.Position), kind .. " " .. i .. " position")
		end
	end
end)

test("identity: the rain at the identity frame stands on Kit.world's mapping", function()
	for _, kind in { KIND.Drop, KIND.Portal } do
		for i, c in ofKind(identity, kind) do
			local x, y, z = BuildingFrame.toPlate(IDENTITY, c.CFrame.Position)
			nearV(c.CFrame.Position, Kit.world(x, y, z), kind .. " " .. i .. " on Kit.world")
		end
	end
	eq(#ofKind(identity, KIND.Streak) > 0, true, "streaks")
end)

local ok, turned = pcall(SkyCarriers.rain, kitOn(TURNED), Plan)

test("turned and raised: the rain is made with no assert (streaks clear of the plate, portal streaks land)", function()
	if not ok then
		error(tostring(turned))
	end
	eq(#ofKind(turned, KIND.Streak) > 0, true, "streaks")
end)

test("turned and raised: each drop and portal carrier is its identity carrier carried by the frame", function()
	assert(ok, "rain at the turned frame failed")
	for _, kind in { KIND.Drop, KIND.Portal } do
		local a, b = ofKind(identity, kind), ofKind(turned, kind)
		eq(#b, #a, kind .. " count")
		for i, c in a do
			local t = b[i]
			local what = kind .. " " .. i
			nearV(t.CFrame.Position, carry(TURNED, c.CFrame.Position), what .. " position")
			nearV(t.CFrame.RightVector, turnDir(TURNED, c.CFrame.RightVector), what .. " right")
			nearV(t.CFrame.UpVector, turnDir(TURNED, c.CFrame.UpVector), what .. " up")
			nearV(t.CFrame.LookVector, turnDir(TURNED, c.CFrame.LookVector), what .. " look")
			nearV(t.Size, c.Size, what .. " size")
			eq(math.abs(t.Rate - c.Rate) <= TOL, true, what .. " rate")
			eq(t.Speed == nil or math.abs(t.Speed - c.Speed) <= TOL, true, what .. " speed")
			eq(t.Lifetime == nil or math.abs(t.Lifetime - c.Lifetime) <= TOL, true, what .. " lifetime")
		end
	end
end)

test("turned and raised: the streaks stand on the deck top through the frame and fall the site's way", function()
	assert(ok, "rain at the turned frame failed")
	local a, b = ofKind(identity, KIND.Streak), ofKind(turned, KIND.Streak)
	-- the fall is the site's: the same look vector on every streak at either frame
	nearV(b[1].CFrame.LookVector, a[1].CFrame.LookVector, "the fall")
	for i, c in b do
		local _, _, z = BuildingFrame.toPlate(TURNED, c.CFrame.Position)
		eq(z >= Plan.Z_DECK_TOP, true, "streak " .. i .. " on or over the deck top")
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("carriers: " .. table.concat(failed, "; "))
end
