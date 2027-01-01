--!strict
-- Shared apartment fit-out in construction coordinates. Each owner gets
-- one empty folder, including both halves of the automatic partition kit.
-- For direct Edit use preflight, prepare, then the prepared install closure.
-- Only detached changes are built or placed on the building frame.
local N = require("./ResidenceNative")
local Survey = require("./Residence93FitoutSurvey")
local Swap = require("./Residence93FitoutSwap")
local Frame = require("./ResidenceFrame")
local Skin = require("./ResidenceShellSkin")
local Snapshot = require("../Snapshot")
local Architecture = require("./Residence93Architecture")
local Doors = require("./Residence93Doors")
local Structure = require("./Residence93Structure")
local Finishes = require("./Residence93Finishes")
local Furniture = require("./ResidenceFurniture")
local Suites = require("./Residence93Suites")
local South = require("./Residence93South")
local Wellness = require("./Residence93Wellness")
local East = require("./Residence93East")
local K = N.Kit
local NAME = Survey.names
local function build(parent: Instance): Folder
	assert(not parent:FindFirstChild(NAME.group), "Residence93: already fitted")
	local interior = K.folder(parent, NAME.group)
	local function group(name: string, place: (Instance) -> ())
		local owner = K.folder(interior, name)
		place(owner)
		assert(Survey.inventory(owner) > 0, "Residence93: missing " .. name)
	end
	group("Architecture", Architecture.build)
	group(NAME.doors, Doors.build)
	group("Structure", Structure.build)
	group("Finishes", Finishes.build)
	return Furniture.fitted.withPlanterStock(function()
		group("Suites", Suites.build)
		group("South", South.build)
		group("Wellness", Wellness.build)
		group("East", East.build)
		require("./Residence93Exhibition").fitout(interior)
		return interior
	end)
end

local function total(rows: string): string
	return assert(string.match(rows, "(%(total%) count %d+ checksum %d+)\n$"), "Residence93: snapshot format")
end
local function origin(): CFrame
	return require("../BuildingFrame").cframe(K.Building, K.Y0) * N.cf(0, 0, 0)
end

local function edit(root: Instance)
	local service = game:GetService("RunService")
	assert(service:IsStudio() and not service:IsRunning(), "Residence93: Edit only")
	Survey.target(root)
end
local function storage(root: Instance, backup: Folder)
	edit(root)
	assert(
		backup:IsA("Folder") and backup.Parent == game:GetService("ServerStorage"),
		"Residence93: ServerStorage backup required"
	)
end

local function preflight(root: Instance): string
	edit(root)
	local rows = Snapshot.rows(root, false)
	task.wait()
	edit(root)
	Survey.inspect(root, origin())
	Survey.signature(root)
	return rows
end

export type Prepared = {
	rows: string,
	after: string,
	install: (Folder) -> string,
}
local function prepare(root: Instance, before: string): Prepared
	local baseline = preflight(root)
	assert(total(baseline) == before, "Residence93: stale writer total")
	local old = Survey.inspect(root, origin())
	local changed: { [Instance]: Instance } = {}
	for _, member in old.removed do
		changed[member] = assert(member.Parent, member.Name)
	end
	local stage = Instance.new("Folder")
	local floor, ceiling = Frame.floor(stage), Skin.ceiling(stage)
	local interior = build(stage)
	-- Retain all three installed courses of the west infill by identity.
	for _, member in Survey.west(floor, N.cf(0, 0, 0)) do
		if member then
			member:Destroy()
		end
	end
	task.wait()
	require("./OnFrame").set(stage, K.Building, K.Y0)
	local added: { Swap.Addition } = {
		{ item = interior, home = root },
		{ item = ceiling, home = old.envelope },
	}
	for _, part in floor:GetChildren() do
		table.insert(added, { item = part, home = old.floor })
	end
	task.wait()
	local rows = Snapshot.rows(stage, false)
	task.wait()
	local after, kept = Survey.forecast(root, stage, old)
	local function verify()
		for item, parent in kept do
			assert(item.Parent == parent, "Residence93: retained member moved " .. item.Name)
		end
		Survey.west(old.floor, origin())
		Survey.inventory(root)
		local installed = Snapshot.rows(root, false)
		assert(total(installed) == after, "Residence93: unexpected installed geometry")
		return installed
	end
	local function commit(backup: Folder): string
		-- The detached preview is complete. Allow one final frame before
		-- validating and exchanging the installed members without a yield.
		task.wait()
		storage(root, backup)
		local current = Survey.inspect(root, origin())
		for _, item in current.removed do
			assert(item.Parent ~= nil and item.Parent == changed[item], "Residence93: altered original " .. item.Name)
		end
		assert(Snapshot.rows(root, false) == baseline, "Residence93: installed apartment changed")
		for item, parent in kept do
			assert(item.Parent == parent, "Residence93: stale identity " .. item.Name)
		end
		return Swap.apply(root, backup, before, old.removed, added, verify)
	end
	return table.freeze({ rows = rows, after = after, install = commit })
end

local function install(root: Instance, backup: Folder, before: string): string
	return prepare(root, before).install(backup)
end
local function restore(root: Instance, backup: Folder): string
	storage(root, backup)
	local before = Swap.restore(root, backup)
	local rows = preflight(root)
	assert(total(rows) == before, "Residence93: restored snapshot differs")
	return rows
end
return table.freeze({ build = build, preflight = preflight, prepare = prepare, install = install, restore = restore })
