--!strict
-- The club's crowd per show venue (brief 41 item 21, docs/detail-notes/show-control/venues.md section 5): one
-- ClubLifeState per Kit.ShowVenues entry with crowd data (Crowd), each made from its entry (ClubLifeVenue.new) and its
-- geometry (ClubLifeGeo.new), and each started in its own thread in ClubLife's order, so one venue's waits never hold
-- another's. ECLIPSE (VenueNames.Default) is the one venue whose crowd runs today: its geometry from Plan and Kit, its
-- seats under Building.Lower.Eclipse, its client values on ClubNames.Inst.ClubLife, every value as before; with its
-- Crowd.Runner on, its crowd level sets the fixed cast in or out and brings its event dancers (ClubLifeLevel). Any
-- other venue with crowd data runs its crowd and DJs through VenueStage (its own geometry, looks and music), its stage's
-- handle kept for the house hold while a player DJ holds its decks (VenueHoldWire).
--
--   ClubLifeVenues.start(owner)   -- every venue's crowd started for the ClubLife Script owner; each one's teardown on
--                                 -- owner's Destroying (ClubLifeSetup.teardown)
--   ClubLifeVenues.eclipse() -> (State?, string?) -- ECLIPSE's state at its starting values, or nil and the reason
-- The startup order, per venue: the client values published and the crowd folder made (ClubLifeSetup.publish); the
-- floor raycast's exclusions (floorExclude); the event's folder, its change and its signals (event); the teardown on
-- the Script's Destroying; the wait for the venue's seat zone (findBuilding: the clients see the values before it);
-- ClubDance (startDance); the drop listener (listenDrops); the crowd level (ClubLifeLevel.bind); then the cast (its
-- looks drawn, Hina and the B2B's controller), ECLIPSE's line hold (ClubLifeHold.start: a change of the hand steps the
-- booth at once, ClubLifeDeck.step), the drop signal's loop, the pit's dancers and the VIP floor's, then the level's
-- extras (ClubLifeLevel.extras).
-- ECLIPSE's run also fills ClubFront.beatOf (its shared beat source's phrase starts), emptied when the Script goes.
-- Owns no state: each venue's is its ClubLifeState.
-- Mirror of studio/club/ClubLifeVenues.luau in the project folder.
local D = require("./ClubLifeDeps")
local N = require("./ClubLifeNames")
local State = require("./ClubLifeState")
local Venue = require("./ClubLifeVenue")
local Geo = require("./ClubLifeGeo")
local Setup = require("./ClubLifeSetup")
local Music = require("./ClubLifeMusic")
local Spawn = require("./ClubLifeSpawn")
local Level = require("./ClubLifeLevel")
local ClubFront = require("./ClubFront")
local VenueHoldWire = require("./VenueHoldWire")
local Hold = require("./ClubLifeHold")
local Deck = require("./ClubLifeDeck")
local VenueStage = require("./VenueStage")

local Kit, ClubSpots, VenueNames = D.Kit, D.ClubSpots, D.VenueNames

type S = State.State

local ClubLifeVenues = {}

-- the state of the venue entry, its seats under seatZone in the Building; nil and the reason when it can't be made
local function stateOf(entry: Venue.Entry, seatZone: { string }): (S?, string?)
	local venue, why = Venue.new({
		entry = entry,
		sound = Kit.Sound,
		defaultVenue = VenueNames.Default,
		defaultConfig = D.ClubNames.Inst.ClubLife,
		seatZone = seatZone,
		claimKey = ClubSpots.claimKey,
		kinds = ClubSpots.KIND,
	})
	if venue == nil then
		return nil, why
	end
	local geo = Geo.new({
		Kit = Kit,
		Plan = D.Plan,
		BuildingFrame = D.BuildingFrame,
		ClubSpots = ClubSpots,
		HouseRules = D.HouseRules,
		keys = venue.keys,
	})
	local sight = RaycastParams.new()
	sight.FilterType = Enum.RaycastFilterType.Exclude
	return State.new(venue, geo, Random.new(), sight), nil
end

function ClubLifeVenues.eclipse(): (S?, string?)
	return stateOf(Kit.ShowVenues[VenueNames.Default], { N.Inst.Lower, N.Inst.Eclipse })
end

-- the front roles' seam (ClubFront.beatOf): a track's phrase starts and tempo from the venue's shared beat source
local function offerBeat(S: S)
	ClubFront.beatOf = function(key: string): ClubFront.Beat?
		local track = S.beatSource:track(key)
		if track == nil then
			return nil
		end
		return { phrases = D.ClubBeat.phrases(track), bpm = track.bpm }
	end
end

-- one venue's crowd, in ClubLife's startup order
local function run(S: S, owner: Script)
	Setup.publish(S, owner)
	Setup.floorExclude(S)
	Setup.event(S)
	table.insert(
		S.connections,
		owner.Destroying:Connect(function()
			ClubFront.beatOf = nil
			Setup.teardown(S)
		end)
	)
	offerBeat(S)
	Setup.findBuilding(S)
	Setup.startDance(S)
	Setup.listenDrops(S)
	Level.bind(S)
	local dancerLooks, hinaLook = Spawn.cast(S)
	Spawn.hina(S, hinaLook)
	Hold.start(S, function()
		Deck.step(S)
	end)
	task.spawn(Music.dropLoop, S)
	Spawn.dancers(S, dancerLooks)
	Spawn.vip(S)
	Level.extras(S, owner)
end

-- a show venue's stage, its handle wired to the house hold (VenueHoldWire)
local function stage(owner: Script, entry: VenueStage.Entry)
	local handle = VenueStage.start(owner, entry)
	if handle ~= nil then
		VenueHoldWire.start(owner, entry, handle)
	end
end

-- the venue ids with crowd data, in order
local function crowdVenues(): { string }
	local ids = {}
	for id, entry in Kit.ShowVenues do
		if entry.Crowd ~= nil then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

function ClubLifeVenues.start(owner: Script)
	for _, id in crowdVenues() do
		if id ~= VenueNames.Default then
			task.spawn(stage, owner, Kit.ShowVenues[id] :: VenueStage.Entry)
			continue
		end
		local S, why = ClubLifeVenues.eclipse()
		if S == nil then
			warn("ClubLifeVenues: no crowd in " .. id .. ": " .. tostring(why))
			continue
		end
		task.spawn(run, S, owner)
	end
end

return table.freeze(ClubLifeVenues)
