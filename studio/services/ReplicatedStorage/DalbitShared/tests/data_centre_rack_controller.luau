--!strict
-- python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitShared/tests/data_centre_rack_controller.luau kit studio/build/Build/DataCentre.luau studio/services/ReplicatedStorage/DalbitShared/DataCentreRackController.luau
-- Exercise the real controller against a manual camera and streaming signals.
-- Drawings and the actual packer identify the stock a hide would affect.
local kitSrc, buildSrc, controllerSrc = ...
local Mock = require("../../../../context/tests/seoul_mock")
local Layout = require("../../../../build/Build/DataCentreLayout")
local Rack = require("../../../../build/Build/DataCentreKitRacks")
local Operations = require("../../../../build/Build/DataCentreKitOperations")
local Place = require("../PlaceNames")
local Detail = require("../DataCentreRackDetail")
local Kit = Mock.kit(kitSrc)

local function signal()
	local listener: ((...unknown) -> ())? = nil
	return {
		Connect = function(_, fn)
			assert(listener == nil, "duplicate subscription")
			listener = fn
			return {
				Disconnect = function()
					listener = nil
				end,
			}
		end,
		fire = function(...)
			assert(listener, "missing subscription")(...)
		end,
		idle = function()
			return listener == nil
		end,
	}
end

local function node(class: string, name: string, parent: Instance?)
	local item = Mock.new(class)
	item.Name, item.Parent = name, parent
	return item
end
local function edge(parent: any)
	local added, removed = signal(), signal()
	-- The mock tree has no automatic replication signals.
	parent.ChildAdded, parent.ChildRemoved = added, removed
	return added, removed
end

-- Obtain the actual container from the system entry without running any CSG.
local function build(root: Instance)
	local racks: any = nil
	local skip = { build = function() end }
	local system = Mock.load(buildSrc, "DataCentre", {
		["../Kit"] = Kit,
		DataCentreFrame = skip,
		DataCentreDecks = skip,
		DataCentreRooms = skip,
		DataCentreRacks = {
			build = function(folder)
				racks = folder
			end,
		},
		DataCentreNetwork = skip,
		DataCentreLifts = skip,
		DataCentreLight = skip,
		DataCentrePartitions = skip,
	})
	system.systems[Kit.DataCentre.Root](root)
	return assert(racks, "system omitted the rack container")
end

local world = Mock.workspace
local heartbeat = signal()
local runService = Mock.new("RunService")
runService.Heartbeat, runService.Parent = heartbeat, Mock.game
local Controller = Mock.load(controllerSrc, "DataCentreRackController", {
	Kit = Kit,
	PlaceNames = Place,
	Scope = require("../Scope"),
	DataCentreRackDetail = Detail,
})
local worldAdd, worldRemove = edge(world)
local stop = Controller.start()
assert(heartbeat.idle(), "no work outside the installed tree")
local site = node("Model", Place.Root, world)
local siteAdd, siteRemove = edge(site)
worldAdd.fire(site)
local building = node("Model", Place.Building, site)
edge(building)
local centre = node("Folder", Kit.DataCentre.Root, building)
local centreAdd, centreRemove = edge(centre)
local racks = build(centre)
local added, removing = signal(), signal()
racks.DescendantAdded, racks.DescendantRemoving = added, removing

-- Each optical fitting is a cylinder per port and drawer. No extra stock
-- (including a comb, label, lead or raised service) may join either union.
local common = Rack.common(Layout.heights.rows[2])
local targets: { [string]: Rack.Group } = {}
local names: { string } = {}
for _, group in common do
	if #group.parts == Rack.Ports * Rack.Drawers and group.parts[1].r ~= nil then
		targets[group.name] = group
		table.insert(names, group.name)
		for _, part in group.parts do
			assert(part.r ~= nil and part.r ~= Rack.FibreRadius, "unexpected jacket or box in fitting")
			assert(math.max(part.u, part.u + part.du) + part.r < Rack.TagU, "touches robot target")
		end
	end
