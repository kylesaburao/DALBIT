-- The DJ gear's targets for studio/anim/build_anims.py (brief 18 item 52), as JSON on stdout: the named points of
-- the club DJ's gear (Club.djGearPoints at Club.djGearSite), its solid boxes (Club.djGearBoxes) and the console's box
-- (Plan.DJ_CLUB from the DJ plinth's top to the console's top), the DJ spots the gear animations are authored at, the
-- way the DJs face (Kit.ClubLife.B2B.Facing), Kit.ClubLife.Gear and the sizes the animations move along. Every number
-- comes from Plan, Kit and Club as the place builds them; nothing is copied. No Roblox runtime: the sources are passed
-- in and loaded under shims (as studio/gates/tests/joints_club_test.luau). Run from the repo root (build_anims.py
-- does):
--   luau studio/anim/gear_points.luau -a "$(cat studio/build/Plan.luau)" "$(cat studio/build/Kit.luau)" \
--     "$(cat studio/build/Build/Props.luau)" "$(cat studio/build/Build/Club.luau)"
-- The spots: the Deck at the console's DJ edge, Plan.DJ_CLUB[3] + Kit.ClubLife.Gear.WorkGap, on the B2B deck's line
-- (Kit.ClubLife.B2B.Deck's y), and Wait1 (south) and Wait2 (north) BodySpan either side of it, shoulder to shoulder:
-- the formula ClubLife's spots follow; kitSpots carries Kit.ClubLife.B2B's own Deck and Wait for comparison.
local planSrc, kitSrc, propsSrc, clubSrc = ...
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
local V3
V3 = {
	__add = function(a, b)
		return V3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
	end,
	__mul = function(a, b)
		if type(a) == "number" then
			a, b = b, a
		end
		return V3.new(a.X * b, a.Y * b, a.Z * b)
	end,
}
function V3.new(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end

local modules = {}
local function load(src, name, script)
	local env = setmetatable({
		script = script,
		require = function(m)
			return assert(modules[m], "gear_points: no shim for require(" .. tostring(m) .. ")")
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r, g, b)
				return { R = r, G = g, B = b }
			end,
		},
		CFrame = {
			-- module-level turns only; nothing is built here
			Angles = function()
				return {}
			end,
		},
		Enum = enumProxy("Enum"),
		Vector3 = { new = V3.new, xAxis = V3.new(1, 0, 0), yAxis = V3.new(0, 1, 0), zAxis = V3.new(0, 0, 1) },
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	modules[name] = f()
	return modules[name]
end

local Plan = load(planSrc, "Plan", { Parent = { Plan = "Plan" } })
local Kit = load(kitSrc, "Kit", { Parent = { Plan = "Plan" } })
load(propsSrc, "Props", { Parent = { Parent = { Kit = "Kit" } } })
modules.Fitout = {} -- Club's module level only keeps the reference
local Club = load(clubSrc, "Club", { Parent = { Parent = { Kit = "Kit" }, Fitout = "Fitout", Props = "Props" } })

-- JSON ----------------------------------------------------------------------------------------
local function encode(v)
	local t = type(v)
	if t == "number" then
		return string.format("%.9g", v)
	elseif t == "string" then
		return string.format("%q", v)
	elseif t == "boolean" then
		return tostring(v)
	end
	assert(t == "table", "gear_points: cannot encode a " .. t)
	if #v > 0 or next(v) == nil then
		local out = {}
		for _, x in v do
			table.insert(out, encode(x))
		end
		return "[" .. table.concat(out, ",") .. "]"
	end
	local keys = {}
	for k in v do
		table.insert(keys, k)
	end
	table.sort(keys)
	local out = {}
	for _, k in keys do
		table.insert(out, string.format("%q", k) .. ":" .. encode(v[k]))
	end
	return "{" .. table.concat(out, ",") .. "}"
end

-- the export --------------------------------------------------------------------------------------
local CL, B, G, D = Kit.ClubLife, Kit.ClubLife.B2B, Kit.ClubLife.Gear, Kit.Detail
local x, y, z, yaw = Club.djGearSite()
local function plan(w)
	return { w.x, -w.z, w.y - Kit.Y0 }
end
local points = {}
for name, w in Club.djGearPoints(x, y, z, yaw) do
	points[name] = { world = { w.x, w.y, w.z }, plan = plan(w) }
end
local boxes = {}
for name, b in Club.djGearBoxes(x, y, z, yaw) do
	boxes[name] = { world = { b.centre.x, b.centre.y, b.centre.z }, plan = plan(b.centre), size = b.size, yaw = b.yaw }
end
local floor = Plan.Z_LOWER + Plan.DJ_PLINTH
local c = Plan.DJ_CLUB
local deck = { c[3] + G.WorkGap, B.Deck[2] }
local spots = {
	Deck = deck,
	Wait1 = { deck[1], deck[2] - B.BodySpan },
	Wait2 = { deck[1], deck[2] + B.BodySpan },
}
local cycles = {}
for name, beats in CL.HardCycle do
	if string.sub(name, 1, 3) == "Djg" then
		cycles[name] = beats
	end
end
print(encode({
	points = points,
	boxes = boxes,
	desk = { plan = { c[1], c[2], c[3], c[4] }, z = { floor, z } },
	floor = floor,
	site = { x, y, z, yaw },
	spots = spots,
	kitSpots = { Deck = B.Deck, Wait1 = B.Wait[1], Wait2 = B.Wait[2] },
	facing = B.Facing,
	npcScale = CL.NpcScale,
	gear = {
		WorkGap = G.WorkGap, TouchTol = G.TouchTol, LoadShift = G.LoadShift, KnobRows = G.KnobRows, Players = G.Players,
		Channel = G.Channel, Once = CL.GearOnce, HardCycle = cycles, BounceSkip = CL.BounceSkip,
	},
	detail = {
		CHANNEL_FADER = D.CHANNEL_FADER, JOG_R = D.JOG_R, KNOB_R = D.KNOB_R, BUTTON_R = D.BUTTON_R,
		LAPTOP_W = D.LAPTOP_W, LAPTOP_D = D.LAPTOP_D, MIXER_W = D.MIXER_W,
	},
}))
