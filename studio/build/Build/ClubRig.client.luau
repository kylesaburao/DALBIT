-- ECLIPSE light rig motion (phase 5c1), on each client, driven by the club's music: the moving heads scan
-- the dance pit and the VIP ledge, snap straight down and flash on drops; the strobes fire on drops; every
-- other head runs a slow violet cycle; the LED wall and the console's LED face run their patterns, the
-- lasers fire on bursts and sweep and spread their fan, the north glass's lines chase and the light under the
-- flush door pulses, all with the music's level; the halo's glow lines breathe with the set's swell, and the
-- corona with the halo's glow.
-- The music: an AudioAnalyzer wired off the set's AudioPlayer (ObjectValue Music) reads its level before
-- distance and muffling. The level over its running peak (falling by
-- PeakFall per second; full while the level stays under Quiet, no music) is smoothed over LevelSmooth
-- seconds into `lvl` (0..1), which sets every light's brightness; over MotionSmooth seconds into `move`,
-- which sets the heads' and the lasers' speed and spread (so the motion follows the set's energy, not each
-- beat); and over LedSmooth seconds into the LED walls' level, which lifts them from LedBase toward LedPeak only
-- on peaks (over LedKnee). A drop: the level's DropFast average jumps over its DropSlow average by DropRatio (once the
-- script has run DropSlow seconds); then for DropTime seconds (and not again for DropCooldown) the heads
-- point straight down and flash with the strobes. A burst (`burst`, the club-wide signal): a drop, or a peak,
-- where the fast average is over the slow one by BurstRatio while the swell's lift (`swellLift`) is over
-- BurstSwell (the set's louder half; once the script has run DropSlow seconds); a peak holds for BurstHold
-- seconds, and no new peak starts until BurstCool seconds after that. Flashes come at most FlashMaxRate a
-- second (the user's cap for the strobes and the heads), each FlashOn seconds long.
-- The halo's glow (the parts named Glow in the rig's Halo model) follows the swell: the raw level smoothed
-- twice in turn, each over half of SwellTau seconds (from LevelLo, so joining mid-set swells in), so it
-- turns smoothly even when the level steps on a beat; as the swell runs from LevelLo to LevelHi the glow
-- rises from GlowMin of full to full. The corona (the rig's Corona model: its Glow parts and its lights)
-- glows at CoronaGlow of the halo's glow, its lights at CoronaBrightness scaled the same.
-- The lasers fire on bursts only: under "Music" the fan is dark at idle (no music) and between bursts, and
-- full through a burst; it rises over a flash gap (1 / FlashMaxRate, never a flash) and eases out over
-- LaserFade once the burst ends. While it is fully dark its
-- beams are disabled and nothing is raycast.
-- Cues: the rig model's Cue attribute (a string; phase 6 sets it on the server for DJ or staff control):
--   "Music"  (default, or unset) the above;
--   "Scan"   the heads scan at full speed and spread, steady; no drop flashes; the halo's glow (and the
--            corona's) on the swell; the lasers on;
--   "Strobe" the heads point down and flash with the strobes at FlashMaxRate, continuously; the lasers on;
--   "Hold"   the heads and lasers stop where they are; every light, the halo's glow and the corona, and the
--            lasers steady at full;
--   "Off"    every rig light, panel, line (the halo's glow and the corona too) and beam dark.
-- Motion runs on a frame-time clock that drifts toward workspace:GetServerTimeNow() over ClockResync seconds,
-- so every player sees about the same scan and a clock re-sync never steps it; the heads ease toward their
-- targets (HeadEase) under a speed cap per frame (dt), taking whichever of the two equivalent pan and tilt
-- pairs (pan a half turn round, tilt mirrored) is nearer, so a target passing under a head never whips the
-- yoke round. The VIP heads (the ones nearest the VIP ledge in plan, each with the part of the ledge it can
-- light as its VipLo and VipHi attributes) sweep that part for half of each VipPeriod, always in reach; a pit
-- scan target beyond a head's Range (HeadRange) comes in along the floor
-- toward the point under it, so every pool lands. The lasers tilt between LaserRise and LaserTilt above level (never down: no
-- beam toward the crowd), and each beam ends where a ray along it hits (characters and the lasers excluded), at most
-- LaserMax; an emitter whose lens stands under LaserMinY stays dark. Parts are anchored: the heads move by CFrame
-- from their rest pose (the Pan and Tilt models' Pivot attributes), which is what the server keeps.
-- Nothing it sets replicates. Values are attributes the build wrote on this script (Kit.Detail, Kit.Light,
-- the colours, and the pit and VIP boxes in world space). Template (RunContext Client, disabled): Build
-- clones it into the Eclipse zone's Rig model. Mirror of studio/build/Build/ClubRig.client.luau in the
-- project folder.
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local TURN = 2 * math.pi -- a full turn, in radians
local rig = script.Parent
local function a(name)
	return script:GetAttribute(name)
end
local function rad(name)
	return math.rad(a(name))
end

local panSpeed, tiltSpeed, snapSpeed, speedMin = rad("PanSpeed"), rad("TiltSpeed"), rad("SnapSpeed"), a("SpeedMin")
local tiltMax, scanPeriod, scanRatio, spreadMin = rad("TiltMax"), a("ScanPeriod"), a("ScanRatio"), a("SpreadMin")
local vipPeriod, headMin, headFlash, headBright = a("VipPeriod"), a("HeadMin"), a("HeadFlash"), a("HeadBrightness")
local uvCycle, uvEvery = a("UvCycle"), a("UvEvery")
local white, uv, lensWhite, lensUv = a("White"), a("Uv"), a("LensWhite"), a("LensUv")
local flashGap, flashOn, strobeBright = 1 / a("FlashMaxRate"), a("FlashOn"), a("StrobeBrightness")
local smooth, fall, quiet = a("LevelSmooth"), a("PeakFall"), a("Quiet")
local dropFast, dropSlow, dropRatio = a("DropFast"), a("DropSlow"), a("DropRatio")
local dropTime, dropCool = a("DropTime"), a("DropCooldown")
local dim, ledMode, ledWave, ledBright = a("Dim"), a("LedMode"), a("LedWave"), a("LedBrightness")
local laserFan, laserTilt, laserTiltPeriod = rad("LaserFan"), rad("LaserTilt"), a("LaserTiltPeriod")
local laserRise = rad("LaserRise")
local laserMax, laserMinY = a("LaserMax"), a("LaserMinY")
local laserSweep, laserPeriod = rad("LaserSweep"), a("LaserPeriod")
local moveSmooth, ledSmooth, headEase, resync = a("MotionSmooth"), a("LedSmooth"), a("HeadEase"), a("ClockResync")
local ledBase, ledPeak, ledKnee, headRange = a("LedBase"), a("LedPeak"), a("LedKnee"), a("HeadRange")
local glassChase, leakBright = a("GlassChase"), a("LeakBrightness")
local glowMin, levelLo, levelHi, swellTau = a("GlowMin"), a("LevelLo"), a("LevelHi"), a("SwellTau")
local coronaGlow, coronaBright = a("CoronaGlow"), a("CoronaBrightness")
local laserFade, laserT = a("LaserFade"), a("LaserT")
local burstRatio, burstSwell, burstHold, burstCool = a("BurstRatio"), a("BurstSwell"), a("BurstHold"), a("BurstCool")
local pitMin, pitMax = a("PitMin"), a("PitMax")

-- the heads: per head its parts' offsets from the Pan and Tilt pivots, its lens and light
local heads = {}
for _, h in rig.Heads:GetChildren() do
	local pan = h:FindFirstChild("Pan")
	local tilt = pan and pan:FindFirstChild("Tilt")
	if tilt then
		local panRest, tiltRest = pan:GetAttribute("Pivot"), tilt:GetAttribute("Pivot")
		local e = {
			index = tonumber(h.Name:match("%d+")) or #heads + 1, panRest = panRest,
			tiltOff = panRest:ToObjectSpace(tiltRest), origin = tiltRest.Position, panParts = {}, tiltParts = {},
			lens = tilt:FindFirstChild("Lens"), phi = 0, theta = 0, vipLo = h:GetAttribute("VipLo"),
			vipHi = h:GetAttribute("VipHi"),
		}
		e.light = e.lens and e.lens:FindFirstChildOfClass("SpotLight")
		for _, p in pan:GetDescendants() do
			if p:IsA("BasePart") then
				if p:IsDescendantOf(tilt) then
					table.insert(e.tiltParts, { p, tiltRest:ToObjectSpace(p.CFrame) })
				else
					table.insert(e.panParts, { p, panRest:ToObjectSpace(p.CFrame) })
				end
			end
		end
		table.insert(heads, e)
	end
end
table.sort(heads, function(p, q)
	return p.index < q.index
end)

local function lensesOf(container)
	local out = {}
	if container then
		for _, m in container:GetChildren() do
			local lens = m:FindFirstChild("Lens")
			if lens then
				table.insert(out, { part = lens, light = lens:FindFirstChildWhichIsA("Light"), beams = {}, targets = {} })
			end
		end
	end
	return out
end
local strobes = lensesOf(rig:FindFirstChild("Strobes"))
local lasers = lensesOf(rig:FindFirstChild("Lasers"))
for _, l in lasers do
	for _, c in l.part:GetChildren() do
		if c:IsA("Beam") then
			table.insert(l.beams, c)
		elseif c:IsA("Attachment") and c:GetAttribute("Index") then
			l.targets[c:GetAttribute("Index")] = c
		elseif c:IsA("Attachment") and c.Name == "Origin" then
			l.origin = c
		end
	end
end

-- LED walls: their panels with column and row
local walls = {}
for _, name in { "LedWall", "LedFace" } do
	local m = rig:FindFirstChild(name)
	if m then
		local w = { cols = m:GetAttribute("Cols"), rows = m:GetAttribute("Rows"), panels = {},
			light = m:FindFirstChild("LedBacking") and m.LedBacking:FindFirstChildWhichIsA("Light") }
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") and p:GetAttribute("Col") then
				table.insert(w.panels, { p, p:GetAttribute("Col"), p:GetAttribute("Row") })
			end
		end
		table.insert(walls, w)
	end
end

local lines, lineCount = {}, 1
local glass = rig:FindFirstChild("GlassLines")
if glass then
	for _, p in glass:GetChildren() do
		if p:IsA("BasePart") and p:GetAttribute("Order") then
			table.insert(lines, { p, p:GetAttribute("Order") })
			lineCount = math.max(lineCount, p:GetAttribute("Order"))
		end
	end
end

-- the halo's glow lines
local glows = {}
local halo = rig:FindFirstChild("Halo")
if halo then
	for _, p in halo:GetDescendants() do
		if p:IsA("BasePart") and p.Name == "Glow" then
			table.insert(glows, p)
		end
	end
end

-- the corona's glow pieces and lights
local coronaGlows, coronaLights = {}, {}
local corona = rig:FindFirstChild("Corona")
if corona then
	for _, p in corona:GetDescendants() do
		if p:IsA("BasePart") and p.Name == "Glow" then
			table.insert(coronaGlows, p)
		elseif p:IsA("Light") then
			table.insert(coronaLights, p)
		end
	end
end

local analyzer = Instance.new("AudioAnalyzer")
analyzer.SpectrumEnabled = false
analyzer.Parent = script
local wire = Instance.new("Wire")
wire.SourceInstance = script.Music.Value
wire.TargetInstance = analyzer
wire.Parent = script

-- An angle wrapped into -half turn .. half turn.
local function wrap(x)
	return (x + TURN / 2) % TURN - TURN / 2
end

-- x moved toward target by at most step.
local function approach(x, target, step)
	return x + math.clamp(target - x, -step, step)
end

-- A head's scan target at time t in the box lo..hi (world), spread across `spread` of its half-size.
local function scan(lo, hi, t, phase, spread)
	local c, h = (lo + hi) / 2, (hi - lo) / 2
	return Vector3.new(c.X + h.X * spread * math.sin(TURN * t / scanPeriod + phase), lo.Y,
		c.Z + h.Z * spread * math.sin(TURN * t / (scanPeriod * scanRatio) + phase))
end

-- the LED wall patterns: how on (0..1) the panel at column col, row row of wall w is at time t
local ledPatterns = {
	function(t, col, row, w, glow) -- level bars, each column rising and falling in its own phase
		return (row - 1) / w.rows < glow * (1 + math.sin(TURN * t / ledWave + col)) / 2 and 1 or 0
	end,
	function(t, col, _, w, glow) -- a wave crossing the wall
		return glow * (1 + math.cos(TURN * (t / ledWave - col / w.cols))) / 2
	end,
	function(_, _, _, _, glow) -- the whole wall breathing with the music
		return glow
	end,
}

local peak, lvl, move, ledLvl, fast, slow = 0, 1, 1, 1, nil, nil
-- the lasers' fan: 0 (dark, the build's rest) .. 1 (full), and the beams' transparency it last set
local fan, fanT = 0, nil
local settle, swell = levelLo, levelLo
local clock, offset, lastFlash, dropUntil = 0, nil, -math.huge, -math.huge
-- a peak's burst runs until peakUntil
local peakUntil = -math.huge
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
local exclude = {}
local parts, frames = {}, {}

RunService.RenderStepped:Connect(function(dt)
	clock += dt
	local now = workspace:GetServerTimeNow()
	offset = offset or now - clock
	offset += (now - clock - offset) * (1 - math.exp(-dt / resync))
	local t = clock + offset
	local cue = rig:GetAttribute("Cue") or "Music"
	-- the music
	local level = analyzer.RmsLevel
	peak = math.max(level, peak * (1 - fall) ^ dt)
	local beat = peak < quiet and 1 or level / peak
	lvl += (beat - lvl) * (1 - math.exp(-dt / smooth))
	move += (beat - move) * (1 - math.exp(-dt / moveSmooth))
	ledLvl += (beat - ledLvl) * (1 - math.exp(-dt / ledSmooth))
	-- the swell: the raw level smoothed twice, each over half of swellTau, whatever the cue
	local swellEase = 1 - math.exp(-dt / (swellTau / 2))
	settle += (level - settle) * swellEase
	swell += (settle - swell) * swellEase
	-- how far the swell is through the set's range, levelLo to levelHi (0..1): the halo's glow and the bursts' gate
	local swellLift = math.clamp((swell - levelLo) / (levelHi - levelLo), 0, 1)
	-- both drop averages start at the first level heard, so joining mid-set is not a drop
	fast, slow = fast or level, slow or level
	fast += (level - fast) * (1 - math.exp(-dt / dropFast))
	slow += (level - slow) * (1 - math.exp(-dt / dropSlow))
	-- a drop may start once the slow average has settled (joining mid-set is not a drop) and after the cooldown
	local settled = clock > dropSlow and clock > dropUntil + dropCool
	if cue == "Music" and settled and slow > quiet and fast > slow * dropRatio then
		dropUntil = clock + dropTime
	end
	-- a peak may start once the slow average has settled and BurstCool after the last peak's burst ended
	local peakReady = clock > dropSlow and clock > peakUntil + burstCool
	if cue == "Music" and peakReady and fast > slow * burstRatio and swellLift > burstSwell then
		peakUntil = clock + burstHold
	end
	-- the burst: a drop or a peak (the lasers fire on it)
	local burst = clock < dropUntil or clock < peakUntil
	local down = cue == "Strobe" or (cue == "Music" and clock < dropUntil)
	if down and clock - lastFlash >= flashGap then
		lastFlash = clock
	end
	local flashing = down and clock - lastFlash < flashOn
	local off, hold = cue == "Off", cue == "Hold"
	local glow = off and 0 or (hold or cue == "Scan") and 1 or lvl
	-- the heads
	local steady = hold or cue == "Scan"
	local energy = off and 0 or steady and 1 or move
	local speed = steady and 1 or speedMin + (1 - speedMin) * move
	local spread = spreadMin + (1 - spreadMin) * energy
	local ease = 1 - math.exp(-dt / headEase)
	table.clear(parts)
	table.clear(frames)
	for i, e in heads do
		if not hold then
			if down then
				-- snap straight down at the snap speed; the pan stays where it is
				e.theta = approach(e.theta, 0, snapSpeed * dt)
			else
				local phase = TURN * (i - 1) / #heads
				local vip = e.vipLo and t % vipPeriod < vipPeriod / 2
				local target = vip and scan(e.vipLo, e.vipHi, t, phase, spread) or scan(pitMin, pitMax, t, phase, spread)
				-- a pit target beyond the light's Range comes in along the floor toward the point under the head,
				-- so its pool always lands (a VIP target is in reach by its box)
				local reach = target - e.origin
				local flat = Vector3.new(reach.X, 0, reach.Z)
				local reachFlat = math.sqrt(math.max(headRange * headRange - reach.Y * reach.Y, 0))
				if not vip and flat.Magnitude > reachFlat then
					target = e.origin + Vector3.new(0, reach.Y, 0) + flat.Unit * reachFlat
				end
				local d = e.panRest:VectorToObjectSpace(target - e.origin)
				local phi = math.atan2(-d.X, -d.Z)
				local theta = math.min(math.atan2(math.sqrt(d.X * d.X + d.Z * d.Z), -d.Y), tiltMax)
				-- the same aim with the pan a half turn round and the tilt mirrored: take the nearer
				local phi2 = wrap(phi + TURN / 2)
				if math.abs(wrap(phi2 - e.phi)) + math.abs(-theta - e.theta) < math.abs(wrap(phi - e.phi)) + math.abs(theta - e.theta) then
					phi, theta = phi2, -theta
				end
				local vp, vt = panSpeed * speed * dt, tiltSpeed * speed * dt
				e.phi = wrap(e.phi + math.clamp(wrap(phi - e.phi) * ease, -vp, vp))
				e.theta += math.clamp((theta - e.theta) * ease, -vt, vt)
			end
		end
		local panCF = e.panRest * CFrame.Angles(0, e.phi, 0)
		local tiltCF = panCF * e.tiltOff * CFrame.Angles(e.theta, 0, 0)
		for _, q in e.panParts do
			table.insert(parts, q[1])
			table.insert(frames, panCF * q[2])
		end
		for _, q in e.tiltParts do
			table.insert(parts, q[1])
			table.insert(frames, tiltCF * q[2])
		end
		local on = off and 0 or down and (flashing and headFlash or 0) or headMin + (1 - headMin) * glow
		if e.light then
			e.light.Brightness = headBright * on
		end
		if e.lens then
			e.lens.Transparency = dim * (1 - math.min(on, 1))
		end
		if e.index % uvEvery == 0 then
			local mix = (1 - math.cos(TURN * t / uvCycle)) / 2
			if e.light then
				e.light.Color = white:Lerp(uv, mix)
			end
			if e.lens then
				e.lens.Color = lensWhite:Lerp(lensUv, mix)
			end
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	-- the strobes
	for _, s in strobes do
		local lit = flashing and not off
		if s.light then
			s.light.Brightness = lit and strobeBright or 0
		end
		s.part.Transparency = lit and 0 or dim
	end
	-- the LED walls: their patterns in turn, LedMode seconds each
	local pattern = ledPatterns[math.floor(t / ledMode) % #ledPatterns + 1]
	-- the walls sit at LedBase and rise toward LedPeak only as the level passes LedKnee (a peak)
	local ledGlow = off and 0 or steady and 1 or ledLvl
	local lift = steady and ledPeak or ledBase + (ledPeak - ledBase) * math.clamp((ledGlow - ledKnee) / (1 - ledKnee), 0, 1)
	for _, w in walls do
		for _, q in w.panels do
			q[1].Transparency = dim * (1 - pattern(t, q[2], q[3], w, ledGlow) * lift)
		end
		if w.light then
			w.light.Brightness = ledBright * ledGlow * lift
		end
	end
	-- the lasers: dark under "Off"; under "Music" full through a burst, else dark; on under the other cues.
	-- The fan rises to full over a flash gap and falls over laserFade, each a linear ramp shown through a
	-- cosine ease, so it never flashes
	local fanOn = cue ~= "Music" or burst
	fan = off and 0 or approach(fan, fanOn and 1 or 0, dt / (fanOn and flashGap or laserFade))
	local tr = 1 - (1 - laserT) * (1 - math.cos(TURN / 2 * fan)) / 2
	local fade = tr ~= fanT and NumberSequence.new(tr)
	fanT = tr
	-- the fan sweeps either way of its aim, opens with the music and tilts between laserRise and laserTilt
	-- above level, never down; each beam ends where a ray along it hits, at most laserMax
	local pitch = laserRise + (laserTilt - laserRise) * (1 - math.cos(TURN * t / laserTiltPeriod)) / 2
	table.clear(exclude)
	table.insert(exclude, rig:FindFirstChild("Lasers") or script)
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	rays.FilterDescendantsInstances = exclude
	for _, l in lasers do
		local n = #l.targets
		local o = l.origin and l.origin.Position or Vector3.zero
		local from = l.part.CFrame * o
		local safe = from.Y >= laserMinY
		if not hold and safe and fan > 0 then
			local sweep = laserSweep * math.sin(TURN * t / laserPeriod)
			for k, target in l.targets do
				local phi = spread * (laserFan * (k - 1) / math.max(n - 1, 1) - laserFan / 2) + sweep
				local dir = Vector3.new(math.cos(pitch) * math.cos(phi), math.sin(pitch), -math.cos(pitch) * math.sin(phi))
				local hit = workspace:Raycast(from, l.part.CFrame:VectorToWorldSpace(dir) * laserMax, rays)
				target.Position = o + dir * (hit and (hit.Position - from).Magnitude or laserMax)
			end
		end
		for _, b in l.beams do
			b.Enabled = safe and fan > 0
			b.Brightness = headMin + (1 - headMin) * glow
			if fade then
				b.Transparency = fade
			end
		end
	end
	-- the north glass: a wave chasing along its lines
	for _, q in lines do
		local on = glow * (1 + math.cos(TURN * (t / glassChase - q[2] / lineCount))) / 2
		q[1].Transparency = dim * (1 - on)
	end
	-- the halo's glow: from glowMin of full to full as the swell runs from levelLo to levelHi
	local haloGlow = off and 0 or hold and 1 or glowMin + (1 - glowMin) * swellLift
	for _, p in glows do
		p.Transparency = dim * (1 - haloGlow)
	end
	-- the corona: coronaGlow of the halo's glow, its lights scaled the same
	local coronaOn = coronaGlow * haloGlow
	for _, p in coronaGlows do
		p.Transparency = dim * (1 - coronaOn)
	end
	for _, l in coronaLights do
		l.Brightness = coronaBright * coronaOn
	end
	-- the light under the flush door (it streams in with HWA, so it may not be here yet)
	local leak = script.Door.Value
	if leak then
		leak.Transparency = dim * (1 - glow)
		local light = leak:FindFirstChildWhichIsA("Light")
		if light then
			light.Brightness = leakBright * glow
		end
	end
end)
