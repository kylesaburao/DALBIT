--!strict
-- Shared lap pool geometry and world-space lift. The server drives loose
-- assemblies and the local client drives its own avatar. Neither changes
-- ownership, collision, gravity, or the installed surface.
local Kit = require("./Kit")
local N = require("./Residence93Names")
local Scope = require("./Scope")
local Rules = require("./Residence93Pool")
local TAG, A = N.Tag.Water, N.Attr
local PATH =
	table.freeze({ Kit.WorldRoots.Dalbit, Kit.Residence.Root, "Fitout", "Wellness", N.Room.Spa, "LapPool", "Water" })
local STEPS, TREAD = "Steps", "Tread"
local NAME = "ResidenceBuoyancy"

export type Pool = {
	top: CFrame,
	basin: Rules.Basin,
	steps: { [BasePart]: boolean },
}

-- Resolve from Workspace to reject tagged scenery, journals and backups.
local function installed(surface: Instance): boolean
	local current: Instance? = workspace
	for _, name in PATH do
		if current == nil then
			return false
		end
		current = current:FindFirstChild(name)
	end
	return current == surface
end

local function bind(owner: Scope.Scope, surface: BasePart, watch: (Scope.Scope, Pool) -> ())
	local model = surface.Parent
	if
		model == nil
		or not surface:HasTag(TAG)
		or surface:GetAttribute(A.Room) ~= N.Room.Spa
		or not installed(surface)
	then
		return
	end
	local scope = Scope.new()
	owner:add(function()
		scope:clean()
	end)
	scope:add(surface.AncestryChanged:Connect(function()
		if not installed(surface) then
			scope:clean()
		end
	end))
	local size = surface.Size
	local steps: { [BasePart]: boolean } = {}
	local function add(child: Instance)
		local parent = child.Parent
		if
			child.Name == TREAD
			and child:IsA("BasePart")
			and parent ~= nil
			and parent.Name == STEPS
			and parent.Parent == model
		then
			steps[child] = true
		end
	end
	scope:add(model.DescendantAdded:Connect(add))
	scope:add(model.DescendantRemoving:Connect(function(child)
		if child:IsA("BasePart") then
			steps[child] = nil
		end
	end))
	for _, child in model:GetDescendants() do
		add(child)
	end
	watch(scope, {
		top = surface.CFrame * CFrame.new(0, size.Y / 2, 0),
		basin = Rules.basin(size.X, size.Z, Kit.DataCentre.MetresPerStud),
		steps = steps,
	})
end

-- Treads displace water. A loose object floats over a submerged step,
-- while a player walking over any of the steps uses regular ground controls.
local function sample(pool: Pool, point: Vector3): (number?, boolean)
	local p = pool.top:PointToObjectSpace(point)
	if not Rules.inside(pool.basin, p.X, p.Y, p.Z) then
		return nil, false
	end
	for step in pool.steps do
		local q = step.CFrame:PointToObjectSpace(point)
		local size = step.Size
		if math.abs(q.X) <= size.X / 2 and math.abs(q.Z) <= size.Z / 2 then
			return if q.Y > size.Y / 2 then -p.Y else nil, true
		end
	end
	return -p.Y, false
end

local function mount(scope: Scope.Scope, root: BasePart): VectorForce
	local attachment = scope:add(Instance.new("Attachment"))
	attachment.Name = NAME
	attachment.Parent = root
	local force = scope:add(Instance.new("VectorForce"))
	force.Name = NAME
	force.Attachment0 = attachment
	force.ApplyAtCenterOfMass = true
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.Force = Vector3.zero
	force.Parent = root
	return force
end

local function apply(pool: Pool, force: VectorForce, root: BasePart, depth: number, height: number, dt: number)
	-- Leave the upper quarter showing. Limit draft so large objects stay
	-- buoyant even when their size exceeds the available water column.
	local draft = math.min(height / 4, pool.basin.depth / 2)
	local lift = Rules.lift(pool.basin, depth, draft, root.AssemblyLinearVelocity.Y, workspace.Gravity, dt)
	force.Force = Vector3.yAxis * (lift * root.AssemblyMass)
end

return table.freeze({ bind = bind, sample = sample, mount = mount, apply = apply })
