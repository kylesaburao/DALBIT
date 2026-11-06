--!strict
-- A venue rig's lasers (brief 42 answers 143 and 144): one built laser's record and its writes, for StadiumRig, the
-- renderer of a rig with no ClubRig script. A laser is a fixture model whose part BuildNames.Rig.Lens holds the
-- attachment BuildNames.Rig.Origin and the beams from it to the attachments StadiumRigNames.TargetPrefix .. k (k from
-- 1), fanned across its aim, each beam's end clipped by the build so it never drops under the venue's lowest laser
-- height; the laser has no moving parts. Roblox glue over FixturePose's maths.
--   StadiumLasers.bind(model, warn) -> Laser?
--     the laser's record: its beams by their Attachment1's number, each with its built widths, its target's built
--     Position and its built end as a plan yaw, a level reach and a rise from the Origin (world studs); the fan from
--     its first and last beams (FixturePose.fan). Its beams take values.emission as their LightEmission when it is set
--     (nil keeps the built one), at their first lit write. nil (not a laser) when the
--     model has no Lens with an Origin and a first target; warned once when it has a target its beams don't reach in
--     order
--   StadiumLasers.write(l, f, values, colours, seq, colourSeq)
--     the room's laser frame f on the laser: beam k from ray k (FixturePose.rayLevel): on while its level is over 0,
--     its Transparency seq(values.laserT, level), its Brightness values.brightness times f.brightness, its widths the
--     built ones times values.width times f.width, its Color colourSeq of the ray's colour this frame
--     (VenueColours.ray of colours, written only when it changes); and its end moved across the built fan to the ray's
--     x (FixturePose.rayYaw), keeping its built reach and rise, so it never ends lower than built. The ray's y is not
--     read: the beams keep their built rise
--   StadiumLasers.dark(l)
--     every beam off (the ends kept)
--   StadiumLasers.rest(l)
--     every beam off, each end back at its built Position and its colour memo cleared
-- State: each record's own; the module holds none. ModuleScript at ReplicatedStorage.DalbitClub.StadiumLasers. Mirror
-- of studio/club/client/StadiumLasers.luau.
local FixturePose = require("./FixturePose")
local StadiumRigNames = require("./StadiumRigNames")
local RoomTypes = require("./Show/RoomTypes")
local ShowTypes = require("./Show/ShowTypes")
local VenueColours = require("./VenueColours")
local BuildNames = require("../DalbitShared/BuildNames")

local R = BuildNames.Rig
local PREFIX = StadiumRigNames.TargetPrefix
local NEVER = -1 -- a written level, brightness or width no beam ever has, so the first write always lands
local NO_X = math.huge -- a ray x no ray has (rays run -1..1), so the first aim always lands

-- the values a laser's beams read: their Transparency at full, the Brightness and width scales, the level's steps and
-- their LightEmission (nil: the built one)
export type Values = {
	laserT: number,
	brightness: number,
	width: number,
	steps: number,
	emission: number?,
}
export type Seq = (t: number, level: number) -> NumberSequence
-- a colour's ColorSequence, made once per colour table
export type ColourSeq = (colour: ShowTypes.Vec3) -> ColorSequence
export type Warn = (key: string, message: string) -> ()
export type LaserBeam = {
	beam: Beam,
	target: Attachment,
	built: Vector3,
	w0: number,
	w1: number,
	yaw: number,
	reach: number,
	rise: number,
	level: number,
	x: number,
	brightness: number,
	width: number,
	-- its first lit write has landed, its LightEmission with it
	coloured: boolean,
	-- the colour last written (nil: none since bind or rest)
	colour: ShowTypes.Vec3?,
}
export type Laser = {
	model: Model,
	lens: BasePart,
	origin: Vector3,
	beams: { LaserBeam },
	centre: number,
	half: number,
}

local StadiumLasers = {}

