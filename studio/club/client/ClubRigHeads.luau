--!strict
-- ECLIPSE's light rig: the moving heads, their lights and lenses, and their burst beams.
--   ClubRigHeads.step(s)   -- each head's aim, ease and slew, its light and lens, then one BulkMoveTo of every head
--   ClubRigHeads.beams(s)  -- each head's Core and Glow beams
--   ClubRigHeads.land(s, radius, sink)  -- each lit head's landing spot (a pool of radius studs) given to sink (the
--                                          landing light's feed)
--   ClubRigHeads.landed(s, owns)  -- each head's own SpotLight off where owns(its index) (a real landing light lights its floor)
--   ClubRigHeads.Follow           -- Head.slotFollow's values: On (following the slot's planned pose), Warned (and warned)
-- The heads scan the dance pit (its box PitBox and PitSize, in the box's own axes, so the scan turns with the Building)
-- across the motion's spread and keep scanning through a drop and under "Strobe": they flash where they are. The VIP
-- heads (each with the part of the VIP ledge it can light as its VipBox and VipSize attributes) sweep that part the same
-- way for half of each VipPeriod, always in reach; a pit target beyond a head's Range
-- (HeadRange) comes in along the floor toward the point under it, so every pool lands. Each head eases toward its
-- target (HeadEase) under a speed cap per frame (its speed with the motion), taking whichever of the two equivalent pan
-- and tilt pairs (pan a half turn round, tilt mirrored) is nearer, so a target passing under a head never whips the yoke
-- round; under "Hold" they stop where they are. Parts are anchored: the heads move by CFrame from their rest pose.
-- The wash (item 17): at rest the heads open wide (WashAngle) and dim (WashLevel of HeadBrightness, breathing with the
-- swell), their light dying out at WashRange, the lenses at WashLens but for two hot cores across the halo at full,
-- going round it every CoreTurn seconds; with the burst's opening they close to their ClubHead cone (BurstAngle,
-- HeadRange, HeadBrightness on the level). Drop flashes are white; each head flashes on its own (s.headOn, s.headLit).
-- The rave's cones (ClubRigHook's s.cones): the heads' levels (but their flashes), their lenses and beams come from the
-- bus, each head white where the bus says so, or in the lasers' colour of its role where a coordination pattern's Heads
-- layer gives one (the bus's headRole, CoordVenueLamps.colourOf over s.lamps; brief 85); the heads aim where RaveRig aims them at its speed, their cones open as it
-- says; through a special moment and its ease (ClubRave.moment) the aim is the bus's blend of the way from this script's
-- own scan target to the bus's, and each head moves by ClubRave.slew (at the bus's speed share of its caps, its speed
-- changing at most the bus's accel), its speed kept every frame so a moment starts from the head's own motion; with
-- reduce motion they move at most the CalmSpeed of their speeds. While the bus's slotHeads says the pattern slot holds
-- the heads (brief 85 items 24 and 27), a head the bus aims takes the planned pose straight through every frame, with no
-- ease, blend, reach pull-in or speed cap (the planner timed the move under the caps; reduce motion's CalmSpeed still
-- holds), lit at the bus's level and role with no drop or beat flash (ClubRigLook); a head it doesn't aim keeps the scan.
-- The caps stay as a guard: a planned step over a head's caps (the bus's speed share, else the motion's, of its pan
-- and tilt speeds) warns once per head per hold, the hold's first frame (the hand-over) left out (Head.slotFollow, a
-- ClubRigHeads.Follow value), the pan step counted as far as it turns the beam (none straight down).
-- The beams (item 17): at the beams' level (s.shaft, or the bus's), each runs along its light's aim to BeamClear over the
-- floor it aims at (the pit's, or the VIP ledge's on a VIP turn; at most its Range), as wide as the head's burst cone
-- there, widening up to BeamCapLength and then thinning as BeamCapLength over its length, fading out at its end, so no
-- shaft reaches eye level; its level moves in BeamFadeSteps steps, the transparency sequences rebuilt only when it
-- moves a step.
-- The landing light's feed (Kit.ShowCoord.Landing, brief 85 item 6; ClubRig calls land only while it is on): where a lit
-- head's aim meets the floor (its lens's own line, as far as HeadRange) land gives sink the spot: the hit, the beam's start,
-- the pool radius ClubRig passes (the design's held pool, Kit.ShowCoord.Landing.EclipseRadius, whatever the light's own
-- cone: the real light lights the floor in place of the wash), and the light's level and colour.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigHeads. Mirror of studio/club/client/ClubRigHeads.luau in the
-- project folder.
local ClubRave = require("./ClubRave")
local CoordVenueLamps = require("./CoordVenueLamps")
local ClubRigFixtures = require("./ClubRigFixtures")
local ClubRigState = require("./ClubRigState")

