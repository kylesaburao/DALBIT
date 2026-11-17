--!strict
-- The pilot's flight on this client (brief 69 items 3, 8, 12, 15, 18, 19, 28, 29, 30, 39, 46), thin glue over the pure
-- SkyCarFlight. It runs only on the pilot's own client: SkyCarClient starts it while the local player sits in a car
-- whose Piloted attribute (SkyCarNames.Attr.Piloted, set by SkyCarBuild.setPilot on the server) holds the local
-- player's UserId, which makes the player the car's network owner, so this client's physics moves the car.
-- The drive: on the car's Root (unanchored in SkyCarBuild's Piloted mode) an Attachment (SkyCarFlightNames.Drive) at the
-- assembly's centre of mass, followed as it shifts with the doors and legs, holds
--   - a LinearVelocity (World, Vector mode) whose VectorVelocity is SkyCarFlight's target velocity and whose MaxForce is
--     Root.AssemblyMass times gravity plus Kit.SkyCar.Flight.ForceAccel: a velocity target maps one to one onto the pure
--     step's output, holds the hover against gravity with no force sums, and its bounded force lets a wall or a tower
--     stop the car (the speed drop SkyCarFlight reads as a bump) rather than drive through it;
--   - an AlignOrientation (OneAttachment) whose CFrame is the heading this glue keeps (turned by the step's yaw rate)
--     with the step's pitch and roll in Root's frame, at Flight.AlignResponse: the lean and the gust's rock without
--     any torque sums, and the car rights itself after a hit.
-- Made here on the pilot's client and destroyed when piloting stops; the server holds the car (SkyCarBuild.setMode
-- Anchored) whenever no pilot is set.
-- Each frame (RunService.PreSimulation) it reads:
--   - the input (SkyCarPilotInput), the bench sign (the pilot's Seat's look against Root's look: +1 facing Root's
--     look, item 29 as clarified: the car flies the way the pilot faces);
--   - the height (item 46): SkyCarProbe's ray down from Root, past the car and the pilot's character, set at start,
--     and every person it meets (item 73: SkyCarProbe looks past players and NPCs, for the footing's casts too; every
--     client reads a piloted car's look with the same probe, SkyCarMotion); the flight's flags read it (a miss reads
--     SkyCarProbe.missHeight: Root's height over the street, at most HeightProbe), and the HUD's clearance line (nil on
--     a miss);
--   - the altitude: Root's height over the street (env.street, nil reading the world's zero plane), no ray, so
--     streaming cannot break it: the HUD's HEIGHT (SkyCarPilotHudView.altitude);
--   - the legs' footing (item 68), under each leg pad (SkyCarNames.Part.Legs' Pads, their flat offsets from Root and
--     footprints read at start from their extents in Root's frame, so the legs' fold doesn't move them): the same ray
--     under its centre, flat when its normal's up component reaches Kit.SkyCar.Pilot.FlatNormal, and
--     SkyCarProbe.footprint's highest surface under the pad's footprint (the higher of the two, as the cast misses a
--     part it starts inside), to SkyCarFlight.depth under Root; a car with a pad missing is flown without the footing
--     rule, warned once;
--   - the belly's (item 69): SkyCarProbe.footprint under each of the hull's cells (SkyCarFlight.cells of the belly
--     shell's, SkyCarNames.Part.Body.Shell's, extents in Root's frame, read at start), so they tile its footprint; each
--     cast a slab as deep as a leg pad, laid level on Root's heading; a car with no shell is flown without the belly
--     rule, warned once;
--   - the street's cars (item 15): physics never touches them (CanCollide off, posed on each client), so while lower
--     than Flight.TrafficBelow a box query over the car's bounds, including only the district's Traffic model
--     (Workspace[Kit.WorldRoots.District].Traffic), gives SkyCarFlight a contact normal (away from the nearest hit);
--   - the weather (item 39): ReplicatedStorage.SkySync's rain level (RainLevel), full while its Storm attribute holds;
--     no SkySync reads dry;
--   - the limits, the street and the cruise: SkyCarLimits' attributes on the cars' folder (SkyCarFlightNames.Attr),
--     read at start. With no Cruise attribute the car only hovers, warned once.
-- and writes the drive, SkyCarPilotState's readout and its flew and touchdown edges.
--   SkyCarPilot.new(cfg, player) -> Pilot      cfg: Kit.SkyCar
--   SkyCarPilot.start(pilot, model, seat)       the local player pilots model from seat: input bound, drive made
--   SkyCarPilot.stop(pilot)                     piloting ends: input unbound, drive destroyed, the readout off
--   SkyCarPilot.step(pilot, dt)                 one frame (bound by start; the tests of the glue are Play's)
--   SkyCarPilot.piloting(pilot) -> Model?       the car piloted, or nil
--   SkyCarPilot.bench(pilot) -> number          the pilot's bench sign: +1 facing Root's look, -1 the other way
--                                               (the chase camera's behind, SkyCarCamera.chase)
-- Types: Pilot.
-- ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarPilot. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilot.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local RainLevel = require("../DalbitSky/RainLevel")
local SkyNames = require("../DalbitSky/SkyNames")
local SkyCarFlight = require("./SkyCarFlight")
local SkyCarFlightNames = require("./SkyCarFlightNames")
local SkyCarNames = require("./SkyCarNames")
local SkyCarPilotHudView = require("./SkyCarPilotHudView")
local SkyCarPilotInput = require("./SkyCarPilotInput")
local SkyCarPilotState = require("./SkyCarPilotState")
local SkyCarProbe = require("./SkyCarProbe")
local SkyCarTypes = require("./SkyCarTypes")

type Vec = SkyCarTypes.Vec
type Cfg = typeof(Kit.SkyCar)

export type Pilot = {
	cfg: Cfg,
	player: Player,
	input: SkyCarPilotInput.PilotInput,
	flight: SkyCarFlight.State,
	out: SkyCarFlight.Out,
	stick: SkyCarFlight.Input,
	car: SkyCarFlight.Car,
	env: SkyCarFlight.Env,
	hit: Vec,
	clearance: number?, -- the probe's distance down to the surface below Root, nil on a miss
	altitude: number, -- Root's height over the street
	published: SkyCarPilotState.Fields, -- the frame's readout fields, filled and handed to SkyCarPilotState
	-- each leg pad's and hull cell's flat offset from Root and its cast's box in Root's frame, read at start, beside
	-- car.legs' and car.belly's records
	legAt: { Vector3 },
	legBox: { Vector3 },
	bellyAt: { Vector3 },
	bellyBox: { Vector3 },
	model: Model?,
	root: BasePart?,
	seat: Seat?,
	attach: Attachment?,
	velocity: LinearVelocity?,
	align: AlignOrientation?,
	heading: number,
	ray: RaycastParams,
	overlap: OverlapParams,
	traffic: Instance?,
	warned: { [string]: boolean },
	scope: Scope.Scope,
}

local MODULE = "SkyCarPilot: "
local ATTR, DRIVE, ROBLOX = SkyCarFlightNames.Attr, SkyCarFlightNames.Drive, SkyCarFlightNames.Roblox
-- the centre of mass moves this far (studs) before the drive's Attachment follows it
local COM_STEP = 0.1

local SkyCarPilot = {}

local function warnOnce(pilot: Pilot, what: string)
	if not pilot.warned[what] then
		pilot.warned[what] = true
		warn(MODULE .. what)
	end
end

local function vec(): Vec
	return { x = 0, y = 0, z = 0 }
end

function SkyCarPilot.new(cfg: Cfg, player: Player): Pilot
	local ray = SkyCarProbe.params()
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	return {
		cfg = cfg,
		player = player,
		input = SkyCarPilotInput.new(cfg.Flight.Keys, player),
		flight = SkyCarFlight.new(),
		out = SkyCarFlight.newOut(),
		stick = { move = 0, turn = 0, up = false, down = false, boost = false },
		car = { pos = vec(), vel = vec(), look = vec(), sign = 1, height = 0, hit = nil, legs = {}, belly = {} },
		env = { cruise = 0, weather = 0, limits = nil, street = nil, now = 0 },
		hit = vec(),
		legAt = {},
		legBox = {},
		bellyAt = {},
		bellyBox = {},
		model = nil,
		root = nil,
		seat = nil,
		attach = nil,
		velocity = nil,
		align = nil,
		heading = 0,
		clearance = nil,
		altitude = 0,
		published = { speed = 0, height = 0, limit = false, low = false, stopped = true, altitude = 0, clearance = nil },
		ray = ray,
		overlap = overlap,
		traffic = nil,
		warned = {},
		scope = Scope.new(),
	}
end

function SkyCarPilot.piloting(pilot: Pilot): Model?
	return pilot.model
end

function SkyCarPilot.bench(pilot: Pilot): number
	return pilot.car.sign
end

local function number(inst: Instance, name: string): number?
	local v = inst:GetAttribute(name)
	return if type(v) == "number" then v else nil
end

-- the limits, street and cruise SkyCarLimits set on the cars' folder
local function readEnv(pilot: Pilot, folder: Instance)
	local env = pilot.env
	local cruise = number(folder, ATTR.Cruise)
	if cruise == nil then
		warnOnce(pilot, "no " .. ATTR.Cruise .. " on the cars' folder; the car only hovers")
	end
	env.cruise = cruise or 0
	env.street = number(folder, ATTR.Street)
	if env.street == nil then
		warnOnce(pilot, "no " .. ATTR.Street .. " on the cars' folder; HEIGHT reads over the world's zero plane")
	end
	local ceiling, minX, maxX =
		number(folder, ATTR.Ceiling), number(folder, ATTR.EdgeMinX), number(folder, ATTR.EdgeMaxX)
	local minZ, maxZ = number(folder, ATTR.EdgeMinZ), number(folder, ATTR.EdgeMaxZ)
	if ceiling ~= nil and minX ~= nil and maxX ~= nil and minZ ~= nil and maxZ ~= nil then
		env.limits = { ceiling = ceiling, minX = minX, maxX = maxX, minZ = minZ, maxZ = maxZ }
	else
		env.limits = nil
		warnOnce(pilot, "no flight limits on the cars' folder; the car flies unbounded")
	end
end

-- a part's flat offset from Root and its half extents along Root's axes: its box turned into Root's frame
local function boxIn(root: BasePart, part: BasePart): (Vector3, Vector3)
	local at, half = root.CFrame:ToObjectSpace(part.CFrame), part.Size / 2
	local function extent(axis: Vector3): number
		return math.abs(at.XVector:Dot(axis)) * half.X
			+ math.abs(at.YVector:Dot(axis)) * half.Y
			+ math.abs(at.ZVector:Dot(axis)) * half.Z
	end
	return Vector3.new(at.X, 0, at.Z), Vector3.new(extent(Vector3.xAxis), extent(Vector3.yAxis), extent(Vector3.zAxis))
end

-- the leg pads' flat offsets from Root, their footprints and a footing record for each; none when a pad is missing
-- (no footing rule)
local function readLegs(pilot: Pilot, model: Model, root: BasePart)
	local legAt, legBox, legs = pilot.legAt, pilot.legBox, pilot.car.legs
	table.clear(legAt)
	table.clear(legBox)
	table.clear(legs)
	for _, names in SkyCarNames.Part.Legs do
		local pad = model:FindFirstChild(names.Pad, true)
		if pad == nil or not pad:IsA(SkyCarNames.Class.BasePart) then
			warnOnce(pilot, model:GetFullName() .. " has no " .. names.Pad .. "; it lands without the legs' footing")
			table.clear(legAt)
			table.clear(legBox)
			table.clear(legs)
			return
		end
		local at, half = boxIn(root, pad :: BasePart)
		table.insert(legAt, at)
		table.insert(legBox, half * 2)
		table.insert(legs, { x = 0, z = 0, y = -math.huge, mid = -math.huge, flat = false })
	end
end

-- the hull's cells (SkyCarFlight.cells of the belly shell's extents): their flat offsets from Root, their casts' boxes
-- (a leg pad's depth) and a record for each; none without the shell or the legs
local function readBelly(pilot: Pilot, model: Model, root: BasePart)
	local bellyAt, bellyBox, belly = pilot.bellyAt, pilot.bellyBox, pilot.car.belly
	table.clear(bellyAt)
	table.clear(bellyBox)
	table.clear(belly)
	if #pilot.legBox == 0 then
		return
	end
	local name = SkyCarNames.Part.Body.Shell
	local shell = model:FindFirstChild(name, true)
	if shell == nil or not shell:IsA(SkyCarNames.Class.BasePart) then
		warnOnce(pilot, model:GetFullName() .. " has no " .. name .. "; it lands without the belly's footing")
		return
	end
	local centre, half = boxIn(root, shell :: BasePart)
	local depth = pilot.legBox[1].Y
	for _, cell in SkyCarFlight.cells(half.X, half.Z) do
		table.insert(bellyAt, centre + Vector3.new(cell.x, 0, cell.z))
		table.insert(bellyBox, Vector3.new(2 * cell.halfX, depth, 2 * cell.halfZ))
		table.insert(belly, { x = 0, z = 0, y = -math.huge })
	end
end

local function makeDrive(pilot: Pilot, root: BasePart)
	local f = pilot.cfg.Flight
	local attach = Instance.new("Attachment")
	attach.Name = DRIVE.Attachment
	attach.Position = root.CFrame:PointToObjectSpace(root.AssemblyCenterOfMass)
	attach.Parent = root
	local velocity = Instance.new("LinearVelocity")
	velocity.Name = DRIVE.Velocity
	velocity.Attachment0 = attach
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	velocity.VectorVelocity = Vector3.zero
	velocity.MaxForce = root.AssemblyMass * (workspace.Gravity + f.ForceAccel)
	velocity.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Name = DRIVE.Align
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attach
	align.Responsiveness = f.AlignResponse
	align.MaxTorque = math.huge
	align.CFrame = CFrame.Angles(0, pilot.heading, 0)
	align.Parent = root
	pilot.attach, pilot.velocity, pilot.align = attach, velocity, align
	pilot.scope:add(attach)
	pilot.scope:add(velocity)
	pilot.scope:add(align)
end

-- the heading of a look (radians about +Y; CFrame.Angles(0, h, 0)'s look is (-sin h, 0, -cos h))
local function headingOf(look: Vector3): number
	return math.atan2(-look.X, -look.Z)
end

function SkyCarPilot.start(pilot: Pilot, model: Model, seat: Seat)
	if pilot.model == model then
		return
	end
	SkyCarPilot.stop(pilot)
	local root = model.PrimaryPart
	if root == nil then
		warnOnce(pilot, model:GetFullName() .. " has no PrimaryPart; it can't be flown")
		return
	end
	pilot.model, pilot.root, pilot.seat = model, root, seat
	local folder = model.Parent
	if folder ~= nil then
		readEnv(pilot, folder)
	end
	pilot.flight = SkyCarFlight.new()
	pilot.heading = headingOf(root.CFrame.LookVector)
	pilot.car.sign = if seat.CFrame.LookVector:Dot(root.CFrame.LookVector) >= 0 then 1 else -1
	local character = pilot.player.Character
	pilot.ray.FilterDescendantsInstances = if character ~= nil then { model, character } else { model }
	readLegs(pilot, model, root)
	readBelly(pilot, model, root)
	makeDrive(pilot, root)
	SkyCarPilotInput.bind(pilot.input)
	pilot.scope:add(RunService.PreSimulation:Connect(function(dt: number)
		SkyCarPilot.step(pilot, dt)
	end))
end

function SkyCarPilot.stop(pilot: Pilot)
	if pilot.model == nil then
		return
	end
	SkyCarPilotInput.unbind(pilot.input)
	pilot.scope:clean()
	pilot.model, pilot.root, pilot.seat = nil, nil, nil
	pilot.attach, pilot.velocity, pilot.align = nil, nil, nil
	SkyCarPilotState.release()
end

-- the distance from Root down to the surface below, at most HeightProbe: the ray starts ProbeLift over Root, so a
-- resting car's surface is found
local function heightOf(pilot: Pilot, root: BasePart): number
	local clearance = SkyCarProbe.clearance(pilot.ray, root, pilot.cfg.Flight)
	pilot.clearance = clearance
	if clearance ~= nil then
		return clearance
	end
	return SkyCarProbe.missHeight(root.Position.Y, pilot.env.street, pilot.cfg.Flight)
end

-- a street car touching the car's bounds while low: the contact normal into pilot.hit, or nil
local function trafficHit(pilot: Pilot, model: Model, height: number): Vec?
	if height >= pilot.cfg.Flight.TrafficBelow then
		return nil
	end
	local traffic = pilot.traffic
	if traffic == nil or traffic.Parent == nil then
		local district = workspace:FindFirstChild(Kit.WorldRoots.District)
		traffic = if district ~= nil then district:FindFirstChild(ROBLOX.Traffic) else nil
		pilot.traffic = traffic
		if traffic == nil then
			return nil
		end
		pilot.overlap.FilterDescendantsInstances = { traffic }
	end
	local cf, size = model:GetBoundingBox()
	local parts = workspace:GetPartBoundsInBox(cf, size, pilot.overlap)
	if #parts == 0 then
		return nil
	end
	local away = cf.Position - parts[1].Position
	local flat = Vector3.new(away.X, 0, away.Z)
	if flat.Magnitude < 1e-3 then
		return nil
	end
	flat = flat.Unit
	local h = pilot.hit
	h.x, h.y, h.z = flat.X, 0, flat.Z
	return h
end

local function weather(): number
	local sync = ReplicatedStorage:FindFirstChild(SkyNames.Inst.SkySync)
	if sync == nil then
		return 0
	end
	if sync:GetAttribute(SkyNames.Attr.Storm) == true then
		return 1
	end
	return RainLevel(sync, workspace:GetServerTimeNow())
end

local function sense(pilot: Pilot, model: Model, root: BasePart)
	local car = pilot.car
	local p, v, l = root.Position, root.AssemblyLinearVelocity, root.CFrame.LookVector
	car.pos.x, car.pos.y, car.pos.z = p.X, p.Y, p.Z
	car.vel.x, car.vel.y, car.vel.z = v.X, v.Y, v.Z
	car.look.x, car.look.y, car.look.z = l.X, l.Y, l.Z
	car.height = heightOf(pilot, root)
	pilot.altitude = SkyCarPilotHudView.altitude(p.Y, pilot.env.street)
	car.hit = trafficHit(pilot, model, car.height)
	local flight, flat = pilot.cfg.Flight, pilot.cfg.Pilot.FlatNormal
	-- Root's position turned to its heading alone: the casts' level frame
	local frame = CFrame.new(p) * CFrame.Angles(0, headingOf(l), 0)
	local depth = SkyCarFlight.depth(flight)
	for i, at in pilot.legAt do
		local leg, w = car.legs[i], frame:VectorToWorldSpace(at)
		local mid, up = SkyCarProbe.under(pilot.ray, root, at, flight)
		local top = SkyCarProbe.footprint(pilot.ray, frame, at, pilot.legBox[i], depth, flight)
		leg.x, leg.z, leg.y, leg.mid, leg.flat = w.X, w.Z, math.max(top, mid), mid, up >= flat
	end
	for i, at in pilot.bellyAt do
		local b, w = car.belly[i], frame:VectorToWorldSpace(at)
		b.x, b.z, b.y = w.X, w.Z, SkyCarProbe.footprint(pilot.ray, frame, at, pilot.bellyBox[i], depth, flight)
	end
	pilot.env.weather = weather()
	pilot.env.now = workspace:GetServerTimeNow()
	local attach = pilot.attach
	if attach ~= nil then
		local com = root.CFrame:PointToObjectSpace(root.AssemblyCenterOfMass)
		if (com - attach.Position).Magnitude > COM_STEP then
			attach.Position = com
		end
	end
end

function SkyCarPilot.step(pilot: Pilot, dt: number)
	local model, root, velocity, align = pilot.model, pilot.root, pilot.velocity, pilot.align
	if model == nil or root == nil or velocity == nil or align == nil then
		return
	end
	sense(pilot, model, root)
	SkyCarPilotInput.read(pilot.input, pilot.stick)
	local out = pilot.out
	SkyCarFlight.step(pilot.flight, pilot.stick, pilot.car, pilot.env, pilot.cfg.Flight, dt, out)
	velocity.VectorVelocity = Vector3.new(out.vel.x, out.vel.y, out.vel.z)
	velocity.MaxForce = root.AssemblyMass * (workspace.Gravity + pilot.cfg.Flight.ForceAccel)
	pilot.heading += out.yawRate * dt
	align.CFrame = CFrame.Angles(0, pilot.heading, 0) * CFrame.Angles(out.pitch, 0, out.roll)
	local f = pilot.published
	f.speed, f.height, f.limit, f.low, f.stopped = out.speed, out.height, out.limit, out.low, out.stopped
	f.altitude, f.clearance = pilot.altitude, pilot.clearance
	SkyCarPilotState.publish(f, pilot.stick)
	if out.flew then
		SkyCarPilotState.flew()
	end
	if out.touchdown then
		SkyCarPilotState.touchdown(out.roof)
	end
end

return table.freeze(SkyCarPilot)
