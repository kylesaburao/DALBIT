-- Offline test of the DJ line's presence (brief 61 items 70 to 72 and 153.1): MixLineProbe.presence over stub instances
-- shaped as the Building's MusicRooms (BuildNames.MusicRooms' names, the real RoomAt), and the line (MixLine over the real
-- rules and MixConfig) fed from it as Mix.server feeds it: each tick sets the player's venue in a MixVenuePresence, whose changed
-- event is the line's one in or out event, and each tick feeds the line whether the player is absent (MixLineAbsence over the character
-- and the venue). A player outside the hall's music zone drops from the line after MixConfig.Line.OutOfHallSeconds (a DJ at the
-- next tick, an absent DJ after the grace), is no SKIP DJ voter and can't be a B2B guest; inside, they stay, vote and
-- can be invited. MixPresence's box (a plate region) is tested here too, on the real Plan, at the identity frame and on a
-- turned, raised one. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitMix/tests/mix_presence.luau
-- It prints one line per test and the totals; it exits with an error when a test fails. The coordinates are the tests'
-- own: points are plain tables shaped as Vector3 (X, Y, Z), and a room is a centre CFrame stand-in (Position and the
-- PointToObjectSpace RoomAt calls, unturned) with a size, as the Build stamps Room<i> and RoomSize<i>.
local BuildingFrame = require("../../../../build/BuildingFrame")
local BuildNames = require("../../../../build/BuildNames")
local PlaceNames = require("../../../../build/PlaceNames")
local Plan = require("../../../../build/Plan")
local MixConfig = require("../../../ReplicatedStorage/DalbitMix/MixConfig")
local RoomAt = require("../../../../sound/client/RoomAt")
local MixLine = require("../MixLine")
local MixLineAbsence = require("../../../ReplicatedStorage/DalbitMix/MixLineAbsence")
local MixLineProbe = require("../MixLineProbe")
local MixNames = require("../../../ReplicatedStorage/DalbitMix/MixNames")
local MixVenueNames = require("../../../ReplicatedStorage/DalbitMix/MixVenueNames")
local MixVenuePresence = require("../MixVenuePresence")

local N = BuildNames.MusicRooms
local HALL = MixConfig.Audio.HallZone
local Line, Vote = MixConfig.Line, MixConfig.Vote
-- the tests' other zones: a main-floor room zone, the lower floor's rest and a lower-floor room zone
local DINING, LOWER_REST, CLUB = "Dining", "Hwa", "Eclipse"
local OUTCOMES = { Completed = "Completed", Forfeit = "Forfeit", Left = "Left" }

local passed, failed = 0, {}
local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(a, b, what)
	if a ~= b then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

-- ---------------------------------------------------------------- the stub place
local function vec(x, y, z)
	return { X = x, Y = y, Z = z }
end
-- the room over world X x0..x1 and Z z0..z1: its centre CFrame (unturned) and its size, height not tested
local function room(x0, z0, x1, z1)
	local c = vec((x0 + x1) / 2, 0, (z0 + z1) / 2)
	local cframe = {
		Position = c,
		PointToObjectSpace = function(_self, p)
			return vec(p.X - c.X, p.Y - c.Y, p.Z - c.Z)
		end,
	}
	return { cframe = cframe, size = vec(x1 - x0, 0, z1 - z0) }
end

-- a stub instance: its name, class, attributes and children, with the methods the probe calls
local function inst(name, class, attrs, kids)
	local self = { Name = name, ClassName = class }
	function self.FindFirstChild(_, child)
		for _, k in kids or {} do
			if k.Name == child then
				return k
			end
		end
		return nil
	end
	function self.GetChildren(_)
		return table.clone(kids or {})
	end
	function self.GetAttribute(_, key)
		return (attrs or {})[key]
	end
	function self.IsA(_, c)
		return c == class
	end
	return self
end