type State = ClubRigState.State
type Head = ClubRigFixtures.Head
type Bus = ClubRigState.Bus

local TURN = 2 * math.pi -- a full turn, in radians
local raveSlew = ClubRave.slew
local MODULE = "ClubRigHeads"
-- a planned step over a head's caps: the head, its pan and tilt steps and caps in degrees
local OVER_CAP =
	"%s: head %d's planned pose steps pan %.2f / %.2f, tilt %.2f / %.2f degrees in one frame, over its caps"

local ClubRigHeads = {}

-- a head's following of the slot's planned pose (Head.slotFollow): following, and following with its warning said
ClubRigHeads.Follow = table.freeze({ On = "On", Warned = "Warned" })
local FOLLOW = ClubRigHeads.Follow

-- head e's light and lens colours from the bus: its slot role's (white with the white lens), else white where the bus
-- says so, else the wash's own
local function busColours(s: State, e: Head, washColor: Color3, lensColor: Color3): (Color3, Color3)
	local c, cones, lamps = s.cfg, s.cones, s.lamps
	if cones == nil then
		return washColor, lensColor
	end
	local role = cones.headRole[e.index]
	if role ~= nil and lamps ~= nil then
		local colour = CoordVenueLamps.colourOf(lamps, role, s.lampAccents, s.lampWhite)
		return colour, if colour == s.lampWhite then c.lensWhite else colour
	elseif cones.headWhite[e.index] then
		return c.white, c.lensWhite
	end
	return washColor, lensColor
end

-- an angle wrapped into -half turn .. half turn
local function wrap(x: number): number
	return (x + TURN / 2) % TURN - TURN / 2
end

-- a head's scan target at time t on the floor of the box (its centre and axes, and its size along them), spread across
-- `spread` of its half-size along the box's own X and Z
local function scan(s: State, box: CFrame, size: Vector3, t: number, phase: number, spread: number): Vector3
	local scanPeriod, scanRatio = s.cfg.scanPeriod, s.cfg.scanRatio
	local h = size / 2
	return box
		* Vector3.new(
			h.X * spread * math.sin(TURN * t / scanPeriod + phase),
			-h.Y,
			h.Z * spread * math.sin(TURN * t / (scanPeriod * scanRatio) + phase)
		)
end

-- the world height of a box's floor: half its height under its centre
local function floorOf(box: CFrame, size: Vector3): number
	return box.Position.Y - size.Y / 2
end

-- head e's target this frame, in reach, and whether it sweeps the VIP ledge (its beams' floor set to match)
local function target(s: State, e: Head, i: number, cones: Bus?): (Vector3, boolean)
	local c, t = s.cfg, s.t
	local pitBox, pitSize = c.pitBox, c.pitSize
	local phase = TURN * (i - 1) / #s.fx.heads
	local vipBox, vipSize = e.vipBox, e.vipSize
	local vip = vipBox ~= nil and vipSize ~= nil and t % c.vipPeriod < c.vipPeriod / 2
	local aim
	if vip and vipBox ~= nil and vipSize ~= nil then
		e.floorY = floorOf(vipBox, vipSize) + c.beamClear
		aim = scan(s, vipBox, vipSize, t, phase, s.spread)
	else
		e.floorY = floorOf(pitBox, pitSize) + c.beamClear
		aim = scan(s, pitBox, pitSize, t, phase, s.spread)
	end
	local busAim = if cones ~= nil then cones.aim[e.index] else nil
	if cones ~= nil and busAim ~= nil then
		aim, vip, e.floorY = aim:Lerp(busAim, cones.blend or 1), false, floorOf(pitBox, pitSize) + c.beamClear
	end
	-- a pit target beyond the light's Range comes in along the floor toward the point under the head, so its pool
	-- always lands (a VIP target is in reach by its box)
	local reach = aim - e.origin
	local flat = Vector3.new(reach.X, 0, reach.Z)
	local reachFlat = math.sqrt(math.max(c.headRange * c.headRange - reach.Y * reach.Y, 0))
	if not vip and flat.Magnitude > reachFlat then
		aim = e.origin + Vector3.new(0, reach.Y, 0) + flat.Unit * reachFlat
	end
	return aim, vip
end

