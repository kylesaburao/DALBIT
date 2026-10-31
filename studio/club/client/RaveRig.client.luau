-- ECLIPSE's rave (brief 18 items 21 and 29, README "ECLIPSE rave"), on each client. At Club (a club track on a normal
-- night) it runs HaloShow's calm patterns on the overhead loop (the halo's two glow lines and the corona); at Rave and
-- Event it also drives every laser beam on its own (its on and off, angle, sweep direction and speed), wider and faster than the club show, and flashes the heads
-- and strobes on the beat through ClubRig. At Normal (a staff cue other than Music, or the player's reduce motion on)
-- it writes nothing and ClubRig's show runs as it is. The pure half (the levels, the clock, the sections, the laser
-- patterns) is ClubRave's; the loop's patterns and colour are HaloShow's.
-- The level: Event while ReplicatedStorage.SkySync's Event is on (the staff's event mode), Rave while the club set's
-- Track is one of the hard tracks (ClubLife's Rave_Hard), else Club.
-- Ownership: it sets the rig attribute ClubLife's Rave_Own names (on this client only) to a scope: Rave_OwnLoop at
-- Club, Rave_OwnAll at Rave and Event. A ClubRig with the rave hook leaves it the loop (and, under Rave_OwnAll, the
-- lasers) and answers the scope on the attribute Rave_Yield names; only then does this script write them ("own"), so
-- the two never write one property in the same frame. Under Rave_OwnAll it flashes the heads and strobes by setting
-- the attribute Rave_Flash names to the level's FlashBoost for FlashOn seconds on each flash beat (ClubRig keeps
-- FlashMaxRate and lights those flashes FlashBoost times as bright); at Club it never does. With no answer after
-- Rave_HookWait seconds (a ClubRig without the hook): at Rave and Event it writes the lasers and the loop after ClubRig
-- each frame instead ("over"), deferred from its RenderStepped handler, so they run once every RenderStepped handler
-- has, before the frame renders, with no beat flashes; at Club it leaves ClubRig's show.
-- The loop's colour: each Glow part (and each corona light) takes its built Color lerped toward ClubRig's LensA (the
-- ClubUv lens's violet) by HaloShow's violet, in Rave_ColorSteps steps, each colour made once, written only on a step
-- change. Handing anything back, in the frame it stops asking for it: the loop's, the beams' and the laser lenses'
-- built colours exactly (ClubRig never writes them) and the beams' built widths (nor those), and, after "over", the
-- beams' club transparency and the lenses' built one; ClubRig takes the rest again on its next frame.
-- The clock: a track with a published tempo (ClubLife's Tempo_<key>, BPM) runs on a beat grid anchored on its cue
-- map's first drop (the track's start with no drop in the map), beats = (TimePosition - anchor) * BPM / 60; any other
-- runs on ClubRig's Beat onsets (the rig's Beat reaching 1), the beat's length the last onset gap (Rave_NominalBeat
-- until there is one), re-anchored on each drop. A phrase is Rave_PhraseBeats beats. A beat faster than ClubRig's
-- FlashMaxRate is counted half time (ClubRave.tempoBeat, ClubRave.onset), so every once-a-beat flash keeps the cap. The sections come from the track's
-- cue map (ClubLife's CueMap_<key>, ClubCues.parse, a drop's peak flag where the map carries one) against the set's
-- TimePosition, else from ClubRig's detector (its Drop count and Burst). While the player carries PausedAt the music's
-- TimePosition holds, so the grid and the sections hold too. A seek (TimePosition jumping more than a beat) moves the
-- grid and the sections with it and starts the onset clock's phrase there.
-- The lasers keep the club show's rules (DECISIONS "ECLIPSE detail" 10b): the fan tilts between LaserRise and
-- LaserTilt above level, never down; each lit beam ends where a ray along it hits (characters and the lasers
-- excluded), at most LaserMax; an emitter whose lens stands under LaserMinY stays dark. Each beam's transparency
-- moves in BeamFadeSteps steps, each step's NumberSequence made once per level.
-- Each laser's lens follows its beams (brief 19 item 12), in the lens colour the heads pair with its beams' light colour
-- (LensWhite for White, the accent's lens colour, LensWhite toned ClubLaserTone toward it at Club; ClubRig's built
-- blue lens at Normal): at Club it takes its beams' colour while ClubRig lights it with them; at Rave and Event it is
-- lit as its brightest lit beam (Transparency Dim * (1 - its step)) and at Dim while none is, in the accent while any
-- lit beam takes it (with none lit, while any of its beams does), else white, so even a dim lens never shows an old
-- accent beside the room's.
-- Values: the rave's from ReplicatedStorage.ClubLife (Kit.ClubLife.Rave), the rig's from ClubRig's own build
-- attributes. Nothing it sets replicates. Script (RunContext Client) at ReplicatedStorage.DalbitClub.RaveRig. Mirror of
-- studio/club/client/RaveRig.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ClubRave = require(script.Parent:WaitForChild("ClubRave"))
local ClubCues = require(script.Parent:WaitForChild("ClubCues"))
local HaloShow = require(script.Parent:WaitForChild("HaloShow"))

