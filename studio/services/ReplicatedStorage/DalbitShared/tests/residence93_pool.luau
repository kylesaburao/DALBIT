--!strict
-- python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitShared/tests/residence93_pool.luau kit \
--     studio/services/ReplicatedStorage/DalbitShared/Residence93Buoyancy.luau \
--     studio/services/ReplicatedStorage/DalbitShared/Residence93Swim.luau \
--     studio/services/ServerScriptService/Residence93Float.luau \
--     studio/services/ReplicatedStorage/DalbitShared/Residence93PoolEffects.luau
-- Run both controllers with the real fitted plan, a simulated character,
-- and assembly samples. Only the vertical force law is integrated here.
local kitSrc, buoyancySrc, swimSrc, floatSrc, effectsSrc = ...
local Mock = require("../../../../context/tests/seoul_mock")
local Frame = require("../../../../build/BuildingFrame")
local N = require("../Residence93Names")
local Scope = require("../Scope")
local Structure = require("../Residence93StructurePlan")
local Rules = require("../Residence93Pool")
local Kit = Mock.kit(kitSrc)
local engine =
	Mock.load("return {cf=CFrame.new, turn=CFrame.Angles, v=Vector3.new, states=Enum.HumanoidStateType}", "Axes", {})
local v, cf, S = engine.v, engine.cf, engine.states
local world = Mock.workspace
world.Gravity = 196.2 -- engine default, tested independently of the control law
local function signal()
	local listeners: { [(any) -> ()]: boolean } = {}
	return {
		Connect = function(_, fn: (any) -> ())
			listeners[fn] = true
			return {
				Disconnect = function()
					listeners[fn] = nil
				end,
			}
		end,
		fire = function(value: any?)
			for fn in listeners do
				fn(value)
			end
		end,
		idle = function()
			return next(listeners) == nil
		end,
	}
end

local function new(parent: any, kind: string, name: string?)
	local o = Mock.new(kind)
	o.Name, o.Parent = name or kind, parent
	o.FindFirstChildOfClass = function(self, class)
		for _, child in self:GetChildren() do
			if child:IsA(class) then
				return child
			end
		end
		return nil
	end
	return o
end

local players = new(Mock.game, "Players")
local player = new(players, "Player")
players.LocalPlayer = player
player.CharacterRemoving = signal()
local sim = signal()
new(Mock.game, "RunService").PreSimulation = sim
local house = new(new(world, "Folder", Kit.WorldRoots.Dalbit), "Model", Kit.Residence.Root)
local wing = new(new(house, "Model", "Fitout"), "Model", "Wellness")
local spa = new(wing, "Model", N.Room.Spa)
local scale, frame = Kit.DataCentre.MetresPerStud, Kit.GroundHall
local lap = Structure.basins.lap
local function water(parent: any, name: string, basin: Structure.Basin)
	local x, _, z =
		Frame.plateVectorToWorld(frame, (basin.u0 + basin.u1) / (2 * scale), (basin.v0 + basin.v1) / (2 * scale), 0)
	local top = cf(frame.siteX + x, Kit.Residence.GroundY + basin.water / scale, -frame.siteY + z)
		* engine.turn(0, math.rad(frame.yaw), 0)
	local tank = new(parent, "Model", name)
	tank.DescendantAdded, tank.DescendantRemoving = signal(), signal()
	local sheet = new(tank, "Part", "Water")
	sheet.AncestryChanged = signal()
	sheet.Size = v((basin.u1 - basin.u0) / scale, 0.1, (basin.v1 - basin.v0) / scale) -- independent sheet thickness
	sheet.CFrame = top * cf(0, -sheet.Size.Y / 2, 0)
	sheet.Anchored = true
	sheet:AddTag(N.Tag.Water)
	sheet:SetAttribute(N.Attr.Room, N.Room.Spa)
	return sheet, top
