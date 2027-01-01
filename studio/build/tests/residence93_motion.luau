--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_motion.luau \
--     studio/services/ServerScriptService/Residence93Rail.luau
-- The harness drives measured root poses into the actual control loop.
-- No engine solver, network smoothing or player collisions are simulated.
local railSource = ...
local Mock = require("../../context/tests/seoul_mock")
local Scope = require("../../services/ReplicatedStorage/DalbitShared/Scope")
local kit = { Detail = { JOINT_TOL = 0.01, SEAM_W = 0.1 } }
local service = Mock.new("RunService")
service.Parent = Mock.game
local function signal()
	local listeners: { [() -> ()]: boolean } = {}
	return {
		Connect = function(_, f: () -> ())
			listeners[f] = true
			return {
				Disconnect = function()
					listeners[f] = nil
				end,
			}
		end,
		fire = function()
			for f in listeners do
				f()
			end
		end,
		idle = function()
			return next(listeners) == nil
		end,
	}
end
service.PostSimulation, service.Heartbeat = signal(), signal()
local clock = 10
local occupied = false
Mock.workspace.GetServerTimeNow = function()
	return clock
end
Mock.workspace.GetPartBoundsInBox = function()
	return if occupied then { { Anchored = false } } else {}
end
local additions = [[
local OverlapParams = {new = function() return {} end}
local os = {clock = function() return workspace:GetServerTimeNow() end}
Vector3.zero = Vector3.new()
Vector3.one = Vector3.new(1,1,1)
getmetatable(CFrame.new()).__add = function(cf, by)
 return CFrame.new(cf.Position + by)
end
]]
local engine = Mock.load("return { pose=CFrame.new, vector=Vector3.new }", "Axes", {})
local rail = Mock.load(additions .. railSource, "Residence93Rail", { Residence93Shared = { Scope = Scope, Kit = kit } })
local model = Mock.new("Model")
model.Parent = Mock.workspace
local function part(class: string, x: number, diameter: number)
	local p = Mock.new(class)
	p.Size = engine.vector(diameter, diameter, diameter)
	p.CFrame = engine.pose(x, 1, 0)
	p.Anchored = true
	p.CanCollide = true
	p.Parent = model
	return p
end
local panel, handle, stock = part("UnionOperation", 0, 1), part("Part", 0.4, 0.2), part("Part", -0.4, 0.3)
local authority = false
panel.CanSetNetworkOwnership = function()
	return true
end
panel.SetNetworkOwner = function(_, p)
	assert(p == nil, "only server owns the assembly")
	authority = true
end
panel.AssemblyMass = 4
local scope = Scope.new()
local open = false
local press = rail.bind(scope, model, engine.vector(2, 0, 0), 0.5, function(value: boolean)
	open = value
end)
local function sample(x: number)
	panel.CFrame = engine.pose(x, 1, 0)
	clock += 0.2
	service.PostSimulation.fire()
end
local function guide()
	local found = nil
	local count = 0
	for _, child in model:GetDescendants() do
		if child:IsA("PrismaticConstraint") then
			assert(found == nil, "duplicate servo")
			found = child
		elseif child:IsA("Weld") then
			assert(child.Part0 == panel and (child.Part1 == handle or child.Part1 == stock), "welded to root")
			count += 1
		end
	end
	return found, count
end
local function parked()
	local servo, count = guide()
	assert(servo == nil and count == 0 and service.PostSimulation.idle(), "no residual drive or welds")
	assert(panel.Anchored and handle.Anchored and stock.Anchored, "all parts secured")
end
parked()
press()
local servo, count = guide()
assert(servo ~= nil and count == 2 and servo.TargetPosition == 2 and authority and open, "guided server assembly")
assert(not panel.CanCollide and not stock.CanCollide and not handle.Anchored, "moving assembly cannot push a player")
sample(0.9)
press()
assert(guide() == servo and not open and servo.TargetPosition == 0 and panel.Position.X == 0.9, "continuous reversal")
press()
assert(guide() == servo and open and servo.TargetPosition == 2, "rapid second reversal")
sample(1.999)
sample(1.999)
parked()
assert(panel.Position.X == 2 and panel.CanCollide, "exact open endpoint")
press()
occupied = true
sample(0.002)
assert(open and panel.Position.X == 0.002 and not panel.CanCollide, "obstruction reverses without force")
sample(1.998)
parked()
assert(not panel.CanCollide and panel.Position.X == 1.998, "both endpoints obstructed")
occupied = false
clock += 1
service.Heartbeat.fire()
assert(panel.CanCollide and panel.Position.X == 2 and service.Heartbeat.idle(), "finish only after clearance")
press()
sample(1.15)
clock += 5
sample(1.15)
parked()
assert(panel.Position.X == 1.15, "stalled assembly must not teleport")
press()
sample(1.6)
scope:clean()
parked()
assert(panel.CanCollide and service.Heartbeat.idle(), "interruption leaves no live job")
print("PASS residence93 rigid fittings, stock, reversals, obstruction and interruption")