local TURN = 2 * math.pi -- a full turn, in radians
-- the attribute prefix of a track's tempo on ReplicatedStorage.ClubLife (Kit.ClubLife.TempoAttribute, which the
-- tempo publisher defines; named here as the clients name ClubLife's other attributes)
local TEMPO = "Tempo_"
-- Sky.server's event flag on ReplicatedStorage.SkySync (named as SkyPanel names it)
local SKY_SYNC, SKY_EVENT = "SkySync", "Event"
-- the halo's rings in build order (Club.halo's Ring_<i>) and the corona, as HaloShow names them
local RINGS = { "Outer", "Inner" }
local CORONA = "Corona"

local player = Players.LocalPlayer
local building = workspace:WaitForChild("Dalbit"):WaitForChild("Building")

-- the rig's parts, cached when a Rig streams in (it streams whole)
local rig = nil
local cache = nil

local function build(m)
	local cs = m:FindFirstChild("ClubRig")
	local function a(name)
		return cs:GetAttribute(name)
	end
	local c = {
		script = cs, loop = {}, lights = {}, lasers = {}, exclude = {}, rays = RaycastParams.new(),
		dim = a("Dim"), glowMin = a("GlowMin"), coronaGlow = a("CoronaGlow"), coronaBright = a("CoronaBrightness"),
		flashOn = a("FlashOn"), fastest = 1 / a("FlashMaxRate"), laserT = a("LaserT"), laserFan = math.rad(a("LaserFan")),
		laserRise = math.rad(a("LaserRise")), laserTilt = math.rad(a("LaserTilt")), laserSweep = math.rad(a("LaserSweep")),
		laserMax = a("LaserMax"), laserMinY = a("LaserMinY"), steps = a("BeamFadeSteps"),
		-- the room's white and violet, ClubRig's own (lights and lenses)
		white = a("White"), lensWhite = a("LensWhite"), violet = a("WashA"), violetLens = a("LensA"),
	}
	c.rays.FilterType = Enum.RaycastFilterType.Exclude
	-- the loop's segments: each Glow part with its ring, its plan angle u (0..1, counter-clockwise from plan +x)
	-- about the halo's centre (the pit's), and its index in its ring by u
	local halo, corona = m:FindFirstChild("Halo"), m:FindFirstChild("Corona")
	local rings = {}
	for i, name in RINGS do
		local ring = halo and halo:FindFirstChild("Ring_" .. i)
		rings[name] = {}
		for _, p in ring and ring:GetChildren() or {} do
			if p:IsA("BasePart") and p.Name == "Glow" then
				table.insert(rings[name], p)
			end
		end
	end
	rings[CORONA] = {}
	for _, p in corona and corona:GetChildren() or {} do
		if p:IsA("BasePart") and p.Name == "Glow" then
			table.insert(rings[CORONA], p)
		end
	end
	local mid, count = Vector3.zero, 0
	for _, name in RINGS do
		for _, p in rings[name] do
			mid += p.Position
			count += 1
		end
	end
	mid = count > 0 and mid / count or mid
	local function around(pos)
		return (math.atan2(-(pos.Z - mid.Z), pos.X - mid.X) / TURN) % 1
	end
	for _, name in { RINGS[1], RINGS[2], CORONA } do
		local list = {}
		for _, p in rings[name] do
			table.insert(list, { part = p, u = around(p.Position), ring = name,
				scale = name == CORONA and c.coronaGlow or 1, built = p.Color, ramp = {}, step = nil, accent = nil })
		end
		table.sort(list, function(p, q)
			return p.u < q.u
		end)
		for i, e in list do
			e.i = i
			table.insert(c.loop, e)
		end
	end
	-- the corona's lights, each on its carrier at its own u
	for _, l in corona and corona:GetDescendants() or {} do
		if l:IsA("Light") and l.Parent:IsA("BasePart") then
			table.insert(c.lights, { light = l, u = around(l.Parent.Position), i = #c.lights + 1, built = l.Color, ramp = {},
				step = nil, accent = nil })
		end
	end
	-- the lasers in name order, each beam by its Target's Index, with its width as built, and each lens with its
	-- colour and transparency as built
	local lasers = m:FindFirstChild("Lasers")
	local models = lasers and lasers:GetChildren() or {}
	table.sort(models, function(p, q)
		return p.Name < q.Name
	end)
	for _, lm in models do
		local lens = lm:FindFirstChild("Lens")
		if lens then
			local l = { lens = lens, origin = lens:FindFirstChild("Origin"), beams = {}, built = lens.Color,
				rest = lens.Transparency, colour = nil }
			for _, b in lens:GetChildren() do
				local k = b:IsA("Beam") and b.Attachment1 and b.Attachment1:GetAttribute("Index")
				if k then
					l.beams[k] = { beam = b, target = b.Attachment1, w0 = b.Width0, w1 = b.Width1, built = b.Color,
						colour = nil }
				end
			end
			table.insert(c.lasers, l)
		end
	end
	c.lasersModel = lasers
	-- the cones (ClubRave.cones): each head (by its number, at its tilt pivot) and par (by its lens), mirrored across the
	-- rig's middle line (world Z through the cones' middle): its partner the cone nearest its mirror image (itself on the
	-- line), its side (-1 or 1 along Z, 0 on the line), and its places in order round the halo from the DJ's end (east,
	-- +X): pair, with Kit's Mirror, its place in a half (the side -1 and the line; a side 1 cone takes its partner's),
	-- and own, without it, its own place round the whole halo (side -1 first). half and count: the places of each
	c.heads, c.pars = {}, {}
	local all = {}
	for _, h in (m:FindFirstChild("Heads") or cs):GetChildren() do
		local tilt = h:FindFirstChild("Pan") and h.Pan:FindFirstChild("Tilt")
		local pivot = tilt and tilt:GetAttribute("Pivot")
		local index = tonumber(string.match(h.Name, "%d+"))
		if pivot and index then
			local e = { index = index, pos = pivot.Position, vip = h:GetAttribute("VipLo") ~= nil }
			table.insert(c.heads, e)
			table.insert(all, e)
		end
	end
	for _, pm in (m:FindFirstChild("Pars") or cs):GetChildren() do
		local lens = pm:FindFirstChild("Lens")
		if lens then
			local e = { lens = lens, pos = lens.Position }
			table.insert(c.pars, e)
			table.insert(all, e)
		end
	end
	local centre = Vector3.zero
	for _, e in all do
		centre += e.pos / #all
	end
	local ranked, round = {}, {}
	for _, e in all do
		local image = Vector3.new(e.pos.X, e.pos.Y, 2 * centre.Z - e.pos.Z)
		local best = math.huge
		for _, q in all do
			if (q.pos - image).Magnitude < best then
				e.partner, best = q, (q.pos - image).Magnitude
			end
		end
		e.side = e.partner == e and 0 or math.sign(e.pos.Z - centre.Z)
		if e.side <= 0 then
			e.round = math.atan2(math.abs(centre.Z - e.pos.Z), e.pos.X - centre.X)
			table.insert(ranked, e)
		end
		e.around = math.atan2(centre.Z - e.pos.Z, e.pos.X - centre.X) % (2 * math.pi)
		table.insert(round, e)
	end
	table.sort(ranked, function(p, q)
		return p.round < q.round
	end)
	for k, e in ranked do
		e.pair = k
	end
	for _, e in all do
		e.pair = e.pair or e.partner.pair
	end
	table.sort(round, function(p, q)
		return p.around < q.around
	end)
	for k, e in round do
		e.own = k
	end
	c.half, c.count = #ranked, #round
	-- the pit's box the heads aim into (ClubRig's), and the VIP sweep's period
	local pitMin, pitMax = a("PitMin"), a("PitMax")
	c.pitMid, c.pitHalf, c.pitY = (pitMin + pitMax) / 2, (pitMax - pitMin) / 2, pitMin.Y
	-- each head's distance from the pit's middle in plan and its height over the pit's floor, for a moment's lap
	-- (ClubRave.momentFactor, its drop to the circle Air of the way up that)
	c.momentHeads = {}
	for _, e in c.heads do
		local dx, dz = e.pos.X - c.pitMid.X, e.pos.Z - c.pitMid.Z
		table.insert(c.momentHeads, { r = math.sqrt(dx * dx + dz * dz), height = e.pos.Y - c.pitY, drop = 0 })
	end
	c.vipPeriod = a("VipPeriod")
	-- the pit's haze emitter the machines' puffs copy (the one in the tallest haze box: the column over the pit)
	local wash = m:FindFirstChild("Wash")
	for _, e in wash and wash:GetDescendants() or {} do
		local box = e.Parent
		if e:IsA("ParticleEmitter") and e.Name == "Haze" and box:IsA("BasePart")
			and not (c.haze and c.haze.Parent.Size.Y >= box.Size.Y) then
			c.haze = e
		end
	end

	return c
