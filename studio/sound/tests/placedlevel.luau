-- Offline tests for a placed zone's level and chain (the pure module studio/sound/PlacedLevel.luau; brief 61 item 182)
-- in the real Kit and plans: Kit.Sound.PlacedLevel.Hanmadang's reach recomputed from the stadium's sound points
-- (SeoulPlan.Production.SoundPoints, Spots.Floor.Centre at Kit.Detail.SOUND_Z) and the zone's Placed roll-off; the
-- floor's centre as its loudest point; the centre heard overDb above the hall's DJ music at its row's overAt (within
-- LEVEL_DB); every peak there at or below the ceiling; and the chain on a mock wiring: player -> Drive -> Limit -> Trim
-- -> the emitters, the player's own wires gone, and what MusicFade.outputs follows (through effects only) reaching
-- Drive. Kit's source is passed in as text and loaded by studio/npc/tests/kitload.luau. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/sound/tests/placedlevel.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The tolerances and
-- the floor's sampling steps are the tests' own; the mock's names and volumes are its own.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../npc/tests/kitload")
local Plan = require("../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
local Production = require("../../context/SeoulPlanProduction")
local PlacedLevel = require("../PlacedLevel")

local S = Kit.Sound
local ZONE = "Hanmadang"
local ROW = S.PlacedLevel[ZONE]
local ROUNDING = 0.005 -- Kit states reach to 0.01
local LEVEL_DB = 0.5 -- the brief's tolerance on the level
local FLOOR_DB = 0.1 -- how far any floor point may sit above the centre
local STEP_R, STEP_DEG = 6, 10 -- the floor's sampling, a coarse sample
local EPS = 1e-9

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

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local function near(a: number, b: number, tolerance: number, what: string)
	if math.abs(a - b) > tolerance then
		error(`{what}: {a} vs {b} (tolerance {tolerance})`, 2)
	end
end

local function db(amplitude: number): number
	return 20 * math.log10(amplitude)
end

-- the stadium's emitters and a floor point at ear height, in the plan's frame (heights from Root.z)
local points = {}
for _, p in Production.SoundPoints do
	table.insert(points, p.Position)
end
local floor = Production.Spots.Floor
local function ear(x: number, y: number): { number }
	return { x, y, floor.Z + Kit.Detail.SOUND_Z }
end
local centre = ear(floor.Centre[1], floor.Centre[2])
local placed = S.Placed[ZONE]
local function reachAt(at: { number }): number
	return PlacedLevel.reach(points, at, placed.near, placed.far)
end

-- the hall: its DJ zone's track volume at its built fader, heard at the row's point from its emitter
local hall = S.Zones[ROW.over]
local hallKey = hall.sounds[1]
local hallVolume = S.Assets[hallKey].volume
	* (if hall.faded ~= nil and hall.faded[hallKey] ~= nil then hall.faded[hallKey] else 1)
local hallLevel = hallVolume
	* PlacedLevel.roll(
		math.sqrt((ROW.overFrom[1] - ROW.overAt[1]) ^ 2 + (ROW.overFrom[2] - ROW.overAt[2]) ^ 2),
		hall.near,
		hall.far
	)
local volume = S.Assets[placed.sounds[1]].volume
local levels = PlacedLevel.levels(ROW, volume, hallVolume, hall)

test("roll: full within near, none from far, even between", function()
	near(PlacedLevel.roll(10, 20, 180), 1, EPS, "inside near")
	near(PlacedLevel.roll(180, 20, 180), 0, EPS, "at far")
	near(PlacedLevel.roll(500, 20, 180), 0, EPS, "past far")
	near(PlacedLevel.roll(100, 20, 180), 0.5, EPS, "half way")
end)

test("Kit's reach is the plan's summed roll-off at the floor's centre", function()
	truthy(#points > 0, "no SoundPoints in the stadium's plan")
	near(ROW.reach, reachAt(centre), ROUNDING, "Kit.Sound.PlacedLevel." .. ZONE .. ".reach")
end)

test("the hall's reference is its DJ's emitter heard at the dance floor's front", function()
	truthy(ROW.overFrom == Plan.DJ_SPOT and ROW.overAt == Plan.DJ_FRONT, "overFrom/overAt aren't Plan.DJ_SPOT/DJ_FRONT")
	truthy(hallLevel > 0, "the hall's DJ is silent at its dance floor")
end)

test("the floor's centre is its loudest point", function()
	local most = 0
	for r = 0, floor.OuterR, STEP_R do
		for deg = 0, 360 - STEP_DEG, STEP_DEG do
			local a = math.rad(deg)
			most = math.max(most, reachAt(ear(floor.Centre[1] + r * math.cos(a), floor.Centre[2] + r * math.sin(a))))
		end
	end
	truthy(db(most / reachAt(centre)) <= FLOOR_DB, `a floor point reaches {most}, over the centre's {reachAt(centre)}`)
end)

test("the centre is heard overDb above the hall's DJ music", function()
	local heard = PlacedLevel.heard(levels, volume, reachAt(centre))
	near(db(heard / hallLevel), ROW.overDb, LEVEL_DB, "the centre over the hall (dB)")
	near(ROW.overDb, 8, EPS, "the user's choice, Clearly louder (+8 dB)")
	truthy(levels.gain < 1, "the gain lowers the stadium")
end)

test("every peak at the centre stays at or below the ceiling", function()
	near(ROW.ceilingDb, -1, EPS, "the brief's ceiling (dBFS)")
	near(levels.ceilingDb, ROW.ceilingDb, EPS, "the limiter's MaxLevel")
	-- a full-scale peak through the player, Drive and the limiter, then Trim and the emitters' sum
	local limited = math.min(volume * levels.drive, 10 ^ (levels.ceilingDb / 20))
	truthy(db(limited * levels.trim * reachAt(centre)) <= levels.ceilingDb + LEVEL_DB / 10, "a peak over the ceiling")
end)

-- a mock wiring: instances are tables, wires { from, to }
type Node = { name: string, class: string, volume: number?, maxLevel: number? }
type MockWire = { from: Node, to: Node }
local EFFECTS = { AudioFilter = true, AudioEcho = true } -- what MusicFade.outputs follows through
local function mock()
	local wires: { MockWire } = {}
	local api: PlacedLevel.Api<Node, MockWire> = {
		wiresFrom = function(source: Node): { MockWire }
			local out = {}
			for _, w in wires do
				if w.from == source then
					table.insert(out, w)
				end
			end
			return out
		end,
		target = function(w: MockWire): Node
			return w.to
		end,
		fader = function(name: string, v: number): Node
			return { name = name, class = "AudioFader", volume = v }
		end,
		limiter = function(name: string, maxLevel: number): Node
			return { name = name, class = "AudioLimiter", maxLevel = maxLevel }
		end,
		wire = function(from: Node, to: Node): MockWire
			local w = { from = from, to = to }
			table.insert(wires, w)
			return w
		end,
		unwire = function(w: MockWire)
			table.remove(wires, table.find(wires, w) :: number)
		end,
	}
	return api, wires
end
local function outputs(wires: { MockWire }, player: Node): { Node }
	local out = {}
	for _, w in wires do
		if w.from == player then
			if EFFECTS[w.to.class] then
				for _, t in outputs(wires, w.to) do
					table.insert(out, t)
				end
			else
				table.insert(out, w.to)
			end
		end
	end
	return out
end

test("the chain sits between the player and every emitter it fed", function()
	local api, wires = mock()
	local player: Node = { name = "Player", class = "AudioPlayer" }
	local other: Node = { name = "Other", class = "AudioPlayer" }
	local emitters = {}
	for i = 1, 3 do
		local e = { name = "Emitter" .. i, class = "AudioEmitter" }
		table.insert(emitters, e)
		api.wire(player, e)
	end
	local kept = api.wire(other, emitters[1])
	local got = PlacedLevel.insert(api, player, levels)
	truthy(got ~= nil, "nothing inserted")
	local chain = got :: PlacedLevel.Inserted<Node>
	local N = PlacedLevel.Names
	truthy(
		chain.drive.name == N.Drive and chain.limit.name == N.Limit and chain.trim.name == N.Trim,
		"the chain's names"
	)
	near(chain.drive.volume :: number, levels.drive, EPS, "Drive's volume")
	near(chain.trim.volume :: number, levels.trim, EPS, "Trim's volume")
	near(chain.limit.maxLevel :: number, ROW.ceilingDb, EPS, "Limit's MaxLevel")
	local from = api.wiresFrom(player)
	truthy(#from == 1 and from[1].to == chain.drive, "the player feeds Drive alone")
	truthy(api.wiresFrom(chain.drive)[1].to == chain.limit, "Drive feeds Limit")
	truthy(api.wiresFrom(chain.limit)[1].to == chain.trim, "Limit feeds Trim")
	local fed = {}
	for _, w in api.wiresFrom(chain.trim) do
		fed[w.to] = true
	end
	for _, e in emitters do
		truthy(fed[e], "Trim doesn't feed " .. e.name)
	end
	truthy(table.find(wires, kept) ~= nil, "another source's wire was touched")
	local out = outputs(wires, player)
	truthy(
		#out == 1 and out[1] == chain.drive,
		"MusicFade.outputs doesn't reach Drive, so the decks would skip the chain"
	)
end)

test("a player with no wires gets no chain", function()
	local api, wires = mock()
	truthy(PlacedLevel.insert(api, { name = "Player", class = "AudioPlayer" }, levels) == nil, "a chain from nothing")
	truthy(#wires == 0, "wires made")
end)

print(`{passed} passed, {#failed} failed`)
if #failed > 0 then
	error(`{#failed} failed: {table.concat(failed, ", ")}`)
end
