-- Offline tests for the client-played NPC animation's shared modules: NpcAnimNames (frozen, distinct names, one
-- attribute per slot), NpcAnimRecord (records and paths round-trip exactly, stamps near 1.8e9 and 15-digit ids
-- included; malformed, out-of-range or wrong-version text decodes to nil) and NpcAnimPlace (a track's position and
-- end, before its start, a looped wrap, the lag, an unloaded length, a music and a server clock alike; a path's pose,
-- clamped, its yaw the short way). Run from the repo root:
--     luau studio/npc/tests/npcanim.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below
-- are the tests' own.
local NpcAnimNames = require("../NpcAnimNames")
local NpcAnimRecord = require("../NpcAnimRecord")
local NpcAnimPlace = require("../NpcAnimPlace")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local MUSIC, SERVER = NpcAnimNames.Clock.Music, NpcAnimNames.Clock.Server
local STAMP = 1763112345.678901 -- a server time's magnitude
local ID = 102599872092043 -- a 15-digit asset id
local FIELDS =
	{ "id", "clock", "start", "rate", "looped", "name", "lag", "beats", "weight", "priority", "fade", "seq", "track" }

local function full()
	return {
		id = ID,
		clock = SERVER,
		start = STAMP,
		rate = 1.25,
		looped = true,
		name = "Shuffle",
		lag = 0.12,
		beats = 8,
		weight = 0.5,
		priority = NpcAnimNames.Priority.Action,
		fade = 0.2,
		seq = 3,
		track = "Neon",
	}
end

local function bare()
	return { id = ID, clock = MUSIC, start = 312.5, rate = 1, looped = false }
end

local function path()
	return {
		clock = SERVER,
		start = STAMP,
		duration = 2,
		from = { x = 10, y = 2, z = 30, yaw = 0 },
		to = { x = 14, y = 2, z = 30, yaw = math.pi / 2 },
	}
end

