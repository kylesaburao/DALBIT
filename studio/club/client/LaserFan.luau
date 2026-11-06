--!strict
-- The stadium's aim on the one laser system (brief 46 item 11): for StadiumRig, each built laser bound over
-- LaserSystem.unit, and each room laser frame turned into LaserSystem's Shots. A laser is a fixture model whose part
-- BuildNames.Rig.Lens holds the attachment BuildNames.Rig.Origin and the beams from it to the attachments
-- StadiumRigNames.TargetPrefix .. k (k from 1), fanned across its aim; the laser has no moving parts. No lens writes.
--   LaserFan.new(deps) -> Fan
--     deps.values the laser values (Values), deps.seq a beam's Transparency by full transparency and level step,
--     deps.paramsFor a laser's raycast params by its model's name (StadiumLaserStops.paramsFor), deps.limit the streaming
--     limit (BeamLimit; nil: none), wrapped here once as the Drive's Limit; deps.warn says each reason once
--   LaserFan.bind(fan, model) -> Laser?
--     the laser's record: its beams by their Attachment1's number, each one's built end as a plan yaw, a level reach and
--     a rise from the Origin (world studs), and the fan from its first and last beams (FixturePose.fan). nil (not a
--     laser) when the model has no Lens with an Origin and a first target; warned once when it has a target its beams
--     don't reach in order
--   LaserFan.write(fan, l, f, colours, dt)
--     the room's laser frame f on the laser through LaserSystem.drive. Beam k from ray k: its level FixturePose.rayLevel,
--     on while over 0. A lit beam's Transparency is seq(values.laserT, level), its Brightness values.brightness times
--     f.brightness, its width values.width times f.width, its colour VenueColours.ray of colours (a ColorSequence made
--     once per colour), with values.emission as its LightEmission where set. Its line runs from the origin along the
--     ray's x across the built fan (FixturePose.rayYaw) at its built rise over its built reach, as long as built; the
--     ray's y is not read. It casts when x changed, or values.refresh seconds (dt adds them up while lit; nil: only on a
--     change) after its last cast, or on its first lit frame; a dark beam doesn't cast. Its end moves when the yaw
--     changed or the length moved by values.step. The rise is fixed and a cast only shortens the line, so no point of a
--     beam goes under the lower of its origin and its built end, which the build clips at LaserMinZ
--   LaserFan.dark(fan, l)
--     every beam off, the ends kept; each casts again on its next lit frame
--   LaserFan.rest(fan, l)
--     every beam off, each end at its built place and its memos cleared, its colour's too
-- Allocation per frame: none beyond the raycast. State: each record's own; the module holds none. ModuleScript at
-- ReplicatedStorage.DalbitClub.LaserFan. Mirror of studio/club/client/LaserFan.luau.
-- Test: studio/club/tests/show/laser_fan.luau.
local BeamLimit = require("./BeamLimit")
local FixturePose = require("./FixturePose")
local LaserSystem = require("./LaserSystem")
local StadiumRigNames = require("./StadiumRigNames")
local VenueColours = require("./VenueColours")
local RoomTypes = require("./Show/RoomTypes")
local ShowTypes = require("./Show/ShowTypes")
local BuildNames = require("../DalbitShared/BuildNames")

local R = BuildNames.Rig
local PREFIX = StadiumRigNames.TargetPrefix
local NO_X = math.huge -- a ray x no ray has (rays run -1..1), so the first aim always lands

