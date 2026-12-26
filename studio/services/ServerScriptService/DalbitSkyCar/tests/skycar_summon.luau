--!strict
-- Exact path and cast parity for a blocked summon (brief 90 MOTION-12).
-- python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_summon.luau kit studio/npc/tests/kit.luau studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotProbe.luau studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotPlace.luau
local kitSrc, hostSrc, probeSrc, placeSrc = ...
local KitLoad = require("../../../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, hostSrc, require("../../../../build/Plan"))
local Path = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarPath")
local V = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")
local Place = require("../SkyCarPilotPlace")
local Types = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
type Vec = Types.Vec
local C = Kit.SkyCar
local P, F = C.Pilot, C.Flight
-- Measured Gust extents used by skycar_pilot_glue.
local SIZE = V.new(11, 10.04, 27)
local SIDE = V.new(1, 0, 0)
local AT = V.new(0, 3, 0)

local function same(a: Vec?, b: Vec?)
	if a == nil or b == nil then
		assert(a == b, "different refusal")
	else
		assert(a.x == b.x and a.y == b.y and a.z == b.z, "different world point or bearing")
	end
end

-- Eager reference. The derivative of minimum jerk is 30u²(1-u)², maximal halfway.
local function eager(plan: Path.Plan, since: number): { Vec }
	local peak = 30 * (1 / 2) ^ 2 * (1 - 1 / 2) ^ 2
	local n = math.max(1, math.ceil(peak * Path.length(plan) / math.max(SIZE.x, SIZE.z)))
	local times = { since }
	for k = 0, n do
		table.insert(times, plan.liftTime + plan.glideTime * k / n)
	end
	table.insert(times, plan.liftTime + plan.glideTime)
	table.insert(times, Path.duration(plan))
	local points: { Vec } = {}
	local last = -math.huge
	for _, t in times do
		if t >= since and t > last then
			last = t
			table.insert(points, Path.pose(plan, t).pos)
		end
	end
	return points
end

local function checkCorridor(at: Vec, side: Vec)
	local plan = Place.dropIn(at, side, C, P.DropTime)
	local finish = Path.duration(plan)
	for _, since in
		{ 0, plan.liftTime / 2, plan.liftTime + plan.glideTime / 2, finish - plan.descentTime / 2, finish, finish * 2 }
	do
		local expected = eager(plan, since)
		local actual = Place.corridor(plan, since, SIZE)
		assert(#actual == #expected, "corridor count")
		for i, p in expected do
			same(actual[i], p)
		end
	end
end
checkCorridor(AT, SIDE)
checkCorridor(V.new(1463.613, -1995.996, -233.434), assert(V.unit(V.new(2, 0, -3))))
print("PASS corridor")

-- Back the Roblox operators with Luau's float vectors, including rounding on construction.
local operators = {}
local function wrap(v: vector): any
	return setmetatable({ X = v.x, Y = v.y, Z = v.z, value = v, Magnitude = vector.magnitude(v) }, operators)
end
operators.__add = function(a: any, b: any)
	return wrap(a.value + b.value)
end
operators.__sub = function(a: any, b: any)
	return wrap(a.value - b.value)
end
operators.__mul = function(a: any, b: number)
	return wrap(a.value * b)
end
operators.__div = function(a: any, b: number)
	return wrap(a.value / b)
end
local function raw(v: Vec): vector
	return vector.create(v.x, v.y, v.z)
end
local size = wrap(raw(SIZE))
local identity, rotation, folder, character, exclude = {}, {}, {}, {}, {}
local frames = {
	__mul = function(a: any, r: any)
		return { at = a.at, rotation = r }
	end,
}
local function loadModule(source: string, modules: { [string]: any }, env: { [string]: any }): any
	env.math, env.table = math, table
	env.require = function(path: string)
		local name = assert(string.match(path, "[^/]+$"))
		return assert(modules[name], path)
	end
	local chunk = assert(loadstring(source))
	setfenv(chunk, env)
	return chunk()
end

type Cast = { at: vector, delta: vector, box: vector, rotation: {} }
local function mockProbe(block: (any, any, any, any, number) -> boolean?, pose: (Vec) -> ())
	local path = table.clone(Path)
	path.pose = function(plan: Path.Plan, t: number)
		local point, motion = Path.pose(plan, t)
		pose(point.pos)
		return point, motion
	end
	local modules: { [string]: any } = {
		SkyCarPath = path,
		SkyCarVec = V,
		SkyCarNames = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarNames"),
		SkyCarSpots = {},
		SkyCarTypes = {},
		SkyCarPilotCheck = {},
		SkyCarFlightNames = {},
		Kit = Kit,
		SayOnce = {
			new = function()
				return error
			end,
		},
		SkyCarProbe = { block = block },
	}
	modules.SkyCarPilotPlace = loadModule(placeSrc, modules, {})
	local probe = loadModule(probeSrc, modules, {
		game = {
			GetService = function()
				return {
					GetPlayers = function()
						return { { Character = character } }
					end,
				}
			end,
		},
		Vector3 = {
			new = function(x: number, y: number, z: number)
				return wrap(vector.create(x, y, z))
			end,
			yAxis = wrap(vector.create(0, 1, 0)),
		},
		CFrame = {
			identity = identity,
			new = function(p: any)
				return setmetatable({ at = p.value }, frames)
			end,
		},
		Enum = { RaycastFilterType = { Exclude = exclude } },
		RaycastParams = {
			new = function()
				return {}
			end,
		},
	})
	return probe.new(folder)
end

-- Independent eager sweep, retaining only the visited prefix. The square box stands
-- one stud above the root as specified by PilotProbe's private LIFT.
local function trace(points: { Vec }, fixed: boolean, hit: number)
	local calls: { Cast } = {}
	local across = math.max(size.X, size.Z)
	local box = if fixed then size.value else vector.create(across, size.Y, across)
	local rise = vector.create(0, (if fixed then 0 else 1) + size.Y / 2, 0)
	for i = 2, #points do
		local from = raw(points[i - 1]) + rise
		local by = raw(points[i]) + rise - from
		local n = math.ceil(vector.magnitude(by) / F.HeightProbe)
		for k = 1, n do
			local delta = by / n
			table.insert(calls, {
				at = from + delta * (k - 1),
				delta = delta,
				box = box,
				rotation = if fixed then rotation else identity,
			})
			if #calls == hit then
				return calls, i, false
			end
		end
	end
	return calls, #points, true
end

local function verifier()
	local calls: { Cast } = {}
	local points: { Vec } = {}
	local hit = 0
	local poses, casts = 0, 0
	local params: any = nil
	local probe = mockProbe(function(filter: any, frame: any, box: any, delta: any, people: number)
		casts += 1
		local expected = assert(calls[casts], "extra cast")
		assert(frame.at == expected.at and frame.rotation == expected.rotation, "cast frame")
		assert(box.value == expected.box and delta.value == expected.delta, "cast hull or displacement")
		assert(filter.FilterType == exclude and filter.RespectCanCollide and people == F.ProbePeople, "query settings")
		local ignored = filter.FilterDescendantsInstances
		assert(ignored[1] == folder and ignored[2] == character, "query exclusions")
		if params == nil then
			assert(#ignored == 2, "inherited NPC filter")
			params = filter
			table.insert(ignored, {})
		else
			assert(params == filter and #ignored == 3, "lost NPC filter")
		end
		return if casts == hit then true else nil
	end, function(p)
		poses += 1
		same(p, points[poses])
	end)
	return function(route: { Vec }, plan: Path.Plan?, obstacle: number, fixed: boolean)
		local count, clear
		points, hit = route, obstacle
		calls, count, clear = trace(points, fixed, hit)
		params, casts, poses = nil, 0, 0
		local result = if plan ~= nil
			then probe.sweepPlan(plan, size)
			else probe.sweep(points, size, if fixed then rotation else nil)
		assert(result == clear and casts == #calls, "sweep prefix")
		assert(poses == (if plan ~= nil then count else 0), "speculative poses")
		return clear, poses, count - 1, casts
	end
end
local verifySweep = verifier()
local sample = Place.dropIn(AT, SIDE, C, P.DropTime)
local path = eager(sample, 0)
local full = trace(path, false, 0)
for _, hit in { 0, 1, math.ceil(#full / 2), #full } do
	verifySweep(path, nil, hit, false)
	verifySweep(path, sample, hit, false)
end
local vertical = { AT, AT, V.add(AT, V.scale(V.UP, F.HeightProbe * 3)) }
for _, hit in { 0, 2 } do
	verifySweep(vertical, nil, hit, true)
end
for _, stop in { 1, 2, #path - 1, #path } do
	local seen = 0
	local complete = Place.walkCorridor(sample, 0, SIZE, function(p)
		seen += 1
		same(p, path[seen])
		return seen ~= stop
	end)
	assert(not complete and seen == stop, "ignored visitor rejection")
end

local function search(name: string, blocked: number, fit: boolean, missing: boolean)
	local candidates = Place.candidates(AT, SIDE, math.max(SIZE.x, SIZE.z) / 2 + P.BesideMargin, P)
	local function run(lazy: boolean)
		local stats = { ground = 0, fit = 0, plans = 0, arcs = 0, poses = 0, chords = 0, casts = 0 }
		local ground, bearing = Place.pick(candidates, AT, V.new(0, 0, 0), F.ExitDrop, P.SkyBearings, {
			forward = SIDE,
			ground = function(c: Vec): Vec?
				stats.ground += 1
				if missing then
					return if stats.ground % 2 == 0 then nil else V.new(c.x, F.ExitDrop * 2, c.z)
				end
				return V.new(c.x, 0, c.z)
			end,
			fits = function()
				stats.fit += 1
				return fit
			end,
			clear = function(g: Vec, away: Vec)
				local plan = Place.dropIn(g, away, C, P.DropTime)
				stats.plans += 1
				stats.arcs += #plan.arcs - 1
				local points = eager(plan, 0)
				local hit = if stats.plans <= blocked then 1 else 0
				local clear, poses, chords, casts = verifySweep(points, if lazy then plan else nil, hit, false)
				stats.poses += if lazy then poses else #points
				stats.chords += chords
				stats.casts += casts
				return clear
			end,
		})
		return ground, bearing, stats
	end
	local old, heading, a = run(false)
	local new, direction, b = run(true)
	same(old, new)
	same(heading, direction)
	assert(a.ground == b.ground and a.fit == b.fit and a.plans == b.plans and a.arcs == b.arcs, "search counts")
	assert(a.chords == b.chords and a.casts == b.casts and b.poses == b.chords + b.plans, "visit counts")
	local attempts = if fit and not missing then math.min(blocked + 1, #candidates * P.SkyBearings) else 0
	assert(b.plans == attempts and (new ~= nil) == (attempts > blocked), "incorrect acceptance")
	assert(b.ground == (if new == nil then #candidates else math.ceil(attempts / P.SkyBearings)), "candidate count")
	assert(b.fit == (if missing then 0 else b.ground), "fit count")
	print(
		name,
		"ground",
		b.ground,
		"fit",
		b.fit,
		"plans",
		b.plans,
		"arc intervals",
		b.arcs,
		"poses",
		a.poses,
		b.poses,
		"chords",
		b.chords,
		"mock blocks",
		b.casts
	)
end
search("open", 0, true, false)
search("next bearing", 1, true, false)
search("next candidate", P.SkyBearings, true, false)
search("attempt 11", 10, true, false)
search("blocked", math.huge, true, false)
search("reopened", 0, true, false)
search("no fit", 0, false, false)
search("missing or outside band", 0, true, true)
print("PASS summon parity")