-- ---------------------------------------------------------------- names
test("NpcAnimNames: frozen, every name a distinct non-empty string, one attribute for each slot", function()
	eq(table.isfrozen(NpcAnimNames), true, "frozen")
	for group, names in NpcAnimNames do
		eq(table.isfrozen(names), true, group .. " frozen")
		local seen = {}
		for key, name in names do
			eq(type(name), "string", group .. "." .. key)
			eq(#name > 0, true, group .. "." .. key .. " non-empty")
			eq(seen[name], nil, group .. "." .. key .. " distinct")
			seen[name] = true
		end
	end
	local slots, attrs = 0, 0
	for key, name in NpcAnimNames.Slot do
		eq(name, key, "Slot." .. key)
		eq(type(NpcAnimNames.SlotAttr[key]), "string", "SlotAttr." .. key)
		slots += 1
	end
	for _ in NpcAnimNames.SlotAttr do
		attrs += 1
	end
	eq(attrs, slots, "an attribute per slot and no more")
	for key, name in NpcAnimNames.Priority do
		eq(name, key, "Priority." .. key)
	end
end)

-- ---------------------------------------------------------------- records
test("NpcAnimRecord: a full record round-trips exactly, a 1.8e9 stamp and a 15-digit id included", function()
	local r = full()
	local text = NpcAnimRecord.encode(r)
	eq(type(text), "string", "encoded")
	local back = NpcAnimRecord.decode(text :: string)
	eq(back ~= nil, true, "decoded")
	for _, k in FIELDS do
		eq((back :: any)[k], (r :: any)[k], k)
	end
	eq(string.sub(text :: string, 1, #NpcAnimRecord.Version + 1), NpcAnimRecord.Version .. NpcAnimRecord.Sep, "version")
end)

test("NpcAnimRecord: a bare record round-trips with its optional fields absent", function()
	local text = NpcAnimRecord.encode(bare())
	local back = NpcAnimRecord.decode(text :: string)
	eq(back ~= nil, true, "decoded")
	local b = back :: any
	eq(b.id, ID, "id")
	eq(b.clock, MUSIC, "clock")
	eq(b.start, 312.5, "start")
	eq(b.looped, false, "looped")
	for _, k in { "name", "lag", "beats", "weight", "priority", "fade", "seq", "track" } do
		eq(b[k], nil, k)
	end
end)

test("NpcAnimRecord: stamps round-trip exactly wherever they fall", function()
	for i = 0, 200 do
		local r = bare()
		r.clock = SERVER
		r.start = STAMP + i * 0.0137 + i / 7
		local back = NpcAnimRecord.decode(NpcAnimRecord.encode(r) :: string)
		eq((back :: any).start, r.start, "stamp " .. i)
	end
end)

test("NpcAnimRecord: an out-of-range record is not encoded, and gives the reason", function()
	local cases = {
		{ "id 0", "id", 0 },
		{ "a fractional id", "id", 1.5 },
		{ "an unknown clock", "clock", "wall" },
		{ "a nan start", "start", 0 / 0 },
		{ "an infinite start", "start", math.huge },
		{ "a negative rate", "rate", -1 },
		{ "an empty name", "name", "" },
		{ "a name with the separator", "name", "a" .. NpcAnimRecord.Sep .. "b" },
		{ "zero beats", "beats", 0 },
		{ "a negative fade", "fade", -0.1 },
		{ "an unknown priority", "priority", "Loud" },
		{ "a fractional seq", "seq", 1.5 },
		{ "an empty track", "track", "" },
		{ "a track with the separator", "track", "a" .. NpcAnimRecord.Sep .. "b" },
	}
	for _, c in cases do
		local r = full() :: any
		r[c[2]] = c[3]
		local text, why = NpcAnimRecord.encode(r)
		eq(text, nil, c[1])
		eq(type(why), "string", c[1] .. " reason")
	end
end)

test("NpcAnimRecord: malformed, out-of-range and wrong-version text decodes to nil", function()
	local good = NpcAnimRecord.encode(full()) :: string
	local f = string.split(good, NpcAnimRecord.Sep)
	local function with(i: number, v: string): string
		local g = table.clone(f)
		g[i] = v
		return table.concat(g, NpcAnimRecord.Sep)
	end
	local bad = {
		[""] = "",
		["another version"] = with(1, "1"),
		["a field short"] = table.concat(f, NpcAnimRecord.Sep, 1, #f - 1),
		["a field over"] = good .. NpcAnimRecord.Sep,
		["nan start"] = with(4, "nan"),
		["inf start"] = with(4, "inf"),
		["hex id"] = with(2, "0x10"),
		["spaced rate"] = with(5, " 1"),
		["empty id"] = with(2, ""),
		["half exponent"] = with(4, "1e"),
		["looped not 0 or 1"] = with(6, "true"),
		["unknown clock"] = with(3, "wall"),
		["negative rate"] = with(5, "-1"),
		["nan lag"] = with(8, "nan"),
		["unknown priority"] = with(11, "Loud"),
		["fractional seq"] = with(13, "1.5"),
		["a track with no field after seq"] = table.concat(f, NpcAnimRecord.Sep, 1, 13),
		["a path"] = NpcAnimRecord.encodePath(path()) :: string,
	}
	for what, text in bad do
		eq(NpcAnimRecord.decode(text), nil, what)
	end
	eq(NpcAnimRecord.decode(with(4, "1e-07")) ~= nil, true, "an exponent reads")
end)

test("NpcAnimRecord: a path round-trips exactly; malformed paths decode to nil", function()
	local p = path()
	local text = NpcAnimRecord.encodePath(p) :: string
	local back = NpcAnimRecord.decodePath(text) :: any
	eq(back ~= nil, true, "decoded")
	eq(back.clock, p.clock, "clock")
	eq(back.start, p.start, "start")
	eq(back.duration, p.duration, "duration")
	for _, end_ in { "from", "to" } do
		for _, k in { "x", "y", "z", "yaw" } do
			eq(back[end_][k], (p :: any)[end_][k], end_ .. "." .. k)
		end
	end
	local f = string.split(text, NpcAnimRecord.Sep)
	local function with(i: number, v: string): string
		local g = table.clone(f)
		g[i] = v
		return table.concat(g, NpcAnimRecord.Sep)
	end
	eq(NpcAnimRecord.decodePath(with(1, "1")), nil, "another version")
	eq(NpcAnimRecord.decodePath(with(2, "wall")), nil, "unknown clock")
	eq(NpcAnimRecord.decodePath(with(4, "-1")), nil, "negative duration")
	eq(NpcAnimRecord.decodePath(with(8, "nan")), nil, "nan yaw")
	eq(NpcAnimRecord.decodePath(NpcAnimRecord.encode(full()) :: string), nil, "a record")
	local wild = path() :: any
	wild.to.x = math.huge
	eq(NpcAnimRecord.encodePath(wild), nil, "an infinite pose is not encoded")
end)

-- ---------------------------------------------------------------- placement
test("NpcAnimPlace.at: before its start, at 0 and not ended; startsIn counts down to it", function()
	local r = bare()
	eq(NpcAnimPlace.startsIn(r, 310), 2.5, "starts in")
	local pos, ended = NpcAnimPlace.at(r, 310, 4)
	eq(pos, 0, "position")
	eq(ended, false, "ended")
	r.looped = true
	pos = NpcAnimPlace.at(r, 311.9, 4)
	eq(pos, 0, "a looped track before its start is at 0, not near its end")
end)

test("NpcAnimPlace.at: a looped track wraps modulo its length at its rate", function()
	local r = bare()
	r.looped = true
	r.rate = 2
	local pos, ended = NpcAnimPlace.at(r, 312.5 + 5, 4) -- 10 s into a 4 s loop
	near(pos, 2, "position")
	eq(ended, false, "a loop never ends")
end)

test("NpcAnimPlace.at: a one-shot plays through, then ends at its length", function()
	local r = bare()
	local pos, ended = NpcAnimPlace.at(r, 312.5 + 1.5, 4)
	near(pos, 1.5, "midway")
	eq(ended, false, "midway ended")
	pos, ended = NpcAnimPlace.at(r, 312.5 + 4, 4)
	eq(pos, 4, "at its length")
	eq(ended, true, "ended at its length")
	pos, ended = NpcAnimPlace.at(r, 312.5 + 9, 4)
	eq(pos, 4, "past it")
	eq(ended, true, "ended past it")
end)

test("NpcAnimPlace: the lag starts the body later by that much", function()
	local r = bare()
	r.lag = 0.25
	eq(NpcAnimPlace.begins(r), 312.75, "begins")
	local pos = NpcAnimPlace.at(r, 313.75, 4)
	near(pos, 1, "a second after its lagged start")
	eq((NpcAnimPlace.at(r, 312.6, 4)), 0, "inside the lag it waits")
end)

test("NpcAnimPlace.at: an unloaded track (length 0) waits at 0", function()
	local pos, ended = NpcAnimPlace.at(bare(), 400, 0)
	eq(pos, 0, "position")
	eq(ended, false, "ended")
end)

test("NpcAnimPlace.at: a music and a server record are the same maths on their own clocks", function()
	local m = bare()
	local s = bare()
	s.clock = SERVER
	s.start = STAMP
	s.looped, m.looped = true, true
	for _, dt in { 0, 0.3, 1.7, 5.2 } do
		local a = NpcAnimPlace.at(m, m.start + dt, 3)
		local b = NpcAnimPlace.at(s, s.start + dt, 3)
		eq(math.abs(a - b) < 1e-4, true, "at " .. dt)
	end
end)

test("NpcAnimPlace.pathAt: from to to over its duration, clamped at both ends", function()
	local p = path()
	local before = NpcAnimPlace.pathAt(p, STAMP - 1)
	eq(before.x, 10, "before: from")
	local mid = NpcAnimPlace.pathAt(p, STAMP + 1)
	near(mid.x, 12, "midway x")
	near(mid.yaw, math.pi / 4, "midway yaw")
	local after = NpcAnimPlace.pathAt(p, STAMP + 10)
	eq(after.x, 14, "after: to")
	near(after.yaw, math.pi / 2, "after: to's yaw")
	p.duration = 0
	eq(NpcAnimPlace.pathAt(p, STAMP - 0.1).x, 10, "no duration: from before its start")
	eq(NpcAnimPlace.pathAt(p, STAMP).x, 14, "no duration: to from its start")
end)

test("NpcAnimPlace.pathAt: the yaw turns the short way round", function()
	local p = path()
	p.from.yaw = math.pi * 0.9
	p.to.yaw = -math.pi * 0.9 -- 0.2 pi the short way, across pi
	local mid = NpcAnimPlace.pathAt(p, STAMP + 1)
	near(mid.yaw, math.pi, "midway across pi")
	local after = NpcAnimPlace.pathAt(p, STAMP + 2)
	near(math.cos(after.yaw), math.cos(p.to.yaw), "ends facing to's yaw (cos)")
	near(math.sin(after.yaw), math.sin(p.to.yaw), "ends facing to's yaw (sin)")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " failed: " .. table.concat(failed, "; "))
end
