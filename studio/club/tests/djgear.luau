-- Offline test of the club DJ's gear (brief 18 item 52): Club.djGear builds its parts and Club.djGearPoints names the
-- points the DJs' hands touch, both from one layout. The test builds the gear at Club.djGearSite on stand-ins for
-- Instance, Vector3 and CFrame (rotations kept, as studio/gates/tests/build_mock_test.luau's) and checks that every
-- named point lies on the top face of a part of its control (a point a hair above it is outside the part), that the
-- four headphone cue buttons are built, and that Club.djGearBoxes holds every player, the mixer and the laptop. Plan,
-- Kit, Props and Club are passed in as source text. Run from the repo root:
--   luau studio/club/tests/djgear.luau -a "$(cat studio/build/Plan.luau)" "$(python3 studio/gates/kit_source.py)" \
--     "$(cat studio/build/Build/Props.luau)" "$(cat studio/build/Build/Club.luau)"
-- Prints one line per check and "ALL PASS" or the failures; errors on a failure. With a fifth argument "dump" it
-- prints the parts instead (name, centre, size, sorted), to compare two versions of Club.luau's gear.
local planSrc, kitSrc, propsSrc, clubSrc, mode = ...
assert(planSrc and kitSrc and propsSrc and clubSrc,
	"pass Plan.luau, Kit.luau, Props.luau and Club.luau source as arguments (see the header)")

-- shims ---------------------------------------------------------------------------------------
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
		__tostring = function()
			return path
		end,
	})
end
local V3 = {}
V3.__index = function(v, k)
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	elseif k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		return V3.new(v.X / m, v.Y / m, v.Z / m)
	end
	return rawget(V3, k)
