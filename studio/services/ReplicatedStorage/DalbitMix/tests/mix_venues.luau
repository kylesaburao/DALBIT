--!strict
-- Offline test of the player DJ's venue registry (DalbitMix/MixVenues.luau, brief 61 items 140 and 146 to 148) on the real Kit,
-- Plan and SeoulShowPlan: the hall's entry is today's constants (names, zone, booth, its first DJ retiring the NPC DJ, no show deck,
-- nobody carried), HANMADANG's is on with its zone, show id and plan from Kit.ShowVenues.hanmadang (its DJs booking beside the NPC
-- DJ, its show deck published), ids are unique and no instance name is shared by two venues, and the stadium's booth stands between
-- its set's two inner stands with the JOIN prompt on the floor in front of the stage, a guest on the inner stand of their deck's
-- side, the exit on the floor at the JOIN point and the deck prompt in a DJ's reach on the stand (MixLineConfig.Prompt.Distance),
-- while the hall's and ECLIPSE's booths have none. ECLIPSE's entry is on and comes after HANMADANG, with its zone Kit.ClubLife's
-- SoundZone and its own names; MixVenues.clubBooth (on a fake plan and B2B, both facings, and on the real Kit) stands the DJ at
-- B2B's Deck on the plinth facing the pit, a guest on the waiting spot of their deck's side (deck A's on Kit.ClubLife.Gear.Players'
-- A end) and the JOIN point and exit on the lower floor in front of the console. No entry build makes has a closed feed;
-- MixVenues.closedPoll treats a nil feed as open and calls setClosed only on a change; MixVenues.crowd fires every venue's
-- crowd with its own zone. Each test names the
-- failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitMix/tests/mix_venues.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau in studio/player/tests). It prints one line per test
-- and the totals; it exits with an error when a test fails.
local Kit = require("../../../../player/tests/kit_arg").load(...)
local Plan = require("../../../../build/Plan")
local SeoulShowPlan = require("../../DalbitShared/SeoulShowPlan")
local MixAudioRules = require("../MixAudioRules")
local MixConfig = require("../MixConfig")
local MixLineConfig = require("../MixLineConfig")
local MixLineNames = require("../MixLineNames")
local MixLineSpot = require("../MixLineSpot")
local MixNames = require("../MixNames")
local MixVenueNames = require("../MixVenueNames")
local MixVenues = require("../MixVenues")
local VenueAt = require("../../../../club/client/VenueAt")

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
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end
local function near(a: number, b: number, what: string)
	expect(math.abs(a - b) < 1e-6, what .. ": " .. tostring(a) .. " ~= " .. tostring(b))
end

local entries = MixVenues.build(Kit :: MixVenues.KitView)
local Id = MixVenueNames.Id
local stadiumKit = Kit.ShowVenues.hanmadang

test("the hall's entry is today's constants: the hall unchanged", function()
	local hall = MixVenues.find(entries, Id.Hall)
	assert(hall ~= nil, "no hall entry")
	expect(hall.enabled, "the hall is on")
	expect(hall.zone == MixConfig.Audio.HallZone, "the hall's zone is MixConfig.Audio.HallZone")
	expect(hall.names.state == MixNames.State.Name, "the decks' state is HallMix")
	expect(hall.names.line == MixLineNames.State.Name, "the line's strip is HallMixLine")
	expect(hall.names.audio == MixAudioRules.Names.Container, "the chain folder is HallMixAudio")
	expect(hall.names.console == MixLineNames.Console.Folder, "the console folder is MixLineConsole")
	expect(hall.names.request == MixNames.Remote.Request, "the request remote is MixRequest")
	expect(hall.names.rated == MixNames.Remote.Rated, "the rated remote is MixRated")
	expect(hall.analysis == MixVenueNames.Analysis.Hall, "the hall reads HallTrackData")
	expect(hall.presence == MixVenueNames.Presence.Room, "the hall's presence is the music rooms")
	expect(hall.show == nil, "the hall is no show venue")
	expect(
		hall.retiresNpc and not hall.showDeck and hall.djWord == nil,
		"the hall's seat, show deck and word are today's"
	)
	expect(hall.panelTitle == MixNames.Words.PanelTitle, "the hall's DECKS title is today's")
	expect(hall.hype, "a CLEAN in the hall HYPEs")
end)

