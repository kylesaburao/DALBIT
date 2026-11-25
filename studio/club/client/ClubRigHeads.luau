--!strict
-- ECLIPSE's light rig: the moving heads, their lights and lenses, and their burst beams.
--   ClubRigHeads.step(s)   -- each head's aim, ease and slew, its light and lens, then one BulkMoveTo of every head
--   ClubRigHeads.beams(s)  -- each head's Core and Glow beams, and its landing light
--   ClubRigHeads.release(s)  -- the landing lights off (the rig is out of sight)
--   ClubRigHeads.close(s)  -- the landing lights destroyed (the rig is going)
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
-- bus, each head white where the bus says so; the heads aim where RaveRig aims them at its speed, their cones open as it
-- says; through a special moment and its ease (ClubRave.moment) the aim is the bus's blend of the way from this script's
-- own scan target to the bus's, and each head moves by ClubRave.slew (at the bus's speed share of its caps, its speed
-- changing at most the bus's accel), its speed kept every frame so a moment starts from the head's own motion; with
-- reduce motion they move at most the CalmSpeed of their speeds.
-- The beams (item 17): at the beams' level (s.shaft, or the bus's), each runs along its light's aim to BeamClear over the
-- floor it aims at (the pit's, or the VIP ledge's on a VIP turn; at most its Range), as wide as the head's burst cone
-- there, widening up to BeamCapLength and then thinning as BeamCapLength over its length, fading out at its end, so no
-- shaft reaches eye level; its level moves in BeamFadeSteps steps, the transparency sequences rebuilt only when it
-- moves a step.
-- The landing light (Kit.ShowCoord.Landing, brief 85 item 6; nothing is made while Enabled is false): where a lit head's
-- aim meets the floor (its lens's own line, as far as HeadRange) beams puts the spot to LandingRig, its pool's radius that
-- cone's at the floor (the light's current Angle, wash or burst) and its level and colour the light's; the nearest
-- up to the budget get a real light on the aim's line, following the head every frame.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigHeads. Mirror of studio/club/client/ClubRigHeads.luau in the
-- project folder.
local ClubRave = require("./ClubRave")
local ClubRigFixtures = require("./ClubRigFixtures")
local ClubRigState = require("./ClubRigState")
local LandingRig = require("./LandingRig")

type State = ClubRigState.State
type Head = ClubRigFixtures.Head
type Bus = ClubRigState.Bus

local TURN = 2 * math.pi -- a full turn, in radians
local raveSlew = ClubRave.slew

local ClubRigHeads = {}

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

-- head e turned toward its target at the frame's speed, eased, under its caps (the bus's slew with the cones' accel)
local function turn(s: State, e: Head, i: number, speed: number, ease: number)
	local c, dt, cones = s.cfg, s.dt, s.cones
	local aim = target(s, e, i, cones)
	local d = e.panRest:VectorToObjectSpace(aim - e.origin)
	local phi = math.atan2(-d.X, -d.Z)
	local theta = math.min(math.atan2(math.sqrt(d.X * d.X + d.Z * d.Z), -d.Y), c.tiltMax)
	-- the same aim with the pan a half turn round and the tilt mirrored: take the nearer
	local phi2 = wrap(phi + TURN / 2)
	local mirrored = math.abs(wrap(phi2 - e.phi)) + math.abs(-theta - e.theta)
	if mirrored < math.abs(wrap(phi - e.phi)) + math.abs(theta - e.theta) then
		phi, theta = phi2, -theta
	end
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
	local washColor, lensColor = s.washColor, s.lensColor
	if cones ~= nil and cones.headWhite[e.index] then
		washColor, lensColor = c.white, c.lensWhite
	end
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
	for i, e in s.fx.heads do
		if not hold then
			turn(s, e, i, speed, ease)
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
	local washColor, washSeq = s.washColor, s.washSeq
	if cones ~= nil and cones.headWhite[e.index] then
		washColor, washSeq = c.white, nil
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

-- each state's landing light, made at its first frame (nil in landings while it is off, which asked records)
local landings: { [State]: LandingRig.Rig? } = setmetatable({}, { __mode = "k" }) :: any
local asked: { [State]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function landingOf(s: State): LandingRig.Rig?
	if not asked[s] then
		asked[s] = true
		landings[s] = LandingRig.new()
	end
	return landings[s]
end

-- head e's lit spot on its floor, fed to the landing light: its aim from the lens to the floor, in reach
local function land(s: State, e: Head, landing: LandingRig.Rig)
	local c, spot, lens, beamFrom, aimAt = s.cfg, e.light, e.lens, e.beamFrom, e.aim
	if spot == nil or lens == nil or beamFrom == nil or aimAt == nil or c.headBright <= 0 then
		return
	end
	local cf = lens.CFrame
	local from, aim = cf * beamFrom.Position, cf:VectorToWorldSpace(aimAt)
	if aim.Y >= 0 then
		return
	end
	local floor = e.floorY - c.beamClear
	local len = math.clamp((from.Y - floor) / -aim.Y, 0, c.headRange)
	local colour = spot.Color
	local radius = len * math.tan(math.rad(spot.Angle) / 2)
	LandingRig.add(
		landing,
		e.index,
		from + aim * len,
		aim,
		radius,
		spot.Brightness / c.headBright,
		colour.R,
		colour.G,
		colour.B
	)
end

function ClubRigHeads.release(s: State)
	local landing = landingOf(s)
	if landing ~= nil then
		LandingRig.begin(landing)
		LandingRig.commit(landing)
	end
end

function ClubRigHeads.close(s: State)
	local landing = landingOf(s)
	if landing ~= nil then
		LandingRig.destroy(landing)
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
	local landing = landingOf(s)
	if landing ~= nil then
		LandingRig.begin(landing)
		for _, e in s.fx.heads do
			land(s, e, landing)
		end
		LandingRig.commit(landing)
	end
end

return table.freeze(ClubRigHeads)
