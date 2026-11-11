--!strict
-- A ClubLife venue's crowd level (brief 42 answer 39 item 8, the user's answer 50), while its Kit.ShowVenues entry's
-- Crowd.Runner is on (ECLIPSE's): the level the sky resolves for it (Kit.ShowCrowd's Level_<id>, VenueSignals.level;
-- unset, Low) sets the fixed cast in or out, and a VenueCrowd runner holds the event dancers on top of it. With
-- Crowd.Runner off nothing here runs: the fixed cast dances at every level, as before. State in the venue's
-- ClubLifeState, S first.
--
--   ClubLifeLevel.bind(S)          -- before the cast spawns: the level's reader and warner (S.crowdLevel, S.crowdWarn),
--       -- and S.castOn from the level now (false at Off) and on each
--       -- change: Off sends the fixed cast (the pit's dancers and the VIP floor's) out by the lift front
--       -- (ClubLifeDancer.staying), any other level brings back each slot gone (ClubLifeSpawn.returning). Hina and
--       -- the B2B stay at every level
--   ClubLifeLevel.extras(S, owner) -- after the cast: the extras' runner, its counts the entry's Counts less the fixed
--       -- cast (VenueRun.extraCounts: Night NightShare of the event dancers, Full all of them, Low and Off none),
--       -- arriving and leaving at the entry's ArriveRate and LeaveRate through the lift front's row (ClubLifeExit.row),
--       -- on the pit's spots no one else holds, in the entry's Crowd.Looks (VenueLooks; RaveLookData for ECLIPSE), its
--       -- bodies ClubLifeExtras';
--       -- stopped (every body retired) when owner goes. A missing look list is warned once and runs no extras
--   ClubLifeLevel.runnerOn(entry) -> boolean   -- whether the entry's Crowd.Runner is on
-- It also fills ClubFront.visit (a guest brought in for a front post), emptied when owner goes.
-- Warnings go through one ClubWarn warner per venue (each reason and detail once).
-- Mirror of studio/club/ClubLifeLevel.luau in the project folder.
local D = require("./ClubLifeDeps")
local N = require("./ClubLifeNames")
local State = require("./ClubLifeState")
local Spawn = require("./ClubLifeSpawn")
local Exit = require("./ClubLifeExit")
local ClubFront = require("./ClubFront")
local Extras = require("./ClubLifeExtras")
local VenueCrowd = require("./VenueCrowd")
local VenueLooks = require("./VenueLooks")
local VenueRun = require("./VenueRun")
local VenueSignals = require("./VenueSignals")

local Kit, KeyedRandom, VenueCrowdRules, ClubWarn = D.Kit, D.KeyedRandom, D.VenueCrowdRules, D.ClubWarn
local C = Kit.ClubLife
local SHOW = Kit.ShowCrowd
local MODULE = "ClubLifeLevel"

type S = State.State
type Entry = typeof(Kit.ShowVenues.eclipse)

local ClubLifeLevel = {}

local function entryOf(S: S): Entry
	return Kit.ShowVenues[S.venue.id]
end

function ClubLifeLevel.runnerOn(entry: Entry): boolean
	return entry.Crowd ~= nil and entry.Crowd.Runner == true
end

-- the venue's level reader and its warner
local function levelOf(S: S): (VenueSignals.Level, VenueSignals.Warner)
	local warner = ClubWarn.new(MODULE .. " " .. S.venue.id, warn)
	local level = VenueSignals.level({
		id = S.venue.id,
		folder = SHOW.folder,
		name = SHOW.name,
		attribute = VenueCrowdRules.levelAttribute(SHOW, S.venue.id),
		warn = warner,
		connections = S.connections,
	})
	return level, warner
end

function ClubLifeLevel.bind(S: S)
	if not ClubLifeLevel.runnerOn(entryOf(S)) then
		return
	end
	local level, warner = levelOf(S)
	S.crowdLevel, S.crowdWarn = level, warner
	local function apply()
		local on = VenueRun.castOn(true, level.read(), SHOW.Level.Off)
		if on == S.castOn then
			return
		end
		S.castOn = on
		if on then
			Spawn.returning(S)
		end
	end
	S.castOn = VenueRun.castOn(true, level.read(), SHOW.Level.Off)
	level.changed(apply)
end

function ClubLifeLevel.extras(S: S, owner: Script)
	local entry = entryOf(S)
	local level, warner = S.crowdLevel, S.crowdWarn
	if not ClubLifeLevel.runnerOn(entry) or level == nil or warner == nil then
		return
	end
	local crowd = entry.Crowd
	local looks = VenueLooks.list(owner.Parent :: Instance, crowd.Looks, N.LookList.Crowd, warner)
	if looks == nil then
		return
	end
	local points = Extras.points(S)
	-- the runner's ways in and out: the lift front's row (ClubLifeExit.row), whose clear point each body takes
	local fronts: { VenueCrowd.Point } = {}
	for _, v in Exit.row(S) do
		table.insert(fronts, Extras.point(v))
	end
	local data, why = VenueRun.crowd({
		id = S.venue.id,
		crowd = {
			Counts = VenueRun.extraCounts(crowd.Counts, C.Dancers),
			ArriveRate = crowd.ArriveRate,
			LeaveRate = crowd.LeaveRate,
		},
		spots = points,
		entrances = fronts,
		exits = fronts,
		spacing = C.SpotSpacing,
		inset = C.SpotInset,
		keyed = KeyedRandom,
		warn = warner,
	})
	if data == nil then
		warner(tostring(why), S.venue.id)
		return
	end
	local function alive(): boolean
		return owner.Parent ~= nil
	end
	local runner = VenueCrowd.new({
		id = data.id,
		levels = SHOW.Level,
		counts = data.counts,
		flow = data.flow,
		spots = data.spots,
		entrances = data.entrances,
		exits = data.exits,
		seed = data.seed,
		keyed = KeyedRandom.unit,
		level = level.read,
		changed = level.changed,
		enabled = alive,
		tick = VenueSignals.clock(alive, C.Tick),
		adapter = Extras.adapter(S, looks, data.spots),
		warn = warner,
		free = Extras.free(S),
	})
	runner:start()
	ClubFront.visit = Extras.visitor(S, looks)
	table.insert(
		S.connections,
		owner.Destroying:Connect(function()
			ClubFront.visit = nil
			runner:stop()
		end)
	)
end

return table.freeze(ClubLifeLevel)