end
local surface, top = water(spa, "LapPool", lap)
local excluded = { water(spa, "ColdPlunge", Structure.basins.plunge), water(spa, "JetBath", Structure.basins.hot) }
excluded[3] = water(new(house, "Folder", "Backup"), "LapPool", lap)
local limits = Rules.basin(surface.Size.X, surface.Size.Z, scale)
local floor = Kit.Residence.GroundY - lap.depth / scale
local depth = top.Position.Y - floor
local function close(a: number, b: number)
	assert(math.abs(a - b) <= Kit.Detail.JOINT_TOL, `expected {b}, got {a}`)
end
close(limits.depth, depth)
for _, side in { -1, 1 } do
	assert(not Rules.inside(limits, limits.halfX * side, -1, 0), "end wall")
	assert(not Rules.inside(limits, 0, -1, limits.halfZ * side), "long wall")
end
assert(not Rules.inside(limits, 0, -limits.depth, 0) and not Rules.inside(limits, 0, 1, 0), "floor and air")

-- From rest on the bottom, no object may launch itself above the water.
for _, rate in { 30, 60, 120 } do
	for _, draft in { 0.01, 0.25, 0.5 } do
		local dt, gravity = 1 / rate, world.Gravity
		local y, vy = -depth + draft, 0
		for _ = 1, rate * 3 do
			local accel = Rules.lift(limits, -y, draft, vy, gravity, dt) - gravity
			y += vy * dt + accel * dt * dt / 2
			vy += accel * dt
			assert(y < 0 and y > -depth, "stays in the water column")
		end
		close(y, -draft)
		close(vy, 0)
	end
end

local Buoyancy = Mock.load(buoyancySrc, "Residence93Buoyancy", {
	Scope = Scope,
	Kit = Kit,
	Residence93Names = N,
	Residence93Pool = Rules,
})
local Effects = Mock.load(effectsSrc, "Residence93PoolEffects", {
	Scope = Scope,
	Kit = Kit,
	Residence93Buoyancy = Buoyancy,
	Residence93Pool = Rules,
})
local Swim = Mock.load(swimSrc, "Residence93Swim", {
	Residence93PoolEffects = Effects,
	Scope = Scope,
	Residence93Buoyancy = Buoyancy,
	Residence93Pool = Rules,
})
local Float = Mock.load(floatSrc, "Residence93Float", {
	Residence93Shared = { Scope = Scope, Buoyancy = Buoyancy, Humanoid = "Humanoid" },
})
local owner = Scope.new()
for _, other in excluded do
	Swim.bind(owner, other)
	Float.bind(owner, other)
end
assert(sim.idle(), "only the installed lap pool can bind")
local body = new(world, "Model")
local h = new(body, "Humanoid")
local root = new(body, "Part")
local state, enabled = S.Freefall, { [S.GettingUp] = true, [S.Swimming] = true, [S.Jumping] = true }
h.GetState = function()
	return state
end
h.ChangeState = function(_, target)
	assert(target ~= S.Swimming or not enabled[S.GettingUp], "native dry-land recovery must be suppressed in the water")
	state = target
end
h.GetStateEnabled = function(_, key)
	return enabled[key]
end
h.SetStateEnabled = function(_, key, on)
	assert(key == S.GettingUp, "other movement flags must not change")
	enabled[key] = on
end
player.Character, h.RootPart = body, root
h.Health, h.Jump, h.UseJumpPower, h.JumpPower = 100, false, true, 50
root.Size, root.AssemblyRootPart, root.AssemblyMass = v(2, 2, 1), root, 10
local launches = 0
root.ApplyImpulse = function(_, impulse: Vector3)
	launches += 1
	root.AssemblyLinearVelocity += impulse / root.AssemblyMass
end
local function point(x: number, y: number, z: number)
	return (top * cf(x, y, z)).Position
end
local function force(part: any): any
	return part:FindFirstChildOfClass("VectorForce")
end
local function move(x: number, y: number, z: number, vy: number?)
	root.Position = point(x, y, z)
	root.AssemblyCenterOfMass = root.Position
	root.AssemblyLinearVelocity = v(4, vy or 0, 2)
	sim.fire(1 / 60)
end
local function dry()
	assert(
		force(root) == nil and #root:GetChildren() == 0 and state ~= S.Swimming,
		"no swimming state or actuator left"
	)
