-- STAGE 2 TEST ONLY (brief 08 item 17, the colour wash): run with execute_luau in the CLIENT datamodel during
-- Play. Everything it makes or changes lives only in this Play run on this client; W.stop() removes it all, and
-- stopping Play discards the rest. It disables the live ClubRig, adds temporary copies of the proposed build
-- pieces (the Wash haze box and its emitter over the pit, each head lens's Origin/End attachments and Core/Glow
-- beams), sets the proposed attributes on the live ClubRig (b2's burst numbers too, in case the place's build
-- predates them), and runs the proposed ClubRig loop (generated from scratchpad/wash/new/ClubRig.client.luau).
-- Controls (_G.WashTest): .force = "wash" | "burst" | nil (natural); .mix = 0 (violet) | 1 (blue) | nil;
-- .camera({x,y,z}, {x,y,z}); .stop(). Reads: .natural (the natural burst now), .burstAt, .bursts, .open,
-- .colour, .frozen (whether the live ClubRig stopped writing).
local Players = game:GetService("Players")
if _G.WashTest and _G.WashTest.stop then
	_G.WashTest.stop()
end
local W = { made = {}, attrs = {}, lights = {}, bursts = 0, natural = false, open = 0 }
_G.WashTest = W
local rgb = Color3.fromRGB
-- the proposed values (scratchpad/wash/new/Kit.luau, Build.luau), test-only literals
local ATTR = {
	WashA = rgb(140, 80, 255), WashB = rgb(24, 64, 255), LensA = rgb(118, 64, 232), LensB = rgb(28, 58, 224),
	WashAngle = 100, WashRange = 13, WashLevel = 0.5, WashLens = 0.3, BurstAngle = 20, CoreTurn = 16, CoreSharp = 4,
	PhraseMin = 32, PhraseMax = 32, WashFade = 4, BeamT = 0.65, BeamGlowT = 0.88, BeamGlowW = 1.8, BeamCoreW = 1.5, HazeBurst = 0.5, BeamCapLength = 13, BeamFadeSteps = 50, BeamSoft = 0.5, BeamSwell = 0.4, BeamEase = 1.5, BeamClear = 6.5,
	LensR = 0.3, HazeBrightness = 2, ParBrightness = 1,
	-- b2's burst signal (8d4a38e)
	LaserFade = 0.75, LevelLo = 0.090, LevelHi = 0.215, BurstRatio = 1.05, BurstSwell = 0.72, BurstHold = 2.5, BurstCool = 4,
}
local HAZE = { lo = -2 + 4, hi = 13.509, floor = 0, dance = { 176, 134, 214, 206 }, club = { 146, 82, 236.7, 236.7 },
	vestibule = { 146, 156, 164, 184 }, density = 0.0125, rings = 2, fall = 0.5, life = 12, size = 8, t = 0.9,
	mistDensity = 0.0015, mistT = 0.96, mistBrightness = 0.5, white = rgb(222, 228, 236),
	fade = 0.25, drift = 0.3, spin = 6, texture = "rbxasset://textures/particles/smoke_main.dds" }
local PAR = { angles = { 67.5, 112.5, 247.5, 292.5 }, oval = { 195, 170, 15, 30 }, y = 12.55, r = 0.35, angle = 90, range = 18 }
local BEAM = { brightness = 4, pitFloor = -2 }

-- the player into the pit (a silhouette in the default view; the rig streams in round it)
local char = Players.LocalPlayer.Character or Players.LocalPlayer.CharacterAdded:Wait()
local root = char:WaitForChild("HumanoidRootPart")
root.CFrame = CFrame.lookAt(Vector3.new(192, BEAM.pitFloor + 3, -158), Vector3.new(168, BEAM.pitFloor + 3, -210))
local rigScript
for _ = 1, 100 do
	for _, d in workspace:GetDescendants() do
		if d.Name == "ClubRig" and d:IsA("BaseScript") and d.Parent and d.Parent:FindFirstChild("Heads") then
			rigScript = d
			break
		end
	end
	if rigScript then
		break
	end
	task.wait(0.1)
end
assert(rigScript, "WashTest: the club's Rig did not stream in")
local rig = rigScript.Parent