end
function V3.new(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end
V3.__add = function(a, b)
	return V3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V3.__sub = function(a, b)
	return V3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
V3.__unm = function(a)
	return V3.new(-a.X, -a.Y, -a.Z)
end
V3.__mul = function(a, b)
	if type(a) == "number" then
		a, b = b, a
	end
	return V3.new(a.X * b, a.Y * b, a.Z * b)
end
V3.__div = function(a, b)
	return V3.new(a.X / b, a.Y / b, a.Z / b)
end
function V3.Dot(a, b)
	return a.X * b.X + a.Y * b.Y + a.Z * b.Z
end
function V3.Cross(a, b)
	return V3.new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
end
local XA, YA, ZA = V3.new(1, 0, 0), V3.new(0, 1, 0), V3.new(0, 0, 1)

-- a CFrame as its position and rotation columns
local CF = {}
CF.__index = function(c, k)
	if k == "Position" then
		return c.p
	end
	return rawget(CF, k)
end
local function cf(p, rx, ry, rz)
	return setmetatable({ p = p, rx = rx, ry = ry, rz = rz }, CF)
end
local function rot(c, v)
	return c.rx * v.X + c.ry * v.Y + c.rz * v.Z
end
CF.__mul = function(a, b)
	if getmetatable(b) == V3 then
		return a.p + rot(a, b)
	end
	return cf(a.p + rot(a, b.p), rot(a, b.rx), rot(a, b.ry), rot(a, b.rz))
end
local function toLocal(c, v)
	local d = v - c.p
	return V3.new(d:Dot(c.rx), d:Dot(c.ry), d:Dot(c.rz))
end
local CFrame = {}
function CFrame.new(a, b, c)
	if a == nil then
		return cf(V3.new(), XA, YA, ZA)
	elseif type(a) == "number" then
		return cf(V3.new(a, b, c), XA, YA, ZA)
	end
	return cf(a, XA, YA, ZA)
end
function CFrame.Angles(a, b, c)
	local function rx(t)
		return cf(V3.new(), XA, V3.new(0, math.cos(t), math.sin(t)), V3.new(0, -math.sin(t), math.cos(t)))
	end
	local function ry(t)
		return cf(V3.new(), V3.new(math.cos(t), 0, -math.sin(t)), YA, V3.new(math.sin(t), 0, math.cos(t)))
	end
	local function rz(t)
		return cf(V3.new(), V3.new(math.cos(t), math.sin(t), 0), V3.new(-math.sin(t), math.cos(t), 0), ZA)
	end
	return rx(a) * ry(b) * rz(c)
end
function CFrame.lookAt(at, target, up)
	local look = (target - at).Unit
	local right = look:Cross(up or YA).Unit
	return cf(at, right, right:Cross(look), -look)
end

local Instance = {}
function Instance.new(className)
	local o = { ClassName = className, Name = className, children = {} }
	return setmetatable(o, {
		__newindex = function(t, k, v)
			if k == "Parent" then
				table.insert(v.children, t)
			end
			rawset(t, k, v)
		end,
	})
end

local ENUM = enumProxy("Enum") -- one proxy for every module, so a part's Shape compares across them
local modules = {}
local function load(src, name, script)
	local env = setmetatable({
		script = script,
		require = function(m)
			return assert(modules[m], "djgear: no shim for require(" .. tostring(m) .. ")")
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r, g, b)
				return { R = r, G = g, B = b }
			end,
		},
		CFrame = CFrame,
		Instance = Instance,
		Enum = ENUM,
		Vector3 = { new = V3.new, xAxis = XA, yAxis = YA, zAxis = ZA },
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	modules[name] = f()
	return modules[name]
end

load(planSrc, "Plan", { Parent = { Plan = "Plan" } })
local Kit = load(kitSrc, "Kit", { Parent = { Plan = "Plan" } })
Kit.finish = function() end -- materials and colours are not under test
load(propsSrc, "Props", { Parent = { Parent = { Kit = "Kit" } } })
modules.Fitout = {} -- Club's module level only keeps the reference
local Club = load(clubSrc, "Club", { Parent = { Parent = { Kit = "Kit" }, Fitout = "Fitout", Props = "Props" } })

-- build -------------------------------------------------------------------------------------------
local m = Instance.new("Model")
local x, y, z, yaw = Club.djGearSite()
Club.djGear(m, x, y, z, yaw)
local parts = m.children

if mode == "dump" then
	local lines = {}
	for _, p in parts do
		local c, s = p.CFrame.p, p.Size
		table.insert(lines, string.format("%s %.9f %.9f %.9f %.9f %.9f %.9f", p.Name, c.X, c.Y, c.Z, s.X, s.Y, s.Z))
	end
	table.sort(lines)
	print(#lines .. " parts")
	print(table.concat(lines, "\n"))
	return
end

-- checks ----------------------------------------------------------------------------------------
local failures, checks = {}, 0
local function check(ok, what)
	checks += 1
	print((ok and "pass " or "FAIL ") .. what)
	if not ok then
		table.insert(failures, what)
	end
end
local EPS = 1e-6 -- float tolerance on a face
local ABOVE = 1e-3 -- a point this far above a top face is outside the part

-- whether world point v is inside part p or on its surface
local function inside(p, v)
	local l, h = toLocal(p.CFrame, v), p.Size / 2
	if p.Shape == ENUM.PartType.Cylinder then
		return math.abs(l.X) <= h.X + EPS and math.sqrt(l.Y * l.Y + l.Z * l.Z) <= h.Y + EPS
	end
	return math.abs(l.X) <= h.X + EPS and math.abs(l.Y) <= h.Y + EPS and math.abs(l.Z) <= h.Z + EPS
end
-- the part a point names: its control's part, by the point's name
local PART = {
	{ "^Jog%a_Center$", "JogHub" }, { "^Jog%a_Edge$", "Jog" }, { "^Play%a$", "Button" }, { "^Cue%a$", "Button" },
	{ "^Pitch%a$", "PitchFader" }, { "^Fader%d$", "ChannelFader" }, { "^Knob%d_%a+$", "Knob" }, { "^MixCue%d$", "MixCue" },
	{ "^Laptop_%a+$", "Laptop" }, { "^Phones$", "Band" },
}
local function partName(name)
	for _, rule in PART do
		if string.match(name, rule[1]) then
			return rule[2]
		end
	end
	return nil
end

local points = Club.djGearPoints(x, y, z, yaw)
local n = 0
for name, w in points do
	n += 1
	local v = V3.new(w.x, w.y, w.z)
	local want = partName(name)
	local on = false
	for _, p in parts do
		if p.Name == want and inside(p, v) and not inside(p, v + YA * ABOVE) then
			on = true
		end
	end
	check(on, name .. " lies on the top face of a " .. tostring(want))
end
local G = Kit.ClubLife.Gear
local expected = 2 * 5 + Kit.Detail.MIXER_CHANNELS * (2 + #G.KnobRows) + 3
check(n == expected, string.format("djGearPoints names %d points (%d expected)", n, expected))
local cues = 0
for _, p in parts do
	if p.Name == "MixCue" then
		cues += 1
	end
end
check(cues == Kit.Detail.MIXER_CHANNELS, "a headphone cue button per mixer channel (" .. cues .. ")")
local boxes = Club.djGearBoxes(x, y, z, yaw)
for _, name in { "Mixer", "PlayerA", "PlayerB", "Laptop" } do
	check(boxes[name] ~= nil, "djGearBoxes has " .. name)
end
-- player A is the south one (Kit.ClubLife.Gear.Players): its jog's plan y (world -Z) under B's
check(points.JogA_Center.z > points.JogB_Center.z, "player A is south of player B")
print(string.format("%d parts, %d checks", #parts, checks))
if #failures > 0 then
	error(#failures .. " FAILED: " .. table.concat(failures, "; "))
end
print("ALL PASS")