test("the hall's booth is today's stand and prompt", function()
	local hall = MixVenues.find(entries, Id.Hall)
	assert(hall ~= nil, "no hall entry")
	local booth = hall.booth(Plan, nil)
	assert(booth ~= nil, "the hall has a booth")
	local offsets = { side = MixConfig.B2b.GuestOffsetStuds, rear = MixConfig.Handover.RearStuds }
	for _, side in MixLineSpot.Side do
		local now, was = MixLineSpot.stand(booth.stand, side, offsets), MixLineSpot.stand(Plan, side, offsets)
		for i = 1, 3 do
			near(now.at[i], was.at[i], side .. " stand")
			near(now.face[i], was.face[i], side .. " facing")
		end
	end
	local prompt = MixLineSpot.prompt(Plan, MixLineConfig.Prompt.FrontGap)
	for i = 1, 3 do
		near(booth.prompt[i], prompt[i], "the prompt")
	end
	expect(booth.side == nil and booth.exit == nil, "the hall's guest offset is MixConfig's and nobody is carried")
end)

test("HANMADANG is on, its zone, show and plan Kit's", function()
	local stadium = MixVenues.find(entries, Id.Hanmadang)
	assert(stadium ~= nil, "no HANMADANG entry")
	expect(stadium.enabled, "HANMADANG is on")
	expect(not stadium.retiresNpc, "its DJs book beside the NPC DJ (its NPC DJs stay on stage)")
	expect(stadium.showDeck, "its decks publish the show deck")
	expect(stadium.djWord == MixVenueNames.DjWord.Hanmadang, "its shift's word is its own")
	expect(stadium.panelTitle == MixVenueNames.PanelTitle.Hanmadang, "its DECKS title is its own")
	expect(not stadium.hype, "a CLEAN at HANMADANG has no HYPE, by design")
	expect(stadium.zone == stadiumKit.Zone, "the stadium's zone is Kit.ShowVenues.hanmadang.Zone")
	expect(Kit.Sound.Playlists[stadium.zone] ~= nil, "the stadium's zone has a playlist")
	local show = stadium.show
	assert(show ~= nil, "the stadium is a show venue")
	expect(show.id == stadiumKit.Id and show.plan == stadiumKit.Plan, "its show id and plan are Kit's")
	expect(stadium.analysis == MixVenueNames.Analysis.Show, "the stadium reads Show/TrackData")
	expect(stadium.presence == MixVenueNames.Presence.ShowVenue, "the stadium's presence is its show plan's zone")
	expect(#MixVenues.enabled(entries) == 3, "the hall, HANMADANG and ECLIPSE are on")
end)

test("venue ids are unique and no instance name is shared by two venues", function()
	local ids, names = {}, {}
	for _, entry in entries do
		expect(ids[entry.id] == nil, "venue id " .. entry.id .. " twice")
		ids[entry.id] = true
		for field, name in entry.names :: { [string]: string } do
			local owner = names[name]
			expect(
				owner == nil or owner == entry.id,
				field .. " " .. name .. " shared by " .. tostring(owner) .. " and " .. entry.id
			)
			names[name] = entry.id
		end
	end
end)

-- the stadium's booth over the real show plan, through its entry
local function stadiumBooth(): MixVenues.Booth?
	local stadium = MixVenues.find(entries, Id.Hanmadang)
	assert(stadium ~= nil, "no HANMADANG entry")
	return stadium.booth(Plan, SeoulShowPlan)
end

test(
	"the stadium's booth: between its set's inner stands, facing the set, the JOIN point on the floor at the stage front",
	function()
		local stadium = MixVenues.find(entries, Id.Hanmadang)
		assert(stadium ~= nil, "no HANMADANG entry")
		local booth = stadiumBooth()
		assert(booth ~= nil, "the stadium has a booth")
		local spots = SeoulShowPlan.Production.Spots
		local set = nil
		for _, candidate in spots.Sets do
			if candidate.Set == MixVenues.Stage.Set then
				set = candidate
			end
		end
		assert(set ~= nil, "the plan has the stage's set")
		local a, b = set.Stands[MixVenues.Stage.Stands[1]], set.Stands[MixVenues.Stage.Stands[2]]
		local raise = SeoulShowPlan.Root.z - Kit.Y0
		near(booth.stand.DJ_SPOT[1], (a.x + b.x) / 2, "the stand's x")
		near(booth.stand.DJ_SPOT[2], (a.y + b.y) / 2, "the stand's y")
		near(booth.stand.Z_MAIN, a.z + raise, "the stand's floor")
		-- the stand maps to the world as the stage's own points do (VenueAt: world Y is plan z plus Root.z)
		near(Kit.world(0, 0, booth.stand.Z_MAIN).Y, a.z + SeoulShowPlan.Root.z, "Kit.world puts the stand on the stage")
		local fx, fy =
			booth.stand.DJ_FRONT[1] - booth.stand.DJ_SPOT[1], booth.stand.DJ_FRONT[2] - booth.stand.DJ_SPOT[2]
		near(
			math.atan2(fy, fx),
			math.atan2(math.sin(math.rad(set.Facing)), math.cos(math.rad(set.Facing))),
			"the facing"
		)
		local floor = spots.Floor
		local px, py = booth.prompt[1] - floor.Centre.x, booth.prompt[2] - floor.Centre.y
		near(
			math.sqrt(px * px + py * py),
			floor.InnerR + MixVenues.Stage.JoinGapStuds,
			"the prompt's distance from the centre"
		)
		local sx, sy = booth.stand.DJ_SPOT[1] - floor.Centre.x, booth.stand.DJ_SPOT[2] - floor.Centre.y
		near(px * sy - py * sx, 0, "the prompt on the line from the centre through the stand")
		expect(px * sx + py * sy > 0, "the prompt on the stand's side of the centre")
		near(booth.prompt[3], floor.Z + Plan.AVATAR_H / 2 + raise, "the prompt at a standing avatar's middle")
		-- a guest stands on the inner stand of their deck's side: Left on the first, Right on the second
		local offsets = { side = booth.side :: number, rear = MixConfig.Handover.RearStuds }
		local left = MixLineSpot.stand(booth.stand, MixLineSpot.Side.Left, offsets)
		local right = MixLineSpot.stand(booth.stand, MixLineSpot.Side.Right, offsets)
		near(left.at[1], a.x, "deck A's guest on the first stand (x)")
		near(left.at[2], a.y, "deck A's guest on the first stand (y)")
		near(right.at[1], b.x, "deck B's guest on the second stand (x)")
		near(right.at[2], b.y, "deck B's guest on the second stand (y)")
		local exit = booth.exit
		assert(exit ~= nil, "a seat end carries the player")
		near(exit.at[1], booth.prompt[1], "the exit at the JOIN point (x)")
		near(exit.at[2], booth.prompt[2], "the exit at the JOIN point (y)")
		near(exit.at[3], floor.Z + raise, "the exit's feet on the floor")
		near(exit.face[1], booth.stand.DJ_SPOT[1], "the exit faces the stand (x)")
		near(exit.face[2], booth.stand.DJ_SPOT[2], "the exit faces the stand (y)")
		expect(stadium.booth(Plan, nil) == nil, "no show plan: no booth")
	end
)

test(
	"the stadium's deck prompt is in a DJ's reach on the stand (catches TAKE THE DECKS shown only on the floor, out of reach)",
	function()
		local booth = stadiumBooth()
		assert(booth ~= nil, "the stadium has a booth")
		local deck = booth.deckPrompt
		assert(deck ~= nil, "the stadium has a prompt at the decks")
		local set = nil
		for _, candidate in SeoulShowPlan.Production.Spots.Sets do
			if candidate.Set == MixVenues.Stage.Set then
				set = candidate
			end
		end
		assert(set ~= nil, "the plan has the stage's set")
		local a, b = set.Stands[MixVenues.Stage.Stands[1]], set.Stands[MixVenues.Stage.Stands[2]]
		-- a DJ standing between the stands, measured at a standing avatar's middle as the prompts are
		local dj = {
			(a.x + b.x) / 2,
			(a.y + b.y) / 2,
			(a.z + b.z) / 2 + SeoulShowPlan.Root.z - Kit.Y0 + Plan.AVATAR_H / 2,
		}
		local dx, dy, dz = deck[1] - dj[1], deck[2] - dj[2], deck[3] - dj[3]
		local reach = math.sqrt(dx * dx + dy * dy + dz * dz)
		expect(
			reach <= MixLineConfig.Prompt.Distance,
			"the deck prompt is "
				.. tostring(reach)
				.. " studs from the DJ, past MixLineConfig.Prompt.Distance "
				.. tostring(MixLineConfig.Prompt.Distance)
		)
	end
)

test(
	"the hall's and ECLIPSE's booths have no deck prompt (catches a second prompt where the JOIN point reaches)",
	function()
		for _, id in { Id.Hall, Id.Eclipse } do
			local entry = MixVenues.find(entries, id)
			assert(entry ~= nil, "no " .. id .. " entry")
			local booth = entry.booth(Plan, nil)
			assert(booth ~= nil, id .. " has a booth")
			expect(booth.deckPrompt == nil, id .. " has a deck prompt")
		end
	end
)

local clubKit = Kit.ClubLife
local SOUTH = "south" -- Kit.ClubLife.Gear.Players' word for the low plan y end

-- a guest's stand beside a booth's DJ on that side
local function guestAt(booth: MixVenues.Booth, side: MixLineSpot.SideName): MixLineSpot.Stand
	return MixLineSpot.stand(booth.stand, side, { side = booth.side :: number, rear = MixConfig.Handover.RearStuds })
end

test("ECLIPSE's entry is on, after HANMADANG, with its zone Kit's and its own names", function()
	-- catches ECLIPSE left off (no line, no presence, the club never holding for a player) or out of precedence order
	local club = MixVenues.find(entries, Id.Eclipse)
	assert(club ~= nil, "no ECLIPSE entry")
	expect(club.enabled, "ECLIPSE is on")
	expect(entries[#entries] == club and entries[#entries - 1].id == Id.Hanmadang, "ECLIPSE comes after HANMADANG")
	local on = MixVenues.enabled(entries)
	expect(on[#on] == club, "ECLIPSE is the last of the enabled venues")
	expect(club.zone == clubKit.SoundZone, "the club's zone is Kit.ClubLife.SoundZone")
	expect(Kit.Sound.Playlists[club.zone] ~= nil, "the club's zone has a playlist")
	expect(club.word == MixVenueNames.Word.Eclipse, "its screen word is its own")
	expect(club.names.state == MixVenueNames.Eclipse.State, "its decks' state is its own")
	expect(club.names.line == MixVenueNames.Eclipse.Line, "its line's strip is its own")
	expect(club.names.audio == MixVenueNames.Eclipse.Audio, "its chain folder is its own")
	expect(club.names.console == MixVenueNames.Eclipse.Console, "its console folder is its own")
	expect(club.names.request == nil and club.names.rated == nil, "it uses the shared remotes")
	expect(club.analysis == MixVenueNames.Analysis.Show, "the club reads Show/TrackData")
	expect(club.presence == MixVenueNames.Presence.Room and club.show == nil, "the club's presence is the music rooms")
	expect(not club.retiresNpc, "its DJs book beside the NPC DJ")
	expect(club.showDeck, "its decks publish the show deck")
	expect(club.djWord == MixVenueNames.DjWord.Eclipse, "its shift's word is its own")
	expect(club.panelTitle == MixVenueNames.PanelTitle.Eclipse, "its DECKS title is its own")
	expect(not club.hype, "a CLEAN at ECLIPSE has no HYPE")
end)

test(
	"clubBooth on a fake plan: the stand at Deck on the plinth, guests on the waiting spots, JOIN and exit off the console",
	function()
		local plan = { DJ_CLUB = { 10, 20, 14, 40 }, Z_LOWER = 3, DJ_PLINTH = 1, AVATAR_H = 6 }
		local gap = MixLineConfig.Prompt.FrontGap
		-- facing -x: the console's pit-facing edge is its x0, the DJ's left the south
		local west = { Deck = { 16, 30 }, Facing = { -1, 0 }, Wait = { { 16, 26 }, { 16, 34 } } }
		local booth = MixVenues.clubBooth(plan, west)
		near(booth.stand.DJ_SPOT[1], 16, "the stand's x")
		near(booth.stand.DJ_SPOT[2], 30, "the stand's y")
		near(booth.stand.DJ_FRONT[1], 15, "faces the pit (x)")
		near(booth.stand.DJ_FRONT[2], 30, "faces the pit (y)")
		near(booth.stand.Z_MAIN, 4, "the stand on the plinth")
		near(booth.prompt[1], 10 - gap, "the prompt FrontGap off the console's pit-facing edge")
		near(booth.prompt[2], 30, "the prompt on the deck's line")
		near(booth.prompt[3], 3 + 6 / 2, "the prompt at a standing avatar's middle on the lower floor")
		local left, right = guestAt(booth, MixLineSpot.Side.Left), guestAt(booth, MixLineSpot.Side.Right)
		near(left.at[1], 16, "deck A's guest on the first waiting spot (x)")
		near(left.at[2], 26, "deck A's guest on the first waiting spot (y)")
		near(right.at[1], 16, "deck B's guest on the second waiting spot (x)")
		near(right.at[2], 34, "deck B's guest on the second waiting spot (y)")
		near(left.at[3], 4, "the guest on the plinth")
		local exit = booth.exit
		assert(exit ~= nil, "a seat end carries the player")
		near(exit.at[1], booth.prompt[1], "the exit at the JOIN point (x)")
		near(exit.at[2], booth.prompt[2], "the exit at the JOIN point (y)")
		near(exit.at[3], 3, "the exit's feet on the lower floor")
		near(exit.face[1], 16, "the exit faces the stand (x)")
		near(exit.face[2], 30, "the exit faces the stand (y)")
		-- facing +x: the edge is the console's x1
		local east = MixVenues.clubBooth(plan, { Deck = { 8, 30 }, Facing = { 1, 0 }, Wait = { { 8, 34 }, { 8, 26 } } })
		near(east.prompt[1], 14 + gap, "facing east, the prompt FrontGap off the console's x1")
		near(east.stand.DJ_FRONT[1], 9, "facing east, the stand faces +x")
		near(guestAt(east, MixLineSpot.Side.Left).at[2], 34, "facing east, deck A's guest on the first waiting spot")
	end
)

test("ECLIPSE's booth on the real Kit: Kit.ClubLife.B2B's deck, deck A's guest on Gear.Players' A end", function()
	local club = MixVenues.find(entries, Id.Eclipse)
	assert(club ~= nil, "no ECLIPSE entry")
	local booth = club.booth(Plan, nil)
	assert(booth ~= nil, "the club has a booth with no show plan")
	local b2b = clubKit.B2B
	near(booth.stand.DJ_SPOT[1], b2b.Deck[1], "the stand at the deck (x)")
	near(booth.stand.DJ_SPOT[2], b2b.Deck[2], "the stand at the deck (y)")
	near(booth.stand.Z_MAIN, Plan.Z_LOWER + Plan.DJ_PLINTH, "the stand on the DJ plinth")
	near(booth.stand.DJ_FRONT[1] - booth.stand.DJ_SPOT[1], b2b.Facing[1], "faces the booth's facing (x)")
	near(booth.stand.DJ_FRONT[2] - booth.stand.DJ_SPOT[2], b2b.Facing[2], "faces the booth's facing (y)")
	local pitX = (Plan.DANCE[1] + Plan.DANCE[3]) / 2
	expect((booth.prompt[1] - b2b.Deck[1]) * (pitX - b2b.Deck[1]) > 0, "the JOIN point on the pit's side of the deck")
	expect(
		booth.prompt[1] < Plan.DJ_CLUB[1] or booth.prompt[1] > Plan.DJ_CLUB[3],
		"the JOIN point off the console, on the floor"
	)
	local left, right = guestAt(booth, MixLineSpot.Side.Left), guestAt(booth, MixLineSpot.Side.Right)
	for i = 1, 2 do
		near(left.at[i], b2b.Wait[1][i], "deck A's guest on the first waiting spot")
		near(right.at[i], b2b.Wait[2][i], "deck B's guest on the second waiting spot")
	end
	local aIsSouth = clubKit.Gear.Players.A == SOUTH
	expect((left.at[2] < b2b.Deck[2]) == aIsSouth, "deck A's guest on Kit.ClubLife.Gear.Players' A end")
	expect((right.at[2] < b2b.Deck[2]) ~= aIsSouth, "deck B's guest on the other end")
	local exit = booth.exit
	assert(exit ~= nil, "a seat end carries the player off the booth")
	near(exit.at[3], Plan.Z_LOWER, "the exit on the lower floor")
end)

test("no entry build makes has a closed feed (catches a client's copy carrying a server feed)", function()
	expect(#entries == 3, "three entries")
	for _, entry in entries do
		expect(entry.closed == nil, entry.id .. "'s closed is not nil")
	end
end)

test("closedPoll treats a nil feed as open: it never calls setClosed (catches the hall or HANMADANG paused)", function()
	local calls: { boolean } = {}
	for _, entry in entries do
		local poll = MixVenues.closedPoll(entry, function(closed: boolean)
			table.insert(calls, closed)
		end)
		poll()
		poll()
	end
	expect(#calls == 0, "a nil feed called setClosed " .. #calls .. " times")
end)

test(
	"closedPoll calls setClosed once per change of the feed, never on no change (catches a call every tick)",
	function()
		local eclipse = MixVenues.find(entries, Id.Eclipse)
		assert(eclipse ~= nil, "no ECLIPSE entry")
		local feed = false
		local served = table.clone(eclipse)
		served.closed = function(): boolean
			return feed
		end
		local calls: { boolean } = {}
		local poll = MixVenues.closedPoll(served, function(closed: boolean)
			table.insert(calls, closed)
		end)
		poll()
		expect(#calls == 0, "an open feed at the first poll called setClosed")
		feed = true
		poll()
		expect(#calls == 1 and calls[1] == true, "the feed turning true did not pause the line once")
		poll()
		expect(#calls == 1, "a feed still true called setClosed again")
		feed = false
		poll()
		expect(#calls == 2 and calls[2] == false, "the feed turning false did not resume the line once")
		poll()
		expect(#calls == 2, "a feed still false called setClosed again")
	end
)

test(
	"closedPoll pauses at the first poll when the feed is already true (catches the line left open at start)",
	function()
		local served = table.clone(entries[1])
		served.closed = function(): boolean
			return true
		end
		local calls: { boolean } = {}
		local poll = MixVenues.closedPoll(served, function(closed: boolean)
			table.insert(calls, closed)
		end)
		poll()
		poll()
		expect(#calls == 1 and calls[1] == true, "a feed true at start did not pause the line exactly once")
	end
)

test(
	"crowd fires every venue's crowd with its own zone (catches the hall-only gate or another venue's zone)",
	function()
		for _, entry in entries do
			local fired: { { rating: string, zone: string } } = {}
			local crowd = MixVenues.crowd(entry, function(rating: string, zone: string)
				table.insert(fired, { rating = rating, zone = zone })
			end)
			crowd(MixNames.Rating.Clean)
			expect(#fired == 1, entry.id .. "'s crowd did not fire once")
			expect(fired[1].rating == MixNames.Rating.Clean, entry.id .. "'s crowd lost the rating")
			expect(fired[1].zone == entry.zone, entry.id .. "'s crowd fired another zone: " .. fired[1].zone)
		end
		local hall = MixVenues.find(entries, Id.Hall)
		assert(hall ~= nil, "no hall entry")
		expect(hall.zone == MixConfig.Audio.HallZone, "the hall's crowd zone is MixConfig.Audio.HallZone")
	end
)

-- brief 86 item 7.5: a deck holder present out of their venue's area loses the role at the next tick, so every slot the booth
-- stands a deck holder at (the DJ's spot, a guest's sides, a handover's rear) must be in the venue's area as the presence probe
-- judges it: the stadium's by VenueAt over its show plan, at the root a standing avatar's middle above the slot's floor
test(
	"every HANMADANG booth slot is inside the stadium's area as presence judges it (catches a DJ ended on the stand)",
	function()
		local stadium = MixVenues.find(entries, Id.Hanmadang)
		assert(stadium ~= nil and stadium.show ~= nil, "no HANMADANG show entry")
		local booth = stadiumBooth()
		assert(booth ~= nil, "the stadium has a booth")
		local offsets = {
			side = if booth.side ~= nil then booth.side else MixConfig.B2b.GuestOffsetStuds,
			rear = MixConfig.Handover.RearStuds,
		}
		local production = SeoulShowPlan.Production
		local zone: VenueAt.Plan = {
			Root = { z = SeoulShowPlan.Root.z },
			Production = { Names = { Venue = production.Names.Venue }, Spots = { Zone = production.Spots.Zone } },
		}
		local function inside(side: MixLineSpot.SideName)
			local at = MixLineSpot.stand(booth.stand, side, offsets).at
			local root = Kit.world(at[1], at[2], at[3] + Plan.AVATAR_H / 2)
			local venue = VenueAt.of({ X = root.X, Y = root.Y, Z = root.Z }, zone)
			expect(
				venue == stadium.show.id,
				side .. ": the slot is outside the stadium's area (" .. tostring(venue) .. ")"
			)
		end
		local Side = MixLineSpot.Side
		inside(Side.Spot)
		inside(Side.Left)
		inside(Side.Right)
		inside(Side.Rear)
		inside(Side.RearLeft)
		inside(Side.RearRight)
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_venues: " .. table.concat(failed, ", "))
end
