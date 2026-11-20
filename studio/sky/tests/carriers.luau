--!strict
-- Offline tests for the cloud deck's carriers (studio/sky/SkyCarriers.luau, SkyCarriers.clouds): with Kit, Plan and
-- ContextPlan as they are, the banks are a CLOUDS.grid by grid square, each a box of the cell's side from the deck's
-- base to its top less half the largest puff at each end, centred at the deck's middle height through Kit.world; each
-- looks level along Kit.Atmosphere.Wind's compass bearing (clockwise from plan north) and emits CLOUDS.rate within
-- CLOUDS.rate_jitter of it. Kit, ContextPlan and SkyCarriers load in a shim environment with plain Vector3, CFrame and
-- Random stand-ins (no Roblox). The bank count is checked over every bank, the shape tests over a sample of two. Run
-- from the repo root:
--     python3 studio/gates/luau_bundle.py studio/sky/tests/carriers.luau studio/build/Plan.luau kit studio/context/ContextPlan.luau studio/sky/SkyCarriers.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local planSrc: string?, kitSrc: string?, contextSrc: string?, carriersSrc: string? = ...
assert(
	planSrc ~= nil and kitSrc ~= nil and contextSrc ~= nil and carriersSrc ~= nil,
	"pass Plan.luau, Kit, ContextPlan.luau and SkyCarriers.luau source (see the header)"
)

-- ---------------------------------------------------------------- Vector3, CFrame and Random, plain numbers
local V3 = {}
local function v3(x: number?, y: number?, z: number?): any
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end
V3.__add = function(a: any, b: any)
	return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V3.__sub = function(a: any, b: any)
	return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
V3.__unm = function(a: any)
	return v3(-a.X, -a.Y, -a.Z)
end
V3.__mul = function(a: any, b: any)
	if type(a) == "number" then
		return v3(a * b.X, a * b.Y, a * b.Z)
	elseif type(b) == "number" then
		return v3(a.X * b, a.Y * b, a.Z * b)
	end
	return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V3.__div = function(a: any, b: any)
	return v3(a.X / b, a.Y / b, a.Z / b)
end
local V3_METHODS = {
	Dot = function(a: any, b: any): number
		return a.X * b.X + a.Y * b.Y + a.Z * b.Z
	end,
	Cross = function(a: any, b: any)
		return v3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
	end,
}
local V3_PROPS = {
	Magnitude = function(a: any): number
		return math.sqrt(a.X * a.X + a.Y * a.Y + a.Z * a.Z)
	end,
	Unit = function(a: any)
		local m = math.sqrt(a.X * a.X + a.Y * a.Y + a.Z * a.Z)
		return v3(a.X / m, a.Y / m, a.Z / m)
	end,
}
V3.__index = function(a: any, k: string)
	local prop = V3_PROPS[k]
	if prop ~= nil then
		return prop(a)
	end
	return V3_METHODS[k]
end
local Vector3 = { new = v3, zero = v3(0, 0, 0) }

-- a CFrame as its position and its three columns (right, up, back), as CFrame.fromMatrix takes them
local CFrame = {
	fromMatrix = function(pos: any, rx: any, ry: any, rz: any): any
		return { Position = pos, RightVector = rx, UpVector = ry, LookVector = -rz }
	end,
}

-- a seeded stand-in for Random: any sequence in [0, 1) serves, since only the rates' bounds are asserted
local LCG_A, LCG_C, LCG_M = 1103515245, 12345, 2 ^ 31 -- the C library's linear congruential constants
local Random = {
	new = function(seed: number): any
		local state = seed % LCG_M
		return {
			NextNumber = function(_self): number
				state = (LCG_A * state + LCG_C) % LCG_M
				return state / LCG_M
			end,
		}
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
local BUILD = { Plan = "Plan", Kit = "Kit" }
local CONTEXT = { ContextPlan = "ContextPlan" }
local services = { ServerStorage = { DalbitBuild = BUILD, DalbitContext = CONTEXT } }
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
		Random = Random,
		warn = function() end,
	}, { __index = getfenv(1) })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Kit = load(kitSrc, "Kit")
modules.Kit = Kit
local CP = load(contextSrc, "ContextPlan")
modules.ContextPlan = CP
local SkyCarriers = load(carriersSrc, "SkyCarriers")
local Plan = modules.Plan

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

local TOL = 1e-6 -- studs, or the cosine's float error: far under a bank's size
local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > TOL then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local C = CP.CLOUDS
local banks = SkyCarriers.clouds(Kit, Plan, CP)
-- the banks the shape tests walk, a sample: the first and the last (the count is checked over all of them)
local SAMPLE = { 1, #banks }

test("the banks: a grid by grid square, each a cell-wide box inside the deck at its middle height", function()
	near(#banks, C.grid * C.grid, "banks")
	local zTop, zBase = C.top - C.size.max / 2, C.base + C.size.max / 2
	local middle = Kit.world(0, 0, (zTop + zBase) / 2).Y
	for _, i in SAMPLE do
		local b = banks[i]
		near(b.Size.X, C.cell, `bank {i} width`)
		near(b.Size.Y, zTop - zBase, `bank {i} height`)
		near(b.Size.Z, C.cell, `bank {i} depth`)
		near(b.CFrame.Position.Y, middle, `bank {i} centre height`)
	end
end)

test("each bank looks level along the wind's bearing and emits within the rate's jitter", function()
	for _, i in SAMPLE do
		local b = banks[i]
		local look = b.CFrame.LookVector
		near(look.Y, 0, `bank {i} level`)
		near(look.Magnitude, 1, `bank {i} unit`)
		-- back to plan terms through Kit.world's mapping (plan x = X, plan y = -Z): its bearing from plan north
		local bearing = math.deg(math.atan2(look.X, -look.Z)) % 360
		near(bearing, Kit.Atmosphere.Wind.toward % 360, `bank {i} bearing`)
		local lo, hi = C.rate * (1 - C.rate_jitter), C.rate * (1 + C.rate_jitter)
		if not (b.Rate >= lo and b.Rate <= hi) then
			error(`bank {i} rate {b.Rate} outside {lo}..{hi}`)
		end
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("carriers: " .. table.concat(failed, "; "))
end
