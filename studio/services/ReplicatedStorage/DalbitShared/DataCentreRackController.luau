--!strict
-- start() follows the installed rack tree on this client. Call its returned
-- cleanup before restarting. Only the two separate optical fitting unions in
-- each static cabinet have their LocalTransparencyModifier changed here.
local RunService = game:GetService("RunService")
local Kit = require("./Kit")
local Place = require("./PlaceNames")
local Scope = require("./Scope")
local Detail = require("./DataCentreRackDetail")

-- DataCentreRacks clones DataCentreKitRacks.common into each family.
-- The row and cabinet checks keep plant and unrelated strain relief out.
type NameSet = { [string]: boolean }
local NAMES = table.freeze({
	Path = table.freeze({ Place.Root, Place.Building, Kit.DataCentre.Root, "Racks" }),
	Row = "^[A-Z]%d%d$",
	Cabinet = "^(%a+)_%d%d$",
	Families = table.freeze({ Compute = true, Network = true, Storage = true } :: NameSet),
	Fittings = table.freeze({ FibreIDs = true, StrainRelief = true } :: NameSet),
})
-- Amortise the initial direct lookups, even when the whole hall is resident.
local ROWS_PER_STEP = 2

local function belongs(racks: Instance, part: UnionOperation): boolean
	local cabinet = part.Parent
	if cabinet == nil or not cabinet:IsA("Model") then
		return false
	end
	local family = string.match(cabinet.Name, NAMES.Cabinet)
	local row = cabinet.Parent
	return family ~= nil
		and NAMES.Families[family] == true
		and row ~= nil
		and row.Parent == racks
		and row:IsA("Model")
		and string.match(row.Name, NAMES.Row) ~= nil
end

local function visibility(): Detail.State<UnionOperation>
	local original: { [UnionOperation]: number } = {}
	return Detail.new(Kit.DataCentre.MetresPerStud, function(part: UnionOperation, visible: boolean)
		local saved = original[part]
		if visible then
			if saved ~= nil then
				part.LocalTransparencyModifier = saved
				original[part] = nil
			end
		elseif saved == nil then
			original[part] = part.LocalTransparencyModifier
			part.LocalTransparencyModifier = 1
		end
	end)
end

local function discover(rows: { Instance }, enqueue: (Instance) -> ())
	for _ = 1, math.min(ROWS_PER_STEP, #rows) do
		local row = table.remove(rows)
		if row == nil or string.match(row.Name, NAMES.Row) == nil then
			continue
		end
		for _, cabinet in row:GetChildren() do
			if cabinet:IsA("Model") then
				for name in NAMES.Fittings do
					local part = cabinet:FindFirstChild(name)
					if part ~= nil then
						enqueue(part)
					end
				end
			end
		end
	end
end

local function mount(scope: Scope.Scope, racks: Instance)
	local state = visibility()
	local rows = racks:GetChildren()
	local pending: { UnionOperation } = {}
	local queued: { [UnionOperation]: number } = {}

	-- A stream-in can overlap the initial row pass. Queue each fitting once,
	-- then check its current ancestry and read its position only on admission.
	local function enqueue(inst: Instance)
		if NAMES.Fittings[inst.Name] == true and inst:IsA("UnionOperation") and queued[inst] == nil then
			table.insert(pending, inst)
			queued[inst] = #pending
		end
	end
	local function remove(inst: Instance)
		if NAMES.Fittings[inst.Name] ~= true or not inst:IsA("UnionOperation") then
			return
		end
		local index = queued[inst]
		if index ~= nil then
			local last = pending[#pending]
			pending[index], queued[last] = last, index
			pending[#pending], queued[inst] = nil, nil
		end
		Detail.remove(state, inst)
	end
	local function step()
		local camera = workspace.CurrentCamera
		if camera == nil then
			return
		end
		if #rows > 0 then
			discover(rows, enqueue)
		end
		for _ = 1, math.min(Detail.Budget, #pending) do
			local part = table.remove(pending)
			if part ~= nil then
				queued[part] = nil
				if belongs(racks, part) then
					local pos = part.Position
					Detail.add(state, part, pos.X, pos.Y, pos.Z)
				end
			end
		end
		local eye = camera.CFrame.Position
		Detail.step(state, eye.X, eye.Y, eye.Z)
	end

	scope:add(function()
		Detail.clear(state)
	end)
	scope:add(racks.DescendantAdded:Connect(enqueue))
	scope:add(racks.DescendantRemoving:Connect(remove))
	scope:add(RunService.Heartbeat:Connect(step))
end

-- Watch only direct edges until the rack folder exists. Replacing any edge
-- releases all connections and restores all hidden parts below it.
local function follow(scope: Scope.Scope, parent: Instance, level: number)
	local name = NAMES.Path[level]
	if name == nil then
		mount(scope, parent)
		return
	end
	local branch = Scope.new()
	local current: Instance? = nil
	local function refresh()
		local child = parent:FindFirstChild(name)
		if current ~= child then
			branch:clean()
			current = child
			if child ~= nil then
				follow(branch, child, level + 1)
			end
		end
	end
	local function changed(child: Instance)
		if child == current or child.Name == name then
			refresh()
		end
	end
	scope:add(function()
		branch:clean()
	end)
	scope:add(parent.ChildAdded:Connect(changed))
	scope:add(parent.ChildRemoved:Connect(changed))
	refresh()
end

local function start(): () -> ()
	local scope = Scope.new()
	follow(scope, workspace, 1)
	return function()
		scope:clean()
	end
end

return table.freeze({ start = start })