end

-- the haze machines' nozzle emitters (Club.hazeMachine's Haze, in the club's Haze chunk, streamed by part), each with
-- the puff made for it (false until the first drop)
local machines = {}
local function take(inst)
	local m = inst.Parent
	if inst.Name == "ClubRig" and m and m:IsA("Model") and m.Name == "Rig" then
		rig, cache = m, nil
	elseif inst.Name == "Haze" and m and m.Name == "Nozzle" and inst:IsA("ParticleEmitter") then
		machines[inst] = false
	end
end
for _, d in building:GetDescendants() do
	take(d)
end
building.DescendantAdded:Connect(take)

-- the rave's values, read again whenever ClubLife's attributes change (or ClubLife is replaced)
local life, P, haloP, dirty = nil, nil, nil, true
local lifeConn = nil

-- the frame's state: the clock, the scope asked and for how long, what this script has written (the loop, the
-- lasers, and those over a ClubRig without the hook), the sections, the flash
local clock, asked, asking = 0, 0, nil
local ownedLoop, ownedLasers, overLasers = false, false, false
local state, sec, lsec, lastHalf, lastPos = {}, ClubRave.newSection(), ClubRave.newSection(), nil, nil
local onsets, lastEnv = nil, 0
local cueTrack, cueMap, cues, anchor = nil, nil, {}, 0
local lastDropAt, detDrops, detDropAt = nil, nil, nil
local flashUntil, flashKey, flashDrop, flashing = -math.huge, nil, nil, false
-- the cones' special moments: the cue map's for the level (ClubRave.moments, made again on a new map or the event mode
-- turning), and one the player's MomentForce attribute starts (a shape's name; its drop the lead after it is set)
local moments, momentCues, momentEvent = {}, nil, nil
local forceLast, forced = nil, nil
local level = ClubRave.NORMAL

