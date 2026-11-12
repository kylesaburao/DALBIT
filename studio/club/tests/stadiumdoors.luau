--!strict
-- Offline tests of the stadium's sliding doors (brief 65 answer 1): the rule (studio/club/client/StadiumDoorRules.luau:
-- shut by default, a player's approach within Radius opens it, it shuts HoldMargin after the approach clears, the
-- fraction runs at 1 / Duration and carries on from where it stood when it turns, the pose's ease, an NPC's hold, the
-- wait before an NPC walks through), the leaves' discovery (studio/club/client/StadiumDoorLeaves.luau) on mocks built to
-- the contract (SeoulNames.StadiumDoors: 4 leaves, two tracks a side, at each doored entrance, whatever its kind: the
-- Arrival, Exits 01, 02, 05, 06, 09 and 10, and the tower joints' three openings each, their two exits and gallery), the
-- crowd's shared holds (studio/club/StadiumDoorHolds.luau), and the client names' mirror of SeoulNames.StadiumDoors.
-- Values are Kit.StadiumDoors' and the crowd's walk speeds Kit.ClubLife's. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/stadiumdoors.luau kit studio/npc/tests/kit.luau
local kitSrc, stubsHostSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local SeoulNames = require("../../context/SeoulNames")
local Names = require("../client/StadiumDoorNames")
local Rules = require("../client/StadiumDoorRules")
local Leaves = require("../client/StadiumDoorLeaves")
local Holds = require("../StadiumDoorHolds")

local V = Kit.StadiumDoors
local MOTION = Names.Motion
local ATTR = Names.Attr
local EPS = 1e-9 -- why: float noise in the fraction's arithmetic, far under any visible pose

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
local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end
local function near(a: number?, b: number, what: string)
	if a == nil or math.abs(a - b) > EPS then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

-- the door's fraction open at now
local function fracAt(door: Rules.Door, now: number): number?
	return Rules.frac(door.motion, door.from, door.start, now, V.Duration)
end

local INSIDE = V.Radius / 2 -- a player well within the radius
local OUTSIDE = V.Radius * 2 -- a player well outside it

-- ------------------------------------------------------------------ the names

test("the client names mirror SeoulNames.StadiumDoors", function()
	local S = SeoulNames.StadiumDoors
	eq(Names.Leaf, S.Leaf, "Leaf")
	eq(Names.Tag, S.Tag, "Tag")
	for key, name in S.Attr do
		eq(Names.Attr[key], name, "Attr." .. key)
	end
	for key, name in Names.Attr do
		eq(S.Attr[key], name, "SeoulNames' Attr." .. key)
	end
end)

-- ------------------------------------------------------------------ the rule

test("a new door is shut and stays shut with nobody near", function()
	local door = Rules.new()
	near(fracAt(door, 0), 0, "shut at 0")
	eq(Rules.step(door, 10, nil, false, V), false, "no player: no turn")
	eq(Rules.step(door, 11, OUTSIDE, false, V), false, "a player outside the radius: no turn")
	near(fracAt(door, 11), 0, "still shut")
	eq(Rules.settled(door.motion, door.from, door.start, 11, V.Duration), true, "settled shut")
end)

test("a player's approach within Radius opens it over Duration", function()
	local door = Rules.new()
	eq(Rules.step(door, 5, V.Radius, false, V), true, "a player at the radius turns it")
	eq(door.motion, MOTION.Opening, "opening")
	eq(door.start, 5, "from now")
	near(fracAt(door, 5), 0, "shut as it starts")
	near(fracAt(door, 5 + V.Duration / 2), 0.5, "half open half way")
	near(fracAt(door, 5 + V.Duration), 1, "open after Duration")
	eq(Rules.settled(door.motion, door.from, door.start, 5 + V.Duration / 2, V.Duration), false, "moving half way")
	eq(Rules.settled(door.motion, door.from, door.start, 5 + V.Duration, V.Duration), true, "settled open")
	eq(Rules.step(door, 5 + V.Duration, INSIDE, false, V), false, "the player still near: no turn")
end)

test("it shuts HoldMargin after the approach clears", function()
	local door = Rules.new()
	Rules.step(door, 0, INSIDE, false, V)
	local last = V.Duration * 3 -- the last look with the player near
	Rules.step(door, last, INSIDE, false, V)
	eq(Rules.step(door, last + V.HoldMargin / 2, nil, false, V), false, "cleared inside the margin: no turn")
	eq(door.motion, MOTION.Opening, "still open")
	local shutAt = last + V.HoldMargin
	eq(Rules.step(door, shutAt, OUTSIDE, false, V), true, "the margin over: it turns")
	eq(door.motion, MOTION.Closing, "closing")
	near(door.from, 1, "from fully open")
	near(fracAt(door, shutAt + V.Duration), 0, "shut after Duration")
end)

test("a reopen while shutting carries on from where it stood", function()
	local door = Rules.new()
	Rules.step(door, 0, INSIDE, false, V)
	local close = V.Duration + V.HoldMargin
	Rules.step(door, close, nil, false, V)
	eq(door.motion, MOTION.Closing, "closing")
	local turn = close + V.Duration / 4
	local before = fracAt(door, turn) :: number
	near(before, 0.75, "a quarter shut")
	eq(Rules.step(door, turn, INSIDE, false, V), true, "a player back: it turns")
	eq(door.motion, MOTION.Opening, "opening again")
	near(fracAt(door, turn), before, "no jump at the turn")
	near(Rules.ease(fracAt(door, turn) :: number), Rules.ease(before), "the pose does not jump")
	near(fracAt(door, turn + V.Duration / 4), 1, "open again after the quarter it lost")
end)

test("an NPC's hold opens it with no player near, and it shuts after the hold and the margin", function()
	local door = Rules.new()
	eq(Rules.step(door, 0, nil, true, V), true, "held: it opens")
	eq(door.motion, MOTION.Opening, "opening")
	eq(Rules.step(door, 1, OUTSIDE, true, V), false, "still held")
	eq(Rules.step(door, 1 + V.HoldMargin / 2, OUTSIDE, false, V), false, "let go: the margin holds it")
	eq(Rules.step(door, 1 + V.HoldMargin, OUTSIDE, false, V), true, "the margin over: it turns")
	eq(door.motion, MOTION.Closing, "closing")
end)

test("the wait before walking through is the time left to open", function()
	near(Rules.openWait(MOTION.Closing, 0, 0, 100, V.Duration), V.Duration, "a shut door: Duration")
	near(Rules.openWait(MOTION.Opening, 0, 10, 10 + V.Duration / 4, V.Duration), V.Duration * 3 / 4, "opening")
	near(Rules.openWait(MOTION.Opening, 0, 0, V.Duration * 2, V.Duration), 0, "open: none")
	near(Rules.openWait(MOTION.Closing, 1, 0, V.Duration / 4, V.Duration), V.Duration / 4, "closing: the share it lost")
	near(Rules.openWait(nil, nil, nil, 0, V.Duration), V.Duration, "no state: Duration")
end)

test("no motion: no fraction, so the leaves stay as built", function()
	eq(Rules.frac(nil, nil, nil, 0, V.Duration), nil, "none")
	eq(Rules.frac("Ajar", 0, 0, 0, V.Duration), nil, "an unknown motion")
	near(Rules.frac(MOTION.Opening, nil, nil, 3, V.Duration), 0, "no from or start: from 0, now")
end)

test("the pose's ease runs from 0 to 1 and never backwards", function()
	near(Rules.ease(0), 0, "0")
	near(Rules.ease(1), 1, "1")
	near(Rules.ease(0.5), 0.5, "half")
	near(Rules.ease(-1), 0, "clamped low")
	near(Rules.ease(2), 1, "clamped high")
	local last = 0
	for i = 1, 20 do
		local e = Rules.ease(i / 20)
		assert(e >= last, "monotonic at " .. i)
		last = e
	end
end)

test("a crowd walker covers less than Radius while a door opens", function()
	local fastest = math.max(Kit.ClubLife.WalkSpeed, Kit.ClubLife.RunSpeed)
	assert(fastest * V.Duration < V.Radius, "Radius must be past what a walker covers in Duration")
end)

-- ------------------------------------------------------------------ the leaves

type Pivot = { x: number, y: number, z: number }
type Mock = { attrs: { [string]: unknown } }

local function asPivot(v: unknown): Pivot?
	return if type(v) == "table" and type((v :: { x: unknown }).x) == "number" then v :: Pivot else nil
end
local function position(p: Pivot): Leaves.Point
	return { x = p.x, y = p.y, z = p.z }
end
local function readMock(m: Mock): (Leaves.Leaf<Pivot>?, string?)
	return Leaves.read(function(key: string): unknown
		return m.attrs[key]
	end, asPivot)
end

-- the contract's doored exits, by number: those beside the Arrival's (intent 11 of docs/builders/b5-rust-seoul.md) and
-- the tower joints' exits either side of each gallery (tools/rs/seoul-stadium/src/doors/spec.rs, joints)
local DOORED_EXITS = table.freeze({ 1, 2, 5, 6, 9, 10 })
local JOINT_EXITS = table.freeze({ 3, 4, 7, 8, 11, 12 })

-- the contract's entrances by SeoulNames.Stadium's model names: the Arrival, every doored exit and the galleries
local function entranceNames(): { string }
	local M = SeoulNames.Stadium.Model
	local out = { M.Arrival }
	for _, numbers in { DOORED_EXITS, JOINT_EXITS } do
		for _, n in numbers do
			table.insert(out, M.Exit .. string.format(SeoulNames.Stadium.NumberFormat, n))
		end
	end
	for _, gallery in M.Galleries do
		table.insert(out, gallery)
	end
	return out
end

-- the leaves at one entrance: a leaf for each track and side
local function perEntrance(): number
	local tracks, sides = 0, 0
	for _ in Names.Track do
		tracks += 1
	end
	for _ in Names.Side do
		sides += 1
	end
	return tracks * sides
end

-- an entrance's four leaves to the contract: two tracks, a side each, closed about (cx, 0, 0), open apart
local function leavesAt(name: string, cx: number): { Mock }
	local out = {}
	for _, track in Names.Track do
		for _, side in Names.Side do
			table.insert(out, {
				attrs = {
					[ATTR.Entrance] = name,
					[ATTR.Side] = side,
					[ATTR.Track] = track,
					[ATTR.ClosedPivot] = { x = cx + side, y = 0, z = track },
					[ATTR.OpenPivot] = { x = cx + side * 4, y = 0, z = track },
				},
			})
		end
	end
	return out
end

test("a leaf built to the contract reads", function()
	local m = leavesAt(SeoulNames.Stadium.Model.Arrival, 0)[1]
	local data, why = readMock(m)
	assert(data ~= nil, tostring(why))
	eq(data.entrance, SeoulNames.Stadium.Model.Arrival, "entrance")
	eq(data.side, m.attrs[ATTR.Side], "side")
	eq(data.track, m.attrs[ATTR.Track], "track")
	eq(data.closed, m.attrs[ATTR.ClosedPivot], "closed pivot")
	eq(data.open, m.attrs[ATTR.OpenPivot], "open pivot")
end)

test("a leaf with a missing or mistyped attribute is refused with its reason", function()
	local R = Leaves.Reason
	local function broken(key: string, value: unknown): string?
		local m = leavesAt(SeoulNames.Stadium.Model.Arrival, 0)[1]
		m.attrs[key] = value
		local data, why = readMock(m)
		eq(data, nil, key .. " refused")
		return why
	end
	eq(broken(ATTR.Entrance, nil), R.NoEntrance, "no Entrance")
	eq(broken(ATTR.Entrance, ""), R.NoEntrance, "an empty Entrance")
	eq(broken(ATTR.Side, 0), R.BadSide, "Side 0")
	eq(broken(ATTR.Side, "1"), R.BadSide, "Side a string")
	eq(broken(ATTR.Track, 3), R.BadTrack, "Track 3")
	eq(broken(ATTR.OpenPivot, nil), R.BadPivot .. " (" .. ATTR.OpenPivot .. ")", "no OpenPivot")
	eq(broken(ATTR.ClosedPivot, 5), R.BadPivot .. " (" .. ATTR.ClosedPivot .. ")", "ClosedPivot a number")
end)

test("every doored entrance's leaves, the Arrival, the exits and the galleries, group by their Entrance", function()
	local reg = Leaves.new(position)
	local names = entranceNames()
	local each = perEntrance()
	for i, name in names do
		for _, m in leavesAt(name, i * 100) do
			local data = readMock(m)
			assert(data ~= nil, "reads")
			eq(reg.add(m, data), name, "its entrance")
		end
	end
	local count, leaves = 0, 0
	for name, e in reg.entrances() do
		count += 1
		leaves += e.count
		eq(e.name, name, "named")
		eq(e.count, each, name .. "'s leaves")
	end
	eq(count, #names, "entrances")
	eq(leaves, #names * each, "leaves")
	for i, name in names do
		local e = reg.entrance(name)
		assert(e ~= nil, name .. " held")
		near(e.centre.x, i * 100, name .. "'s centre x")
		near(e.centre.y, 0, name .. "'s centre y")
		near(e.centre.z, 1.5, name .. "'s centre z: between the tracks")
	end
end)

test("a leaf streamed out and in again leaves and rejoins its entrance", function()
	local reg = Leaves.new(position)
	local name = SeoulNames.Stadium.Model.Arrival
	local mocks = leavesAt(name, 0)
	for _, m in mocks do
		reg.add(m, readMock(m) :: Leaves.Leaf<Pivot>)
	end
	eq(reg.remove(mocks[1]), name, "removed from its entrance")
	eq((reg.entrance(name) :: Leaves.Entrance<Mock, Pivot>).count, 3, "three left")
	eq(reg.remove(mocks[1]), nil, "a second remove: not held")
	reg.add(mocks[1], readMock(mocks[1]) :: Leaves.Leaf<Pivot>)
	eq((reg.entrance(name) :: Leaves.Entrance<Mock, Pivot>).count, 4, "back to four")
	for _, m in mocks do
		reg.remove(m)
	end
	eq(reg.entrance(name), nil, "an entrance with no leaves is gone")
end)

test("a leaf added again under another entrance moves there", function()
	local reg = Leaves.new(position)
	local M = SeoulNames.Stadium.Model
	local m = leavesAt(M.Arrival, 0)[1]
	reg.add(m, readMock(m) :: Leaves.Leaf<Pivot>)
	local other = M.Exit .. string.format(SeoulNames.Stadium.NumberFormat, 1)
	m.attrs[ATTR.Entrance] = other
	eq(reg.add(m, readMock(m) :: Leaves.Leaf<Pivot>), other, "its new entrance")
	eq(reg.entrance(M.Arrival), nil, "gone from the old one")
	eq((reg.entrance(other) :: Leaves.Entrance<Mock, Pivot>).count, 1, "in the new one")
end)

-- ------------------------------------------------------------------ the crowd's holds

test("the crowd's holds are counted per entrance, and turn only at the first take and the last give", function()
	local told: { string } = {}
	local unlisten = Holds.listen(function(entrance: string)
		table.insert(told, entrance)
	end)
	local a = SeoulNames.Stadium.Model.Arrival
	eq(Holds.held(a), false, "not held")
	Holds.take(a)
	Holds.take(a)
	eq(Holds.held(a), true, "held")
	eq(#told, 1, "told once at the first take")
	Holds.give(a)
	eq(Holds.held(a), true, "one still holds it")
	Holds.give(a)
	eq(Holds.held(a), false, "let go")
	eq(#told, 2, "told at the last give")
	Holds.give(a)
	eq(#told, 2, "a give with none holding: nothing")
	unlisten()
	Holds.take(a)
	eq(#told, 2, "a removed listener is not told")
	Holds.give(a)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("stadiumdoors: " .. table.concat(failed, ", "))
end
