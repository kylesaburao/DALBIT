-- ECLIPSE strip motion (DECISIONS F14): the overhead LED strips in this model loop chase ->
-- strobe -> pulse forever, each mode for STRIP_MODE seconds, white only: it changes nothing but
-- the strips' Transparency, between lit (0) and STRIP_DIM. Chase: one strip lit at a time from west
-- to east, the next every STRIP_STEP; strobe: all strips on for STRIP_STROBE, then dim for as long;
-- pulse: all strips breathe from lit to dim and back once every STRIP_PULSE. Timings come from
-- Kit.Detail. Template: Build clones it into the Eclipse zone's Strips model. Mirror of
-- studio/build/Build/StripMotion.server.luau in the project folder.
local Kit = require(game:GetService("ServerStorage").DalbitBuild.Kit)
local D = Kit.Detail

local TURN = 2 * math.pi -- a full turn, in radians

local strips = {}
for _, c in script.Parent:GetChildren() do
	if c:IsA("BasePart") then
		table.insert(strips, c)
	end
end
table.sort(strips, function(a, b)
	return a.Position.X < b.Position.X
end)

local function set(transparency)
	for i, s in strips do
		s.Transparency = transparency(i)
	end
end

local modes = {
	function(t) -- chase
		local lit = math.floor(t / D.STRIP_STEP) % #strips + 1
		set(function(i)
			return i == lit and 0 or D.STRIP_DIM
		end)
	end,
	function(t) -- strobe
		local on = math.floor(t / D.STRIP_STROBE) % 2 == 0
		set(function()
			return on and 0 or D.STRIP_DIM
		end)
	end,
	function(t) -- pulse: (1 - cos) / 2 runs 0 -> 1 -> 0 over one period
		local v = (1 - math.cos(TURN * t / D.STRIP_PULSE)) / 2 * D.STRIP_DIM
		set(function()
			return v
		end)
	end,
}

local start = os.clock()
while true do
	local t = os.clock() - start
	local mode = math.floor(t / D.STRIP_MODE) % #modes + 1
	modes[mode](t % D.STRIP_MODE)
	task.wait()
end
