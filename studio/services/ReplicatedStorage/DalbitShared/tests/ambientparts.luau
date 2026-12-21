--!strict
-- luau studio/services/ReplicatedStorage/DalbitShared/tests/ambientparts.luau
-- Fake streaming signals and one-dimensional translations stand in for Instances and CFrames.
local AmbientParts = require("../AmbientParts")

local function signal()
	local callback: ((Instance) -> ())? = nil
	return {
		Connect = function(_, fn: (Instance) -> ())
			callback = fn
			return {
				Disconnect = function()
					callback = nil
				end,
			}
		end,
		fire = function(part: Instance)
			local fn = callback
			if fn ~= nil then
				fn(part)
			end
		end,
		connected = function()
			return callback ~= nil
		end,
	}
end

local function part(at: number): any
	return {
		CFrame = at,
		IsA = function(_, class: string)
			return class == "BasePart"
		end,
	}
end

local function frame(at: number): any
	return setmetatable({
		ToObjectSpace = function(_, position: number)
			return position - at
		end,
	}, {
		__mul = function(_, offset: number)
			return at + offset
		end,
	})
end

local scans = 0
local first, second = part(15), part(18)
local added, removing = signal(), signal()
local fan: any = {
	IsA = function()
		return false
	end,
	GetDescendants = function()
		scans += 1
		return { first }
	end,
	DescendantAdded = added,
	DescendantRemoving = removing,
}

local offsets, stop = AmbientParts.watch(fan, frame(10))
AmbientParts.place(offsets, frame(20))
assert(first.CFrame == 25, "initial blade")
added.fire(first)
added.fire(second)
AmbientParts.place(offsets, frame(30))
assert(first.CFrame == 35 and second.CFrame == 38, "streamed blade and original offsets")
removing.fire(first)
assert(first.CFrame == 15, "leave at rest")
AmbientParts.place(offsets, frame(40))
assert(first.CFrame == 15 and second.CFrame == 48, "removed blade no longer moves")
added.fire(first)
AmbientParts.place(offsets, frame(10))
assert(first.CFrame == 15 and second.CFrame == 18, "rest after rejoining")
assert(scans == 1, "one initial scan")
assert(stop ~= nil, "model has a watch")
stop()
assert(not added.connected() and not removing.connected(), "both watches released")

local canopy, cleanup = AmbientParts.watch(first, frame(10))
AmbientParts.place(canopy, frame(20))
assert(first.CFrame == 25 and cleanup == nil, "a single canopy part needs no watches")
print("ALL PASS")
