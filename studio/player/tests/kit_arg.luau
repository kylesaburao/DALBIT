--!strict
-- Kit for the player folder's offline tests, from Kit's source text passed in as a script argument (the chunk
-- studio/gates/kit_source.py writes; a test's header passes it with -a). Each test loads its own Kit this way, so no
-- test reads a file another run writes. Plan is the repo's studio/build/Plan.luau, required directly (plain data that
-- requires nothing).
--
-- load(kitSrc) compiles the chunk with loadstring and runs it in an environment of its own whose stand-ins cover what
-- Kit touches at load, as the Roblox stubs of the npc folder's Kit test do: Enum, CFrame, Instance and task are
-- inexhaustible tables (any index or call gives another), Color3 and Vector3 plain tables of their arguments, and
-- `script.Parent.Plan` a key the environment's `require` answers with Plan. `game` is absent, so Kit's guarded
-- ContextPlan lookup leaves the street and Sky Garden floors out, as in every offline test. Anything else resolves to
-- the interpreter's globals. It returns Kit; a missing argument or a chunk that fails to compile raises an error that
-- names this module.
local Plan = require("../../build/Plan")

local MODULE = "kit_arg"
local CHUNK_NAME = "Kit"
local PLAN_KEY = "Plan"
local RGB_MAX = 255

export type Kit = { [string]: any }

local function anything(): any
	local t = {}
	setmetatable(t, {
		__index = function()
			return anything()
		end,
		__call = function()
			return anything()
		end,
	})
	return t
end

local function environment(): { [string]: any }
	local env = {
		Enum = anything(),
		CFrame = anything(),
		Instance = anything(),
		task = anything(),
		Color3 = {
			fromRGB = function(r: number, g: number, b: number)
				return { R = r / RGB_MAX, G = g / RGB_MAX, B = b / RGB_MAX }
			end,
			new = function(r: number, g: number, b: number)
				return { R = r, G = g, B = b }
			end,
		},
		Vector3 = {
			new = function(x: number, y: number, z: number)
				return { X = x, Y = y, Z = z }
			end,
		},
		script = { Parent = { Plan = PLAN_KEY } },
		require = function(m: any): any
			if m ~= PLAN_KEY then
				error(MODULE .. ": Kit requires " .. tostring(m) .. ", which has no stand-in", 2)
			end
			return Plan
		end,
	}
	return setmetatable(env, { __index = _G }) :: any
end

local function load(kitSrc: string?): Kit
	if kitSrc == nil or kitSrc == "" then
		error(MODULE .. ": pass Kit's source as the first argument: -a \"$(python3 studio/gates/kit_source.py)\"", 2)
	end
	local chunk, err = loadstring(kitSrc, CHUNK_NAME)
	if chunk == nil then
		error(MODULE .. ": Kit's source does not compile: " .. tostring(err), 2)
	end
	setfenv(chunk, environment())
	return chunk()
end

return table.freeze({ load = load })