-- the accent ClubRig's wash was last handed (nil: none set)
local washAccent = nil

-- hands back what this script no longer keeps (loop, lasers: whether it may go on writing each): the loop's built
-- colours, the beams' built widths (and, after "over", the club show's beam transparency), the beat flash
local function handBack(loop: boolean, lasers: boolean)
	if cache and ownedLasers and not lasers then
		local rest = overLasers and NumberSequence.new(cache.laserT)
		for _, l in cache.lasers do
			for _, e in l.beams do
				e.beam.Width0, e.beam.Width1 = e.w0, e.w1
				if rest then
					e.beam.Transparency = rest
				end
			end
			-- after "over" the lens as built (a ClubRig without the hook never writes it); else ClubRig's next frame's
			if rest then
				l.lens.Transparency = l.rest
			end
		end
	end
	if not lasers then
		ownedLasers, overLasers = false, false
		if flashing and rig and P then
			rig:SetAttribute(P.Flash, false)
		end
		flashing = false
	end
	if cache and ownedLoop and not loop then
		for _, list in { cache.loop, cache.lights } do
			for _, e in list do
				if e.step ~= nil then
					if e.part then
						e.part.Color = e.built
					else
						e.light.Color = e.built
					end
					e.step, e.accent = nil, nil
				end
			end
		end
		-- the beams' and the lenses' built colours, and the wash's own colours back to ClubRig
		for _, l in cache.lasers do
			for _, e in l.beams do
				if e.colour ~= nil then
					e.beam.Color = e.built
					e.colour = nil
				end
			end
			if l.colour ~= nil then
				l.lens.Color = l.built
				l.colour = nil
			end
		end
	end
	if not loop then
		ownedLoop = false
		if washAccent and rig and P then
			rig:SetAttribute(P.AccentAttr, nil)
			rig:SetAttribute(P.AccentLensAttr, nil)
		end
		washAccent = nil
	end
end

-- hands everything back and stops asking
-- the accents' colours (lights and lenses): violet ClubRig's, red Kit's (filled by accents(), with the values)
local accentLight, accentLens = {}, {}

