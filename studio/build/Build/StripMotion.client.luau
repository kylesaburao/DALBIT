-- ECLIPSE strip motion (DECISIONS F14; the kinetic waves, phase 5c1), on each client, driven by the club's
-- music. The overhead LED lines in this model loop chase -> strobe -> pulse forever, each mode for Mode
-- seconds, white only. Chase: one line on at a time from west to east, the next every Step; strobe: all on for
-- Strobe, then off for as long; pulse: all breathe on and off once every Pulse. The music sets how bright "on"
-- is: an AudioAnalyzer wired off the set's AudioPlayer (ObjectValue Music) reads its level before distance and
-- muffling, so every player sees the same beat; the level over its running peak (falling by PeakFall per
-- second) scales an on line from dim to lit, and its SurfaceLight from off to LitBrightness. An off line is Dim
-- transparent, its light off. While the level stays under Quiet (no music), on lines are fully lit.
-- A wave line (a Model built by Club.waveLine) is a chain of bars, its light on a still carrier: a sine wave
-- WaveLength long rolls along it at Roll studs per second (its phase integrated over frame time, so it never
-- steps), each joint at Start + Step * k, at the wave's height over its phase Phase0 + PhaseStep * k; each bar
-- sits on the chord between its two joints. The amplitude runs from AmpIdle to AmpMax as the swell runs from
-- LevelLo to LevelHi: the level smoothed twice in turn, each over half of SwellTau seconds (from LevelLo, so
-- joining mid-set swells in), so the swell turns smoothly even when the level steps on a beat, and the bars
-- never kink. Every bar moves in one BulkMoveTo per frame. The halo's glow lines (ObjectValue Halo, parts named Glow) breathe with
-- the same swell, from GlowMin of full to full. A plain strip (a BasePart child) is a line of one still bar.
-- Values are attributes the build wrote on this script (Kit.Detail STRIP_*, WAVE_*, HALO_GLOW_MIN,
-- Kit.Light.Strip). Nothing it sets replicates. Template (RunContext Client, disabled): Build clones it into
-- the Eclipse zone's Strips model. Mirror of studio/build/Build/StripMotion.client.luau in the project folder.
local RunService = game:GetService("RunService")

local TURN = 2 * math.pi -- a full turn, in radians
local a = function(name)
	return script:GetAttribute(name)
end
local step, strobe, pulse, mode = a("Step"), a("Strobe"), a("Pulse"), a("Mode")
local dim, lit, fall, quiet = a("Dim"), a("LitBrightness"), a("PeakFall"), a("Quiet")
local ampIdle, ampMax, levelLo, levelHi = a("AmpIdle"), a("AmpMax"), a("LevelLo"), a("LevelHi")
local swellTau, roll, waveLength, glowMin = a("SwellTau"), a("Roll"), a("WaveLength"), a("GlowMin")

local lines = {}
for _, c in script.Parent:GetChildren() do
	if c:IsA("BasePart") then
		table.insert(lines, { x = c.Position.X, bars = { c }, light = c:FindFirstChildOfClass("SurfaceLight") })
	elseif c:IsA("Model") and c:GetAttribute("PhaseStep") then
		local bars = {}
		for _, p in c:GetChildren() do
			if p:IsA("BasePart") and p:GetAttribute("Index") then
				bars[p:GetAttribute("Index")] = p
			end
		end
		local start = c:GetAttribute("Start")
		table.insert(lines, {
			x = start.X, bars = bars, light = c:FindFirstChildWhichIsA("SurfaceLight", true), start = start,
			step = c:GetAttribute("Step"), phase0 = c:GetAttribute("Phase0"), phaseStep = c:GetAttribute("PhaseStep"),
		})
	end
end
table.sort(lines, function(x, y)
	return x.x < y.x
end)

local analyzer = Instance.new("AudioAnalyzer")
analyzer.SpectrumEnabled = false
analyzer.Parent = script
local wire = Instance.new("Wire")
wire.SourceInstance = script.Music.Value
wire.TargetInstance = analyzer
wire.Parent = script

-- each mode: how on (0..1) line i is at time t into the mode
local modes = {
	function(t, i) -- chase
		return i == math.floor(t / step) % #lines + 1 and 1 or 0
	end,
	function(t) -- strobe
		return math.floor(t / strobe) % 2 == 0 and 1 or 0
	end,
	function(t) -- pulse: (1 - cos) / 2 runs 0 -> 1 -> 0 over one period
		return (1 - math.cos(TURN * t / pulse)) / 2
	end,
}

-- the halo's glow lines (the halo streams with the rig, so it may come later than this model)
local glows = {}
local function findGlows()
	local ref = script:FindFirstChild("Halo")
	if ref and ref.Value and #glows == 0 then
		for _, p in ref.Value:GetDescendants() do
			if p:IsA("BasePart") and p.Name == "Glow" then
				table.insert(glows, p)
			end
		end
	end
end

local start, peak, roll0 = os.clock(), 0, 0
local settle, swell = levelLo or 0, levelLo or 0
local parts, frames = {}, {}
RunService.RenderStepped:Connect(function(dt)
	local level = analyzer.RmsLevel
	peak = math.max(level, peak * (1 - fall) ^ dt)
	local beat = peak < quiet and 1 or level / peak
	local t = os.clock() - start
	-- the wave (when the build wrote its values): the swell, the amplitude it sets, and the roll's phase
	local lift = 0
	if ampIdle then
		local ease = 1 - math.exp(-dt / (swellTau / 2))
		settle += (level - settle) * ease
		swell += (settle - swell) * ease
		lift = math.clamp((swell - levelLo) / (levelHi - levelLo), 0, 1)
		local amp = ampIdle + (ampMax - ampIdle) * lift
		roll0 = (roll0 + TURN * roll * dt / waveLength) % TURN
		table.clear(parts)
		table.clear(frames)
		for _, l in lines do
			if l.step then
				local p = l.start + Vector3.yAxis * amp * math.sin(l.phase0 - roll0)
				for k, bar in l.bars do
					local q = l.start + l.step * k + Vector3.yAxis * amp * math.sin(l.phase0 + k * l.phaseStep - roll0)
					table.insert(parts, bar)
					table.insert(frames, CFrame.lookAt((p + q) / 2, q))
					p = q
				end
			end
		end
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	-- the lines' pattern
	local m = modes[math.floor(t / mode) % #modes + 1]
	for i, l in lines do
		local on = m(t % mode, i) * beat
		local tr = dim * (1 - on)
		if tr ~= l.tr then
			l.tr = tr
			for _, bar in l.bars do
				bar.Transparency = tr
			end
		end
		if l.light then
			l.light.Brightness = lit * on
		end
	end
	-- the halo's glow breathes with the swell
	findGlows()
	if glowMin then
		local glow = dim * (1 - (glowMin + (1 - glowMin) * lift))
		for _, p in glows do
			p.Transparency = glow
		end
	end
end)