-- head e's pan and tilt toward aim (the tilt within TiltMax): of the two equivalent pairs (pan a half turn round, tilt
-- mirrored) the one nearer its pose now
local function poseOf(s: State, e: Head, aim: Vector3): (number, number)
	local d = e.panRest:VectorToObjectSpace(aim - e.origin)
	local phi = math.atan2(-d.X, -d.Z)
	local theta = math.min(math.atan2(math.sqrt(d.X * d.X + d.Z * d.Z), -d.Y), s.cfg.tiltMax)
	local phi2 = wrap(phi + TURN / 2)
	local mirrored = math.abs(wrap(phi2 - e.phi)) + math.abs(-theta - e.theta)
	if mirrored < math.abs(wrap(phi - e.phi)) + math.abs(theta - e.theta) then
		return phi2, -theta
	end
	return phi, theta
end

-- the caps as a guard (brief 85 item 27): a planned step over the head's caps (share of its pan and tilt speeds) warns
-- once per head per run of the slot's hold, never on the frame the hold takes the head (a hand-over, not a move). The
-- pan step counts as far as it turns the beam: times the sine of the larger tilt of its two poses, so near straight
-- down, where poseOf's pan is the same aim at any value (its pose pair flips there), a pan step moves nothing
local function guard(s: State, e: Head, dPhi: number, dTheta: number, theta0: number, theta: number, share: number)
	local c, dt = s.cfg, s.dt
	if e.slotFollow ~= FOLLOW.On then
		e.slotFollow = e.slotFollow or FOLLOW.On
		return
	end
	local vp, vt = c.panSpeed * share * dt, c.tiltSpeed * share * dt
	local swing = math.abs(dPhi) * math.sin(math.max(math.abs(theta0), math.abs(theta)))
	if swing > vp or math.abs(dTheta) > vt then
		e.slotFollow = FOLLOW.Warned
		warn(
			string.format(
				OVER_CAP,
				MODULE,
				e.index,
				math.deg(math.abs(dPhi)),
				math.deg(vp),
				math.deg(math.abs(dTheta)),
				math.deg(vt)
			)
		)
	end
end