-- the values a laser's beams read: their Transparency at full, the Brightness and width scales, the level's steps,
-- their LightEmission (nil: the built one), a still beam's seconds between casts and the least length change written
export type Values = {
	laserT: number,
	brightness: number,
	width: number,
	steps: number,
	emission: number?,
	refresh: number?,
	step: number?,
}
export type Seq = (t: number, level: number) -> NumberSequence
export type Warn = (key: string, message: string) -> ()
export type Deps = {
	values: Values,
	seq: Seq,
	paramsFor: (name: string) -> RaycastParams,
	limit: BeamLimit.Limit?,
	warn: Warn,
}
-- what the aim keeps per beam: the built reach, rise and length, the last x and its lens-local direction, and whether a
-- cast is due whatever x does
type FanBeam = {
	reach: number,
	rise: number,
	full: number,
	x: number,
	dir: Vector3?,
	due: boolean,
}
export type Laser = {
	name: string,
	unit: LaserSystem.Unit,
	beams: { FanBeam },
	centre: number,
	half: number,
}
export type Fan = {
	warn: Warn,
	aim: LaserSystem.Aim,
	drive: LaserSystem.Drive,
	-- the one unit drive runs over, and what the aim reads during LaserFan.write
	one: { LaserSystem.Unit },
	laser: Laser?,
	frame: RoomTypes.LaserFrame?,
	colours: VenueColours.Colours?,
	dt: number,
	-- each colour's key and its ColorSequence, made once
	keys: { [ShowTypes.Vec3]: string },
	sequences: { [string]: ColorSequence },
}

local LaserFan = {}

-- the colour's key, its ColorSequence made with it
local function keyOf(fan: Fan, colour: ShowTypes.Vec3): string
	local found: string? = fan.keys[colour]
	if found ~= nil then
		return found
	end
	local key = string.format("%f %f %f", colour.x, colour.y, colour.z)
	fan.keys[colour] = key
	fan.sequences[key] = ColorSequence.new(Color3.new(colour.x, colour.y, colour.z))
	return key
end

-- beam k's lens-local direction at the ray's x, kept until x changes
local function dirAt(l: Laser, e: FanBeam, x: number): Vector3
	local dir = e.dir
	if dir ~= nil and x == e.x then
		return dir
	end
	local yaw = FixturePose.rayYaw(x, l.centre, l.half)
	local world = Vector3.new(e.reach * math.cos(yaw), e.rise, -e.reach * math.sin(yaw)).Unit
	local made = l.unit.lens.CFrame:VectorToObjectSpace(world)
	e.dir = made
	return made
end