-- stop the live ClubRig and check it no longer writes (a head light's brightness and lens frame hold)
rigScript.Enabled = false
task.wait(0.1)
local probe = rig.Heads:GetChildren()[1]:FindFirstChild("Lens", true)
local probeLight = probe:FindFirstChildOfClass("SpotLight")
local b0, c0 = probeLight.Brightness, probe.CFrame
task.wait(0.5)
W.frozen = probeLight.Brightness == b0 and probe.CFrame == c0

-- attributes: the proposed ones set, the old values kept to restore
for k, v in ATTR do
	W.attrs[k] = { rigScript:GetAttribute(k) }
	rigScript:SetAttribute(k, v)
end

-- the heads' lights and lenses as they were, to restore
for _, h in rig.Heads:GetChildren() do
	local lens = h:FindFirstChild("Lens", true)
	local l = lens and lens:FindFirstChildOfClass("SpotLight")
	if l then
		table.insert(W.lights, { l, l.Brightness, l.Angle, l.Range, l.Color, lens, lens.Color, lens.Transparency })
	end
end

-- the haze (as Build's washHaze and Club.hazeBox): the pit's column, its rings and the white mist
local function hazeBox(name, r, z0, z1, rate, t, color, brightness, on)
	local box = Instance.new("Part")
	box.Name = "HazeWash"
	box.Size = Vector3.new(r[3] - r[1], z1 - z0, r[4] - r[2])
	box.CFrame = CFrame.new((r[1] + r[3]) / 2, (z0 + z1) / 2, -(r[2] + r[4]) / 2)
	box.Anchored, box.CanCollide, box.CanTouch, box.CanQuery, box.CastShadow = true, false, false, false, false
	box.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Rate = rate
	e.Lifetime = NumberRange.new(HAZE.life / 2, HAZE.life)
	e.Speed = NumberRange.new(0, HAZE.drift)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new(HAZE.size)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-HAZE.spin, HAZE.spin)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(HAZE.fade, t),
		NumberSequenceKeypoint.new(1 - HAZE.fade, t), NumberSequenceKeypoint.new(1, 1),
	})
	e.Color = ColorSequence.new(color)
	e.LightEmission, e.LightInfluence, e.Brightness = 1, 0, brightness
	e.Texture = HAZE.texture
	e.Enabled = on
	e.Parent = box
	box.Parent = W.wash
	return e
end
W.wash = Instance.new("Model")
W.wash.Name = "Wash"
do
	local dn, club, v, h = HAZE.dance, HAZE.club, HAZE.vestibule, HAZE.size / 2
	local zFloor, zTop = HAZE.floor + h, HAZE.hi
	local function area(r)
		return (r[3] - r[1]) * (r[4] - r[2])
	end
	local function wash(r, z0, k)
		local f = HAZE.fall ^ k
		hazeBox("Haze", r, z0, zTop, HAZE.density * f * area(r), 1 - (1 - HAZE.t) * f, ATTR.WashA, ATTR.HazeBrightness, false)
	end
	wash({ dn[1] + h, dn[2] + h, dn[3] - h, dn[4] - h }, HAZE.lo, 0)
	for k = 1, HAZE.rings do
		local i, o = HAZE.size * (k - 1), HAZE.size * k
		local a = { dn[1] - i, dn[2] - i, dn[3] + i, dn[4] + i }
		local b = { dn[1] - o, dn[2] - o, dn[3] + o, dn[4] + o }
		for _, r in { { b[1], a[4], b[3], b[4] }, { b[1], b[2], b[3], a[2] }, { b[1], a[2], a[1], a[4] },
			{ a[3], a[2], b[3], a[4] } } do
			wash(r, zFloor, k)
		end
	end
	local c = { club[1] + h, club[2] + h, club[3] - h, club[4] - h }
	local vx = v[3] + h
	W.mist = {}
	for _, r in {
		{ c[1], c[2], c[3], dn[2] }, { c[1], dn[4], c[3], c[4] }, { dn[3], dn[2], c[3], dn[4] },
		{ vx, dn[2], dn[1], dn[4] }, { c[1], dn[2], vx, v[2] - h }, { c[1], v[4] + h, vx, dn[4] },
	} do
		table.insert(W.mist, hazeBox("Mist", r, zFloor, zTop, HAZE.mistDensity * area(r), HAZE.mistT, HAZE.white,
			HAZE.mistBrightness, true))
	end