-- the cones' values for ClubRig (ClubRave.bus), or none: cleared whenever this script stops driving them, so nothing
-- carries over a hand-off
local bus = ClubRave.bus
-- the DJ front light this script drives (ClubRig's ObjectValue DjLight; it streams with the booth) and its built
-- brightness and colour, put back on a hand-off
local dj, djBrightness, djColor = nil, nil, nil
local function djBack()
	if dj then
		dj.Brightness, dj.Color = djBrightness, djColor
		dj = nil
	end
end
-- the cones this frame, from state: each head's and par's level and colour (white, or the room's accent where the wash
-- takes it) at its place (its pair's with Kit's Mirror, else its own), and each head's aim into the pit's box: across
-- it by u, along it by v toward its own end (its side; the middle line for a cone on it), on the floor or up at Air of
-- the way to its own height. With VipJoin off the VIP heads keep ClubRig's ledge sweep through its half of each
-- VipPeriod. The heads and pars only while Kit's Cones.Enabled; the DJ front light whenever on.
-- A special moment (ClubRave.moment, momentAge beats into one of momentShape, set by the frame; from its lead before
-- the drop, the heads moving in black): every head, the VIP heads and floods too, aims by the shape at Air of the way
-- up to its own height, moving at the moment's speed share and acceleration, the bus's share of its aim blending back
-- to ClubRig's scan after it. The lap comes from the circle's fastest-turning beam (ClubRave.momentFactor)
local momentAge, momentShape = nil, nil
local function cones(on: boolean)
	local C = P and P.cones
	if on and cache and C and C.Enabled then
		local n = C.Mirror and cache.half or cache.count
		ClubRave.cones(state, P, n, cache.fastest)
		if cache.momentAir ~= C.Air then
			-- the heads' drop to the circle: (1 - Air) of their height over the floor, made again when Air changes
			cache.momentAir = C.Air
			for _, h in cache.momentHeads do
				h.drop = (1 - C.Air) * h.height
			end
		end
		local ring = C.MomentRing * math.min(cache.pitHalf.X, cache.pitHalf.Z)
		ClubRave.moment(state, P, n, momentAge, momentShape, cache.fastest,
			ClubRave.momentFactor(ring, cache.momentHeads))
		local fixtures = state.L and state.L.fixtures or P.clubFixtures
		local wash = fixtures.Wash == true
		local mid, half, floor = cache.pitMid, cache.pitHalf, cache.pitY
		local ledge = not C.VipJoin and workspace:GetServerTimeNow() % cache.vipPeriod < cache.vipPeriod / 2
		local blend = state.momentBlend
		for _, e in cache.heads do
			local k = C.Mirror and e.pair or e.own
			bus.heads[e.index] = state.coneG[k]
			bus.headWhite[e.index] = not (wash and state.coneAccent[k])
			if blend then
				local x, z = ClubRave.momentAim(C, state.momentShape, state.momentAge, e.around / TURN, state.momentLap,
					half.X, half.Z)
				bus.aim[e.index] = Vector3.new(mid.X + x, floor + C.Air * (e.pos.Y - floor), mid.Z + z)
			elseif not C.Aim or e.vip and ledge then
				bus.aim[e.index] = nil
			else
				local y = state.coneDown[k] and floor or floor + C.Air * (e.pos.Y - floor)
				bus.aim[e.index] = Vector3.new(mid.X + half.X * state.coneU[k], y,
					mid.Z + e.side * half.Z * state.coneV[k])
			end
		end
		for _, e in cache.pars do
			local k = C.Mirror and e.pair or e.own
			bus.pars[e.lens] = state.coneG[k]
			bus.parWhite[e.lens] = not (wash and state.coneAccent[k])
		end
		bus.shaft = C.Shaft
		-- with Aim off the heads keep ClubRig's own speed and cone opening as well as its aim (but in a moment)
		if C.Aim then
			bus.speed, bus.open, bus.openRange = state.coneL.Speed, C.Open, C.Open
		else
			bus.speed, bus.open, bus.openRange = nil, nil, nil
		end
		if blend then
			bus.speed, bus.accel, bus.blend = C.MomentSpeed, math.rad(C.MomentAccel), blend
		else
			bus.accel, bus.blend = nil, nil
		end
		bus.active = true
	elseif bus.active then
		bus.active = false
		bus.accel, bus.blend = nil, nil
		for _, t in { bus.heads, bus.aim, bus.headWhite, bus.pars, bus.parWhite } do
			table.clear(t)
		end
	end
	if on and cache and C then
		-- the DJ front light
		local ref = cache.script:FindFirstChild("DjLight")
		local light = ref and ref.Value
		if light ~= dj then
			djBack()
			if light then
				dj, djBrightness, djColor = light, light.Brightness, light.Color
			end
		end
		if dj then
			local level, accented = ClubRave.dj(state, P)
			dj.Brightness = C.DjBrightness * level
			dj.Color = accented and state.accent and accentLight[state.accent] or cache.white
		end
	else
		djBack()
	end
end

local function release()
	cones(false)
	handBack(false, false)
	if asking and rig and P then
		rig:SetAttribute(P.Own, false)
	end
	asking = nil
end

local function accents()
	accentLight[ClubRave.VIOLET], accentLens[ClubRave.VIOLET] = cache.violet, cache.violetLens
	accentLight[ClubRave.RED], accentLens[ClubRave.RED] = P.RedLight, P.RedLens
end

-- e's colour at accent step `step` of `steps` toward `accent`: its built colour lerped toward the accent's lens
-- colour, made once
local function tint(e, accent: string, step: number, steps: number)
	if step == 0 then
		return e.built
	end
	local ramp = e.ramp[accent]
	if not ramp then
		ramp = {}
		e.ramp[accent] = ramp
	end
	local col = ramp[step]
	if not col then
		col = e.built:Lerp(accentLens[accent], step / steps)
		ramp[step] = col
	end
	return col
end

-- a laser colour key's colour: White (white), an accent (its colour) or Club's toned accent (Club_<accent>: ClubLaserTone
-- of the way from white to it), from a white and the accents' colours (the lights' for the beams, the lenses' for the
-- lenses, as the heads pair them)
local function keyColour(key: string, accent: string?, white: Color3, colours: { [string]: Color3 }): Color3
	if accent and key == accent then
		return colours[accent]
	elseif accent then
		return white:Lerp(colours[accent], P.ClubLaserTone)
	end
	return white
end

-- the beams' colour sequences and the lenses' colours by key, made once
local beamSeqs, lensColours = {}, {}
local function beamSeq(key: string, accent: string?)
	local seq = beamSeqs[key]
	if not seq then
		seq = ColorSequence.new(keyColour(key, accent, cache.white, accentLight))
		beamSeqs[key] = seq
	end
	return seq
end
local CLUB_KEY = { Violet = "Club_Violet", Red = "Club_Red" }

-- a beam's colour by key, written on a change
local function colourBeam(e, key: string, accent: string?)
	if e.colour ~= key then
		e.colour = key
		e.beam.Color = beamSeq(key, accent)
	end