end
Swim.bind(owner, surface)
local PRINT, WAVE = "WetFootprint", "SwimRipple"
local function marks(name: string): { Part }
	local result = {}
	for _, p in world:GetChildren() do
		if p.Name == name then
			assert(p.Anchored and not p.CanCollide and not p.CanTouch and not p.CanQuery and not p.CastShadow, name)
			table.insert(result, p)
		end
	end
	return result
end
local tile = new(new(wing, "Model", "PoolDeck"), "Part", "HonedStone")
local ground = Kit.Residence.GroundY + require("../../../../build/Build/ResidenceFloorsPlan").top / scale
world.Raycast = function(_, origin: Vector3, down: Vector3, filter: RaycastParams)
	assert(filter.FilterDescendantsInstances[1] == body and down.Y < 0, "exclude walking character")
	return { Instance = tile, Normal = v(0, 1, 0), Position = v(origin.X, ground, origin.Z) }
end
local deckZ = limits.halfZ + (lap.coping + 0.50) / scale
assert(Rules.deck(limits, 0, deckZ, 0, scale), "first dry course")
assert(not Rules.deck(limits, 0, limits.halfZ + lap.coping / (2 * scale), 0, scale), "coping stays clear")
for _, sheet in excluded do
	local pos = top:PointToObjectSpace(sheet.Position)
	assert(not Rules.deck(limits, pos.X, pos.Z, 0, scale), "no trail on another water sheet")
end
local function land(x: number)
	state = S.Running
	move(x, 3, deckZ)
