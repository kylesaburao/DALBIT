--!strict
-- A venue rig's lasers (brief 42 answers 143 and 144): one built laser's record and its writes, for StadiumRig, the
-- renderer of a rig with no ClubRig script. A laser is a fixture model whose part BuildNames.Rig.Lens holds the
-- attachment BuildNames.Rig.Origin and the beams from it to the attachments StadiumRigNames.TargetPrefix .. k (k from
-- 1), fanned across its aim, each beam's end clipped by the build so it never drops under the venue's lowest laser
-- height; the laser has no moving parts. Each beam stops at what it hits (brief 46 items 3, 4 and 6), fired through
-- BeamCast, the step every laser in the game shares. Roblox glue over FixturePose's and BeamLimit's maths.
--   StadiumLasers.bind(model, warn) -> Laser?
--     the laser's record: its beams by their Attachment1's number, each with its built widths, its target's built
--     Position and its built end as a plan yaw, a level reach and a rise from the Origin (world studs); the fan from
--     its first and last beams (FixturePose.fan). Its beams take values.colour, and values.emission as their
--     LightEmission when it is set (nil keeps the built one), at their first lit write. nil (not a laser) when the
--     model has no Lens with an Origin and a first target; warned once when it has a target its beams don't reach in
--     order
--   StadiumLasers.write(l, f, values, seq, warn)
--     the room's laser frame f on the laser: beam k from ray k (FixturePose.rayLevel): on while its level is over 0,
--     its Transparency seq(values.laserT, level), its Brightness values.brightness times f.brightness, its widths the
--     built ones times values.width times f.width, its colour values.colour. An accent ray shows values.colour, warned
--     once (the venue has no accent colours on its lasers).
--     A lit beam's line runs from the origin along the ray's x across the built fan (FixturePose.rayYaw) at its built
--     rise over its built reach, as long as built. It casts (BeamCast.length, params) along that line when x
--     changed, or values.refresh seconds (dt adds them up while lit; nil: only on a change) after its last cast, or on
--     its first lit frame; a dark beam doesn't cast. Its end is the hit, else limit's allowed length
--     (StadiumLasers.limitFrom; nil: no limit), else the built length. The target is written (BeamCast.place) only when the yaw changed or the length moved by
--     values.step. The ray's y is not read. Since the rise is fixed and the cast only shortens the line, every point
--     of a beam stays on its built line, so none goes under the lower of the origin and the built end, which the
--     build clips at LaserMinZ.
--   StadiumLasers.limitFrom(limit) -> BeamCast.Limit
--     the streaming limit (BeamLimit) as BeamCast's Limit, made once and stored by the caller
--   StadiumLasers.dark(l)
--     every beam off (the ends kept); each casts again on its next lit frame
--   StadiumLasers.rest(l)
--     every beam off, each end back at its built Position and its memos cleared
-- Allocation per frame: none beyond the raycast. State: each record's own; the module holds none. ModuleScript at
-- ReplicatedStorage.DalbitClub.StadiumLasers. Mirror
-- of studio/club/client/StadiumLasers.luau.
local FixturePose = require("./FixturePose")
local BeamCast = require("./BeamCast")
local BeamLimit = require("./BeamLimit")
local StadiumRigNames = require("./StadiumRigNames")
local RoomNames = require("./Show/RoomNames")
local RoomTypes = require("./Show/RoomTypes")
local BuildNames = require("../DalbitShared/BuildNames")

local R = BuildNames.Rig
local PREFIX = StadiumRigNames.TargetPrefix
local ACCENT = RoomNames.ColourRole.Accent
local NEVER = -1 -- a written level, brightness or width no beam ever has, so the first write always lands
local NO_X = math.huge -- a ray x no ray has (rays run -1..1), so the first aim always lands

