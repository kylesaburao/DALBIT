--!strict
-- One removable folder of unpowered details. build takes a fresh residence
-- in construction coordinates. For a fitted residence in Edit, compare the
-- prepared world rows and detached stage before calling install once. The
-- forecast retains every existing member, including the fitted floor models.
local K = require("../Kit")
local Frame = require("../BuildingFrame")
local Snapshot = require("../Snapshot")
local OnFrame = require("./OnFrame")
local Survey = require("./Residence93FitoutSurvey")
local Swap = require("./Residence93FitoutSwap")
local C = require("./Residence93CraftKit")
local ROOT = "Craft"

local function validate(craft: Folder)
	local items = craft:GetDescendants()
	table.insert(items, craft)
	for _, item in items do
		if item:IsA("BasePart") then
			assert(
				(item:IsA("Part") or item:IsA("WedgePart") or item:IsA("UnionOperation"))
					and item.CanQuery == false
					and not item.CanCollide
					and not item.CanTouch
					and not item.CastShadow,
				"Residence93Craft: expected decorative stock " .. item.Name
			)
		else
			assert(item:IsA("Folder") or item:IsA("Model"), "Residence93Craft: unexpected class " .. item.ClassName)
		end
		assert(#item:GetTags() == 0, "Residence93Craft: tagged " .. item.Name)
		for key in item:GetAttributes() do
			assert(key == K.STRUCTURAL, "Residence93Craft: unexpected attribute " .. key)
		end
	end
	Survey.inventory(craft)
end

local function assemble(hosts: C.Hosts): Folder
	local craft = Instance.new("Folder")
	craft.Name = ROOT
	local function group(name: string, place: (Instance, C.Hosts) -> ())
		local owner = K.folder(craft, name)
		place(owner, hosts)
		assert(Survey.inventory(owner) > 0, "Residence93Craft: empty " .. name)
		task.wait()
	end
	local ok, failure = pcall(function()
		group("Suites", require("./Residence93CraftSuites").build)
		group("East", require("./Residence93CraftEast").build)
		group("South", require("./Residence93CraftSouth").build)
		group("Spa", require("./Residence93CraftSpa").build)
		group("Gallery", require("./Residence93CraftGallery").build)
		validate(craft)
	end)
	if not ok then
		craft:Destroy()
		error(failure)
	end
	return craft
end

local function vacant(root: Instance)
	assert(root:FindFirstChild(ROOT) == nil, "Residence93Craft: already installed")
end

local function build(root: Instance): Folder
	assert(root ~= game and not root:IsDescendantOf(game), "Residence93Craft: detached parent required")
	vacant(root)
	local craft = assemble(C.hosts(root))
	craft.Parent = root
	return craft
end

local function preflight(root: Instance): string
	Survey.edit(root)
	vacant(root)
	assert(Survey.one(root, Survey.names.group):IsA("Folder"), "Residence93Craft: expected fit-out")
	Survey.inventory(root)
	return Snapshot.rows(root, false)
end

export type Prepared = {
	stage: Folder,
	rows: string,
	after: string,
	install: (Folder) -> string,
}

local function prepare(root: Instance, before: string): Prepared
	local baseline = preflight(root)
	assert(Survey.total(baseline) == before, "Residence93Craft: stale writer total")
	local stage = Instance.new("Folder")
	local craft = assemble(C.hosts(root, Frame.cframe(K.Building, K.Y0)))
	craft.Parent = stage
	OnFrame.set(stage, K.Building, K.Y0)
	local rows = Snapshot.rows(stage, false)
	local after, kept = Survey.forecast(root, stage, { removed = {} })
	local function retained()
		for item, home in kept do
			assert(item.Parent == home, "Residence93Craft: retained member moved " .. item.Name)
		end
	end
	local function verify(): string
		retained()
		assert(Survey.one(root, ROOT) == craft, "Residence93Craft: wrong addition")
		local installed = Snapshot.rows(root, false)
		assert(Survey.total(installed) == after, "Residence93Craft: unexpected installed geometry")
		return installed
	end
	local function install(backup: Folder): string
		task.wait()
		Survey.storage(root, backup)
		assert(
			stage.Parent == nil and craft.Parent == stage and #stage:GetChildren() == 1,
			"Residence93Craft: stale stage"
		)
		validate(craft)
		assert(Snapshot.rows(stage, false) == rows, "Residence93Craft: preview changed")
		retained()
		assert(preflight(root) == baseline, "Residence93Craft: installed apartment changed")
		return Swap.apply(root, backup, before, {}, { { item = craft, home = root } }, verify, ROOT)
	end
	return table.freeze({ stage = stage, rows = rows, after = after, install = install })
end

local function restore(root: Instance, backup: Folder): string
	Survey.storage(root, backup)
	local before = Swap.restore(root, backup, ROOT)
	local rows = preflight(root)
	assert(Survey.total(rows) == before, "Residence93Craft: restored snapshot differs")
	return rows
end

return table.freeze({ root = ROOT, build = build, preflight = preflight, prepare = prepare, restore = restore })