-- head e at the pattern slot's planned aim (brief 85 items 5 and 27): the pose passes straight through, with no ease and
-- no speed cap (the planner timed the move under the caps at share of the heads' speeds; guard warns past them), but
-- reduce motion's calm cap; its speeds kept, so a hand-back to the slew starts from the head's own motion
local function follow(s: State, e: Head, aim: Vector3, share: number)
	local c, dt = s.cfg, s.dt
	e.floorY = floorOf(c.pitBox, c.pitSize) + c.beamClear
	local phi, theta = poseOf(s, e, aim)
	local phi0, theta0 = e.phi, e.theta
	guard(s, e, wrap(phi - phi0), theta - theta0, theta0, theta, share)
	local calmCap = s.calmCap
	if calmCap ~= nil then
		local vp, vt = c.panSpeed * calmCap * dt, c.tiltSpeed * calmCap * dt
		phi, theta = wrap(phi0 + math.clamp(wrap(phi - phi0), -vp, vp)), theta0 + math.clamp(theta - theta0, -vt, vt)
	end
	e.phi, e.theta = phi, theta
	if dt > 0 then
		e.panVel, e.tiltVel = wrap(phi - phi0) / dt, (theta - theta0) / dt
	end
end

-- head e turned toward its target at the frame's speed, eased, under its caps (the bus's slew with the cones' accel)
local function turn(s: State, e: Head, i: number, speed: number, ease: number)
	local c, dt, cones = s.cfg, s.dt, s.cones
	local phi, theta = poseOf(s, e, (target(s, e, i, cones)))
	local panSpeed, tiltSpeed = c.panSpeed, c.tiltSpeed
	local vp, vt = panSpeed * speed * dt, tiltSpeed * speed * dt
	local busSpeed = if cones ~= nil then cones.speed else nil
	if busSpeed ~= nil then
		vp, vt = panSpeed * busSpeed * dt, tiltSpeed * busSpeed * dt
	end
	local calmCap = s.calmCap
	if calmCap ~= nil then
		vp, vt = math.min(vp, panSpeed * calmCap * dt), math.min(vt, tiltSpeed * calmCap * dt)
	end
	local phi0, theta0 = e.phi, e.theta
	e.phi = wrap(e.phi + math.clamp(wrap(phi - e.phi) * ease, -vp, vp))
	e.theta += math.clamp((theta - e.theta) * ease, -vt, vt)
	local accel = if cones ~= nil then cones.accel else nil
	if accel ~= nil and busSpeed ~= nil then
		local dp, dq
		dp, e.panVel = raveSlew(wrap(phi - phi0), e.panVel or 0, panSpeed * busSpeed, accel, dt)
		dq, e.tiltVel = raveSlew(theta - theta0, e.tiltVel or 0, tiltSpeed * busSpeed, accel, dt)
		e.phi, e.theta = wrap(phi0 + dp), theta0 + dq
	elseif dt > 0 then
		e.panVel, e.tiltVel = wrap(e.phi - phi0) / dt, (e.theta - theta0) / dt
	end
end

-- head e's parts at its pose, queued for the frame's BulkMoveTo
local function pose(s: State, e: Head)
	local panCF = e.panRest * CFrame.Angles(0, e.phi, 0)
	local tiltCF = panCF * e.tiltOff * CFrame.Angles(e.theta, 0, 0)
	for _, q in e.panParts do
		table.insert(s.parts, q.part)
		table.insert(s.frames, panCF * q.offset)
	end
	for _, q in e.tiltParts do
		table.insert(s.parts, q.part)
		table.insert(s.frames, tiltCF * q.offset)
	end
end

-- head e (at place i) its light and lens: the wash at rest, opening with the burst to the ClubHead pool, drop flashes
-- white; open is the cones' opening carried from head to head (as the bus's openRange leaves it); returns it
local function light(s: State, e: Head, i: number, open: number, headFlash: number): number
	local c, cones, t = s.cfg, s.cones, s.t
	local strobing, flashing, off, breath, glow = s.headOn[i] == true, s.headLit[i] == true, s.off, s.breath, s.glow
	local washColor, lensColor = busColours(s, e, s.washColor, s.lensColor)
	local busLevel = if cones ~= nil then cones.heads[e.index] else nil
	local full = c.headMin + (1 - c.headMin) * glow
	local rest = c.washLevel * breath
	local on = if off then 0 elseif strobing then (if flashing then headFlash else 0) else rest + (full - rest) * open
	if cones ~= nil and not strobing and busLevel ~= nil then
		on = busLevel
	end
	local hot = ((1 + math.cos(2 * (TURN * t / c.coreTurn - e.around))) / 2) ^ c.coreSharp
	local glint = (c.washLens + (1 - c.washLens) * hot) * breath
	local lit = if off
		then 0
		elseif strobing then (if flashing then 1 else 0)
		else glint + (math.min(full, 1) - glint) * open
	if cones ~= nil and not strobing and busLevel ~= nil then
		lit = busLevel
	end
	local flash = strobing and flashing
	local spot = e.light
	if spot ~= nil then
		spot.Brightness = c.headBright * on
		spot.Angle = c.washAngle + (c.burstAngle - c.washAngle) * open
		local openRange = if cones ~= nil then cones.openRange else nil
		if openRange ~= nil then
			open = openRange
		end
		spot.Range = c.washRange + (c.headRange - c.washRange) * open
		local busOpen = if cones ~= nil then cones.open else nil
		if busOpen ~= nil then
			open = busOpen
		end
		spot.Color = if flash then c.white else washColor
	end
	local lens = e.lens
	if lens ~= nil then
		lens.Transparency = c.dim * (1 - lit)
		lens.Color = if flash then c.lensWhite else lensColor
	end
	return open
end

