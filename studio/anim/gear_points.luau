--!strict
-- The DJ gear's targets for studio/anim/build_anims.py (brief 18 item 52), as JSON on stdout: the named points of
-- the club DJ's gear (Club.djGearPoints at Club.djGearSite), its solid boxes (Club.djGearBoxes) and the console's box
-- (Plan.DJ_CLUB from the DJ plinth's top to the console's top), the DJ spots the gear animations are authored at, the
-- way the DJs face (Kit.ClubLife.B2B.Facing), Kit.ClubLife.Gear and the sizes the animations move along. Every number
-- comes from Plan, Kit and Club as the place builds them; nothing is copied. No Roblox runtime: the sources are passed
-- in and loaded under shims (as studio/gates/tests/joints_club_test.luau). Run from the repo root (build_anims.py
-- does), through the bundle runner, as the sources together pass the OS argument limit:
--   python3 studio/gates/luau_bundle.py studio/anim/gear_points.luau studio/build/Plan.luau kit \
--     studio/build/Build/Props.luau studio/build/Build/Club.luau
-- The spots are Kit.ClubLife.B2B's, the ones ClubLife stands the DJs on: the Deck at the console's DJ edge
-- (Plan.DJ_CLUB[3] + Kit.ClubLife.Gear.WorkGap), and Wait1 (south) and Wait2 (north) BodySpan either side of it.
local planSrc, kitSrc, propsSrc, clubSrc = ...
assert(
	planSrc and kitSrc and propsSrc and clubSrc,
	"pass Plan.luau, Kit.luau, Props.luau and Club.luau source as arguments (see the header)"
)

-- shims ---------------------------------------------------------------------------------------
type Vec = { X: number, Y: number, Z: number }
type Proxy = { Name: string }
-- the shapes of what the three sources export that this file reads
type Plan = { Z_LOWER: number, DJ_PLINTH: number, DJ_CLUB: { number } }
type Kit = {
	Y0: number,
	Detail: { [string]: number },
	ClubLife: {
		B2B: { Deck: { number }, Wait: { { number } }, Facing: { number } },
		Gear: { [string]: unknown },
		HardCycle: { [string]: unknown },
		NpcScale: number,
		GearOnce: unknown,
		BounceSkip: unknown,
	},
}
type Pt = { x: number, y: number, z: number }
type Box = { centre: Pt, size: unknown, yaw: unknown }
type Club = {
	djGearSite: () -> (number, number, number, number),
	djGearPoints: (number, number, number, number) -> { [string]: Pt },
	djGearBoxes: (number, number, number, number) -> { [string]: Box },
}
type Script = { Parent: { [string]: unknown } }

-- a table with its metatable set, still typed as the table it was
local function withMeta<T>(value: T & {}, meta: {}): T & {}
	setmetatable(value :: {}, meta)
	return value
end
local function enumProxy(path: string): Proxy
	local proxy: Proxy = { Name = path }
	return withMeta(proxy, {
		__index = function(t: Proxy, k: string)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
		__tostring = function()
			return path
		end,
	})
end
local V3Meta = {}
local function newV3(x: number?, y: number?, z: number?): Vec
	local v: Vec = { X = x or 0, Y = y or 0, Z = z or 0 }
	return withMeta(v, V3Meta)
end
V3Meta.__add = function(a: Vec, b: Vec): Vec
	return newV3(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V3Meta.__mul = function(a: Vec | number, b: Vec | number): Vec
	local v, k = a, b
	if type(a) == "number" then
		v, k = b, a
	end
	return newV3((v :: Vec).X * (k :: number), (v :: Vec).Y * (k :: number), (v :: Vec).Z * (k :: number))
end

local modules: { [string]: unknown } = {}
local function load<T>(src: string, name: string, script: Script): T
	local globals: { [string]: unknown } = {
		script = script,
		require = function(m: string)
			return assert(modules[m], "gear_points: no shim for require(" .. tostring(m) .. ")")
		end,
		Color3 = {
			fromRGB = function(r: number, g: number, b: number)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r: number, g: number, b: number)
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
		Vector3 = { new = newV3, xAxis = newV3(1, 0, 0), yAxis = newV3(0, 1, 0), zAxis = newV3(0, 0, 1) },
	}
	local f = assert(loadstring(src, name))
	setfenv(f, withMeta(globals, { __index = _G }))
	modules[name] = f()
	return modules[name] :: T
end

local Plan: Plan = load(planSrc, "Plan", { Parent = { Plan = "Plan" } })
local Kit: Kit = load(kitSrc, "Kit", { Parent = { Plan = "Plan" } })
load(propsSrc, "Props", { Parent = { Parent = { Kit = "Kit" } } })
modules.Fitout = {} -- Club's module level only keeps the reference
local Club: Club = load(clubSrc, "Club", { Parent = { Parent = { Kit = "Kit" }, Fitout = "Fitout", Props = "Props" } })

-- JSON ----------------------------------------------------------------------------------------
local function encode(v: unknown): string
	if type(v) == "number" then
		return string.format("%.9g", v)
	elseif type(v) == "string" then
		return string.format("%q", v)
	elseif type(v) == "boolean" then
		return tostring(v)
	end
	assert(type(v) == "table", "gear_points: cannot encode a " .. type(v))
	local list = v :: { unknown }
	if #list > 0 or next(list) == nil then
		local out = {}
		for _, x in list do
			table.insert(out, encode(x))
		end
		return "[" .. table.concat(out, ",") .. "]"
	end
	local map = v :: { [string]: unknown }
	local keys = {}
	for k in map do
		table.insert(keys, k)
	end
	table.sort(keys)
	local out = {}
	for _, k in keys do
		table.insert(out, string.format("%q", k) .. ":" .. encode(map[k]))
	end
	return "{" .. table.concat(out, ",") .. "}"
end

-- the export --------------------------------------------------------------------------------------
local CL, B, G, D = Kit.ClubLife, Kit.ClubLife.B2B, Kit.ClubLife.Gear, Kit.Detail
local x, y, z, yaw = Club.djGearSite()
local function plan(w: Pt)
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
local spots = { Deck = B.Deck, Wait1 = B.Wait[1], Wait2 = B.Wait[2] }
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
	facing = B.Facing,
	npcScale = CL.NpcScale,
	gear = {
		WorkGap = G.WorkGap,
		TouchTol = G.TouchTol,
		LoadShift = G.LoadShift,
		KnobRows = G.KnobRows,
		Players = G.Players,
		Channel = G.Channel,
		Once = CL.GearOnce,
		HardCycle = cycles,
		BounceSkip = CL.BounceSkip,
	},
	detail = {
		CHANNEL_FADER = D.CHANNEL_FADER,
		JOG_R = D.JOG_R,
		KNOB_R = D.KNOB_R,
		BUTTON_R = D.BUTTON_R,
		LAPTOP_W = D.LAPTOP_W,
		LAPTOP_D = D.LAPTOP_D,
		MIXER_W = D.MIXER_W,
	},
}))