end
W.wash.Parent = rig
table.insert(W.made, W.wash)
-- the par cans (lights and lenses only; as Club.washPar)
do
	local pars = Instance.new("Model")
	pars.Name = "Pars"
	for i, deg in PAR.angles do
		local th = math.rad(deg)
		local m = Instance.new("Model")
		m.Name = "Par_" .. i
		local lens = Instance.new("Part")
		lens.Name = "Lens"
		lens.Shape = Enum.PartType.Cylinder
		lens.Size = Vector3.new(0.05, 2 * PAR.r, 2 * PAR.r)
		lens.CFrame = CFrame.new(PAR.oval[1] + PAR.oval[3] * math.cos(th), PAR.y, -(PAR.oval[2] + PAR.oval[4] * math.sin(th)))
			* CFrame.Angles(0, 0, -math.pi / 2)
		lens.Material = Enum.Material.Neon
		lens.Anchored, lens.CanCollide, lens.CanTouch, lens.CanQuery, lens.CastShadow = true, false, false, false, false
		local l = Instance.new("SpotLight")
		l.Name = "ClubPar"
		l.Face, l.Angle, l.Range, l.Brightness, l.Shadows = Enum.NormalId.Right, PAR.angle, PAR.range, ATTR.ParBrightness, false
		l.Parent = lens
		lens.Parent = m
		m.Parent = pars
	end
	pars.Parent = rig
	table.insert(W.made, pars)
end

-- each lens's beams (as Club.movingHead's headBeams)
for _, h in rig.Heads:GetChildren() do
	local lens = h:FindFirstChild("Lens", true)
	if lens and not lens:FindFirstChild("Core") then
		local face = lens.Size.X / 2
		local origin = Instance.new("Attachment")
		origin.Name = "Origin"
		origin.Position = Vector3.new(face, 0, 0)
		origin.Parent = lens
		local stop = Instance.new("Attachment")
		stop.Name = "End"
		stop.Position = Vector3.new(face + 6, 0, 0)
		stop.Parent = lens
		table.insert(W.made, origin)
		table.insert(W.made, stop)
		for _, spec in { { "Core", 1, ATTR.BeamT }, { "Glow", ATTR.BeamGlowW, ATTR.BeamGlowT } } do
			local beam = Instance.new("Beam")
			beam.Name = spec[1]
			beam.Attachment0, beam.Attachment1 = origin, stop
			beam.Color = ColorSequence.new(ATTR.WashA)
			beam.Width0, beam.Width1 = 2 * ATTR.LensR * ATTR.BeamCoreW * spec[2], 2 * spec[2]
			beam.Transparency = NumberSequence.new(spec[3], 1)
			beam.LightEmission, beam.LightInfluence, beam.Brightness = 1, 0, BEAM.brightness
			beam.FaceCamera, beam.Segments, beam.Enabled = true, 1, false
			if spec[1] == "Glow" then
				beam.Texture, beam.TextureMode, beam.TextureLength = HAZE.texture, Enum.TextureMode.Stretch, 1
			end
			beam.Parent = lens
			table.insert(W.made, beam)
		end
	end
end

-- the camera held at a view each frame after the camera scripts (its type stays Custom: the MCP resets a changed type)
function W.camera(pos, look)
	W.view = pos and CFrame.lookAt(Vector3.new(pos[1], pos[2], pos[3]), Vector3.new(look[1], look[2], look[3])) or nil
end
game:GetService("RunService"):BindToRenderStep("WashTestCam", Enum.RenderPriority.Camera.Value + 1, function()
	if W.view then
		workspace.CurrentCamera.CFrame = W.view
	end
end)

function W.stop()
	if W.conn then
		W.conn:Disconnect()
		W.conn = nil
	end
	for i = #W.made, 1, -1 do
		W.made[i]:Destroy()
	end
	table.clear(W.made)
	for k, old in W.attrs do
		rigScript:SetAttribute(k, old[1])
	end
	for _, q in W.lights do
		q[1].Brightness, q[1].Angle, q[1].Range, q[1].Color = q[2], q[3], q[4], q[5]
		q[6].Color, q[6].Transparency = q[7], q[8]
	end
	game:GetService("RunService"):UnbindFromRenderStep("WashTestCam")
	rigScript.Enabled = true
	_G.WashTest = nil
	return "WashTest stopped and cleaned up"
end

-- the proposed ClubRig loop, run against the live rig
local script = rigScript
do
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

