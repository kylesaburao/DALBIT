--!strict
-- Offline tests for the glowstick throw's pure parts: ClubThrowRules (studio/club/ClubThrowRules.luau: the gap, the NPC
-- count and aim), ClubThrowFlight (studio/club/client/ClubThrowFlight.luau: the floor's cap oldest first, the launch
-- velocity), ClubNpcThrow (an NPC's client-only throw: its packing and its release time), a crowd's throw on a peak
-- (ClubCrowdThrow), the venue test it uses (VenueHereRules.at over
-- ClubZone.inClub: any show venue's box less its vestibule), ClubThrowNames and ClubThrowConfig. Run from the repo root:
--     luau studio/club/tests/clubthrow.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The numbers are the
-- tests' own, hand-worked, not ClubThrowConfig's or ClubThrowFlight's, so a tune doesn't move them.
-- Not covered: ClubThrow's runtime (the stick, its flight, the animation and the timers), which needs the place.
local Rules = require("../ClubThrowRules")
local Config = require("../ClubThrowConfig")
local CrowdThrow = require("../ClubCrowdThrow")
local Names = require("../client/ClubThrowNames")
local Flight = require("../client/ClubThrowFlight")
local NpcThrow = require("../client/ClubNpcThrow")
local ClubZone = require("../client/ClubZone")
local VenueHereRules = require("../client/VenueHereRules")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: any, b: any, what: string)
	assert(a == b, what .. ": expected " .. tostring(b) .. ", got " .. tostring(a))
end

local CLOSE = 1e-9 -- float rounding
local function near(a: number, b: number, what: string)
	assert(math.abs(a - b) < CLOSE, what .. ": expected " .. tostring(b) .. ", got " .. tostring(a))
end

local function vec(x: number, y: number, z: number): ClubZone.Point
	return { X = x, Y = y, Z = z }
end

test("gap: a first throw is ready", function()
	eq(Rules.ready(nil, 0, 3), true, "never thrown")
end)

test("gap: refused inside the gap, ready at and after it", function()
	eq(Rules.ready(10, 12.9, 3), false, "2.9 s after")
	eq(Rules.ready(10, 13, 3), true, "3 s after")
	eq(Rules.ready(10, 20, 3), true, "10 s after")
end)

test("cap: nothing fades up to the cap, the excess past it, oldest first by count", function()
	eq(Flight.overflow(0, 30), 0, "empty")
	eq(Flight.overflow(30, 30), 0, "at the cap")
	eq(Flight.overflow(31, 30), 1, "one over")
	eq(Flight.overflow(35, 30), 5, "five over")
end)

test("velocity: speed along the aim plus the arc up", function()
	local x, y, z = Flight.velocity(0.6, 0, 0.8, 10, 4)
	near(x, 6, "x")
	near(y, 4, "y")
	near(z, 8, "z")
	x, y, z = Flight.velocity(0, 1, 0, 10, 4)
	near(x, 0, "x up")
	near(y, 14, "y up")
	near(z, 0, "z up")
end)

test("npc count: the draw, never more than the holders, none with no holders", function()
	local function draw(_: number, max: number): number
		return max
	end
	eq(Rules.npcCount(10, 2, 4, draw), 4, "plenty")
	eq(Rules.npcCount(3, 2, 4, draw), 3, "three holders")
	eq(Rules.npcCount(0, 2, 4, draw), 0, "none")
end)

test("npc aim: toward the target, turned by the angle, rising by the lift, a unit vector", function()
	local x, y, z = Rules.aimToward(0, 0, 10, 0, 0, 0)
	near(x, 1, "flat x")
	near(y, 0, "flat y")
	near(z, 0, "flat z")
	x, y, z = Rules.aimToward(0, 0, 10, 0, math.pi / 2, 0)
	near(x, 0, "turned x")
	near(z, 1, "turned z")
	x, y, z = Rules.aimToward(0, 0, 0, 5, 0, 1)
	local s = 1 / math.sqrt(2)
	near(x, 0, "lifted x")
	near(y, s, "lifted y")
	near(z, s, "lifted z")
	near(x * x + y * y + z * z, 1, "unit")
end)

test("npc aim: straight ahead when the points coincide", function()
	local x, y, z = Rules.aimToward(3, 3, 3, 3, 0, 0)
	near(x, 1, "x")
	near(y, 0, "y")
	near(z, 0, "z")
end)

test("club: in the club box, not in its vestibule, not outside", function()
	local lo, hi = vec(0, 0, 0), vec(100, 20, 50)
	local vLo, vHi = vec(90, 0, 0), vec(100, 20, 10)
	eq(ClubZone.inClub(vec(50, 5, 25), lo, hi, vLo, vHi), true, "the floor")
	eq(ClubZone.inClub(vec(95, 5, 5), lo, hi, vLo, vHi), false, "the vestibule")
	eq(ClubZone.inClub(vec(150, 5, 25), lo, hi, vLo, vHi), false, "outside")
end)

test("names: each table frozen, every name a non-empty string", function()
	local groups: { { [string]: string } } = { Names.Module, Names.Inst, Names.Attr, Names.Marker, Names.Class }
	for _, group in groups do
		eq(table.isfrozen(group), true, "frozen")
		for _, name in group do
			eq(type(name) == "string" and #name > 0, true, "a name")
		end
	end
	eq(table.isfrozen(Names), true, "the table frozen")
end)

test("config: positive times and counts, a sane NPC range", function()
	eq(table.isfrozen(Config), true, "frozen")
	eq(table.isfrozen(Flight), true, "the flight's frozen")
	local positive: { [string]: number } = {
		Gap = Config.Gap,
		MaxOnFloor = Flight.MaxOnFloor,
		Glow = Flight.Glow,
		FadeTime = Flight.FadeTime,
		Speed = Flight.Speed,
		ReleaseTime = Flight.ReleaseTime,
		WarnGap = Config.WarnGap,
	}
	for key, value in positive do
		eq(value > 0, true, key)
	end
	eq(Config.NpcThrows.min >= 1 and Config.NpcThrows.max >= Config.NpcThrows.min, true, "NpcThrows")
	eq(Flight.AnimId >= 0, true, "AnimId")
	local servers: { [string]: boolean } = {}
	for key in Config do
		if type(key) == "string" then
			servers[key] = true
		end
	end
	for key in Flight do
		if type(key) == "string" then
			eq(servers[key], nil, key .. " has one home")
		end
	end
end)

test("npc throw: packed and read back exactly, a stamp near 1.8e9 included", function()
	local t = { at = 1763112345.678901, ax = 0.6, ay = 0.28, az = -0.8 }
	local text = NpcThrow.pack(t)
	local back = NpcThrow.unpack(text)
	assert(back ~= nil, "read back")
	eq(back.at, t.at, "at")
	eq(back.ax, t.ax, "ax")
	eq(back.ay, t.ay, "ay")
	eq(back.az, t.az, "az")
	local tiny = NpcThrow.unpack(NpcThrow.pack({ at = 1, ax = 1e-7, ay = 0, az = -1 }))
	assert(tiny ~= nil, "an exponent reads back")
	eq(tiny.ax, 1e-7, "tiny ax")
end)

test("npc throw: malformed text reads as nothing", function()
	local sep = NpcThrow.Sep
	eq(NpcThrow.unpack(""), nil, "empty")
	eq(NpcThrow.unpack(table.concat({ "1", "2", "3" }, sep)), nil, "three fields")
	eq(NpcThrow.unpack(table.concat({ "1", "2", "3", "4", "5" }, sep)), nil, "five fields")
	eq(NpcThrow.unpack(table.concat({ "1", "nan", "0", "1" }, sep)), nil, "nan")
	eq(NpcThrow.unpack(table.concat({ "1", "inf", "0", "1" }, sep)), nil, "inf")
	eq(NpcThrow.unpack(table.concat({ "0x10", "0", "0", "1" }, sep)), nil, "hex")
	eq(NpcThrow.unpack(table.concat({ " 1", "0", "0", "1" }, sep)), nil, "a space")
	eq(NpcThrow.unpack(table.concat({ "1", "", "0", "1" }, sep)), nil, "an empty field")
end)

test("npc throw: released a wind-up after its stamp, at once when late, never when a wind-up later", function()
	near(assert(NpcThrow.releaseIn(100, 0.5, 99.8), "ahead"), 0.7, "a listener's clock behind the stamp")
	near(assert(NpcThrow.releaseIn(100, 0.5, 100.2), "fresh"), 0.3, "fresh")
	eq(NpcThrow.releaseIn(100, 0.5, 100.5), 0, "at the release")
	eq(NpcThrow.releaseIn(100, 0.5, 100.9), 0, "a slow packet: at once")
	eq(NpcThrow.releaseIn(100, 0.5, 101), 0, "one wind-up late: still thrown")
	eq(NpcThrow.releaseIn(100, 0.5, 101.1), nil, "later: the stick has flown")
end)

test("venue box: a throw's zone is any show venue, the stadium's inverted vestibule refusing nobody", function()
	local rows = VenueHereRules.rows(
		{ club = {}, bowl = { Names = { Config = "BowlLife" } } },
		"club",
		"ClubLife",
		"house",
		"site"
	)
	-- each row's frame keeps a point as it is: the boxes are the test's own, in the same terms as its points
	local function same(_: string, x: number, y: number, z: number): (number, number, number)
		return x, y, z
	end
	local boxes: { [string]: { ClubZone.Point } } = {
		-- ECLIPSE's: a real vestibule at the box's corner
		ClubLife = { vec(0, 0, 0), vec(10, 10, 10), vec(0, 0, 0), vec(2, 2, 2) },
		-- the stadium's: VenueConfig.geometry's vestibule, the box's corners swapped
		BowlLife = { vec(100, 0, 100), vec(200, 50, 200), vec(200, 50, 200), vec(100, 0, 100) },
	}
	local function boxOf(config: string): (ClubZone.Point?, ClubZone.Point?, ClubZone.Point?, ClubZone.Point?)
		local box = boxes[config]
		if box == nil then
			return nil, nil, nil, nil
		end
		return box[1], box[2], box[3], box[4]
	end
	eq(VenueHereRules.at(vec(5, 5, 5), rows, boxOf, same), "club", "in ECLIPSE")
	eq(VenueHereRules.at(vec(1, 1, 1), rows, boxOf, same), nil, "ECLIPSE's vestibule: no throw")
	eq(VenueHereRules.at(vec(150, 25, 150), rows, boxOf, same), "bowl", "in the stadium")
	eq(
		VenueHereRules.at(vec(100, 0, 100), rows, boxOf, same),
		"bowl",
		"on the stadium's corner: its vestibule holds nothing"
	)
	eq(VenueHereRules.at(vec(50, 5, 50), rows, boxOf, same), nil, "between the venues: no throw")
	boxes.BowlLife = nil
	eq(VenueHereRules.at(vec(150, 25, 150), rows, boxOf, same), nil, "a venue not published holds nobody")
	eq(VenueHereRules.at(vec(5, 5, 5), rows, boxOf, same), "club", "ECLIPSE's throws go on without it")
end)

-- a crowd of n holders around (0, 0): each npc's position, and the throws made
local function crowdThrow(n: number): any
	local h: any = { throws = {}, draws = {} }
	local holders = {}
	for i = 1, n do
		table.insert(holders, { model = "model" .. i, root = { Position = { X = 10 * i, Z = 0 } } })
	end
	h.opts = {
		holders = function(): any
			return holders
		end,
		centre = { X = 0, Z = 0 },
		rng = {
			NextInteger = function(_: any, lo: number, hi: number): number
				table.insert(h.draws, { lo, hi })
				return lo
			end,
			NextNumber = function(): number
				return 0
			end,
		},
		throwFrom = function(model: any, aim: any): boolean
			table.insert(h.throws, { model = model, aim = aim })
			return true
		end,
		aim = function(x: number, y: number, z: number): any
			return { x, y, z }
		end,
	}
	return h
end

test("a crowd's throw: a peak throws NpcThrows' draw of the holders, each once, toward the centre, rising", function()
	local h = crowdThrow(10)
	CrowdThrow.onDrop({ peak = true }, h.opts)
	eq(#h.throws, Config.NpcThrows.min, "the draw (this rng's lowest)")
	eq(h.draws[1][1], Config.NpcThrows.min, "the draw's min")
	eq(h.draws[1][2], Config.NpcThrows.max, "the draw's max")
	eq(h.throws[1].model, "model1", "a holder")
	eq(h.throws[2].model, "model2", "another")
	assert(h.throws[1].aim[1] < 0, "toward the centre")
	assert(h.throws[1].aim[2] > 0, "rising")
end)

test("a crowd's throw: never more than the holders, none with none, none on a drop that is no peak", function()
	local h = crowdThrow(1)
	CrowdThrow.onDrop({ peak = true }, h.opts)
	eq(#h.throws, 1, "the one holder")
	local none = crowdThrow(0)
	CrowdThrow.onDrop({ peak = true }, none.opts)
	eq(#none.throws, 0, "no holders")
	local calm = crowdThrow(5)
	CrowdThrow.onDrop({ peak = false }, calm.opts)
	CrowdThrow.onDrop("not a cue", calm.opts)
	eq(#calm.throws, 0, "no peak")
end)

test("holding: in the world with the stick in its hand", function()
	local function modelWith(child: any, parent: any): any
		return {
			Parent = parent,
			FindFirstChild = function(_: any, name: string): any
				return if name == "Stick" then child else nil
			end,
		}
	end
	eq(CrowdThrow.holding({ model = modelWith("stick", "folder") }, "Stick"), true, "holding")
	eq(CrowdThrow.holding({ model = modelWith(nil, "folder") }, "Stick"), false, "no stick")
	eq(CrowdThrow.holding({ model = modelWith("stick", nil) }, "Stick"), false, "gone")
	eq(CrowdThrow.holding({}, "Stick"), false, "no model")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