end

-- a laser unit's lens colour by its beams' key (brief 19 item 12: the lens follows its beams), the lens's own colour
-- for it as the heads' lenses take theirs, written on a change
local function colourLens(l, key: string, accent: string?)
	if l.colour ~= key then
		l.colour = key
		local col = lensColours[key]
		if not col then
			col = keyColour(key, accent, cache.lensWhite, accentLens)
			lensColours[key] = col
		end
		l.lens.Color = col
	end
end

-- a lit beam's transparency at level values L and lit step q, made once each and written every frame (so a ClubRig
-- without the hook, which rewrites it only when its own fan moves, never leaves its value showing)
local seqs = {}
local function seq(L, q)
	local byStep = seqs[L]
	if not byStep then
		byStep = {}
		seqs[L] = byStep
	end
	local s = byStep[q]
	if not s then
		s = NumberSequence.new(1 - (1 - L.LaserT) * q)
		byStep[q] = s
	end
	return s
end

-- the loop, and with writeAll the lasers, for this frame's state
local writeAll, writeOver = false, false
local accentDirty = true
local function write()
	local c = cache
	if not (c and rig and rig.Parent and P) then
		return
	end
	ownedLoop = true
	local steps, accent = P.ColorSteps, state.accent
	local L = state.L
	local fixtures = L and L.fixtures or P.clubFixtures
	-- the wash's accent, through ClubRig's hook. ClubRig takes a new one on its next frame, or this one, whichever
	-- order the two run in, so for the frame the accent is handed over this script's own fixtures show white: the old
	-- and the new accent never show together
	local wash = fixtures.Wash and accent or nil
	if wash ~= washAccent then
		washAccent = wash
		rig:SetAttribute(P.AccentAttr, wash and accentLight[wash])
		rig:SetAttribute(P.AccentLensAttr, wash and accentLens[wash])
		accent = nil
	end
	-- the loop: HaloShow's glow, its accent share toward the room's accent (none where the halo takes no accent)
	local haloAccent = fixtures.Halo == true
	for _, e in c.loop do
		local g, share = HaloShow.glow(state, haloP, e.u, e.i, e.ring)
		e.part.Transparency = c.dim * (1 - g * e.scale)
		local step = haloAccent and accent and math.round((share or 0) * steps) or 0
		if step ~= e.step or (step > 0 and accent ~= e.accent) then
			e.step, e.accent = step, accent
			e.part.Color = tint(e, accent, step, steps)
		end
	end
	for _, e in c.lights do
		local g, share = HaloShow.glow(state, haloP, e.u, e.i, CORONA)
		e.light.Brightness = c.coronaBright * c.coronaGlow * g
		local step = haloAccent and accent and math.round((share or 0) * steps) or 0
		if step ~= e.step or (step > 0 and accent ~= e.accent) then
			e.step, e.accent = step, accent
			e.light.Color = tint(e, accent, step, steps)
		end
	end
	if not writeAll then
		-- Club: the lasers stay ClubRig's but for their colour (Rave_ClubLaserColor)
		if P.ClubLaserColor ~= "Blue" then
			local toned = P.ClubLaserColor == "Accent" and accent or nil
			local key = toned and CLUB_KEY[toned] or "White"
			for _, l in c.lasers do
				for _, e in l.beams do
					colourBeam(e, key, toned)
				end
				colourLens(l, key, toned)
			end
		end
		return
	end
	ownedLasers, overLasers = true, writeOver
	ClubRave.lasers(state, P, c.lasers[1] and #c.lasers[1].beams or 0)
	-- the lasers: the fan full, swept and tilted on the beat
	-- a beam's yaw of 1 is the fan's half and the level's sweep either side of the unit's aim (Kit keeps it inside a
	-- quarter turn); its tilt runs from LaserRise to LaserTilt, never down
	local span = c.laserFan / 2 + c.laserSweep * L.SweepScale
	table.clear(c.exclude)
	table.insert(c.exclude, c.lasersModel or script)
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(c.exclude, p.Character)
		end
	end
	c.rays.FilterDescendantsInstances = c.exclude
	for i, l in c.lasers do
		local n = #l.beams
		local o = l.origin and l.origin.Position or Vector3.zero
		local cf = l.lens.CFrame
		local from = cf * o
		local safe = from.Y >= c.laserMinY
		-- the lens follows its beams: lit as its brightest lit beam; in the accent while any lit beam takes it (with none
		-- lit, while any beam does), else white
		local lit, toned, anyToned = 0, false, false
		for k, e in l.beams do
			local g, yaw, tilt, accented = ClubRave.beam(state, i, k, n)
			local q = safe and math.round(g * c.steps) / c.steps or 0
			if accented and accent and L.fixtures.Lasers then
				colourBeam(e, accent, accent)
				toned, anyToned = toned or q > 0, true
			else
				colourBeam(e, "White", nil)
			end
			lit = math.max(lit, q)
			e.beam.Enabled = q > 0
			if q > 0 then
				local phi = span * math.clamp(yaw, -1, 1)
				local pitch = c.laserRise + (c.laserTilt - c.laserRise) * math.clamp(tilt, 0, 1)
				local dir = Vector3.new(math.cos(pitch) * math.cos(phi), math.sin(pitch), -math.cos(pitch) * math.sin(phi))
				local hit = workspace:Raycast(from, cf:VectorToWorldSpace(dir) * c.laserMax, c.rays)
				e.target.Position = o + dir * (hit and (hit.Position - from).Magnitude or c.laserMax)
				e.beam.Transparency = seq(L, q)
				e.beam.Brightness = L.LaserBrightness
				e.beam.Width0, e.beam.Width1 = e.w0 * L.LaserWidth, e.w1 * L.LaserWidth
			end
		end
		l.lens.Transparency = c.dim * (1 - lit)
		local keyed = if lit > 0 then toned else anyToned
		colourLens(l, keyed and accent or "White", keyed and accent or nil)
	end
end

-- the haze machines' puff on a drop (brief 18 item 50; ClubLife's RaveHaze_ values, Kit.ClubLife.Rave.Haze): each machine
-- streamed in blows ClubLife's RaveHaze_Burst puffs (PeakBurst times as many on a peak drop) from a copy of the pit's
-- haze emitter on its nozzle, out along its aim, in the haze's colour now (the room's accent toned toward white, as
-- ClubRig's hook shows it) at the haze's brightness and LightEmission now
local function puff(peak: boolean)
	local c = cache
	if not (c and c.haze and life) then
		return
	end
	local function h(name)
		return life:GetAttribute("RaveHaze_" .. name)
	end
	local count = h("Burst") * (peak and h("PeakBurst") or 1)
	local accent = state.accent and accentLight[state.accent]
	local color = ColorSequence.new(accent and c.white:Lerp(accent, h("Tone")) or c.haze.Color.Keypoints[1].Value)
	for src, e in machines do
		if not src:IsDescendantOf(workspace) then
			machines[src] = nil
			continue
		end
		if not e then
			e = c.haze:Clone()
			e.Name, e.Rate = "Puff", 0
			e.Shape = Enum.ParticleEmitterShape.Box
			e.EmissionDirection = src.EmissionDirection
			e.Parent = src.Parent
			machines[src] = e
		end
		local size = c.haze.Size.Keypoints[1].Value
		e.Speed = NumberRange.new(h("PuffSpeed") / 2, h("PuffSpeed"))
		e.Drag = h("PuffDrag")
		e.SpreadAngle = Vector2.new(h("PuffSpread"), h("PuffSpread"))
		e.Size = NumberSequence.new(size, size * h("PuffGrow"))
		e.Color, e.Brightness, e.LightEmission = color, c.haze.Brightness, h("Emission")
		e:Emit(count)
	end