local panSpeed, tiltSpeed, speedMin = rad("PanSpeed"), rad("TiltSpeed"), a("SpeedMin")
local tiltMax, scanPeriod, scanRatio, spreadMin = rad("TiltMax"), a("ScanPeriod"), a("ScanRatio"), a("SpreadMin")
local vipPeriod, headMin, headFlash, headBright = a("VipPeriod"), a("HeadMin"), a("HeadFlash"), a("HeadBrightness")
local white, lensWhite = a("White"), a("LensWhite")
local washA, washB, lensA, lensB = a("WashA"), a("WashB"), a("LensA"), a("LensB")
local washAngle, washRange, washLevel, washLens = a("WashAngle"), a("WashRange"), a("WashLevel"), a("WashLens")
local burstAngle, coreTurn, coreSharp = a("BurstAngle"), a("CoreTurn"), a("CoreSharp")
local phraseMin, phraseMax, washFade = a("PhraseMin"), a("PhraseMax"), a("WashFade")
local beamT, beamGlowT, beamGlowW, beamClear = a("BeamT"), a("BeamGlowT"), a("BeamGlowW"), a("BeamClear")
local lensR, hazeBright, beamCoreW, hazeBurst = a("LensR"), a("HazeBrightness"), a("BeamCoreW"), a("HazeBurst")
local beamSoft, beamSwell, beamEase = a("BeamSoft"), a("BeamSwell"), a("BeamEase")
local parBright = a("ParBrightness")
local beamCapLen, beamSteps = a("BeamCapLength"), a("BeamFadeSteps")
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
		-- its burst beams (item 17): the lens's Origin and End attachments, the Core and Glow beams
		if e.lens then
			e.beamFrom, e.beamTo = e.lens:FindFirstChild("Origin"), e.lens:FindFirstChild("End")
			e.core, e.glowBeam = e.lens:FindFirstChild("Core"), e.lens:FindFirstChild("Glow")
			-- the shaft runs along the light's own face, in the lens's frame
			e.aim = Vector3.FromNormalId(e.light and e.light.Face or Enum.NormalId.Right)
		end
		for _, p in pan:GetDescendants() do
			if p:IsA("BasePart") then
				if p:IsDescendantOf(tilt) then
					table.insert(e.tiltParts, { p, tiltRest:ToObjectSpace(p:GetAttribute("WashTestRest") or p.CFrame) })
				else
					table.insert(e.panParts, { p, panRest:ToObjectSpace(p:GetAttribute("WashTestRest") or p.CFrame) })
				end
			end
		end
		table.insert(heads, e)
	end
