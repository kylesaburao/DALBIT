--!strict
-- Offline test of what a venue other than the hall changes on the DJ line's server (brief 61 items 146 to 148; DalbitMix/MixLine.luau,
-- MixLineApply.luau and MixLinePublish.luau over the real rules): the seat flags (deps.retiresNpc false books every DJ beside the chip's
-- NPC DJ and apart, so no seat of it takes over the NPC's name; nil keeps the hall's first DJ retiring it, its seats not apart), the one carry-off rule (any seat end leaves the booth: deps.carryOff gets
-- exactly the players whose seat went from held to Off, however it ended) and the owns filter (each player's own attributes come
-- from the one line that owns them, LineVenue naming the line that holds them; the old owner's release clears what it wrote) and a
-- paused line's Closed on the strip and each view, set through MixLine.setClosed (an act: settled and published); ECLIPSE's feed
-- (MixClubFeed: closed while the club's event or a guest set is on, open with neither, with no folder, with Hina missing, and
-- for a guest set when DalbitClub's GuestSetFlag was not found; item 192.2). Stub decks, a stub shift book, a stub clock and stand-in attribute holders. Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitMix/tests/mix_line_venue.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../../../ReplicatedStorage/DalbitMix/MixConfig")
local MixLineNames = require("../../../ReplicatedStorage/DalbitMix/MixLineNames")
local MixLinePanel = require("../../../ReplicatedStorage/DalbitMix/MixLinePanel")
local MixLineRules = require("../../../ReplicatedStorage/DalbitMix/MixLineRules")
local MixLineView = require("../../../ReplicatedStorage/DalbitMix/MixLineView")
local MixNames = require("../../../ReplicatedStorage/DalbitMix/MixNames")
local MixVenueLine = require("../../../ReplicatedStorage/DalbitMix/MixVenueLine")
local MixVenueNames = require("../../../ReplicatedStorage/DalbitMix/MixVenueNames")
local MixClubFeed = require("../MixClubFeed")
local MixLine = require("../MixLine")
local MixLinePublish = require("../MixLinePublish")
local SeatEnd = MixLineNames.SeatEnd

local Deck, Mine, Strip = MixNames.Deck, MixLineNames.Mine, MixLineNames.Strip
local LineVenue = MixVenueNames.Attr.LineVenue
local Off = MixLineRules.SeatPhase.Off

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end

local DJ, GUEST = 1, 5
local PLAYERS = { DJ, GUEST }

type Rig = {
	line: MixLine.MixLine,
	outcomes: { [number]: string },
	retired: { boolean }, -- each seat's retireNpc, in order
	apart: { boolean }, -- each seat's apart, in order
	carried: { number }, -- each carry-off, in order
}

type Opts = {
	retiresNpc: boolean?,
	publish: ((strip: any, mine: any, panel: any) -> ())?,
}

local function newRig(o: Opts): Rig
	local retired: { boolean } = {}
	local apart: { boolean } = {}
	local carried: { number } = {}
	local outcomes: { [number]: string } = {}
	local now = 1000
	local decks: MixLine.Decks = {
		take = function()
			return true
		end,
		apply = function() end,
		fadeToHouse = function() end,
		release = function() end,
		endsAt = function()
			return nil
		end,
		louder = function()
			return Deck.A
		end,
		heldDeck = function()
			return nil
		end,
		airDeck = function()
			return Deck.A
		end,
		trackOf = function()
			return nil
		end,
		destroy = function() end,
	}
	local line = MixLine.new({
		decks = decks,
		hooks = {
			seat = function(_id, _chip, retireNpc, isApart)
				table.insert(retired, retireNpc)
				table.insert(apart, isApart)
				return true
			end,
			unseat = function(id, _word, outcome)
				outcomes[id] = outcome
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
		outcomes = { Completed = "Completed", Forfeit = "Forfeit", Left = "Left" },
		pay = {
			shift = function()
				return 0
			end,
			job = function()
				return 0
			end,
		},
		chipId = "ChipId",
		lineWord = "ChipWord",
		now = function()
			return now
		end,
		nameOf = tostring,
		bump = function()
			return true
		end,
		setRated = function() end,
		crowd = function() end,
		distanceToSpot = function()
			return MixConfig.Afk.StandRadiusStuds + 1
		end,
		publish = if o.publish ~= nil then o.publish else function() end,
		say = function() end,
		retiresNpc = o.retiresNpc,
		carryOff = function(id)
			table.insert(carried, id)
		end,
	})
	return { line = line, outcomes = outcomes, retired = retired, apart = apart, carried = carried }
end

local function take(rig: Rig, id: number)
	rig.line.setInHall(id, true)
	rig.line.join(id)
	rig.line.takeDecks(id)
end

local function backToBack(rig: Rig)
	take(rig, DJ)
	rig.line.setInHall(GUEST, true)
	rig.line.invite(DJ, GUEST)
	rig.line.accept(GUEST)
end

test("staff removes only the selected current set, including both members and only the requested bar", function()
	local zones = { MixConfig.Audio.HallZone, "stadium", "club" }
	for _, zone in zones do
		for _, bar in { true, false } do
			local rigs: { [string]: Rig } = {}
			local lines: { [string]: MixLine.MixLine } = {}
			for _, name in zones do
				local rig = newRig({})
				backToBack(rig)
				rigs[name], lines[name] = rig, rig.line
			end
			local token = assert(lines[zone].tenure())
			expect(not MixLine.removeAt(lines, zone, false, token, bar), "not handed")
			expect(not MixLine.removeAt(lines, "disabled", true, token, bar), "unsupported zone")
			expect(MixLine.removeAt(lines, zone, true, token, bar), "selected set refused")
			for name, rig in rigs do
				for _, id in PLAYERS do
					expect(rig.outcomes[id] == (if name == zone then "Forfeit" else nil), "wrong forfeit: " .. name)
				end
			end
			lines[zone].join(DJ)
			expect(
				lines[zone].actionOf(DJ) == (if bar then MixLineNames.Action.Join else MixLineNames.Action.Take),
				"wrong bar"
			)
		end
	end
end)

test("a queued staff press expires when the pair changes, even with an empty hall", function()
	local rig = newRig({})
	local lines = { [MixConfig.Audio.HallZone] = newRig({}).line, club = rig.line }
	backToBack(rig)
	local token = assert(rig.line.tenure())
	rig.line.tick()
	expect(rig.line.tenure() == token, "tick invalidated a live press")
	rig.line.seatEnded(GUEST, SeatEnd.Asked)
	expect(not MixLine.removeAt(lines, "club", true, token, true), "removed a changed pair")
	expect(rig.outcomes[DJ] == nil, "host forfeited")
	expect(MixLine.removeAt(lines, "club", true, assert(rig.line.tenure()), false), "empty hall blocked club")
end)

-- ---------------------------------------------------------------- the seat flag
test("retiresNpc false books the first DJ beside the NPC DJ (catches a stadium DJ retiring the hall's NPC)", function()
	local rig = newRig({ retiresNpc = false })
	backToBack(rig)
	expect(#rig.retired == 2, "the DJ and the guest were seated")
	expect(rig.retired[1] == false and rig.retired[2] == false, "nobody retires the NPC DJ")
	expect(rig.apart[1] == true and rig.apart[2] == true, "every seat is apart: none takes over the NPC's name")
end)

test("retiresNpc nil keeps the hall's rule: the first DJ retires the NPC DJ (catches the hall changed)", function()
	local rig = newRig({})
	backToBack(rig)
	expect(rig.retired[1] == true, "the first DJ retires the NPC DJ")
	expect(rig.retired[2] == false, "the guest books beside it")
	expect(rig.apart[1] == false and rig.apart[2] == false, "no hall seat is apart: the guest may inherit")
end)

-- ---------------------------------------------------------------- any seat end leaves the booth
-- one rule, checked after every act of every way a seat ends: the carried players are exactly those whose seat went Off
local function seatedSet(rig: Rig): { [number]: boolean }
	local set: { [number]: boolean } = {}
	for _, id in PLAYERS do
		if rig.line.seatOf(id).phase ~= Off then
			set[id] = true
		end
	end
	return set
end

local function checked(rig: Rig, act: () -> ()): number
	local before = seatedSet(rig)
	local from = #rig.carried + 1
	act()
	local after = seatedSet(rig)
	local carried: { [number]: boolean } = {}
	for i = from, #rig.carried do
		local id = rig.carried[i]
		expect(carried[id] == nil, "carried twice: " .. id)
		carried[id] = true
	end
	for _, id in PLAYERS do
		local ended = before[id] == true and after[id] == nil
		expect(ended == (carried[id] == true), "player " .. id .. " carried " .. tostring(carried[id] == true))
	end
	return #rig.carried - from + 1
end

test(
	"any seat end carries exactly the players whose seat ended (catches a way out that leaves a DJ on stage)",
	function()
		for _, name in MixLineNames.SeatEnd do
			local why: MixLineRules.SeatEnd = name :: any -- each SeatEnd value, read from its table
			local rig = newRig({ retiresNpc = false })
			checked(rig, function()
				backToBack(rig)
			end)
			local guest = checked(rig, function()
				rig.line.seatEnded(GUEST, why)
			end)
			expect(guest > 0, why .. ": the guest's end carried nobody")
			checked(rig, function()
				rig.line.seatEnded(DJ, why)
			end)
			expect(rig.line.seatOf(DJ).phase == Off, why .. ": the DJ's seat is on")
		end
		local acts: { [string]: (rig: Rig) -> () } = {
			leaveDecks = function(rig)
				rig.line.seatEnded(DJ, SeatEnd.Asked)
			end,
			remove = function(rig)
				rig.line.remove(false)
			end,
		}
		for name, act in acts do
			local rig = newRig({ retiresNpc = false })
			checked(rig, function()
				backToBack(rig)
			end)
			local count = checked(rig, function()
				act(rig)
			end)
			expect(count > 0, name .. " carried nobody")
		end
	end
)

-- ---------------------------------------------------------------- the owns filter
type Holder = {
	attrs: { [string]: unknown },
	GetAttribute: (any, string) -> unknown,
	SetAttribute: (any, string, unknown) -> (),
}
local function holder(): Holder
	return {
		attrs = {},
		GetAttribute = function(self, name)
			return self.attrs[name]
		end,
		SetAttribute = function(self, name, value)
			self.attrs[name] = value
		end,
	}
end

-- brief 86 item 7.2: catches a JOIN at one venue while on the decks at another refused with only a server warning. Mix.server's
-- mayJoin, step for step: MixVenueLine.join decides, and the refusal goes to the line that owns the player (MixVenueLine.venueOf)
test(
	"a JOIN at another venue while on the decks shows LEAVE THE DECKS FIRST, written by the owning venue's line",
	function()
		local player = holder()
		local Id = MixVenueNames.Id
		local order: { MixVenueNames.VenueId } = { Id.Hall, Id.Hanmadang }
		local lines: { [MixVenueNames.VenueId]: Rig } = {}
		local function statusAt(venue: MixVenueNames.VenueId, id: number): MixVenueLine.Status
			local rig = lines[venue]
			return { venue = venue, state = rig.line.stateOf(id), phase = rig.line.seatOf(id).phase }
		end
		local function ownerOf(id: number): MixVenueNames.VenueId?
			return MixVenueLine.venueOf(order, function(venue)
				return MixVenueLine.holds(statusAt(venue, id))
			end, nil)
		end
		for _, venue in order do
			local publish = MixLinePublish.new(holder() :: any, function(id: number): any
				return if id == DJ then player else nil
			end, function(id)
				return ownerOf(id) == venue
			end, {
				id = venue,
				holds = function(id)
					return lines[venue].line.stateOf(id) ~= nil
				end,
			})
			lines[venue] = newRig({ publish = publish })
		end
		take(lines[Id.Hanmadang], DJ)
		local join = MixVenueLine.join(Id.Hall, { statusAt(Id.Hanmadang, DJ) })
		expect(join.refusedBy == Id.Hanmadang, "the decks at HANMADANG refuse the hall's JOIN")
		local owner = ownerOf(DJ)
		expect(owner == Id.Hanmadang, "the venue holding the decks owns the player")
		lines[Id.Hanmadang].line.refuse(DJ, MixLineNames.Refusal.OtherVenue)
		expect(player.attrs[Mine.Notice] == MixNames.Words.LeaveDecksFirst, "the player reads LEAVE THE DECKS FIRST")
		expect(lines[Id.Hall].line.stateOf(DJ) == nil, "the hall's line did not take them")
	end
)

test("a player's attributes come from the line that owns them; the old owner's release clears them", function()
	local player = holder()
	local owner = { venue = "Hall" }
	local function playerOf(id: number): any
		return if id == DJ then player else nil
	end
	local function lineOf(venue: string): (Rig, (id: number) -> ())
		local box: { rig: Rig? } = { rig = nil }
		local publish, release = MixLinePublish.new(holder() :: any, playerOf, function(_id)
			return owner.venue == venue
		end, {
			id = venue,
			holds = function(id)
				local rig = box.rig
				return rig ~= nil and rig.line.stateOf(id) ~= nil
			end,
		})
		box.rig = newRig({ publish = publish })
		return box.rig :: Rig, release
	end
	local hall, releaseHall = lineOf("Hall")
	local stadium = lineOf("Hanmadang")
	hall.line.setInHall(DJ, true)
	hall.line.join(DJ)
	local waiting = player.attrs[Mine.State]
	expect(waiting ~= nil, "the hall wrote the waiting state")
	expect(player.attrs[LineVenue] == "Hall", "LineVenue names the line that holds the player")
	stadium.line.setInHall(DJ, true)
	stadium.line.tick()
	expect(
		player.attrs[Mine.State] == waiting,
		"a line that does not own the player writes nothing (catches clobbering)"
	)
	owner.venue = "Hanmadang"
	hall.line.tick()
	expect(player.attrs[Mine.State] == waiting, "a line that lost the player leaves the owner's attributes alone")
	releaseHall(DJ)
	expect(player.attrs[Mine.State] == nil and player.attrs[Mine.Action] == nil, "release clears what the hall wrote")
	expect(player.attrs[LineVenue] == nil, "release clears LineVenue")
	stadium.line.tick()
	expect(player.attrs[Mine.Action] ~= nil, "the new owner writes the player's view (catches nothing written after)")
	expect(player.attrs[Mine.State] == nil, "a stranger at the stadium has no line state")
	expect(player.attrs[LineVenue] == nil, "no line holds a stranger: no LineVenue")
end)

test(
	"a paused line publishes Closed on the strip and each player's view, and resuming clears both (never false)",
	function()
		local config, player = holder(), holder()
		local publish = MixLinePublish.new(config :: any, function(id: number): any
			return if id == GUEST then player else nil
		end)
		local line = MixLineRules.new()
		MixLineRules.setInHall(line, GUEST, true, 0)
		local function nameOf(_id: number): string
			return "JOON"
		end
		local function show(at: number)
			local mine = { [GUEST] = MixLineView.mine(line, GUEST, at, nameOf) }
			local panel: MixLinePanel.Published = { hall = MixLinePanel.hall(line, nameOf, at), mine = {}, marks = {} }
			publish(MixLineView.strip(line, at, nil), mine, panel)
		end
		MixLineRules.setClosed(line, true, 1, {})
		MixLineRules.join(line, GUEST, 2)
		show(2)
		expect(config.attrs[Strip.Closed] == true, "the strip did not carry the pause")
		expect(player.attrs[Mine.Closed] == true, "the player's view did not carry the pause")
		MixLineRules.setClosed(line, false, 3, {})
		show(3)
		expect(config.attrs[Strip.Closed] == nil and player.attrs[Mine.Closed] == nil, "resuming left Closed written")
	end
)

test(
	"MixLine.setClosed pauses and resumes its line and publishes each (catches a passthrough that skips the rules or the publish)",
	function()
		local strips: { any } = {}
		local rig = newRig({
			publish = function(strip: any, _mine: any, _panel: any)
				table.insert(strips, strip)
			end,
		})
		rig.line.setInHall(GUEST, true)
		rig.line.join(GUEST)
		local before = #strips
		rig.line.setClosed(true)
		expect(#strips == before + 1, "the pause was not published")
		expect(strips[#strips].closed == true, "the published strip does not carry the pause")
		expect(rig.line.stateOf(GUEST) ~= nil, "the pause dropped the waiting player (JOIN's order is kept)")
		rig.line.setClosed(false)
		expect(#strips == before + 2, "the resume was not published")
		expect(strips[#strips].closed ~= true, "the resumed strip still carries the pause")
	end
)

-- ECLIPSE's feed over a stand-in club event folder: its attributes by stand-in names (nil: the folder is missing); Mix.server
-- passes Kit.ClubLife.Event.event and DalbitClub's GuestSetFlag.Attr
local FEED_EVENT, FEED_GUEST = "StandInEvent", "StandInGuestSet"
local FEED: MixClubFeed.Names = { event = FEED_EVENT, guest = FEED_GUEST }
local COUNT = "StandInDancerCount" -- another attribute the folder carries (ClubLife's event dancers' count)
local function feedOver(attrs: { [string]: unknown }?): boolean
	if attrs == nil then
		return MixClubFeed.closed(nil, FEED)
	end
	return MixClubFeed.closed(function(name: string): unknown
		return attrs[name]
	end, FEED)
end

test("ECLIPSE's feed: a guest set alone closes the line (catches a feed that reads the event only)", function()
	expect(feedOver({ [FEED_EVENT] = false, [FEED_GUEST] = true }) == true, "a guest set left the line open")
end)

test("ECLIPSE's feed: the event alone closes the line (catches the event dropped for the guest set)", function()
	expect(feedOver({ [FEED_EVENT] = true }) == true, "the event left the line open")
end)

test("ECLIPSE's feed: neither is open, and so is a missing folder (catches a stuck pause)", function()
	expect(feedOver({ [FEED_EVENT] = false }) == false, "neither closed the line")
	expect(feedOver({}) == false, "no attributes closed the line")
	expect(feedOver(nil) == false, "no folder (ClubLife not running) closed the line")
end)

test(
	"ECLIPSE's feed: Hina missing from the booth, with neither on, is open (catches a feed on the chip's open rule)",
	function()
		-- the folder as ClubLife leaves it with no DJ in the booth: no event, no guest set, its dancers' count 0
		local attrs: { [string]: unknown } = { [FEED_EVENT] = false, [COUNT] = 0 }
		expect(feedOver(attrs) == false, "Hina missing closed the line")
	end
)

test(
	"ECLIPSE's feed: GuestSetFlag absent, a guest set closes nothing; the event still closes (catches a load that needs the club)",
	function()
		local noFlag: MixClubFeed.Names = { event = FEED_EVENT, guest = nil }
		local attrs: { [string]: unknown } = { [FEED_EVENT] = false, [FEED_GUEST] = true }
		local function get(name: string): unknown
			return attrs[name]
		end
		expect(MixClubFeed.closed(get, noFlag) == false, "the line closed with no flag module")
		attrs[FEED_EVENT] = true
		expect(MixClubFeed.closed(get, noFlag) == true, "the event no longer closed the line")
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_line_venue: " .. table.concat(failed, ", "))
end