end
land(0)
assert(#marks(PRINT) == 0 and #marks(WAVE) == 0, "dry walk")
move(0, -1, 0)
assert(#marks(WAVE) > 0, "entry ripple")
for _ = 1, 65 do
	move(0, -root.Size.Y * 1.1, 0)
end
assert(#marks(WAVE) == 0, "no idle ripples")
move(0, -0.5, 0)
assert(#marks(WAVE) > 0, "surface ripple")
move(0, 3, deckZ)
assert(#marks(PRINT) == 0, "no print over the edge in flight")
land(0)
local footprints = marks(PRINT)
assert(#footprints > 0, "wet heel and toes")
local alpha = footprints[1].Transparency
land(2)
assert(#marks(PRINT) == 2 * #footprints and footprints[1].Transparency > alpha, "step and fade")
move(3, 3, deckZ + limits.halfZ)
land(0)
assert(#marks(PRINT) == 2 * #footprints, "no trail after leaving the deck")
for _ = 1, 240 do
	sim.fire(1 / 60)
end
assert(#marks(PRINT) == 0 and #marks(WAVE) == 0, "dry and still")
move(0, -1, 0)
player.CharacterRemoving.fire(body)
assert(#marks(WAVE) == 0, "reset on respawn")
state = S.Freefall
move(0, 1, 0)
dry()
move(0, -1, 0)
assert(state == S.Swimming and force(root).Force.Y > world.Gravity * root.AssemblyMass, "swimmer rises")
local first = force(root)
state = S.Freefall -- native transitions can race the entry request
move(0, -0.5, 0)
assert(state == S.Swimming, "recover swimming without replacing the actuator")
assert(force(root) == first and first.ApplyAtCenterOfMass, "one continuous actuator")
close(first.Force.Y, root.AssemblyMass * world.Gravity)
assert(first.Force.X == 0 and first.Force.Z == 0, "native steering untouched")
enabled[S.Jumping], h.Jump = false, true
sim.fire(1 / 60)
assert(launches == 0 and force(root) ~= nil, "respect external jump hold")
enabled[S.Jumping] = true
sim.fire(1 / 60)
dry()
assert(enabled[S.GettingUp] and launches == 1, "restore dry state and jump")
assert(root.AssemblyLinearVelocity == v(4, h.JumpPower, 2), "configured vertical takeoff only")
sim.fire(1 / 60)
dry()
assert(launches == 1, "no repeated impulse on ascent")
h.Jump = false
move(0, -1, 0, -1)
assert(force(root) ~= nil, "re-entry after launch")
move(0, -1, limits.halfZ + 1)
dry()
move(0, -1, 0)
move(0, -depth - 1, 0)
dry()

-- A streamed tread takes precedence over swimming even when the avatar's
-- root is still submerged. Test an offset and turned block in the pool.
local steps = new(surface.Parent, "Model", "Steps")
local tread = new(steps, "Part", "Tread")
tread.Size = v(3, 1, 1)
tread.CFrame = top * cf(2, -2, -2) * engine.turn(0, math.pi / 2, 0)
tread.Anchored = true
surface.Parent.DescendantAdded.fire(tread)
move(2, -1, -3)
dry()
move(3, -1, -3)
assert(force(root) ~= nil, "swim beside stair")
move(2, -1, -3)
dry()
surface.Parent.DescendantRemoving.fire(tread)
move(2, -1, -3)
assert(force(root) ~= nil, "removed tread")
surface.Parent.DescendantAdded.fire(tread)
h.Sit = true
sim.fire(1 / 60)
dry()
h.Sit, enabled[S.GettingUp] = false, false
move(0, -1, 0)
player.CharacterRemoving.fire(body)
dry()
assert(not enabled[S.GettingUp], "preserve preexisting disabled recovery")
move(0, -1, 0)
h.Health = 0
state = S.Dead
sim.fire(1 / 60)
dry()
assert(state == S.Dead, "death state preserved")
h.Health, state = 100, S.Freefall
move(0, -1, 0)

local barrel = new(surface.Parent, "Part")
barrel.Size, barrel.AssemblyRootPart, barrel.AssemblyMass = v(1, 1, 2), barrel, 4
barrel.AssemblyLinearVelocity = v(0, 0, 0)
barrel.AssemblyCenterOfMass = point(2, -1, -3)
local child = new(world, "Part")
child.AssemblyRootPart = barrel
local anchored = new(world, "Part")
anchored.Anchored, anchored.AssemblyRootPart = true, anchored
local hits = { root, child, barrel, anchored, surface }
world.GetPartBoundsInBox = function(_, centre, size)
	close(size.Y, depth)
	close(size.X, surface.Size.X)
	close(size.Z, surface.Size.Z)
	close(centre.Position.Y, floor + depth / 2)
	assert(centre.RightVector == top.RightVector, "query rotated with water")
	return hits
end
Float.bind(owner, surface)
sim.fire(1 / 60)
assert(force(barrel).Force.Y > barrel.AssemblyMass * world.Gravity, "raise loose assembly above tread")
assert(#barrel:GetChildren() == 2 and force(child) == nil, "one actuator per assembly")
assert(#root:GetChildren() == 2 and force(anchored) == nil, "avatars and fixed pieces unaffected")
barrel.AssemblyCenterOfMass = point(2, -2, -3)
sim.fire(1 / 60)
assert(#barrel:GetChildren() == 0, "no lift inside stone")
barrel.AssemblyCenterOfMass = point(0, -1, 0)
sim.fire(0.1)
assert(force(barrel) ~= nil, "drop re-enters")
barrel.AssemblyRootPart = root
sim.fire(1 / 60)
assert(force(barrel) == nil, "pickup weld stops lift")
barrel.AssemblyRootPart, barrel.AssemblyCenterOfMass = barrel, point(limits.halfX + 1, -1, 0)
sim.fire(0.1)
assert(force(barrel) == nil, "broad-phase hit beyond wall")
barrel.AssemblyCenterOfMass = point(0, -1, 0)
sim.fire(0.1)
assert(force(barrel) ~= nil and force(root) ~= nil, "independent ownership")
surface.Parent = nil
surface.AncestryChanged.fire()
dry()
assert(#marks(PRINT) == 0 and #marks(WAVE) == 0, "streamed visual cleanup")
assert(#barrel:GetChildren() == 0 and sim.idle() and player.CharacterRemoving.idle(), "stream out and removal cleanup")
owner:clean()
print("PASS lap pool swimming, jump, treads, flotation, scoped ripples, fading prints and cleanup")
