-- Kit for the club's offline tests, loaded from source text in a shim environment. A test run through
-- studio/gates/luau_bundle.py with the source `kit` reads Kit's text as its `...` and hands it here:
--     local Kit, Plan = require("./KitShim")(kitSrc)
-- Kit touches Roblox at load, so its chunk runs with stand-ins: Enum, CFrame, Instance and task inexhaustible tables
-- (any index or call gives another), Color3 and Vector3 plain tables of their arguments, and `script.Parent.Plan`
-- served by a `require` that returns studio/build/Plan.luau, the same table this returns, so a test and Kit hold one
-- Plan. Not a suite: the tests that require it name their own run commands.
local Plan = require("../../build/Plan")

local PLAN_KEY = "Plan"
local KIT_CHUNK = "Kit"

local function anything()
	return setmetatable({}, {
		__index = function()
			return anything()
		end,
		__call = function()
			return anything()
		end,
	})
end

local modules = { [PLAN_KEY] = Plan }

local function load(kitSrc: string)
	assert(type(kitSrc) == "string", "pass Kit's source (luau_bundle.py's `kit`; see the test's header)")
	local env = setmetatable({
		script = { Parent = { [PLAN_KEY] = PLAN_KEY } },
		require = function(name)
			return assert(modules[name], "KitShim: no module " .. tostring(name))
		end,
		Enum = anything(),
		CFrame = anything(),
		Instance = anything(),
		task = anything(),
		Color3 = {
			fromRGB = function(r, g, b)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r, g, b)
				return { R = r, G = g, B = b }
			end,
		},
		Vector3 = {
			new = function(x, y, z)
				return { X = x, Y = y, Z = z }
			end,
		},
	}, { __index = _G })
	local f = assert(loadstring(kitSrc, KIT_CHUNK))
	setfenv(f, env)
	return f(), Plan
end

return load