end
table.sort(heads, function(p, q)
	return p.index < q.index
end)
-- each head's plan angle round the heads' middle (the halo's centre), for the wash's hot cores; its beams end
-- over the pit floor until it aims elsewhere
do
	local mid = Vector3.zero
	for _, e in heads do
		mid += e.origin / #heads
	end
	for _, e in heads do
		e.around = math.atan2(mid.Z - e.origin.Z, e.origin.X - mid.X)
		e.floorY = pitMin.Y + beamClear
	end
end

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

-- the wash's haze (item 17): every emitter named Haze in the Wash model (the column over the pit and its rings) with
-- its build rate, filled at once so joining mid-set needs no wait (the white mist, Mist, runs by itself)
local hazes = {}
local wash = rig:FindFirstChild("Wash")
if wash then
	for _, e in wash:GetDescendants() do
		if e:IsA("ParticleEmitter") and e.Name == "Haze" then
			table.insert(hazes, { e, e.Rate })
			e.Enabled = true
			e:Emit(math.round(e.Rate * e.Lifetime.Max))
		end
	end
end
-- the wash's par cans (item 17): each lens and its light
local pars = {}
for _, m in (rig:FindFirstChild("Pars") or script):GetChildren() do
	local lens = m:FindFirstChild("Lens")
	if lens then
		table.insert(pars, { lens, lens:FindFirstChildOfClass("SpotLight") })
	end
end

local analyzer = Instance.new("AudioAnalyzer")
analyzer.SpectrumEnabled = false
analyzer.Parent = script
local wire = Instance.new("Wire")
wire.SourceInstance = script.Music.Value
wire.TargetInstance = analyzer
wire.Parent = script
table.insert(W.made, analyzer)
table.insert(W.made, wire)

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
-- the wash's colour (item 17): washFrom to washTo (0 = washA .. 1 = washB) from fadeAt (t) over washFade; the
-- phrase's start (t); last frame's drop and burst; the colour and fade the beams and haze last took
local washFrom, washTo, fadeAt, phraseAt, wasDrop, wasBurst = 0, 0, -math.huge, nil, false, false
local washSeq, washLast = nil, nil
-- the head beams' level (0 .. 1), apart from the fan: they also show, softer, through the set's louder passages
local beamLvl = 0
-- a peak's burst runs until peakUntil
local peakUntil = -math.huge
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
local exclude = {}
local parts, frames = {}, {}

W.conn = RunService.RenderStepped:Connect(function(dt)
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
	W.lift = swellLift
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
	-- TEST: the natural burst's rising edge (os.clock), then the forced state
	if burst and not W.natural then
		W.burstAt, W.bursts = os.clock(), W.bursts + 1
	end
	W.natural = burst
	if W.force == "wash" or W.force == "soft" then
		burst, dropUntil, peakUntil = false, -math.huge, -math.huge
	elseif W.force == "burst" then
		burst = true
	end
	local down = cue == "Strobe" or (cue == "Music" and clock < dropUntil)
	if down and clock - lastFlash >= flashGap then
		lastFlash = clock
	end
	local flashing = down and clock - lastFlash < flashOn
	local off, hold = cue == "Off", cue == "Hold"
	local glow = off and 0 or (hold or cue == "Scan") and 1 or lvl
	-- the lasers' fan (moved up from the lasers: the heads' beams and wash open with it): dark under "Off"; under
	-- "Music" full through a burst, else dark; on under the other cues. It rises to full over a flash gap and
	-- falls over laserFade, each a linear ramp shown through a cosine ease, so it never flashes
	local fanOn = cue ~= "Music" or burst
	fan = off and 0 or approach(fan, fanOn and 1 or 0, dt / (fanOn and flashGap or laserFade))
	-- item 17: the burst's opening, eased as the lasers' fade is
	local open = (1 - math.cos(TURN / 2 * fan)) / 2
	-- the head beams' level: full with the fan (a burst, or a cue other than "Music"), beamSoft while the swell's lift
	-- is over beamSwell (the set's louder passages), else none; it rises to full over a flash gap and otherwise eases
	-- over beamEase, shown through a cosine ease, so it never flashes
	local beamTarget = off and 0 or fanOn and 1 or swellLift > beamSwell and beamSoft or 0
	beamLvl = approach(beamLvl, beamTarget, dt / (beamTarget == 1 and beamLvl < 1 and flashGap or beamEase))
	if W.force == "wash" then
		beamLvl = 0
	elseif W.force == "soft" then
		beamLvl = beamSoft
	end
	local shaft = (1 - math.cos(TURN / 2 * beamLvl)) / 2
	W.shaft = shaft
	-- the wash's breath with the swell (as the halo's glow)
	local breath = off and 0 or hold and 1 or glowMin + (1 - glowMin) * swellLift
	-- the wash's colour: under "Music" a drop's start cuts to the other colour; a burst's start once the colour has
	-- held phraseMin, or phraseMax with neither, crossfades to it over washFade
	phraseAt = phraseAt or t
	local dropping, bursting = clock < dropUntil, burst
	local mixNow = washFrom + (washTo - washFrom) * math.clamp((t - fadeAt) / washFade, 0, 1)
	if cue == "Music" then
		if dropping and not wasDrop then
			-- cut to the colour the room is not mostly in now
			washTo = mixNow < 1 / 2 and 1 or 0
			washFrom, fadeAt, phraseAt = washTo, -math.huge, t
		elseif (bursting and not wasBurst and t - phraseAt >= phraseMin) or t - phraseAt >= phraseMax then
			washFrom, washTo, fadeAt, phraseAt = mixNow, 1 - washTo, t, t
		end
	end
	wasDrop, wasBurst = dropping, bursting
	local mix = washFrom + (washTo - washFrom) * math.clamp((t - fadeAt) / washFade, 0, 1)
	mix = (1 - math.cos(TURN / 2 * mix)) / 2
	mix = W.mix or mix -- TEST: a forced colour (0 violet .. 1 blue)
	local washColor, lensColor = washA:Lerp(washB, mix), lensA:Lerp(lensB, mix)
	W.open, W.colour = open, mix
	if washColor ~= washLast then
		washLast, washSeq = washColor, ColorSequence.new(washColor)
	else
		washSeq = nil
	end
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
			-- the heads keep scanning through a drop and under "Strobe": they flash where they are
			local phase = TURN * (i - 1) / #heads
			local vip = e.vipLo and t % vipPeriod < vipPeriod / 2
			e.floorY = (vip and e.vipLo.Y or pitMin.Y) + beamClear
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
		-- item 17: at rest a wide, dim wash in the room's colour breathing with the swell, its lens at washLens but for
		-- the two hot cores; opening with the burst to the ClubHead pool on the level; drop flashes white
		local full = headMin + (1 - headMin) * glow
		local rest = washLevel * breath
		local on = off and 0 or down and (flashing and headFlash or 0) or rest + (full - rest) * open
		local hot = ((1 + math.cos(2 * (TURN * t / coreTurn - e.around))) / 2) ^ coreSharp
		local glint = (washLens + (1 - washLens) * hot) * breath
		local lit = off and 0 or down and (flashing and 1 or 0) or glint + (math.min(full, 1) - glint) * open
		local flash = down and flashing
		if e.light then
			e.light.Brightness = headBright * on
			e.light.Angle = washAngle + (burstAngle - washAngle) * open
			e.light.Range = washRange + (headRange - washRange) * open
			e.light.Color = flash and white or washColor
		end
		if e.lens then
			e.lens.Transparency = dim * (1 - lit)
			e.lens.Color = flash and lensWhite or lensColor
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	-- the heads' beams (item 17): at the beams' level (shaft); each runs along its light's aim to beamClear over the
	-- floor it aims at (at most its Range), as wide as the head's burst cone there, fading out at its end
	local beamsOn = shaft > 0 and not off
	local coneSpread = 2 * math.tan(math.rad(burstAngle) / 2)
	for _, e in heads do
		if e.core and e.glowBeam and e.beamFrom and e.beamTo then
			e.core.Enabled, e.glowBeam.Enabled = beamsOn, beamsOn
			if beamsOn then
				local cf = e.lens.CFrame
				local from, aim = cf * e.beamFrom.Position, cf:VectorToWorldSpace(e.aim)
				-- a shaft only runs downward: a head aimed level or up shows none
				local len = aim.Y < 0 and math.clamp((from.Y - e.floorY) / -aim.Y, 0, headRange) or 0
				e.core.Enabled, e.glowBeam.Enabled = len > 0, len > 0
				e.beamTo.Position = e.beamFrom.Position + e.aim * len
				-- a shaft widens with the cone up to beamCapLen, then stops widening and thins as capLen / len, so a long
				-- shallow shaft (a VIP sweep's) fades out instead of reading as a flat panel from below
				local w0 = 2 * lensR * beamCoreW
				local w1 = w0 + coneSpread * math.min(len, beamCapLen)
				e.core.Width0, e.core.Width1 = w0, w1
				e.glowBeam.Width0, e.glowBeam.Width1 = w0 * beamGlowW, w1 * beamGlowW
				-- its level in beamSteps steps: the transparency sequences are rebuilt only when it moves a step
				local thin = math.round(shaft * math.min(1, beamCapLen / math.max(len, beamCapLen)) * beamSteps) / beamSteps
				if thin ~= e.beamLevel then
					e.beamLevel = thin
					e.core.Transparency = NumberSequence.new(1 - (1 - beamT) * thin, 1)
					e.glowBeam.Transparency = NumberSequence.new(1 - (1 - beamGlowT) * thin, 1)
				end
				if e.beamColor ~= washColor then
					local seq = washSeq or ColorSequence.new(washColor)
					e.core.Color, e.glowBeam.Color, e.beamColor = seq, seq, washColor
				end
			end
		end
	end
	-- the wash's haze: on but under "Off", breathing with the swell in the room's colour; a burst lifts its glow and
	-- its puffs by hazeBurst at full
	for _, q in hazes do
		local haze = q[1]
		if off and haze.Enabled then
			haze:Clear()
		end
		haze.Enabled = not off
		haze.Brightness = hazeBright * breath * (1 + hazeBurst * open)
		haze.Rate = q[2] * (1 + hazeBurst * open)
		if washSeq then
			haze.Color = washSeq
		end
	end
	-- the par cans: the room's colour, breathing with the swell
	for _, q in pars do
		q[1].Transparency = dim * (1 - breath)
		q[1].Color = lensColor
		if q[2] then
			q[2].Brightness = parBright * breath
			q[2].Color = washColor
		end
	end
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
	-- the lasers: the fan from above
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
	local haloGlow = breath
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
end

return string.format("WashTest running: frozen=%s, heads=%d, emitters=%d", tostring(W.frozen), #W.lights, #W.wash:GetDescendants())
