--!strict
-- python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitShared/tests/residence_door_client.luau studio/services/ReplicatedStorage/DalbitShared/ResidenceDoorClient.client.luau
-- Run the client against fixed sensors and a manual clock. Count velocity
-- reads and root-to-sensor distances entirely in the fixture.
local source = ...
local Mock = require("../../../../context/tests/seoul_mock")
local Door = require("../ResidenceDoor")
local axes = Mock.load("return {cf=CFrame.new, v=Vector3.new}", "Axes", {})
local cf, v = axes.cf, axes.v

local function signal()
	local listener: ((...unknown) -> ())? = nil
	return {
		Connect = function(_, f)
			assert(listener == nil, "duplicate connection")
			listener = f
			return {
				Disconnect = function()
					listener = nil
				end,
			}
		end,
		fire = function(...)
			assert(listener, "missing connection")(...)
		end,
		idle = function()
			return listener == nil
		end,
	}
end

local function portal(y: number, halfWidth: number)
	local model, sensor, leaf = Mock.new("Model"), Mock.new("Part"), Mock.new("Model")
	model.PrimaryPart, model.Parent = sensor, Mock.workspace
	sensor.CFrame, sensor.Size, sensor.Parent = cf(0, y, 0), v(2 * halfWidth, 8, Door.Depth), model
	leaf.PrimaryPart, leaf.Parent = Mock.new("Part"), model
	leaf:SetAttribute(Door.Closed, cf())
	leaf:SetAttribute(Door.Travel, halfWidth)
	leaf.PivotTo = function(_, frame)
		leaf.WorldPivot = frame
	end
	return model, leaf
end

local reads, distances = 0, 0
local function player(y: number, z: number?, speed: number?)
	local position = setmetatable({ X = 0, Y = y, Z = z or 0 }, {
		__sub = function(a, b)
			distances += 1
			return v(a.X, a.Y, a.Z) - b
		end,
	})
	local root = setmetatable({ Position = position }, {
		__index = function(_, key)
			assert(key == "AssemblyLinearVelocity", `unexpected root property {key}`)
			reads += 1
			return v(0, 0, speed)
		end,
	})
	return { Character = { PrimaryPart = root } }
end

local halfWidth, wider = 2, 5 -- independent fixture apertures in studs
local upperY = 3 * Door.Wake
local lower, lowLeaf = portal(0, halfWidth)
local upper, highLeaf = portal(upperY, wider)
local added, removed, rendered, dead = signal(), signal(), signal(), signal()
local players, run = Mock.new("Players"), Mock.new("RunService")
local roster: { typeof(player(0)) } = {}
players.GetPlayers = function()
	return roster
end
run.RenderStepped, run.Parent, players.Parent = rendered, Mock.game, Mock.game
Mock.CollectionService.GetTagged = function()
	return { lower }
end
Mock.CollectionService.GetInstanceAddedSignal = function()
	return added
end
Mock.CollectionService.GetInstanceRemovedSignal = function()
	return removed
end

local now, delayTime = 0, 0
local pending: (() -> ())? = nil
local function schedule(dt: number, f: () -> ())
	assert(pending == nil, "duplicate scan")
	pending, delayTime = f, dt
	return f
end
local prelude = [[
local fixture = require("./Fixture")
local task, os, script = fixture.task, fixture.os, fixture.script
-- The mock lacks translation by Vector3. Both test portals face along Z.
getmetatable(CFrame.new()).__add = function(c, d) return CFrame.new(c.Position + d) end
]]
Mock.load(prelude .. source, "ResidenceDoorClient", {
	ResidenceDoor = Door,
	Scope = require("../Scope"),
	Fixture = {
		script = { Destroying = dead },
		os = {
			clock = function()
				return now
			end,
		},
		task = {
			delay = schedule,
			defer = function(f)
				return schedule(0, f)
			end,
			cancel = function(f)
				assert(f == pending, "wrong scan cancelled")
				pending = nil
			end,
		},
	},
})

local function scan(interval: number, candidates: number, doors: number, ...: typeof(player(0)))
	local tick = assert(pending, "no scan scheduled")
	now += delayTime
	pending = nil
	roster = { ... }
	reads, distances = 0, 0
	tick()
	assert(delayTime == interval, `next scan after {delayTime}, expected {interval}`)
	assert(reads == candidates, `{reads} velocity reads for {candidates} candidates`)
	assert(distances == candidates * doors, `{distances} distance checks for {candidates} candidates and {doors} doors`)
end

local bottom, top = -Door.Wake - halfWidth, upperY + Door.Wake + wider
local below, above = player(bottom - 1), player(top + 1)
scan(Door.IdleScan, 0, 1, below, player(upperY))
scan(Door.Scan, 1, 1, player(bottom))
scan(Door.IdleScan, 1, 1, player(0, -bottom + 1))
added.fire(upper)
assert(delayTime == 0, "stream-in must wake immediately")
scan(Door.Scan, 1, 2, below, player(top), above)
scan(Door.Scan, 2, 2, player(bottom), above, player(top), below)
scan(Door.IdleScan, 0, 2, below, above)
assert(rendered.idle(), "wake range alone started motion")
print("PASS inclusive wake limits, mixed players and zero velocity or distance checks outside both doors")

-- A moving approach outside the throat starts opening. Filtering every
-- player on subsequent scans must still complete the stroke, hold and close.
scan(Door.Scan, 2, 2, player(0, Door.Depth), below, player(upperY, Door.Depth, -Door.Depth / Door.Open), above)
assert(not rendered.idle(), "missed approach")
for _ = 1, math.ceil(Door.Hold / Door.Scan) - 1 do
	scan(Door.Scan, 0, 2, below, above)
end
assert(highLeaf.WorldPivot.Position.X == wider and lowLeaf.WorldPivot.Position.X == 0, "incorrect hold")
scan(Door.IdleScan, 0, 2, below, above)
now += Door.Close
rendered.fire()
assert(highLeaf.WorldPivot.Position.X == 0 and rendered.idle(), "did not settle closed")
removed.fire(upper)
scan(Door.IdleScan, 0, 1, player(upperY))
removed.fire(lower)
assert(pending == nil, "scan after last stream-out")
added.fire(upper)
scan(Door.Scan, 1, 1, player(0), player(upperY))
dead.fire()
assert(pending == nil and rendered.idle() and added.idle() and removed.idle(), "client cleanup")
print("PASS approach, hold and closure with no candidates, stream-out, re-entry and cleanup")
