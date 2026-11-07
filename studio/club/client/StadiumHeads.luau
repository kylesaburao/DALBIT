--!strict
-- A venue rig's moving heads (brief 42 answers 143 and 144): one built head's record and its writes, for StadiumRig,
-- the renderer of a rig with no ClubRig script. A head is a fixture model named by its manifest bindingKey holding
-- model BuildNames.Rig.Pan (its Pivot attribute, BuildNames.Motion.Pivot, the pan axis' frame) and in it model
-- BuildNames.Rig.Tilt (its Pivot the tilt axis' frame), the Tilt's part BuildNames.Rig.Lens holding a SpotLight and
-- two Beams (the core and its wider glow), built dark at the manifest's rest. The model's own part
-- StadiumRigNames.Display, a lit plate on the fixed base, shows the same light as the lens. Roblox glue over FixturePose's
-- maths.
--   StadiumHeads.bind(model, fixture, old, warn, angle?) -> Head?
--     the head's record: each part's offset from its Pan or Tilt Pivot (the parts of old, the record it replaces, keep
--     theirs, and it keeps old's drop; a part new to the record is at rest, as it streams in: StadiumRings puts a leaving
--     part back at its built frame), the lens part, its SpotLight, and its two Beams,
--     the core the narrower (its glow is Kit.Detail.BEAM_GLOW_W of it), and its Display. The lens's and the Display's built
--     Color and Transparency are old's for a part old holds (read here for one new to the record), so a bind during the
--     show never takes the show's for built. Its pose carries on from old (else the
--     manifest's rest) and its next pose is written whatever it moves. angle (degrees, the venue's head angle) is the
--     SpotLight's Angle (light gives when an intent has no beamWidth or the head has cones), written at once; without it
--     the SpotLight's built Angle.
--     The record carries no parts outside the model until carry adds them. nil, warned once per head and reason, with
--     no Pan holding a Tilt, a Pivot that isn't there, or no manifest limits or rest; a head with no Display warns once
--     and runs with its lens alone
--   StadiumHeads.carry(h, part, offset)
--     a part outside the head (StadiumCones' carrier) moved with the Tilt from now on: its frame the Tilt Pivot's at
--     the pose times offset, appended with the head's own parts; the next step writes every frame
--   StadiumHeads.uncarry(h, part)
--     that part no longer moved with the head
--   StadiumHeads.lensOffset(h) -> CFrame?
--     the lens part's offset from the Tilt Pivot (nil: no lens), the offset that carries a part at the lens
--   StadiumHeads.tiltFrame(h) -> CFrame
--     the Tilt Pivot's frame at the pose last placed (the built rest pose before the first): where the lens is this
--     frame, before the frame's BulkMoveTo lands
--   StadiumHeads.step(h, intent, dt, parts, frames) -> boolean
--     the head's pose slewed toward the intent (FixturePose.step); when it moves (or after a bind or a carry) every
--     part's frame at the new pose is appended to parts and frames, for the frame's one BulkMoveTo, and it says true. A
--     ride alone (StadiumHeads.ride) appends them too, and says false: the head's beam still lands where it did
--   StadiumHeads.ride(h, drop, floorY)
--     the head's ring has fallen drop from its built height (floorY the floor's world height): every Pan and Tilt part and
--     carried part lowered with it at the next placing, the tilt aimed so its beam crosses the floor where it did at the
--     built height (RingRipple.headTilt, past the slew, so the slew limits never lag it). The head's fixed parts are
--     StadiumRings' to move
--   StadiumHeads.settle(h, parts, frames)
--     every part's frame appended if the ride still waits to be placed: a head with no step this frame (no intents, or a
--     held cue)
--   StadiumHeads.shortWay(h, pan)
--     the pose's pan moved by whole turns to within half a turn of pan (nil: none), which shows the same pose, so the next
--     step turns the short way, as ClubRig's heads do (a special moment's aims: StadiumMoments)
--   StadiumHeads.light(h, intent, tint, values, seq, boost?)
--     the head's light from the intent, boost (the level's FlashBoost on a flash; nil: none) and its resolved colour tint
--     (FixturePose.light, into h.lit), the lens's and the Display's Transparency values.dim * (1 - the level), ECLIPSE's lens
--     rule (ClubRigHeads), that level the boosted one on a flash, and their Color taking the tint while lit: the SpotLight on while
--     lit, except with values.cones, when it stays off whatever the level, its Brightness values.brightness times the level, its Angle from the intent's beamWidth (the record's angle
--     for an intent without one, and always with values.cones, so the light matches the drawn cone), and its Color and the beams' tint (Vec3, linear RGB); the beams on while lit, their Transparency seq(values.coreT or values.glowT, level), except with values.cones, when
--     the drawn cones (StadiumCones) stand in for them and they stay off. Each property is written only when its value
--     changes; a colour is made only then
--   StadiumHeads.dark(h, values, seq)
--     the light off, the lens and the Display at values.dim in their built Color (the head's pose kept)
--   StadiumHeads.rest(h, parts, frames)
--     the pose back to the manifest's rest at the built height, every part's frame appended (the carried parts' too), and
--     StadiumHeads.built
--   StadiumHeads.built(h)
--     the lens's and the Display's Transparency and Color as built; the next write lands whatever it is
-- State: each record's own; the module holds none. ModuleScript at ReplicatedStorage.DalbitClub.StadiumHeads. Mirror
-- of studio/club/client/StadiumHeads.luau.
local Aim = require("./Show/Aim")
local FixturePose = require("./FixturePose")
local RingRipple = require("./RingRipple")
local ShowTypes = require("./Show/ShowTypes")
local StadiumRigNames = require("./StadiumRigNames")
local BuildNames = require("../DalbitShared/BuildNames")

type FixtureIntent = ShowTypes.FixtureIntent
type Fixture = ShowTypes.Fixture
type Limits = ShowTypes.Limits
type RestPose = ShowTypes.RestPose
type Vec3 = ShowTypes.Vec3

local R = BuildNames.Rig
local PIVOT = BuildNames.Motion.Pivot
local NEVER = -1 -- a written level no light ever has, so the first write always lands
local BUILT_DOWN = math.pi / 2 -- radians from level to straight down, where a head is built (FixturePose.joints)

-- the values a head's light reads: the SpotLight's full Brightness, the core's and the glow's Transparency at full,
-- the level's steps and the lens's and Display's Transparency at no level (dim); angle the venue's head angle (degrees, StadiumRig passes it
-- to bind; nil: the built one) and cones whether the drawn cones stand in for the built beams (nil: they don't)
export type Values = {
	brightness: number,
	coreT: number,
	glowT: number,
	steps: number,
	dim: number,
	angle: number?,
	cones: boolean?,
}
-- a beam's Transparency at a level step: seq(full transparency, level)
export type Seq = (t: number, level: number) -> NumberSequence
export type Warn = (key: string, message: string) -> ()
-- a part showing the head's light (its lens, its Display) and its built look
export type Shown = { part: BasePart, color: Color3, transparency: number }
export type Head = {
	model: Model,
	limits: Limits,
	restPose: RestPose,
	pose: FixturePose.Pose,
	panRest: CFrame,
	tiltOff: CFrame,
	-- how far its ring has fallen, the Tilt Pivot's built height over the floor, its built world height, and whether the
	-- ride waits to be placed
	drop: number,
	height: number,
	tiltY: number,
	rode: boolean,
	offsets: { [BasePart]: CFrame },
	panParts: { BasePart },
	tiltParts: { BasePart },
	-- the parts outside the model moved with the Tilt (carry), their offsets in offsets
	extras: { BasePart },
	-- the Tilt Pivot's frame at the pose last placed
	tiltCF: CFrame,
	lens: BasePart?,
	spot: SpotLight?,
	core: Beam?,
	glow: Beam?,
	lit: FixturePose.Light,
	-- the parts showing the light, with their built looks
	shown: { Shown },
	-- whether a shown part holds a tint dark must take off
	tinted: boolean,
	-- the SpotLight's Angle for an intent with no beamWidth or with cones: the venue's head angle, else its built one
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

-- the Pan's and the Tilt's frames at the head's pose and drop
local function frames(
	pose: FixturePose.Pose,
	restPose: RestPose,
	panRest: CFrame,
	tiltOff: CFrame,
	drop: number,
	height: number
): (CFrame, CFrame)
	local phi, theta = FixturePose.joints(pose, restPose)
	local base = panRest
	if drop ~= 0 then
		base = CFrame.new(0, -drop, 0) * panRest
		-- the joint's turn is from the built head, straight down whatever the rest's rounding, so the true tilt is read from it
		theta = RingRipple.headTilt(theta - BUILT_DOWN, drop, height) + BUILT_DOWN
	end
	local panCF = base * CFrame.Angles(0, phi, 0)
	return panCF, panCF * tiltOff * CFrame.Angles(theta, 0, 0)
end

-- part's built look: old's where old holds the part, else read now
local function shownOf(part: BasePart, old: Head?): Shown
	if old ~= nil then
		for _, s in old.shown do
			if s.part == part then
				return s
			end
		end
	end
	return { part = part, color = part.Color, transparency = part.Transparency }
end

-- the head's Display, or nil, warned
local function displayOf(model: Model, warn: Warn): BasePart?
	local display = model:FindFirstChild(StadiumRigNames.Display)
	if display ~= nil and display:IsA("BasePart") then
		return display
	end
	warn(
		model.Name .. ":display",
		"head " .. model.Name .. " has no " .. StadiumRigNames.Display .. "; its lens runs alone"
	)
	return nil
end

-- the angle a bound head's SpotLight shows for an intent with no beamWidth, written at once when the venue gives one
local function restAngle(spot: SpotLight?, old: Head?, angle: number?): number?
	if angle ~= nil then
		if spot ~= nil then
			spot.Angle = angle
		end
		return angle
	end
	if old ~= nil then
		return old.builtAngle
	end
	return if spot ~= nil then spot.Angle else nil
end

function StadiumHeads.bind(model: Model, fixture: Fixture, old: Head?, warn: Warn, angle: number?): Head?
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
	local lensInst = tilt:FindFirstChild(R.Lens)
	local lens = if lensInst ~= nil and lensInst:IsA("BasePart") then lensInst else nil
	local spot, core, glow = lensParts(lens)
	local pose = if old ~= nil then old.pose else FixturePose.rest(restPose)
	local tiltOff = (panRest :: CFrame):ToObjectSpace(tiltRest)
	local drop, height = 0, 0
	if old ~= nil then
		drop, height = old.drop, old.height
	end
	local _, tiltCF = frames(pose, restPose, panRest, tiltOff, drop, height)
	local builtAngle = restAngle(spot, old, angle)
	local shown: { Shown } = {}
	if lens ~= nil then
		table.insert(shown, shownOf(lens, old))
	end
	local display = displayOf(model, warn)
	if display ~= nil then
		table.insert(shown, shownOf(display, old))
	end
	local h: Head = {
		model = model,
		limits = limits,
		restPose = restPose,
		pose = pose,
		panRest = panRest,
		tiltOff = tiltOff,
		drop = drop,
		height = height,
		tiltY = (tiltRest :: CFrame).Position.Y,
		rode = false,
		offsets = {},
		panParts = {},
		tiltParts = {},
		extras = {},
		tiltCF = tiltCF,
		lens = lens,
		spot = spot,
		core = core,
		glow = glow,
		builtAngle = builtAngle,
		lit = { on = false, level = 0, r = 0, g = 0, b = 0, angle = nil },
		shown = shown,
		tinted = old ~= nil and old.tinted,
		level = NEVER,
		r = NEVER,
		g = NEVER,
		b = NEVER,
		angle = if angle ~= nil and spot ~= nil then angle else nil,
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

-- every part's frame at the head's pose (the carried parts' too), appended
local function place(h: Head, parts: { BasePart }, out: { CFrame })
	local panCF, tiltCF = frames(h.pose, h.restPose, h.panRest, h.tiltOff, h.drop, h.height)
	h.tiltCF = tiltCF
	for _, p in h.panParts do
		table.insert(parts, p)
		table.insert(out, panCF * h.offsets[p])
	end
	for _, p in h.tiltParts do
		table.insert(parts, p)
		table.insert(out, tiltCF * h.offsets[p])
	end
	for _, p in h.extras do
		table.insert(parts, p)
		table.insert(out, tiltCF * h.offsets[p])
	end
	h.stale, h.rode = false, false
end

function StadiumHeads.carry(h: Head, part: BasePart, offset: CFrame)
	if table.find(h.extras, part) == nil then
		table.insert(h.extras, part)
	end
	h.offsets[part] = offset
	h.stale = true
end

function StadiumHeads.uncarry(h: Head, part: BasePart)
	local at = table.find(h.extras, part)
	if at ~= nil then
		table.remove(h.extras, at)
		h.offsets[part] = nil
	end
end

function StadiumHeads.lensOffset(h: Head): CFrame?
	local lens = h.lens
	return if lens ~= nil then h.offsets[lens] else nil
end

function StadiumHeads.tiltFrame(h: Head): CFrame
	return h.tiltCF
end

function StadiumHeads.step(h: Head, intent: FixtureIntent, dt: number, parts: { BasePart }, out: { CFrame }): boolean
	local moved = FixturePose.step(h.pose, intent, h.limits, dt) or h.stale
	if moved or h.rode then
		place(h, parts, out)
	end
	return moved
end

function StadiumHeads.ride(h: Head, drop: number, floorY: number)
	if drop ~= h.drop then
		h.drop, h.height, h.rode = drop, h.tiltY - floorY, true
	end
end

function StadiumHeads.settle(h: Head, parts: { BasePart }, out: { CFrame })
	if h.rode then
		place(h, parts, out)
	end
end

function StadiumHeads.shortWay(h: Head, pan: number?)
	if pan ~= nil then
		h.pose.pan = pan + Aim.wrapAngle(h.pose.pan - pan)
	end
end

function StadiumHeads.built(h: Head)
	for _, s in h.shown do
		s.part.Transparency, s.part.Color = s.transparency, s.color
	end
	h.tinted = false
	h.level, h.r, h.g, h.b = NEVER, NEVER, NEVER, NEVER
end

function StadiumHeads.rest(h: Head, parts: { BasePart }, out: { CFrame })
	h.pose = FixturePose.rest(h.restPose)
	h.drop = 0
	place(h, parts, out)
	StadiumHeads.built(h)
end

-- the colour on the light, the beams, the lens and the Display, made only when a channel moved a step
local function colour(h: Head, lit: FixturePose.Light)
	if lit.r == h.r and lit.g == h.g and lit.b == h.b then
		return
	end
	h.r, h.g, h.b = lit.r, lit.g, lit.b
	local c = Color3.new(lit.r, lit.g, lit.b)
	if h.spot ~= nil then
		h.spot.Color = c
	end
	for _, s in h.shown do
		s.part.Color = c
	end
	h.tinted = true
	if h.core ~= nil and h.glow ~= nil then
		local s = ColorSequence.new(c)
		h.core.Color, h.glow.Color = s, s
	end
end

-- the level on the light, the beams, the lens and the Display, written only when it moved a step
local function level(h: Head, on: boolean, value: number, values: Values, seq: Seq)
	if value == h.level then
		return
	end
	h.level = value
	local t = values.dim * math.max(1 - value, 0) -- a boosted level over 1 holds full, never a negative Transparency
	for _, s in h.shown do
		s.part.Transparency = t
	end
	local spot, core, glow = h.spot, h.core, h.glow
	if spot ~= nil then
		spot.Enabled, spot.Brightness = on and values.cones ~= true, values.brightness * value
	end
	if core ~= nil and glow ~= nil then
		local shown = on and values.cones ~= true
		core.Enabled, glow.Enabled = shown, shown
		if shown then
			core.Transparency, glow.Transparency = seq(values.coreT, value), seq(values.glowT, value)
		end
	end
end

function StadiumHeads.light(h: Head, intent: FixtureIntent, tint: Vec3, values: Values, seq: Seq, boost: number?)
	local lit = FixturePose.light(intent, tint, values.steps, h.lit, boost)
	level(h, lit.on, lit.level, values, seq)
	if lit.on then
		colour(h, lit)
	end
	local angle = if lit.angle ~= nil and values.cones ~= true then lit.angle else h.builtAngle
	if angle ~= nil and angle ~= h.angle and h.spot ~= nil then
		h.angle = angle
		h.spot.Angle = angle
	end
end

function StadiumHeads.dark(h: Head, values: Values, seq: Seq)
	level(h, false, 0, values, seq)
	if h.tinted then
		for _, s in h.shown do
			s.part.Color = s.color
		end
		h.tinted = false
		h.r, h.g, h.b = NEVER, NEVER, NEVER
	end
end

return table.freeze(StadiumHeads)
