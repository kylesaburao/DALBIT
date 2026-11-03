-- Offline tests for ECLIPSE's names table (studio/club/client/ClubNames.luau): its Config names are Kit.ClubLife.Client's
-- keys, every table in it is frozen, it copies none of BuildNames.Rig's names (the rig model, its Cue attribute and the
-- default cue are BuildNames'), and the per-file club tables spell its shared names the same (the client ones
-- re-export them; ClubLifeNames, in ServerScriptService, keeps its own copies). Plan.luau and Kit's source are passed
-- in as text (luau_bundle.py hands them to the test as its `...`, past the OS argument limit) and loaded in a shim
-- environment (as halo.luau's). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/clubnames.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local N = require("../client/ClubNames")
local BuildNames = require("../../build/BuildNames")
local ClubClientNames = require("../client/ClubClientNames")
local DanceHudNames = require("../client/DanceHudNames")
local RaveRigNames = require("../client/RaveRigNames")
local ClubLifeNames = require("../ClubLifeNames")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit's source (see the header)")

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
local Kit = load(kitSrc, "Kit")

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

-- every string in t, with its path
local function strings(t, path: string, out)
	for key, value in t do
		local at = path .. "." .. tostring(key)
		if type(value) == "table" then
			strings(value, at, out)
		elseif type(value) == "string" then
			out[at] = value
		end
	end
	return out
end

-- ---------------------------------------------------------------- the tests
test("Config: every name is a Kit.ClubLife.Client key, named as itself", function()
	local count = 0
	for key, name in N.Config do
		eq(key, name, "Config." .. key)
		eq(Kit.ClubLife.Client[name] ~= nil, true, "Kit.ClubLife.Client." .. name)
		count += 1
	end
	eq(count > 0, true, "Config has names")
end)

test("frozen: the table and every table in it", function()
	local function check(t, path: string)
		eq(table.isfrozen(t), true, path)
		for key, value in t do
			if type(value) == "table" then
				check(value, path .. "." .. tostring(key))
			end
		end
	end
	check(N, "ClubNames")
end)

test("no copies: no name is one of BuildNames.Rig's", function()
	local rig = {}
	for _, value in BuildNames.Rig do
		rig[value] = true
	end
	for at, value in strings(N, "ClubNames", {}) do
		eq(rig[value] == nil, true, at .. " (" .. value .. ") is BuildNames.Rig's")
	end
end)

test("same spelling: the club tables' copies match ClubNames", function()
	local pairs_ = {
		{ ClubClientNames.Inst.ClubLife, N.Inst.ClubLife, "ClubClientNames.Inst.ClubLife" },
		{ DanceHudNames.Inst.ClubLife, N.Inst.ClubLife, "DanceHudNames.Inst.ClubLife" },
		{ RaveRigNames.Life.Folder, N.Inst.ClubLife, "RaveRigNames.Life.Folder" },
		{ ClubLifeNames.Inst.ClubLife, N.Inst.ClubLife, "ClubLifeNames.Inst.ClubLife" },
		{ ClubLifeNames.Module.DalbitClub, N.Inst.DalbitClub, "ClubLifeNames.Module.DalbitClub" },
		{ ClubClientNames.AnimPrefix, N.AnimPrefix, "ClubClientNames.AnimPrefix" },
		{ ClubLifeNames.Attr.AnimPrefix, N.AnimPrefix, "ClubLifeNames.Attr.AnimPrefix" },
		{ ClubClientNames.Player.ClubShakeScale, N.Player.ClubShakeScale, "ClubClientNames.Player.ClubShakeScale" },
		{ DanceHudNames.Attr.ClubShakeScale, N.Player.ClubShakeScale, "DanceHudNames.Attr.ClubShakeScale" },
		{ DanceHudNames.Attr.Swell, N.Signal.Swell, "DanceHudNames.Attr.Swell" },
		{ RaveRigNames.Life.EventAttribute, N.Config.EventAttribute, "RaveRigNames.Life.EventAttribute" },
		{ RaveRigNames.Life.ReduceMotion, N.Config.ReduceMotion, "RaveRigNames.Life.ReduceMotion" },
		{ ClubClientNames.ListSep, N.ListSep, "ClubClientNames.ListSep" },
		{ ClubClientNames.PairSep, N.PairSep, "ClubClientNames.PairSep" },
	}
	for _, p in pairs_ do
		eq(p[1], p[2], p[3])
	end
	for key, name in N.Geometry do
		eq(ClubClientNames.Geometry[key], name, "ClubClientNames.Geometry." .. key)
		eq(ClubLifeNames.Attr[key], name, "ClubLifeNames.Attr." .. key)
	end
	for key, name in ClubClientNames.Rig do
		eq(N.Signal[key], name, "ClubClientNames.Rig." .. key)
	end
	for key, name in N.Signal do
		eq(RaveRigNames.Live[key], name, "RaveRigNames.Live." .. key)
	end
	for key, name in N.Config do
		local copy = ClubClientNames.Config[key]
		if copy ~= nil then
			eq(copy, name, "ClubClientNames.Config." .. key)
		end
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