end
assert(#names == 2, "expected sleeves and boots")
local patch = Operations.patch()[1].name
assert(targets[patch] ~= nil, "missing Operations namesake in fixture")

local original = 0.25 -- non-default client state distinguishes restoration from forcing visibility
local function union(parent: Instance, name: string)
	local part = node("UnionOperation", name, parent)
	part.LocalTransparencyModifier = original
	return part
end
local row = node("Model", Rack.id(1), racks)
local function cabinet(parent: Instance, family: string, index: number)
	return node("Model", string.format("%s_%02d", family, index), parent)
end
local fittings, untouched = {}, {}
for i, family in Rack.Kinds do
	local model = cabinet(row, family, i)
	local count = 0
	for _, groups in { common, Rack.front(family) } do
		for _, group in Rack.pack(groups) do
			local part = union(model, group.name)
			local raw = targets[group.name]
			if raw == nil then
				table.insert(untouched, part)
			else
				assert(#group.parts == #raw.parts, group.name .. " shares its union")
				for index, piece in group.parts do
					assert(piece == raw.parts[index], "mixed stock in " .. group.name)
				end
				count += 1
				table.insert(fittings, part)
			end
		end
	end
	assert(count == #names, "missing isolated fitting on " .. family)
end
local other = cabinet(row, "Other", 1)
local plant = node("Model", "Plant", racks)
local outside = node("Model", "Operations", centre)
table.insert(untouched, union(outside, patch))
table.insert(untouched, union(other, patch))
table.insert(untouched, union(cabinet(plant, Rack.Kinds[1], 1), patch))
local testCabinet = cabinet(row, Rack.Kinds[1], #Rack.Kinds + 1)
local impostor = node("Part", patch, testCabinet)
impostor.LocalTransparencyModifier = original
table.insert(untouched, impostor)
local function check(parts: { any }, value: number)
	for _, part in parts do
		assert(part.LocalTransparencyModifier == value, part:GetFullName())
	end
end
local function camera(x: number)
	world.CurrentCamera = { CFrame = { Position = { X = x, Y = 0, Z = 0 } } }
end
local far = Detail.Far * 2 / Kit.DataCentre.MetresPerStud
siteAdd.fire(building)
heartbeat.fire()
check(fittings, original)
camera(far)
heartbeat.fire()
check(fittings, 1)
check(untouched, original)
local first = fittings[1]
added.fire(first)
heartbeat.fire()
camera(0)
heartbeat.fire()
check(fittings, original)
camera(far)
heartbeat.fire()
check(fittings, 1)
print("PASS independently packed fittings, all cabinet families, unrelated stock and replacement camera")

local parent = first.Parent
removing.fire(first)
first.Parent = nil
assert(first.LocalTransparencyModifier == original, "stream-out did not restore")
first.Parent = parent
added.fire(first)
heartbeat.fire()
assert(first.LocalTransparencyModifier == 1, "same object did not rejoin")
local pending = union(testCabinet, names[1])
added.fire(pending)
local neighbour = union(testCabinet, names[2])
added.fire(neighbour)
removing.fire(pending)
pending.Parent = nil
heartbeat.fire()
assert(pending.LocalTransparencyModifier == original, "cancelled stream-in wrote a modifier")
assert(neighbour.LocalTransparencyModifier == 1, "cancelling one fitting dropped another")
pending.Parent = testCabinet
added.fire(pending)
racks.Parent = nil
centreRemove.fire(racks)
assert(heartbeat.idle() and added.idle() and removing.idle(), "old folder still subscribed")
check(fittings, original)
assert(neighbour.LocalTransparencyModifier == original, "late fitting survived cleanup")
local replacement = build(centre)
local newAdd, newRemove = signal(), signal()
replacement.DescendantAdded, replacement.DescendantRemoving = newAdd, newRemove
centreAdd.fire(replacement)
heartbeat.fire()
assert(pending.LocalTransparencyModifier == original, "old queue survived replacement")
site.Parent = nil
worldRemove.fire(site)
assert(heartbeat.idle() and newAdd.idle() and newRemove.idle() and siteRemove.idle(), "detached root still live")
print("PASS stream-out, re-entry, queued removal and replacement of folder and ancestors")

-- Start with one shell per real drawing address. No descendants other than
-- the two direct fitting unions are needed to exercise the admission bound.
local all = {}
for index, count in Layout.counts do
	local run = node("Model", Rack.id(index), replacement)
	for i = 1, count do
		local model = cabinet(run, Rack.Kinds[1], i)
		for _, name in names do
			table.insert(all, union(model, name))
		end
	end
end
site.Parent = world
worldAdd.fire(site)
local function hidden(): number
	local total = 0
	for _, item in all do
		if item.LocalTransparencyModifier == 1 then
			total += 1
		end
	end
	return total
end
local previous, steps = 0, 0
for _ = 1, #Layout.rows + math.ceil(#all / Detail.Budget) do
	heartbeat.fire()
	local current = hidden()
	assert(current > previous and current - previous <= Detail.Budget, "unbounded or stalled discovery")
	steps += 1
	previous = current
	if current == #all then
		break
	end
end
check(all, 1)
-- A burst of returning instances has the same budget as initial discovery.
for _, item in all do
	newRemove.fire(item)
	newAdd.fire(item)
end
check(all, original)
heartbeat.fire()
assert(hidden() == math.min(Detail.Budget, #all), "unbounded or stalled stream-in")
for _ = 2, math.ceil(#all / Detail.Budget) do
	heartbeat.fire()
end
check(all, 1)
stop()
stop()
check(all, original)
assert(heartbeat.idle() and newAdd.idle() and newRemove.idle() and worldAdd.idle(), "cleanup left connections")
local restart = Controller.start()
heartbeat.fire()
assert(hidden() > 0, "restart did not rediscover existing fittings")
restart()
check(all, original)
assert(heartbeat.idle() and worldRemove.idle(), "restart leaked")
print(`PASS {#all} mock fittings in {steps} Heartbeats, bounded discovery, full cleanup and restart`)
