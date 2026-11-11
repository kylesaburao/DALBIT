-- WorkKit: Plan.luau and Kit.luau loaded in a shim environment for the offline tests that need WorkConfig.build (a helper,
-- not a suite). WorkKit.load(planSrc, kitSrc) -> (Kit, Plan).
local WorkKit = {}

function WorkKit.load(planSrc, kitSrc)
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
	local function load(src, name)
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
	modules.Plan = load(planSrc, "Plan")
	local Plan = modules.Plan
	local Kit = load(kitSrc, "Kit")
	return Kit, Plan
end

return WorkKit