-- the beam's number from its target's name (TargetPrefix .. k), or nil
local function numberOf(beam: Beam): number?
	local a = beam.Attachment1
	if a == nil or string.sub(a.Name, 1, #PREFIX) ~= PREFIX then
		return nil
	end
	return tonumber(string.sub(a.Name, #PREFIX + 1))
end

-- a beam's record: its built end as a plan yaw, a level reach and a rise from the origin (world)
local function beamOf(beam: Beam, target: Attachment, lensCF: CFrame, origin: Vector3): LaserBeam
	local d = lensCF * target.Position - origin
	return {
		beam = beam,
		target = target,
		built = target.Position,
		w0 = beam.Width0,
		w1 = beam.Width1,
		-- world -Z is plan +y, so the plan yaw is atan2(-dZ, dX)
		yaw = math.atan2(-d.Z, d.X),
		reach = math.sqrt(d.X * d.X + d.Z * d.Z),
		rise = d.Y,
		level = NEVER,
		x = NO_X,
		brightness = NEVER,
		width = NEVER,
		coloured = false,
	}
end

function StadiumLasers.bind(model: Model, warn: Warn): Laser?
	local lens = model:FindFirstChild(R.Lens)
	local origin = if lens ~= nil then lens:FindFirstChild(R.Origin) else nil
	if lens == nil or not lens:IsA("BasePart") or origin == nil or not origin:IsA("Attachment") then
		return nil
	end
	local lensCF = lens.CFrame
	local from = lensCF * origin.Position
	local byNumber: { [number]: LaserBeam } = {}
	local count = 0
	for _, c in lens:GetChildren() do
		local k = if c:IsA("Beam") then numberOf(c) else nil
		local target = if c:IsA("Beam") then c.Attachment1 else nil
		if c:IsA("Beam") and k ~= nil and target ~= nil then
			byNumber[k] = beamOf(c, target, lensCF, from)
			count = math.max(count, k)
		end
	end
	if count == 0 then
		return nil
	end
	local beams: { LaserBeam } = {}
	for k = 1, count do
		local b = byNumber[k]
		if b == nil then
			warn(
				model.Name .. ":beams",
				"laser " .. model.Name .. " has no beam to " .. PREFIX .. k .. "; it stays dark"
			)
			return nil
		end
		beams[k] = b
	end
	local centre, half = FixturePose.fan(beams[1].yaw, beams[count].yaw)
	return { model = model, lens = lens, origin = from, beams = beams, centre = centre, half = half }
end

-- beam e's end at the ray's x across the fan, at its built reach and rise
local function aim(l: Laser, e: LaserBeam, x: number)
	if x == e.x then
		return
	end
	e.x = x
	local yaw = FixturePose.rayYaw(x, l.centre, l.half)
	local point = l.origin + Vector3.new(e.reach * math.cos(yaw), e.rise, -e.reach * math.sin(yaw))
	e.target.Position = l.lens.CFrame:PointToObjectSpace(point)
end

-- beam e lit at level q in colour (its scales and colour written only when they change, its emission once)
local function lit(
	e: LaserBeam,
	f: RoomTypes.LaserFrame,
	q: number,
	colour: ShowTypes.Vec3,
	values: Values,
	seq: Seq,
	colourSeq: ColourSeq
)
	local b = e.beam
	if q ~= e.level then
		e.level = q
		b.Transparency = seq(values.laserT, q)
	end
	local brightness, width = values.brightness * f.brightness, values.width * f.width
	if brightness ~= e.brightness then
		e.brightness, b.Brightness = brightness, brightness
	end
	if width ~= e.width then
		e.width = width
		b.Width0, b.Width1 = e.w0 * width, e.w1 * width
	end
	if colour ~= e.colour then
		e.colour, b.Color = colour, colourSeq(colour)
	end
	if not e.coloured then
		e.coloured = true
		local emission = values.emission
		if emission ~= nil then
			b.LightEmission = emission
		end
	end
end

function StadiumLasers.write(
	l: Laser,
	f: RoomTypes.LaserFrame,
	values: Values,
	colours: VenueColours.Colours,
	seq: Seq,
	colourSeq: ColourSeq
)
	for k, e in l.beams do
		local ray = f.rays[k]
		local q = FixturePose.rayLevel(ray, values.steps)
		local on = q > 0
		if e.beam.Enabled ~= on then
			e.beam.Enabled = on
		end
		if ray ~= nil and on then
			lit(e, f, q, VenueColours.ray(colours, ray.role), values, seq, colourSeq)
			aim(l, e, ray.x)
		end
	end
end

function StadiumLasers.dark(l: Laser)
	for _, e in l.beams do
		if e.beam.Enabled then
			e.beam.Enabled = false
		end
	end
end

function StadiumLasers.rest(l: Laser)
	for _, e in l.beams do
		e.beam.Enabled = false
		e.target.Position = e.built
		e.x, e.level, e.colour = NO_X, NEVER, nil
	end
end

return table.freeze(StadiumLasers)
