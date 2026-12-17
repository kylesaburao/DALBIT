--!strict
-- Run from the root:
-- python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitWork/tests/work_lifetime.luau studio/services/ServerScriptService/DalbitWork/WorkRequests.luau studio/player/client/WorkToolsAim.luau
-- Exercise the actual remote and streaming callbacks with fake Roblox signals.
local requests, aim = ...
local names = require("../../../ReplicatedStorage/DalbitWork/WorkGearNames")
local gear = require("../../../ReplicatedStorage/DalbitWork/WorkGearRules")
local sayOnce = require("../../../ReplicatedStorage/DalbitShared/SayOnce")
local shared = {
	Limiter = require("../../../ReplicatedStorage/DalbitShared/Limiter"),
	SayOnce = sayOnce,
}
local work = {
	WorkNames = require("../../../ReplicatedStorage/DalbitWork/WorkNames"),
	WorkArgs = require("../../../ReplicatedStorage/DalbitWork/WorkArgs"),
}
local function signal(): any
	local s: any = {}
	function s:Connect(fn: any)
		s.fire = fn
		return {
			Disconnect = function()
				s.fire = nil
			end,
		}
	end
	return s
end
local scope = { add = function() end }
local remote = signal()
local players = {
	PlayerAdded = signal(),
	PlayerRemoving = signal(),
	GetPlayers = function()
		return {}
	end,
}
local function loadModule(src: string, overrides: any): any
	local chunk = assert(loadstring(src))
	setfenv(chunk, setmetatable(overrides, { __index = getfenv() }))
	return chunk()
end
local module = loadModule(requests, {
	game = {
		GetService = function(_: any, name: string): any
			return if name == "Players" then players else { DalbitWork = work, DalbitShared = shared }
		end,
	},
	require = function(m: any): any
		return if type(m) == "table" then m else {}
	end,
})
local warnings = 0
module.new({
	scope = scope,
	state = { W = { Bar = { MaxTaps = 1 }, Client = { MaxText = 1, ServerGap = 1 } } },
	request = { OnServerEvent = remote },
	say = sayOnce.new(function(message)
		assert(not string.find(message, "invalid"), "invalid verb leaked")
		warnings += 1
	end),
})
for i = 1, 100 do
	remote.fire({ Name = "visitor" }, "invalid" .. i)
end
assert(warnings == 1, "unbounded warning keys")
local function part(id: string): any
	local changed = signal()
	return {
		IsA = function()
			return true
		end,
		GetAttribute = function(_: any, attr: string)
			return if attr == names.Attr.TargetKind then names.Target.Ticket else id
		end,
		GetAttributeChangedSignal = function()
			return changed
		end,
	}
end
local parts = {}
for i = 1, 100 do
	table.insert(parts, part(tostring(i)))
end
local folder = {
	DescendantAdded = signal(),
	DescendantRemoving = signal(),
	GetDescendants = function()
		return parts
	end,
}
local aimModule = loadModule(aim, {
	require = function(path: string): any
		if path == "../DalbitWork/WorkGearNames" then
			return names
		end
		if path == "../DalbitWork/WorkGearRules" then
			return gear
		end
		return {}
	end,
	workspace = {
		FindFirstChild = function()
			return folder
		end,
		ChildAdded = signal(),
	},
	RaycastParams = {
		new = function()
			return {}
		end,
	},
	Enum = { RaycastFilterType = { Include = true } },
})
local visits = 0
local index = aimModule.new(scope, {
	resolve = function()
		visits += 1
		return {}
	end,
})
assert(visits == #parts, "repeated initial resolutions")
local duplicate = part("1")
folder.DescendantAdded.fire(duplicate)
local key = gear.targetKey(names.Target.Ticket, "1")
assert(index.partOf(key) == parts[1], "first box lost")
folder.DescendantRemoving.fire(parts[1])
assert(index.partOf(key) == duplicate, "duplicate not promoted")
folder.DescendantRemoving.fire(duplicate)
assert(index.partOf(key) == nil and visits == #parts + 1, "stale target or repeated churn")
print("2 passed, 0 failed")