function ClubRigHeads.step(s: State)
	local c, cones, hold = s.cfg, s.cones, s.hold
	local speed = if s.steady then 1 else c.speedMin + (1 - c.speedMin) * s.move
	local ease = 1 - math.exp(-s.dt / c.headEase)
	table.clear(s.parts)
	table.clear(s.frames)
	local headFlash = c.headFlash * s.headBoost
	local open = s.open
	local busOpen = if cones ~= nil then cones.open else nil
	if busOpen ~= nil then
		open = busOpen
	end
	local slotAims = if cones ~= nil and cones.slotHeads == true then cones.aim else nil
	local share = if cones ~= nil and cones.speed ~= nil then cones.speed else speed
	for i, e in s.fx.heads do
		local planned = if slotAims ~= nil then slotAims[e.index] else nil
		if not hold and planned ~= nil then
			follow(s, e, planned, share)
		else
			e.slotFollow = nil
			if not hold then
				turn(s, e, i, speed, ease)
			end
		end
		pose(s, e)
		open = light(s, e, i, open, headFlash)
	end
	workspace:BulkMoveTo(s.parts, s.frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- head e's beams along its light's aim to its floor, at the level shaft
local function beam(s: State, e: Head, beamsOn: boolean, coneSpread: number, shaft: number): number
	local c, cones = s.cfg, s.cones
	local core, glowBeam, beamFrom, beamTo, lens, aimAt = e.core, e.glowBeam, e.beamFrom, e.beamTo, e.lens, e.aim
	if core == nil or glowBeam == nil or beamFrom == nil or beamTo == nil or lens == nil or aimAt == nil then
		return shaft
	end
	local washColor, washSeq = busColours(s, e, s.washColor, s.lensColor), s.washSeq
	if washColor ~= s.washColor then
		washSeq = nil
	end
	core.Enabled, glowBeam.Enabled = beamsOn, beamsOn
	if not beamsOn then
		return shaft
	end
	local cf = lens.CFrame
	local from, aim = cf * beamFrom.Position, cf:VectorToWorldSpace(aimAt)
	-- a shaft only runs downward: a head aimed level or up shows none
	local len = if aim.Y < 0 then math.clamp((from.Y - e.floorY) / -aim.Y, 0, c.headRange) else 0
	core.Enabled, glowBeam.Enabled = len > 0, len > 0
	beamTo.Position = beamFrom.Position + aimAt * len
	-- a shaft widens with the cone up to beamCapLen, then stops widening and thins as capLen / len, so a long shallow
	-- shaft (a VIP sweep's) fades out instead of reading as a flat panel from below
	local w0 = 2 * c.lensR * c.beamCoreW
	local w1 = w0 + coneSpread * math.min(len, c.beamCapLen)
	core.Width0, core.Width1 = w0, w1
	glowBeam.Width0, glowBeam.Width1 = w0 * c.beamGlowW, w1 * c.beamGlowW
	-- its level in beamSteps steps: the transparency sequences are rebuilt only when it moves a step
	if cones ~= nil then
		shaft = (cones.heads[e.index] or 0) * cones.shaft
	end
	local steps = c.beamSteps
	local thin = math.round(shaft * math.min(1, c.beamCapLen / math.max(len, c.beamCapLen)) * steps) / steps
	if thin ~= e.beamLevel then
		e.beamLevel = thin
		core.Transparency = NumberSequence.new(1 - (1 - c.beamT) * thin, 1)
		glowBeam.Transparency = NumberSequence.new(1 - (1 - c.beamGlowT) * thin, 1)
	end
	if e.beamColor ~= washColor then
		local seq = washSeq or ColorSequence.new(washColor)
		core.Color, glowBeam.Color, e.beamColor = seq, seq, washColor
	end
	return shaft
end

-- a landing spot's receiver: the head's index, the hit, the beam's start at the head, the pool's radius, its level, colour
export type Sink = (
	key: number,
	hit: Vector3,
	from: Vector3,
	radius: number,
	level: number,
	r: number,
	g: number,
	b: number
) -> ()

function ClubRigHeads.land(s: State, radius: number, sink: Sink)
	local c = s.cfg
	for _, e in s.fx.heads do
		local spot, lens, beamFrom, aimAt = e.light, e.lens, e.beamFrom, e.aim
		if spot ~= nil and lens ~= nil and beamFrom ~= nil and aimAt ~= nil and c.headBright > 0 then
			local cf = lens.CFrame
			local from, aim = cf * beamFrom.Position, cf:VectorToWorldSpace(aimAt)
			if aim.Y < 0 then
				-- the floor itself, under the beams' own end (BeamClear over it)
				local len = math.clamp((from.Y - (e.floorY - c.beamClear)) / -aim.Y, 0, c.headRange)
				local colour = spot.Color
				sink(
					e.index,
					from + aim * len,
					from,
					radius,
					spot.Brightness / c.headBright,
					colour.R,
					colour.G,
					colour.B
				)
			end
		end
	end
end

function ClubRigHeads.landed(s: State, owns: (key: number) -> boolean)
	for _, e in s.fx.heads do
		local spot = e.light
		if spot ~= nil then
			spot.Enabled = not owns(e.index)
		end
	end
end

function ClubRigHeads.beams(s: State)
	local beamsOn = s.shaft > 0 and not s.off
	beamsOn = beamsOn or s.cones ~= nil
	local coneSpread = 2 * math.tan(math.rad(s.cfg.burstAngle) / 2)
	local shaft = s.shaft
	for _, e in s.fx.heads do
		shaft = beam(s, e, beamsOn, coneSpread, shaft)
	end
end

return table.freeze(ClubRigHeads)
