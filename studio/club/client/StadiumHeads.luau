--!strict
-- A venue rig's moving heads (brief 42 answers 143 and 144): one built head's record and its writes, for StadiumRig,
-- the renderer of a rig with no ClubRig script. A head is a fixture model named by its manifest bindingKey holding
-- model BuildNames.Rig.Pan (its Pivot attribute, BuildNames.Motion.Pivot, the pan axis' frame) and in it model
-- BuildNames.Rig.Tilt (its Pivot the tilt axis' frame), the Tilt's part BuildNames.Rig.Lens holding a SpotLight and
-- two Beams (the core and its wider glow), built dark at the manifest's rest. Roblox glue over FixturePose's maths.
--   StadiumHeads.bind(model, fixture, old, warn) -> Head?
--     the head's record: each part's offset from its Pan or Tilt Pivot (the parts of old, the record it replaces, keep
--     theirs; a part new to the record is at rest, as it streams in), the lens's SpotLight, and its two Beams, the core
--     the narrower (its glow is Kit.Detail.BEAM_GLOW_W of it). Its pose carries on from old (else the manifest's rest)
--     and its next pose is written whatever it moves. nil, warned once per head and reason, with no Pan holding a
--     Tilt, a Pivot that isn't there, or no manifest limits or rest
--   StadiumHeads.step(h, intent, dt, parts, frames)
--     the head's pose slewed toward the intent (FixturePose.step); when it moves (or after a bind) every part's frame
--     at the new pose is appended to parts and frames, for the frame's one BulkMoveTo
--   StadiumHeads.light(h, intent, values, seq)
--     the head's light from the intent (FixturePose.light): the SpotLight on while lit, its Brightness
--     values.brightness times the level, its Angle from the intent's beamWidth (the built angle for an intent without
--     one), and its Color and the beams' the intent's colour (values.venue, the venue's own, for none); the beams on
--     while lit, their Transparency seq(values.coreT or values.glowT, level). Each property is written only when its value
--     changes; a colour is made only then
--   StadiumHeads.dark(h, values, seq)
--     the light off (the head's pose kept)
--   StadiumHeads.rest(h, parts, frames)
--     the pose back to the manifest's rest, every part's frame appended
-- State: each record's own; the module holds none. ModuleScript at ReplicatedStorage.DalbitClub.StadiumHeads. Mirror
-- of studio/club/client/StadiumHeads.luau.
local FixturePose = require("./FixturePose")
local ShowTypes = require("./Show/ShowTypes")
local BuildNames = require("../DalbitShared/BuildNames")

type FixtureIntent = ShowTypes.FixtureIntent
type Fixture = ShowTypes.Fixture
type Limits = ShowTypes.Limits
type RestPose = ShowTypes.RestPose
type Vec3 = ShowTypes.Vec3

local R = BuildNames.Rig
local PIVOT = BuildNames.Motion.Pivot
local NEVER = -1 -- a written level no light ever has, so the first write always lands

-- the values a head's light reads: the SpotLight's full Brightness, the core's and the glow's Transparency at full,
-- the venue's own colour (linear RGB) and the level's steps
export type Values = { brightness: number, coreT: number, glowT: number, venue: Vec3, steps: number }
-- a beam's Transparency at a level step: seq(full transparency, level)
export type Seq = (t: number, level: number) -> NumberSequence
export type Warn = (key: string, message: string) -> ()
export type Head = {
	model: Model,
	limits: Limits,
	restPose: RestPose,
	pose: FixturePose.Pose,
	panRest: CFrame,
	tiltOff: CFrame,
	offsets: { [BasePart]: CFrame },
	panParts: { BasePart },
	tiltParts: { BasePart },
	spot: SpotLight?,
	core: Beam?,
	glow: Beam?,
	lit: FixturePose.Light,
	-- the SpotLight's built Angle, for an intent with no beamWidth
	builtAngle: number?,
	-- what was last written: the level, the colour's channels and the angle
	level: number,
	r: number,
	g: number,
	b: number,
	angle: number?,
	stale: boolean,
}

local StadiumHeads = {}

-- an attribute's value: any, as each holds its own kind (here a CFrame)
local function attr(x: Instance, name: string): any
	return x:GetAttribute(name)
end

-- the lens's SpotLight and its two beams, the core the narrower
local function lensParts(lens: Instance?): (SpotLight?, Beam?, Beam?)
	if lens == nil then
		return nil, nil, nil
	end
	local spot: SpotLight? = nil
	local beams: { Beam } = {}
	for _, c in lens:GetChildren() do
		if c:IsA("SpotLight") and spot == nil then
			spot = c
		elseif c:IsA("Beam") then
			table.insert(beams, c)
		end
	end
	table.sort(beams, function(a: Beam, b: Beam): boolean
		return a.Width0 < b.Width0
	end)
	return spot, beams[1], beams[2]
end

-- each part under pan (the tilt's apart) with its offset from its pivot's rest frame, old's kept
local function collect(h: Head, pan: Instance, tilt: Instance, tiltRest: CFrame, old: Head?)
	for _, p in pan:GetDescendants() do
		if p:IsA("BasePart") then
			local inTilt = p:IsDescendantOf(tilt)
			local kept = if old ~= nil then old.offsets[p] else nil
			h.offsets[p] = if kept ~= nil
				then kept
				else (if inTilt then tiltRest else h.panRest):ToObjectSpace(p.CFrame)
			table.insert(if inTilt then h.tiltParts else h.panParts, p)
		end
	end
end

function StadiumHeads.bind(model: Model, fixture: Fixture, old: Head?, warn: Warn): Head?
	local pan = model:FindFirstChild(R.Pan)
	local tilt = if pan ~= nil then pan:FindFirstChild(R.Tilt) else nil
	if pan == nil or tilt == nil then
		warn(
			model.Name .. ":pan",
			"head " .. model.Name .. " has no " .. R.Pan .. " holding a " .. R.Tilt .. "; it stays still"
		)
		return nil
	end
	local panRest, tiltRest = attr(pan, PIVOT), attr(tilt, PIVOT)
	local limits, restPose = fixture.limits, fixture.rest
	if panRest == nil or tiltRest == nil or limits == nil or restPose == nil then
		warn(
			model.Name .. ":pivot",
			"head " .. model.Name .. " lacks a " .. PIVOT .. " or its manifest limits; it stays still"
		)
		return nil
	end
	local spot, core, glow = lensParts(tilt:FindFirstChild(R.Lens))
	local h: Head = {
		model = model,
		limits = limits,
		restPose = restPose,
		pose = if old ~= nil then old.pose else FixturePose.rest(restPose),
		panRest = panRest,
		tiltOff = (panRest :: CFrame):ToObjectSpace(tiltRest),
		offsets = {},
		panParts = {},
		tiltParts = {},
		spot = spot,
		core = core,
		glow = glow,
		builtAngle = if old ~= nil then old.builtAngle elseif spot ~= nil then spot.Angle else nil,
		lit = { on = false, level = 0, r = 0, g = 0, b = 0, angle = nil },
		level = NEVER,
		r = NEVER,
		g = NEVER,
		b = NEVER,
		angle = nil,
		stale = true,
	}
	collect(h, pan, tilt, tiltRest, old)
	if spot == nil or core == nil or glow == nil then
		warn(
			model.Name .. ":lens",
			"head " .. model.Name .. "'s lens lacks its SpotLight or its two beams; those stay dark"
		)
	end
	return h
end

-- every part's frame at the head's pose, appended
local function place(h: Head, parts: { BasePart }, frames: { CFrame })
	local phi, theta = FixturePose.joints(h.pose, h.restPose)
	local panCF = h.panRest * CFrame.Angles(0, phi, 0)
	local tiltCF = panCF * h.tiltOff * CFrame.Angles(theta, 0, 0)
	for _, p in h.panParts do
		table.insert(parts, p)
		table.insert(frames, panCF * h.offsets[p])
	end
	for _, p in h.tiltParts do
		table.insert(parts, p)
		table.insert(frames, tiltCF * h.offsets[p])
	end
	h.stale = false
end

function StadiumHeads.step(h: Head, intent: FixtureIntent, dt: number, parts: { BasePart }, frames: { CFrame })
	local moved = FixturePose.step(h.pose, intent, h.limits, dt)
	if moved or h.stale then
		place(h, parts, frames)
	end
end

function StadiumHeads.rest(h: Head, parts: { BasePart }, frames: { CFrame })
	h.pose = FixturePose.rest(h.restPose)
	place(h, parts, frames)
end

-- the colour on the light and the beams, made only when a channel moved a step
local function colour(h: Head, lit: FixturePose.Light)
	if lit.r == h.r and lit.g == h.g and lit.b == h.b then
		return
	end
	h.r, h.g, h.b = lit.r, lit.g, lit.b
	local c = Color3.new(lit.r, lit.g, lit.b)
	if h.spot ~= nil then
		h.spot.Color = c
	end
	if h.core ~= nil and h.glow ~= nil then
		local s = ColorSequence.new(c)
		h.core.Color, h.glow.Color = s, s
	end
end

-- the level on the light and the beams, written only when it moved a step
local function level(h: Head, on: boolean, value: number, values: Values, seq: Seq)
	if value == h.level then
		return
	end
	h.level = value
	local spot, core, glow = h.spot, h.core, h.glow
	if spot ~= nil then
		spot.Enabled, spot.Brightness = on, values.brightness * value
	end
	if core ~= nil and glow ~= nil then
		core.Enabled, glow.Enabled = on, on
		if on then
			core.Transparency, glow.Transparency = seq(values.coreT, value), seq(values.glowT, value)
		end
	end
end

function StadiumHeads.light(h: Head, intent: FixtureIntent, values: Values, seq: Seq)
	local lit = FixturePose.light(intent, values.venue, values.steps, h.lit)
	level(h, lit.on, lit.level, values, seq)
	if lit.on then
		colour(h, lit)
	end
	local angle = if lit.angle ~= nil then lit.angle else h.builtAngle
	if angle ~= nil and angle ~= h.angle and h.spot ~= nil then
		h.angle = angle
		h.spot.Angle = angle
	end
end

function StadiumHeads.dark(h: Head, values: Values, seq: Seq)
	level(h, false, 0, values, seq)
end

return table.freeze(StadiumHeads)
