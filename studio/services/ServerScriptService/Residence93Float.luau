--!strict
-- Discover loose parts only in the oriented lap tank. Lift acts once per
-- unanchored assembly at its centre of mass. Avatar swimming belongs to
-- Residence93Swim. Bookkeeping ends on exit, pickup, weld or removal.
local RunService = game:GetService("RunService")
local Shared = require("./Residence93Shared")
local Buoyancy = Shared.Buoyancy
type Float = { force: VectorForce, clean: () -> () }
local SCAN = 1 / 20 -- seconds between broad-phase queries for incoming drops

local function loose(root: BasePart): boolean
	if root.Anchored or root.AssemblyRootPart ~= root or root.AssemblyMass == math.huge then
		return false
	end
	local parent = root.Parent
	while parent ~= nil and parent ~= workspace do
		if parent:IsA("Model") and parent:FindFirstChildOfClass(Shared.Humanoid) ~= nil then
			return false
		end
		parent = parent.Parent
	end
	return parent == workspace
end

local function bind(owner: Shared.Lifetime, surface: BasePart)
	Buoyancy.bind(owner, surface, function(scope, pool)
		local active: { [BasePart]: Float } = {}
		local bounds = pool.basin
		local centre = pool.top * CFrame.new(0, -bounds.depth / 2, 0)
		local size = Vector3.new(2 * bounds.halfX, bounds.depth, 2 * bounds.halfZ)
		local elapsed = SCAN
		local function discover()
			for _, piece in workspace:GetPartBoundsInBox(centre, size) do
				local root = if not piece.Anchored then piece.AssemblyRootPart else nil
				if
					root ~= nil
					and active[root] == nil
					and loose(root)
					and Buoyancy.sample(pool, root.AssemblyCenterOfMass) ~= nil
				then
					local life = Shared.Scope.new()
					active[root] = {
						force = Buoyancy.mount(life, root),
						clean = function()
							life:clean()
						end,
					}
				end
			end
		end
		scope:add(function()
			for _, item in active do
				item.clean()
			end
		end)
		scope:add(RunService.PreSimulation:Connect(function(dt)
			elapsed += dt
			if elapsed >= SCAN then
				elapsed %= SCAN
				discover()
			end
			for root, item in active do
				local depth = if loose(root) then Buoyancy.sample(pool, root.AssemblyCenterOfMass) else nil
				if depth == nil then
					item.clean()
					active[root] = nil
				else
					local extent = root.Size
					local height = math.min(extent.X, extent.Y, extent.Z)
					Buoyancy.apply(pool, item.force, root, depth, height, dt)
				end
			end
		end))
	end)
end

return table.freeze({ bind = bind })