-- the Shot for beam k of the laser being written (LaserFan.write's)
local function shoot(fan: Fan, values: Values, seq: Seq, out: LaserSystem.Shot, u: LaserSystem.Unit, k: number)
	local l, f, colours = fan.laser, fan.frame, fan.colours
	if l == nil or f == nil or colours == nil then
		return
	end
	local e = l.beams[k]
	local ray = f.rays[k]
	local q = FixturePose.rayLevel(ray, values.steps)
	if ray == nil or q <= 0 then
		e.due = true
		return
	end
	local b = u.beams[k]
	b.since += fan.dt
	local refresh = values.refresh
	local fire = e.due or ray.x ~= e.x or (refresh ~= nil and b.since >= refresh)
	out.dir = dirAt(l, e, ray.x)
	e.x = ray.x
	if fire then
		b.since, e.due = 0, false
	end
	out.level, out.max, out.fire = q, e.full, fire
	out.t = seq(values.laserT, q)
	out.brightness = values.brightness * f.brightness
	out.width = values.width * f.width
	out.key = keyOf(fan, VenueColours.ray(colours, ray.role))
end

function LaserFan.new(deps: Deps): Fan
	local values, seq, paramsFor, limit = deps.values, deps.seq, deps.paramsFor, deps.limit
	local fan: Fan
	local sequences: { [string]: ColorSequence } = {}
	local step = values.step
	fan = {
		warn = deps.warn,
		aim = function(out: LaserSystem.Shot, _: number, u: LaserSystem.Unit, k: number, _: number)
			shoot(fan, values, seq, out, u, k)
		end,
		drive = {
			shot = LaserSystem.shot(),
			minY = -math.huge,
			-- never read: paramsOf answers for every laser
			params = RaycastParams.new(),
			paramsOf = function(_: LaserSystem.Unit): RaycastParams
				local l = fan.laser
				return paramsFor(if l ~= nil then l.name else "")
			end,
			limit = if limit ~= nil
				then function(from: Vector3, dir: Vector3, max: number): number
					local line = dir * max
					return BeamLimit.allowed(
						limit,
						from.X,
						from.Y,
						from.Z,
						from.X + line.X,
						from.Y + line.Y,
						from.Z + line.Z
					)
				end
				else nil,
			step = if step ~= nil then step else 0,
			rewrite = false,
			colour = function(key: string): ColorSequence
				return sequences[key]
			end,
			emission = values.emission,
		},
		one = {},
		laser = nil,
		frame = nil,
		colours = nil,
		dt = 0,
		keys = {},
		sequences = sequences,
	}
	return fan
end

-- the beam's number from its target's name (TargetPrefix .. k), or nil
local function numberOf(beam: Beam): number?
	local a = beam.Attachment1
	if a == nil or string.sub(a.Name, 1, #PREFIX) ~= PREFIX then
		return nil
	end
	return tonumber(string.sub(a.Name, #PREFIX + 1))
end

-- the lens's beams in order, or nil: none, or a gap (warned)
local function boundOf(fan: Fan, model: Model, lens: Instance): { LaserSystem.Bound }?
	local byNumber: { [number]: LaserSystem.Bound } = {}
	local count = 0
	for _, c in lens:GetChildren() do
		local k = if c:IsA("Beam") then numberOf(c) else nil
		local target = if c:IsA("Beam") then c.Attachment1 else nil
		if c:IsA("Beam") and k ~= nil and target ~= nil then
			byNumber[k] = { beam = c, target = target }
			count = math.max(count, k)
		end
	end
	if count == 0 then
		return nil
	end
	local bound: { LaserSystem.Bound } = {}
	for k = 1, count do
		local b: LaserSystem.Bound? = byNumber[k]
		if b == nil then
			fan.warn(
				model.Name .. ":beams",
				"laser " .. model.Name .. " has no beam to " .. PREFIX .. k .. "; it stays dark"
			)
			return nil
		end
		bound[k] = b
	end
	return bound
end

function LaserFan.bind(fan: Fan, model: Model): Laser?
	local lens = model:FindFirstChild(R.Lens)
	local origin = if lens ~= nil then lens:FindFirstChild(R.Origin) else nil
	if lens == nil or not lens:IsA("BasePart") or origin == nil or not origin:IsA("Attachment") then
		return nil
	end
	local bound = boundOf(fan, model, lens)
	if bound == nil then
		return nil
	end
	local cf = lens.CFrame
	local from = cf * origin.Position
	local beams: { FanBeam } = {}
	local first, last = 0, 0
	for k, b in bound do
		local d = cf * b.target.Position - from
		-- world -Z is plan +y, so the plan yaw is atan2(-dZ, dX)
		local yaw = math.atan2(-d.Z, d.X)
		first = if k == 1 then yaw else first
		last = yaw
		beams[k] = {
			reach = math.sqrt(d.X * d.X + d.Z * d.Z),
			rise = d.Y,
			full = d.Magnitude,
			x = NO_X,
			dir = nil,
			due = true,
		}
	end
	local centre, half = FixturePose.fan(first, last)
	return {
		name = model.Name,
		unit = LaserSystem.unit(lens, origin.Position, bound),
		beams = beams,
		centre = centre,
		half = half,
	}
end

function LaserFan.write(fan: Fan, l: Laser, f: RoomTypes.LaserFrame, colours: VenueColours.Colours, dt: number)
	fan.laser, fan.frame, fan.colours, fan.dt = l, f, colours, dt
	fan.one[1] = l.unit
	LaserSystem.drive(fan.one, fan.aim, fan.drive)
end

function LaserFan.dark(fan: Fan, l: Laser)
	fan.one[1] = l.unit
	LaserSystem.dark(fan.one)
	for _, e in l.beams do
		e.due = true
	end
end

function LaserFan.rest(fan: Fan, l: Laser)
	fan.one[1] = l.unit
	LaserSystem.rest(fan.one)
	for k, e in l.beams do
		e.x, e.dir, e.due = NO_X, nil, true
		l.unit.beams[k].colour = nil
	end
end

return table.freeze(LaserFan)