-- the identity frame (today's) and a turned, raised one (the test's own numbers)
local IDENTITY = { plateX = 0, plateY = 0, siteX = 0, siteY = 0, yaw = 0, y0 = 0 }
local TURNED = { plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 }
local function toPlateIn(frame)
	return function(p): (number, number, number)
		return BuildingFrame.worldToPlate(frame, p.X, p.Y, p.Z)
	end
end

-- the floors: FloorLow 16, FloorHigh 20 (so 18 is the louder floor's line); the box, at the identity frame: world x 0..100,
-- y -10..60, z -100..0 (plate x and y 0..100, z -10..60)
local LOW, HIGH = 16, 20
local BOX = { min = { x = 0, y = 0, z = -10 }, max = { x = 100, y = 100, z = 60 }, toPlate = toPlateIn(IDENTITY) }
local MAIN_Y, LOWER_Y = 25, 5
local DINING_ROOM = room(60, -100, 100, -60)
local CLUB_ROOM = room(0, -30, 30, 0)

-- the Workspace's path to MusicRooms, as Mix.server hands it in
local PATH = { PlaceNames.Root, PlaceNames.Building, BuildNames.Sound.Folder, BuildNames.Templates.MusicRooms }

local function zoneRef(name, floor, rest, rooms)
	local attrs = { [N.Floor] = floor, [N.Rest] = rest }
	for i, r in rooms do
		attrs[N.RoomPrefix .. i] = r.cframe
		attrs[N.RoomSizePrefix .. i] = r.size
	end
	return inst(N.ZonePrefix .. name, "ObjectValue", attrs, {})
end

local function newWorld()
	local music = inst(BuildNames.Templates.MusicRooms, "LocalScript", { [N.FloorLow] = LOW, [N.FloorHigh] = HIGH }, {
		zoneRef(HALL, N.Floors.Main, true, {}),
		zoneRef(DINING, N.Floors.Main, false, { DINING_ROOM }),
		zoneRef(LOWER_REST, N.Floors.Lower, true, {}),
		zoneRef(CLUB, N.Floors.Lower, false, { CLUB_ROOM }),
		-- a door reference: not a zone
		inst(N.DoorPrefix .. "Flush", "ObjectValue", { [N.DoorRoom] = LOWER_REST }, {}),
	})
	local sound = inst(BuildNames.Sound.Folder, "Folder", {}, { music })
	local building = inst(PlaceNames.Building, "Model", {}, { sound })
	return inst("Workspace", "Workspace", {}, { inst(PlaceNames.Root, "Model", {}, { building }) })
end

local function player(id, at)
	local character = if at ~= nil then { PrimaryPart = { Position = at } } else nil
	return { UserId = id, Character = character }
end

-- the presence over the stub place, and what it warned
local function presence(world)
	local said = {}
	local inZone = MixLineProbe.presence(world, function(reason, message)
		table.insert(said, reason .. ": " .. message)
	end, { inside = RoomAt.inside, rooms = RoomAt.rooms, box = BOX, path = PATH, names = N })
	return inZone, said
end

-- places in the stub place
local IN_HALL = vec(20, MAIN_Y, -50)
local IN_DINING = vec(80, MAIN_Y, -80)
local ON_LOWER = vec(50, LOWER_Y, -50)
local IN_CLUB = vec(10, LOWER_Y, -10)
local ABOVE = vec(20, 500, -50) -- over the hall, above the Building (a garden higher up the tower)
local BELOW = vec(20, -500, -50) -- under the hall, below the Building (the ground district)
local OFF_PLATE = vec(150, MAIN_Y, -50)

-- ---------------------------------------------------------------- presence
test("presence: in the hall's zone only on the main floor outside every room zone and inside the Building", function()
	local inZone, said = presence(newWorld())
	eq(inZone(player(1, IN_HALL), HALL), true, "the hall")
	eq(inZone(player(1, vec(20, (LOW + HIGH) / 2, -50)), HALL), true, "the stair's midpoint counts as the main floor")
	eq(inZone(player(1, IN_DINING), HALL), false, "a dining room is its own zone")
	eq(inZone(player(1, ON_LOWER), HALL), false, "the lower floor")
	eq(inZone(player(1, ABOVE), HALL), false, "above the Building")
	eq(inZone(player(1, BELOW), HALL), false, "below the Building")
	eq(inZone(player(1, OFF_PLATE), HALL), false, "off the plate at the hall's height")
	eq(inZone(player(1, nil), HALL), false, "no character")
	eq(#said, 0, "nothing warned")
end)

test("presence: keyed by venue zone (a room zone and a floor's rest)", function()
	local inZone = presence(newWorld())
	eq(inZone(player(1, IN_CLUB), CLUB), true, "in the club's room")
	eq(inZone(player(1, IN_CLUB), LOWER_REST), false, "the club's room is not the lower floor's rest")
	eq(inZone(player(1, ON_LOWER), LOWER_REST), true, "the lower floor's rest")
	eq(inZone(player(1, IN_DINING), DINING), true, "in a dining room")
	eq(inZone(player(1, IN_HALL), CLUB), false, "the hall is not the club")
end)

test("presence: without the Building's MusicRooms every player counts, warned once", function()
	local inZone, said = presence(inst("Workspace", "Workspace", {}, {}))
	eq(inZone(player(1, BELOW), HALL), true, "everyone counts")
	eq(inZone(player(2, ABOVE), HALL), true, "everyone counts")
	eq(#said >= 1, true, "warned")
end)

test("presence: a venue zone MusicRooms doesn't carry counts everyone, warned", function()
	local inZone, said = presence(newWorld())
	eq(inZone(player(1, BELOW), "NoSuchZone"), true, "everyone counts")
	eq(#said, 1, "warned")
end)

test("MixPresence.building spans the plate from the dance pit to the deck's top", function()
	local MixPresence = require("../MixPresence")
	local plan = Plan
	local box = MixPresence.building(toPlateIn(IDENTITY), plan)
	eq(box.min.x, 0, "west")
	eq(box.max.x, plan.PLATE, "east")
	eq(box.min.y, 0, "south")
	eq(box.max.y, plan.PLATE, "north")
	eq(box.min.z, plan.Z_LOWER - plan.PIT_DEPTH, "the pit's floor")
	eq(box.max.z, plan.Z_DECK_TOP, "the deck's top")
end)

test("MixPresence.zoneAt: the box holds the Building's points on a turned, raised frame, and no other", function()
	local MixPresence = require("../MixPresence")
	local plan = Plan
	local box = MixPresence.building(toPlateIn(TURNED), plan)
	local rooms = { zones = {}, low = LOW, high = HIGH, main = N.Floors.Main, lower = N.Floors.Lower, box = box }
	-- a rest zone on each floor, so a point in the box always has a zone
	rooms.zones = {
		{ name = "Zone_MainRest", floor = N.Floors.Main, rest = true, rooms = {} },
		{ name = "Zone_LowerRest", floor = N.Floors.Lower, rest = true, rooms = {} },
	}
	local function never()
		return false
	end
	local function at(x: number, y: number, z: number)
		return vec(BuildingFrame.plateToWorld(TURNED, x, y, z))
	end
	local mid = plan.PLATE / 2
	eq(MixPresence.zoneAt(rooms, never, at(mid, mid, plan.Z_MAIN)) ~= nil, true, "the plate's middle")
	eq(MixPresence.zoneAt(rooms, never, at(1, plan.PLATE - 1, plan.Z_MAIN)) ~= nil, true, "the north-west corner")
	eq(MixPresence.zoneAt(rooms, never, at(-1, mid, plan.Z_MAIN)), nil, "just west of the plate")
	eq(MixPresence.zoneAt(rooms, never, at(mid, plan.PLATE + 1, plan.Z_MAIN)), nil, "just north of the plate")
	eq(MixPresence.zoneAt(rooms, never, at(mid, mid, plan.Z_DECK_TOP + 1)), nil, "over the deck")
	-- a corner of the world axis-aligned box round the plate's corners, a stud in: inside that box, off the turned plate
	local lo, hi = vec(math.huge, 0, math.huge), vec(-math.huge, 0, -math.huge)
	for _, c in { { 0, 0 }, { plan.PLATE, 0 }, { 0, plan.PLATE }, { plan.PLATE, plan.PLATE } } do
		local cx, _, cz = BuildingFrame.plateToWorld(TURNED, c[1], c[2], plan.Z_MAIN)
		lo.X, lo.Z, hi.X, hi.Z = math.min(lo.X, cx), math.min(lo.Z, cz), math.max(hi.X, cx), math.max(hi.Z, cz)
	end
	local _, wy = BuildingFrame.plateToWorld(TURNED, 0, 0, plan.Z_MAIN)
	local off = vec(lo.X + 1, wy, lo.Z + 1)
	local px, py = BuildingFrame.worldToPlate(TURNED, off.X, off.Y, off.Z)
	eq(px < 0 or py < 0 or px > plan.PLATE or py > plan.PLATE, true, "the test point is off the plate")
	eq(MixPresence.zoneAt(rooms, never, off), nil, "off the turned plate")
end)

-- ---------------------------------------------------------------- the line fed from presence
type Rig = {
	line: any,
	clock: { now: number },
	log: { string },
	mine: { [number]: any },
	strip: { last: any },
	where: { [number]: any },
	absent: { [number]: boolean }, -- players with no character this tick (Mix.server's probe: no venue, and absent)
	inZone: (any, string) -> boolean,
	venues: MixVenuePresence.Presence<number>,
}

local function newRig(): Rig
	local log, clock, mine, strip = {}, { now = 1000 }, {}, { last = nil }
	local function note(entry)
		table.insert(log, entry)
	end
	local applied: { owners: string? } = { owners = nil }
	local decks = {
		take = function()
			return true
		end,
		-- each change of owners the line applies, as MixDecks sets only what differs
		apply = function(_, holds)
			local owners = holds.owners
			local entry = "owners:" .. tostring(owners[MixNames.Deck.A]) .. "," .. tostring(owners[MixNames.Deck.B])
			if entry ~= applied.owners then
				applied.owners = entry
				note(entry)
			end
		end,
		fadeToHouse = function() end,
		release = function() end,
		endsAt = function()
			return clock.now + 90
		end,
		louder = function()
			return nil
		end,
		heldDeck = function()
			return nil
		end,
		airDeck = function()
			return MixNames.Deck.A
		end,
		trackOf = function()
			return nil
		end,
		destroy = function() end,
	}
	local line = MixLine.new({
		decks = decks,
		hooks = {
			seat = function()
				return true
			end,
			unseat = function(id, _, outcome)
				note("unseat:" .. id .. ":" .. outcome)
			end,
			job = function()
				return true
			end,
			busy = function()
				return true
			end,
			may = function()
				return true
			end,
		},
		outcomes = OUTCOMES,
		chipId = "ChipId",
		lineWord = "ChipWord",
		now = function()
			return clock.now
		end,
		nameOf = function(id)
			return "P" .. id
		end,
		bump = function()
			return true
		end,
		setRated = function() end,
		crowd = function() end,
		distanceToSpot = function()
			return nil
		end,
		publish = function(newStrip, newMine)
			strip.last = newStrip
			for k in mine do
				mine[k] = nil
			end
			for k, v in newMine do
				mine[k] = v
			end
		end,
		say = function(reason, message)
			note("say:" .. reason .. ": " .. message)
		end,
	} :: any)
	local inZone = presence(newWorld())
	local venues = MixVenuePresence.new()
	venues.connect(function(id: number, from, to)
		if from ~= nil then
			line.setInHall(id, false)
		end
		if to ~= nil then
			line.setInHall(id, true)
		end
	end)
	return {
		line = line,
		clock = clock,
		log = log,
		mine = mine,
		strip = strip,
		where = {},
		absent = {},
		inZone = inZone,
		venues = venues,
	}
end

-- one of Mix.server's ticks: every player's presence in the hall's zone, then the line's clocks
local function tick(rig: Rig)
	for id, at in rig.where do
		local absent = rig.absent[id] == true
		rig.line.setAbsent(id, absent)
		local inHall = not absent and rig.inZone(player(id, at), HALL)
		rig.venues.set(id, if inHall then MixVenueNames.Id.Hall else nil)
	end
	rig.line.tick()
end

local function seatDj(rig: Rig, id: number)
	rig.where[id] = IN_HALL
	tick(rig)
	rig.line.join(id)
	rig.line.takeDecks(id)
end

local function count(log, entry)
	local n = 0
	for _, e in log do
		if e == entry then
			n += 1
		end
	end
	return n
end

test("item 70: a line holder out of the hall drops after OutOfHallSeconds; one in the hall stays", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.where[2], rig.where[3] = IN_HALL, IN_HALL
	tick(rig)
	rig.line.join(2)
	rig.line.join(3)
	rig.where[2] = IN_DINING
	tick(rig)
	rig.clock.now += Line.OutOfHallSeconds
	tick(rig)
	eq(rig.mine[2] == nil or rig.mine[2].state == nil, true, "the one out of the hall left the line")
	eq(rig.mine[3] ~= nil and rig.mine[3].place ~= nil, true, "the one in the hall keeps their place")
end)

-- brief 86 item 7.5: catches a DJ who walks or teleports out keeping the decks for the grace
test(
	"item 174: a DJ who walks out of the music area loses the seat at the next tick, once; the next player is called",
	function()
		local rig = newRig()
		seatDj(rig, 1)
		rig.where[2] = IN_HALL
		tick(rig)
		rig.line.join(2)
		rig.where[1] = IN_DINING
		tick(rig)
		eq(count(rig.log, "unseat:1:" .. OUTCOMES.Left), 1, "the DJ out of the area keeps the seat")
		eq(rig.mine[2] ~= nil and rig.mine[2].state, MixNames.LineState.CalledUp, "the next player is not called")
		rig.clock.now += Line.OutOfHallSeconds
		tick(rig)
		eq(count(rig.log, "unseat:1:" .. OUTCOMES.Left), 1, "the seat ended twice")
	end
)

-- brief 86 item 7.5: catches a respawning DJ (no character) removed before the grace
test("item 7.5: a DJ with no character keeps the seat for the grace, then loses it once", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.absent[1] = true
	tick(rig)
	rig.clock.now += Line.OutOfHallSeconds - 1
	tick(rig)
	eq(count(rig.log, "unseat:1:" .. OUTCOMES.Left), 0, "the seat ended before the grace")
	rig.clock.now += 1
	tick(rig)
	eq(count(rig.log, "unseat:1:" .. OUTCOMES.Left), 1, "the absent DJ out past the grace keeps the seat")
end)

-- the server's tick with MixLineAbsence between the probe and the line: characters[id] is the character that places the player
-- (nil: none), where[id] where it stands
local function trackedTick(rig: Rig, absence: MixLineAbsence.Absence, characters: { [number]: unknown })
	for id, at in rig.where do
		local character = characters[id]
		local inHall = character ~= nil and rig.inZone(player(id, at), HALL)
		rig.line.setAbsent(id, absence.absent(id, character, if inHall then MixVenueNames.Id.Hall else nil))
		rig.venues.set(id, if inHall then MixVenueNames.Id.Hall else nil)
	end
	rig.line.tick()
end

local function trackedDj(rig: Rig, absence: MixLineAbsence.Absence, characters: { [number]: unknown }, id: number)
	rig.where[id] = IN_HALL
	characters[id] = { name = "first" }
	trackedTick(rig, absence, characters)
	rig.line.join(id)
	rig.line.takeDecks(id)
end

-- brief 86 item 7.5: catches a DJ who dies and respawns at the lobby spawn losing the decks at once
test(
	"item 7.5: a DJ who died and respawned outside the area keeps the seat for the grace, then loses it once",
	function()
		local rig, absence, characters = newRig(), MixLineAbsence.new(), {}
		trackedDj(rig, absence, characters, 1)
		absence.died(1, characters[1])
		characters[1] = nil
		trackedTick(rig, absence, characters)
		characters[1] = { name = "respawned" }
		rig.where[1] = IN_DINING
		trackedTick(rig, absence, characters)
		rig.clock.now += Line.OutOfHallSeconds - 1
		trackedTick(rig, absence, characters)
		eq(count(rig.log, "unseat:1:" .. OUTCOMES.Left), 0, "the respawned DJ lost the seat before the grace")
		rig.clock.now += 1
		trackedTick(rig, absence, characters)
		eq(count(rig.log, "unseat:1:" .. OUTCOMES.Left), 1, "the respawned DJ kept the seat past the grace")
	end
)

-- brief 86 item 7.5: catches an absence that never clears, so a DJ who respawned and walked back in keeps a grace out of the area
test(
	"item 7.5: a DJ who respawned and walked into the area is present again, and ends at once on leaving it",
	function()
		local rig, absence, characters = newRig(), MixLineAbsence.new(), {}
		trackedDj(rig, absence, characters, 1)
		absence.died(1, characters[1])
		characters[1] = { name = "respawned" }
		rig.where[1] = IN_DINING
		trackedTick(rig, absence, characters)
		rig.where[1] = IN_HALL
		trackedTick(rig, absence, characters)
		eq(count(rig.log, "unseat:1:" .. OUTCOMES.Left), 0, "the DJ back in the area lost the seat")
		rig.where[1] = IN_DINING
		trackedTick(rig, absence, characters)
		eq(count(rig.log, "unseat:1:" .. OUTCOMES.Left), 1, "the living DJ present outside kept the seat")
	end
)

-- brief 86 item 7.5: catches a living DJ teleported out being graced like a respawn
test("item 7.5: a living DJ teleported out of the area loses the seat at the next tick", function()
	local rig, absence, characters = newRig(), MixLineAbsence.new(), {}
	trackedDj(rig, absence, characters, 1)
	rig.where[1] = IN_DINING
	trackedTick(rig, absence, characters)
	eq(count(rig.log, "unseat:1:" .. OUTCOMES.Left), 1, "the teleported DJ kept the seat")
end)

test("item 70: a line holder above or below the Building is out of the hall too", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.where[2], rig.where[3] = ABOVE, BELOW
	tick(rig)
	rig.line.join(2)
	rig.line.join(3)
	rig.clock.now += Line.OutOfHallSeconds
	tick(rig)
	eq(rig.mine[2] == nil or rig.mine[2].state == nil, true, "above: dropped")
	eq(rig.mine[3] == nil or rig.mine[3].state == nil, true, "below: dropped")
end)

test("item 71: only players in the hall vote to skip; one outside can't start or join a vote", function()
	local rig = newRig()
	seatDj(rig, 1)
	for id = 11, 10 + Vote.MinVoters do
		rig.where[id] = IN_HALL
	end
	rig.where[20] = ON_LOWER
	rig.clock.now += Vote.NotBeforeSeconds + 1
	tick(rig)
	rig.line.voteStart(20)
	eq(rig.strip.last.voteText, nil, "the outsider's start is refused")
	rig.line.voteStart(11)
	eq(rig.strip.last.voteText ~= nil, true, "an insider starts the vote")
	eq(rig.mine[12] ~= nil and rig.mine[12].canVote, true, "an insider may vote")
	eq(rig.mine[20] ~= nil and rig.mine[20].canVote, false, "the outsider may not")
end)

test("item 72: a B2B invite reaches a player in the hall, never one outside", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.where[5], rig.where[6] = IN_CLUB, IN_HALL
	tick(rig)
	rig.line.invite(1, 5)
	eq(rig.mine[5] ~= nil and rig.mine[5].invite ~= nil, false, "no invite outside the hall")
	rig.line.accept(5)
	eq(count(rig.log, "owners:1,5"), 0, "the outsider is not a guest")
	rig.line.invite(1, 6)
	eq(rig.mine[6] ~= nil and rig.mine[6].invite ~= nil, true, "the insider is invited")
	rig.line.accept(6)
	eq(count(rig.log, "owners:1,6"), 1, "the insider is the guest (the host keeps deck A)")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
