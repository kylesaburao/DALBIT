-- ECLIPSE's rave (brief 18 item 21, README "ECLIPSE rave"), on each client: at the Rave and Event levels it fires the
-- lasers beam by beam on the beat, wider and faster than the club show, and runs the overhead loop's patterns (the
-- halo's two glow lines and the corona, HaloShow), and it flashes the heads and strobes on the beat through ClubRig.
-- At Normal (a club track on a normal night, a staff cue other than Music, or the player's reduce motion on) it writes
-- nothing and ClubRig's show runs as it is. The pure half (the levels, the clock, the sections, the laser patterns) is
-- ClubRave's; the loop's patterns are HaloShow's.
-- The level: Event while ReplicatedStorage.SkySync's Event is on (the staff's event mode), Rave while the club set's
-- Track is one of the hard tracks (ClubLife's Rave_Hard), else Normal.
-- Ownership: at Rave and Event it sets the rig attribute ClubLife's Rave_Own names (on this client only); a ClubRig
-- with the rave hook then leaves the lasers, the halo's glow and the corona to this script and answers on the one
-- Rave_Yield names, and only then does this script write them ("own"), so the two never write one property in the same
-- frame; it flashes the heads and strobes by setting the one Rave_Flash names to the level's FlashBoost for FlashOn
-- seconds on each flash beat (ClubRig keeps FlashMaxRate and lights those flashes FlashBoost times as bright). With no answer after Rave_HookWait seconds (a ClubRig without the hook) it writes the
-- lasers and the loop after ClubRig each frame instead ("over"): deferred from its RenderStepped handler, so they run
-- once every RenderStepped handler has, before the frame renders; no beat flashes then. Back at Normal it puts the
-- beams' widths and transparency back as built and stops asking; ClubRig takes them again on its next frame.
-- The clock: a track with a published tempo (ClubLife's Tempo_<key>, BPM) runs on a beat grid anchored on its cue
-- map's first drop (the track's start with no drop in the map), beats = (TimePosition - anchor) * BPM / 60; any other
-- runs on ClubRig's Beat onsets (the rig's Beat reaching 1), the beat's length the last onset gap (Rave_NominalBeat
-- until there is one), re-anchored on each drop. A phrase is Rave_PhraseBeats beats. A beat faster than ClubRig's
-- FlashMaxRate is counted half time (ClubRave.tempoBeat, ClubRave.onset), so every once-a-beat flash keeps the cap. The sections come from the track's
-- cue map (ClubLife's CueMap_<key>, ClubCues.parse, a drop's peak flag where the map carries one) against the set's
-- TimePosition, else from ClubRig's detector (its Drop count and Burst). While the player carries PausedAt the music's
-- TimePosition holds, so the grid and the sections hold too.
-- The lasers keep the club show's rules (DECISIONS "ECLIPSE detail" 10b): the fan tilts between LaserRise and
-- LaserTilt above level, never down; each lit beam ends where a ray along it hits (characters and the lasers
-- excluded), at most LaserMax; an emitter whose lens stands under LaserMinY stays dark. Each beam's transparency
-- moves in BeamFadeSteps steps, each step's NumberSequence made once per level.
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
				scale = name == CORONA and c.coronaGlow or 1 })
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
			table.insert(c.lights, { light = l, u = around(l.Parent.Position), i = #c.lights + 1 })
		end
	end
	-- the lasers in name order, each beam by its Target's Index, with its width as built
	local lasers = m:FindFirstChild("Lasers")
	local models = lasers and lasers:GetChildren() or {}
	table.sort(models, function(p, q)
		return p.Name < q.Name
	end)
	for _, lm in models do
		local lens = lm:FindFirstChild("Lens")
		if lens then
			local l = { lens = lens, origin = lens:FindFirstChild("Origin"), beams = {} }
			for _, b in lens:GetChildren() do
				local k = b:IsA("Beam") and b.Attachment1 and b.Attachment1:GetAttribute("Index")
				if k then
					l.beams[k] = { beam = b, target = b.Attachment1, w0 = b.Width0, w1 = b.Width1 }
				end
			end
			table.insert(c.lasers, l)
		end
	end
	c.lasersModel = lasers
	return c
end

local function take(inst)
	local m = inst.Parent
	if inst.Name == "ClubRig" and m and m:IsA("Model") and m.Name == "Rig" then
		rig, cache = m, nil
	end
end
for _, d in building:GetDescendants() do
	take(d)
end
building.DescendantAdded:Connect(take)

-- the rave's values, read again whenever ClubLife's attributes change (or ClubLife is replaced)
local life, P, haloP, dirty = nil, nil, nil, true
local lifeConn = nil

-- the frame's state: the clock, the asking, the sections, the flash
local clock, asked, asking, owned = 0, 0, false, false
local state, sec = {}, ClubRave.newSection()
local onsets, lastEnv = nil, 0
local cueTrack, cueMap, cues, anchor = nil, nil, {}, 0
local lastDropAt, detDrops, detDropAt = nil, nil, nil
local flashUntil, flashKey, flashDrop, flashing = -math.huge, nil, nil, false
local level = ClubRave.NORMAL

-- back to the build's widths and the club show's beam transparency, and stop asking
local function release()
	if cache and owned then
		local rest = NumberSequence.new(cache.laserT)
		for _, l in cache.lasers do
			for _, e in l.beams do
				e.beam.Width0, e.beam.Width1 = e.w0, e.w1
				e.beam.Transparency = rest
			end
		end
	end
	owned = false
	if rig and P then
		if asking then
			rig:SetAttribute(P.Own, false)
		end
		if flashing then
			rig:SetAttribute(P.Flash, false)
		end
	end
	asking, flashing = false, false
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

-- the lasers and the loop for this frame's state
local function write()
	local c = cache
	if not (c and rig and rig.Parent and P) then
		return
	end
	owned = true
	local L = state.L
	-- the loop
	for _, e in c.loop do
		local g = HaloShow.glow(state, haloP, e.u, e.i, e.ring)
		e.part.Transparency = c.dim * (1 - g * e.scale)
	end
	for _, e in c.lights do
		e.light.Brightness = c.coronaBright * c.coronaGlow * HaloShow.glow(state, haloP, e.u, e.i, CORONA)
	end
	-- the lasers: the fan full, swept and tilted on the beat
	local pitch = c.laserRise + (c.laserTilt - c.laserRise) * state.tilt
	local sweep = c.laserSweep * L.SweepScale * state.sweep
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
		for k, e in l.beams do
			local g = safe and ClubRave.beam(state, i, k, n) or 0
			local q = math.round(g * c.steps) / c.steps
			e.beam.Enabled = q > 0
			if q > 0 then
				local phi = c.laserFan * (k - 1) / math.max(n - 1, 1) - c.laserFan / 2 + sweep
				local dir = Vector3.new(math.cos(pitch) * math.cos(phi), math.sin(pitch), -math.cos(pitch) * math.sin(phi))
				local hit = workspace:Raycast(from, cf:VectorToWorldSpace(dir) * c.laserMax, c.rays)
				e.target.Position = o + dir * (hit and (hit.Position - from).Magnitude or c.laserMax)
				e.beam.Transparency = seq(L, q)
				e.beam.Brightness = L.LaserBrightness
				e.beam.Width0, e.beam.Width1 = e.w0 * L.LaserWidth, e.w1 * L.LaserWidth
			end
		end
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
		dirty = false
	end
	if rig and not rig.Parent then
		rig, cache = nil, nil
	end
	if rig and not cache and rig:FindFirstChild("ClubRig") then
		cache = build(rig)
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
	asked = level == ClubRave.NORMAL and 0 or asked + dt
	local ask, mode = ClubRave.drive(level, rig:GetAttribute(P.Yield) == true, asked, P.HookWait)
	if not ask then
		release()
	elseif not asking then
		asking = true
		rig:SetAttribute(P.Own, true)
	end
	-- the clock (kept through Normal, so a level change lands on the beat)
	local map = track and life:GetAttribute("CueMap_" .. track)
	if track ~= cueTrack or map ~= cueMap then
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
	else
		local drops = rig:GetAttribute("Drop") or 0
		if detDrops and drops > detDrops then
			detDropAt = clock
		end
		detDrops = drops
		ClubRave.detected(sec, clock, detDropAt, rig:GetAttribute("Burst") == true, beatLen)
	end
	if sec.dropAt ~= lastDropAt then
		lastDropAt = sec.dropAt
		if sec.dropAt and not bpm then
			ClubRave.reanchor(onsets, clock, P.PhraseBeats)
			base, phraseBase = onsets.base, onsets.phrases
		end
	end
	if mode ~= "own" and mode ~= "over" then
		return
	end
	local breath = cache.glowMin + (1 - cache.glowMin) * (rig:GetAttribute("Swell") or 0)
	ClubRave.frame(state, P, level, b, beatLen, sec, breath, base, phraseBase)
	-- the beat flashes, through ClubRig (one with the hook)
	if mode == "own" then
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
		write()
	else
		task.defer(write)
	end
end)
