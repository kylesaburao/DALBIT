-- ECLIPSE strip motion (DECISIONS F14, phase 5c1), on each client, driven by the club's music. The straight
-- LED strips in this model (its BasePart children) loop chase -> strobe -> pulse forever, each mode for Mode
-- seconds, white only. Chase: one strip on at a time from west to east, the next every Step; strobe: all on for
-- Strobe, then off for as long; pulse: all breathe on and off once every Pulse. The music sets how bright "on"
-- is: an AudioAnalyzer wired off the set's AudioPlayer (ObjectValue Music) reads its level before distance and
-- muffling, so every player sees the same beat; the level over its running peak (falling by PeakFall per
-- second) scales an on strip from dim to lit, and its SurfaceLight from off to LitBrightness. An off strip is
-- Dim transparent, its light off. While the level stays under Quiet (no music), on strips are fully lit.
-- Values are attributes the build wrote on this script (Kit.Detail STRIP_*, Kit.Light.Strip). Nothing it
-- sets replicates. Template (RunContext Client, disabled): Build clones it into a Strips model when ECLIPSE
-- has ceiling strips; none are built at present. Mirror of studio/build/Build/StripMotion.client.luau in the
-- project folder.
local RunService = game:GetService("RunService")

local TURN = 2 * math.pi -- a full turn, in radians
local a = function(name)
	return script:GetAttribute(name)
end
local step, strobe, pulse, mode = a("Step"), a("Strobe"), a("Pulse"), a("Mode")
local dim, lit, fall, quiet = a("Dim"), a("LitBrightness"), a("PeakFall"), a("Quiet")

local strips = {}
for _, c in script.Parent:GetChildren() do
	if c:IsA("BasePart") then
		table.insert(strips, { part = c, light = c:FindFirstChildOfClass("SurfaceLight") })
	end
end
table.sort(strips, function(p, q)
	return p.part.Position.X < q.part.Position.X
end)

local analyzer = Instance.new("AudioAnalyzer")
analyzer.SpectrumEnabled = false
analyzer.Parent = script
local wire = Instance.new("Wire")
wire.SourceInstance = script.Music.Value
wire.TargetInstance = analyzer
wire.Parent = script

-- each mode: how on (0..1) strip i is at time t into the mode
local modes = {
	function(t, i) -- chase
		return i == math.floor(t / step) % #strips + 1 and 1 or 0
	end,
	function(t) -- strobe
		return math.floor(t / strobe) % 2 == 0 and 1 or 0
	end,
	function(t) -- pulse: (1 - cos) / 2 runs 0 -> 1 -> 0 over one period
		return (1 - math.cos(TURN * t / pulse)) / 2
	end,
}

local start, peak = os.clock(), 0
RunService.RenderStepped:Connect(function(dt)
	local level = analyzer.RmsLevel
	peak = math.max(level, peak * (1 - fall) ^ dt)
	local beat = peak < quiet and 1 or level / peak
	local t = os.clock() - start
	local m = modes[math.floor(t / mode) % #modes + 1]
	for i, s in strips do
		local on = m(t % mode, i) * beat
		local tr = dim * (1 - on)
		if tr ~= s.tr then
			s.tr = tr
			s.part.Transparency = tr
		end
		if s.light then
			s.light.Brightness = lit * on
		end
	end
end)