end

RunService.RenderStepped:Connect(function(dt)
	clock += dt
	local now = ReplicatedStorage:FindFirstChild("ClubLife")
	if now ~= life then
		life, dirty = now, true
		if lifeConn then
			lifeConn:Disconnect()
		end
		lifeConn = life and life.AttributeChanged:Connect(function()
			dirty = true
		end)
	end
	if dirty and life then
		local attrs = life:GetAttributes()
		P = ClubRave.params(attrs)
		haloP = P and HaloShow.params(attrs)
		table.clear(seqs)
		table.clear(beamSeqs)
		table.clear(lensColours)
		accentDirty = true
		dirty = false
	end
	if rig and not rig.Parent then
		rig, cache = nil, nil
	end
	if rig and not cache and rig:FindFirstChild("ClubRig") then
		cache = build(rig)
		table.clear(beamSeqs)
		table.clear(lensColours)
		accentDirty = true
	end
	local music = cache and cache.script:FindFirstChild("Music") and cache.script.Music.Value
	if not (cache and P and haloP and life and music) then
		release()
		return
	end
	-- the level
	local track = music:GetAttribute("Track")
	local sky = ReplicatedStorage:FindFirstChild(SKY_SYNC)
	local calmName = life:GetAttribute("ReduceMotion")
	local calm = calmName ~= nil and player:GetAttribute(calmName) == true
	level = ClubRave.level(track, P.hard, sky ~= nil and sky:GetAttribute(SKY_EVENT) == true, rig:GetAttribute("Cue"),
		calm)
	local scope = ClubRave.scope(level, P)
	if scope ~= asking then
		asking, asked = scope, 0
		rig:SetAttribute(P.Own, scope or false)
	end
	asked += dt
	local mode = ClubRave.drive(scope, rig:GetAttribute(P.Yield), asked, P.HookWait, P)
	-- what may stay this script's: the scope asked, while ClubRig answers it or the answer is awaited
	local holding = mode ~= "none"
	handBack(holding, holding and scope == P.OwnAll)
	-- the clock (kept through Normal, so a level change lands on the beat)
	local map = track and life:GetAttribute("CueMap_" .. track)
	if not onsets or track ~= cueTrack or map ~= cueMap then
		cueTrack, cueMap = track, map
		cues = ClubCues.parse(map)
		anchor = ClubRave.anchor(cues)
		onsets, lastDropAt, detDrops, detDropAt = ClubRave.newOnsets(P.NominalBeat), nil, nil, nil
	end
	local env = rig:GetAttribute("Beat") or 0
	if env >= 1 and lastEnv < 1 then
		ClubRave.onset(onsets, clock, P.OnsetSlowest, cache.fastest)
	end
	lastEnv = env
	local bpm = track and life:GetAttribute(TEMPO .. track)
	local pos = music.TimePosition
	-- a seek (the set's TimePosition jumping more than a beat off its run): the onset clock starts a phrase there (the
	-- tempo grid and the sections follow the position by themselves)
	local jumped = lastPos ~= nil and math.abs(pos - lastPos - dt * music.PlaybackSpeed) > onsets.len
	lastPos = pos
	local b, beatLen, base, phraseBase
	if bpm then
		beatLen = ClubRave.tempoBeat(bpm, 1 / cache.fastest)
		b, base, phraseBase = (pos - anchor) / beatLen, 0, 0
	else
		beatLen = onsets.len
		b, base, phraseBase = ClubRave.onsetBeats(onsets, clock), onsets.base, onsets.phrases
	end
	-- the sections: the cue map's, else the detector's; on the onset clock each drop starts a phrase
	if #cues > 0 then
		ClubRave.section(sec, cues, pos, beatLen, P.RampBeats)
		-- the lasers' section, on the half-beat grid: every laser start and stop falls on it
		ClubRave.section(lsec, cues, pos - (b * 2 % 1) / 2 * beatLen, beatLen, P.RampBeats)
	else
		local drops = rig:GetAttribute("Drop") or 0
		if detDrops and drops > detDrops then
			detDropAt = clock
		end
		detDrops = drops
		ClubRave.detected(sec, clock, detDropAt, rig:GetAttribute("Burst") == true, beatLen)
		-- the lasers take the detector's section at each half-beat only
		if math.floor(b * 2) ~= lastHalf then
			lastHalf = math.floor(b * 2)
			lsec.section, lsec.dropAge, lsec.buildProgress, lsec.peak = sec.section, sec.dropAge, sec.buildProgress, sec.peak
		end
	end
	-- a drop's start (not a seek into one): the haze machines puff, at Club, Rave and Event only
	local newDrop = sec.dropAt ~= nil and sec.dropAt ~= lastDropAt and not jumped
	if sec.dropAt ~= lastDropAt or jumped then
		lastDropAt = sec.dropAt
		if (sec.dropAt or jumped) and not bpm then
			ClubRave.reanchor(onsets, clock, P.PhraseBeats)
			base, phraseBase = onsets.base, onsets.phrases
		end
	end
	if mode ~= "own" and mode ~= "over" then
		cones(false)
		return
	end
	-- the special moment now or within its lead (its heads moving in black before the drop), the latest of the map's and
	-- a forced one, and the beats into it (negative in the lead)
	local C = P.cones
	local event = level == ClubRave.EVENT
	if cues ~= momentCues or event ~= momentEvent then
		momentCues, momentEvent = cues, event
		moments = ClubRave.moments(cues, event, C, (C.MomentPhrases * P.PhraseBeats + C.MomentEaseBeats) * beatLen)
	end
	local lead = ClubRave.momentLead(C) * beatLen
	local force = player:GetAttribute(C.MomentForce)
	if force ~= forceLast then
		forceLast = force
		forced = ClubRave.MOMENT_SHAPES[force] and { t = pos + lead, shape = force } or nil
	end
	local m = ClubRave.momentAt(moments, pos + lead)
	if forced and pos + lead >= forced.t and (not m or forced.t >= m.t) then
		m = forced
	end
	momentAge, momentShape = m and (pos - m.t) / beatLen, m and m.shape
	if accentDirty then
		accents()
		accentDirty = false
	end
	local breath = cache.glowMin + (1 - cache.glowMin) * (rig:GetAttribute("Swell") or 0)
	ClubRave.frame(state, P, level, b, beatLen, sec, breath, base, phraseBase, lsec)
	if newDrop then
		puff(sec.peak)
	end
	writeAll, writeOver = scope == P.OwnAll, mode == "over"
	-- the cones, through ClubRig's hook (a ClubRig without it never reads them)
	cones(mode == "own")
	-- the beat flashes, through ClubRig (one with the hook), under Rave_OwnAll only
	if mode == "own" then
		if writeAll then
			if state.flashKey and (state.flashKey ~= flashKey or sec.dropAt ~= flashDrop) then
				flashUntil = clock + cache.flashOn
			end
			flashKey, flashDrop = state.flashKey, sec.dropAt
			-- the flag carries the level's FlashBoost while on (false while off)
			local on = clock < flashUntil and state.L.FlashBoost
			if on ~= flashing then
				flashing = on
				rig:SetAttribute(P.Flash, on)
			end
		end
		write()
	else
		task.defer(write)
	end
end)