-- the values a laser's beams read: their Transparency at full, the Brightness and width scales, the colour (white),
-- the level's steps and their LightEmission (nil: the built one), a still beam's seconds between casts and the least
-- length change written (studs)
export type Values = {
	laserT: number,
	brightness: number,
	width: number,
	colour: Color3,
	steps: number,
	emission: number?,
	refresh: number?,
	step: number?,
}
export type Seq = (t: number, level: number) -> NumberSequence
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
	-- the built length, and what was last aimed: the yaw and the length written, the seconds since the last cast, and
	-- whether a cast is due whatever x does
	full: number,
	aimed: number,
	length: number,
	since: number,
	due: boolean,
	level: number,
	x: number,
	brightness: number,
	width: number,
	coloured: boolean,
}
export type Laser = {
	model: Model,
	lens: BasePart,
	-- the Origin in the world and in the lens's own space
	origin: Vector3,
	near: Vector3,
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
	local reach = math.sqrt(d.X * d.X + d.Z * d.Z)
	return {
		beam = beam,
		target = target,
		built = target.Position,
		w0 = beam.Width0,
		w1 = beam.Width1,
		-- world -Z is plan +y, so the plan yaw is atan2(-dZ, dX)
		yaw = math.atan2(-d.Z, d.X),
		reach = reach,
		rise = d.Y,
		full = d.Magnitude,
		aimed = NO_X,
		length = NEVER,
		since = 0,
		due = true,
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
	return {
		model = model,
		lens = lens,
		origin = from,
		near = origin.Position,
		beams = beams,
		centre = centre,
		half = half,
	}
end

function StadiumLasers.limitFrom(limit: BeamLimit.Limit): BeamCast.Limit
	return function(from: Vector3, dir: Vector3, max: number): number
		local line = dir * max
		return BeamLimit.allowed(limit, from.X, from.Y, from.Z, from.X + line.X, from.Y + line.Y, from.Z + line.Z)
	end
end

-- beam e's end for the ray's x: cast when one is due (the header's), written when it moved
local function aim(
	l: Laser,
	e: LaserBeam,
	x: number,
	dt: number,
	values: Values,
	params: RaycastParams,
	limit: BeamCast.Limit?
)
	e.since += dt
	local refresh = values.refresh
	if x == e.x and not e.due and (refresh == nil or e.since < refresh) then
		return
	end
	e.x, e.since, e.due = x, 0, false
	local yaw = FixturePose.rayYaw(x, l.centre, l.half)
	local dir = Vector3.new(e.reach * math.cos(yaw), e.rise, -e.reach * math.sin(yaw)).Unit
	local length = BeamCast.length(l.origin, dir, e.full, params, limit)
	local moved = math.abs(length - e.length)
	local step = values.step
	if yaw ~= e.aimed or (moved > 0 and (step == nil or moved >= step)) then
		e.aimed, e.length = yaw, length
		BeamCast.place(e.target, l.near, l.lens.CFrame:PointToObjectSpace(l.origin + dir) - l.near, length)
	end
end

-- beam e lit at level q from ray (its scales written only when they change, its colour and emission once)
local function lit(e: LaserBeam, f: RoomTypes.LaserFrame, q: number, values: Values, seq: Seq)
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
	if not e.coloured then
		e.coloured, b.Color = true, ColorSequence.new(values.colour)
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
	seq: Seq,
	warn: Warn,
	dt: number,
	params: RaycastParams,
	limit: BeamCast.Limit?
)
	for k, e in l.beams do
		local ray = f.rays[k]
		local q = FixturePose.rayLevel(ray, values.steps)
		local on = q > 0
		if e.beam.Enabled ~= on then
			e.beam.Enabled = on
		end
		if ray ~= nil and on then
			lit(e, f, q, values, seq)
			aim(l, e, ray.x, dt, values, params, limit)
			if ray.role == ACCENT then
				warn("accent", "the venue's lasers have no accent colour; accent rays show white")
			end
		else
			e.due = true
		end
	end
end

function StadiumLasers.dark(l: Laser)
	for _, e in l.beams do
		if e.beam.Enabled then
			e.beam.Enabled = false
		end
		e.due = true
	end
end

function StadiumLasers.rest(l: Laser)
	for _, e in l.beams do
		e.beam.Enabled = false
		e.target.Position = e.built
		e.x, e.level, e.aimed, e.length, e.since, e.due = NO_X, NEVER, NO_X, NEVER, 0, true
	end
end

return table.freeze(StadiumLasers)
