--!strict
-- The B2B's controller (ClubLife; brief 18 item 14, values Kit.ClubLife.B2B, the schedule B2B's), each Tick till the
-- ClubLife Script goes. State in the venue's ClubLifeState, S first in every call.
--
--   ClubLifeB2BLoop.run(S, b2bLooks)
--       -- each B2B DJ (b2bLooks, ClubLooks.B2B) wanted in the club (the event on, or early: EarlyDjs on the night
--       -- clock) and without a trip starts one (ClubLifeTrip.trip), on its own waiting spot's side when free, else the
--       -- other (the guest set may hold one), none free while the guest has the booth: it stays out for the set. The
--       -- guest set steps (ClubLifeGuest.step). While the event is on the primary follows B2B's schedule for the
--       -- playing track (ClubLifeMusic.trackHandovers: the show's phrase starts with the Npcs switch on, else its cue
--       -- map's drops, or NominalBpm from its start): a new track is mixed in by the DJ at the decks, who hands over
--       -- (to the next DJ in turn) at the first phrase mark after the mix completes (Gear.MixPhrases phrases from its
--       -- start, ClubLifeMusic.swapAt), and then every HandoverPhrases phrases,
--       -- counted from where the track was when its schedule was made; the next swap's server time is published as
--       -- DjHandoverAt, and the upcoming DJ carries DjNext (markNext). While a guest has the booth the rotation holds
--       -- (its schedule made again from the primary after the set). Off the event: Hina takes the deck back (but from a
--       -- guest at the deck for its set), nobody is upcoming and no swap is coming; the B2B DJs' trips take them out.
--       -- While a player holds ECLIPSE's decks (ClubLifeDeck.step: the DJ line's hand) the rotation pauses and
--       -- resumes from now, as it does for a guest set. An event starting during a line player's turn leaves it to them
--       -- (item 146.3): the event's B2B DJs come in to B2B.Wait[1] and [2] and wait there, Hina at her spot beside the booth
--       -- (ClubLifeAside.spot; her waiting spot side counts as free meanwhile, ClubLifeAside.heldSlots), and the rotation
--       -- takes them in once she is back on the deck after the release. A guest set starting during a line player's turn
--       -- does the same (item 192.2): its DJ comes in to a waiting spot and waits there, nothing cleared, and takes the deck
--       -- from Hina once she is back on it (ClubLifeGuest, ClubLifeAside.guestWaits); in the event it benches the next B2B
--       -- DJ due for its spot, as it does without a hold.
--       -- A tick that errors is warned (once per error) and the next tick runs: the controller lives as long as the
--       -- Script.
--
-- The night clock for the early arrivals: NightCount (ReplicatedStorage.DalbitSky.NightCount, b2's), the rule the sky
-- server reads the cycle by: the period, dusk and dawn from Kit.Atmosphere (NightCount.cycle), the sky's place from
-- SkySync's HoldAt and CycleStart (NightCount.at; on the clock during a staff event's own hold, NightCount.onClock)
-- and NightCount.untilEvent on SkySync's NightCount attribute (Kit.Atmosphere.EventNights.CountAttribute): the seconds
-- of running sky to the next event night's dusk and whether an auto event runs (EventNights.LockAttribute); nothing
-- when any of it is missing (no auto event nights in this place: every event is a walk-in). A NightCount that fails
-- to load or answer is warned once.
--
-- The stand-aside: the north waiting DJ stands aside for the deck DJ's laptop load (DjgLoad's side step carries the
-- deck DJ Gear.LoadShift north, into its spot): on the shared clock, from its step back before the load (DjPlan.aside,
-- on the ECLIPSE player's NextStart and the mix's DjGearTimes) it steps back to the back line, facing the crowd,
-- hyping there (DjSlot walking: no prep), and steps in again once the load ends; whenever another DJ is in the booth
-- (the event's B2B, or a guest set's), and only while the load's animation is uploaded.
-- Mirror of studio/club/ClubLifeB2BLoop.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local D = require("./ClubLifeDeps")
local N = require("./ClubLifeNames")
local State = require("./ClubLifeState")
local Rules = require("./ClubLifeRules")
local Music = require("./ClubLifeMusic")
local Dj = require("./ClubLifeDj")
local Booth = require("./ClubLifeBooth")
local Trip = require("./ClubLifeTrip")
local Guest = require("./ClubLifeGuest")
local Cast = require("./ClubLifeCast")
local Deck = require("./ClubLifeDeck")

local Kit, B2B, CueClock, EarlyDjs, GuestSet, DjPlan, DjGearTimes =
	D.Kit, D.B2B, D.CueClock, D.EarlyDjs, D.GuestSet, D.DjPlan, D.DjGearTimes
local C = Kit.ClubLife
local CL = C.Client
local B = C.B2B
local HYPE = CL.DjHype
-- DjPlan.aside's cfg: the fields its DjPlan.mix reads (the rest of DjPlan.Cfg is the clients' DjGear's)
local asideCfg = { stepGap = C.Gear.StepGap, phonesHold = C.Gear.PhonesHold } :: D.DjPlanCfg
-- the sky's NightCount (ReplicatedStorage.DalbitSky.NightCount), found by name on first use: its type only here
type NightCount = typeof(require(ReplicatedStorage.DalbitSky.NightCount))

-- the playing track's schedule, and the controller's books
type Track = { key: string, times: { number }?, base: number, n: number }
type Loop = {
	clock: D.Clock,
	track: Track?,
	handoverAt: number?,
	asideFor: number?,
	early: D.EarlyState,
	earlyRng: D.EarlyRng,
}

type S = State.State

local ClubLifeB2BLoop = {}

local function warnNight(S: S, reason: string)
	if Rules.firstTime(S.warned, N.Warn.NightClock) then
		warn("ClubLifeB2BLoop: no night clock (" .. reason .. "): the B2B DJs come only with the event")
	end
end

-- NightCount, required: nil (warned once) when it fails to load or lacks a rule
local function nightCountModule(S: S, module: Instance): NightCount?
	local ok, NightCount = pcall(require, module :: ModuleScript)
	if not ok or type(NightCount) ~= "table" then
		warnNight(S, "NightCount failed to load: " .. tostring(NightCount))
		return nil
	end
	for _, fn in { NightCount.cycle, NightCount.at, NightCount.onClock, NightCount.untilEvent } do
		if type(fn) ~= "function" then
			warnNight(S, "NightCount lacks a rule")
			return nil
		end
	end
	return NightCount
end

-- the seconds of running sky to the next event night's dusk, and whether an auto event runs; nil when any is missing
local function nightClock(S: S): (number?, boolean)
	local EN = Kit.Atmosphere.EventNights
	local sky = ReplicatedStorage:FindFirstChild(N.Inst.DalbitSky)
	local module = if sky ~= nil then sky:FindFirstChild(N.Module.NightCount) else nil
	local sync = ReplicatedStorage:FindFirstChild(N.Inst.SkySync)
	if not (EN and EN.CountAttribute and EN.LockAttribute and EN.Cadence and module ~= nil and sync ~= nil) then
		return nil, false
	end
	local NightCount = nightCountModule(S, module :: Instance)
	if NightCount == nil then
		return nil, false
	end
	local okCycle, period, dusk, dawn = pcall(NightCount.cycle, Kit.Atmosphere)
	if not okCycle then
		warnNight(S, "NightCount.cycle: " .. tostring(period))
		return nil, false
	end
	local count, cycleStart = sync:GetAttribute(EN.CountAttribute), sync:GetAttribute(N.Sky.CycleStart)
	if
		not (type(period) == "number" and period > 0 and type(dusk) == "number" and type(dawn) == "number")
		or type(count) ~= "number"
		or type(cycleStart) ~= "number"
	then
		return nil, false
	end
	-- a staff event's own hold runs the count on the clock (NightCount.onClock), any other hold freezes it
	local locked = sync:GetAttribute(EN.LockAttribute) == true
	local onClock = NightCount.onClock(
		sync:GetAttribute(Kit.Events.EventAttribute) == true,
		locked,
		sync:GetAttribute(N.Sky.Cue),
		Kit.Atmosphere.Event.sky
	)
	local held = if onClock then nil else sync:GetAttribute(N.Sky.HoldAt)
	local at = NightCount.at(held, cycleStart, workspace:GetServerTimeNow(), period)
	local okLeft, left = pcall(NightCount.untilEvent, count, at, period, dusk, dawn, EN.Cadence)
	if not okLeft or type(left) ~= "number" then
		warnNight(S, "NightCount.untilEvent: " .. tostring(left))
		return nil, false
	end
	return left, sync:GetAttribute(EN.LockAttribute) == true
end

-- the north waiting DJ hyping at its spot, or nil
local function northDj(S: S): State.Npc?
	local d = nil
	for _, x in S.djs do
		if x.slot == S.geo.NorthSide and not x.moving and x.role == HYPE then
			d = x
		end
	end
	return d
end

-- the stand-aside for the load before nextStart (the header's "The stand-aside")
local function standAside(S: S, nextStart: number)
	local other = DjPlan.other(Music.PLAYERS, S.onAir)
	local from, to = DjPlan.aside(nextStart, other, DjGearTimes, asideCfg, S.geo.asideWalk)
	if from == nil then
		return
	end
	task.wait(math.max(0, from - workspace:GetServerTimeNow()))
	local gen, d = S.eventGen, northDj(S)
	local p = Music.playing(S)
	local still = if p ~= nil then p.nextStart else nil
	if d == nil or still ~= nextStart then
		return -- nobody there, or the next start moved (a skip): its own plan steps aside
	end
	local wait = B.Wait[S.geo.NorthSide]
	local back = { B.Back, wait[2] }
	local request = d.guestRequest
	d.aside = true
	Dj.djWalk(S, d, { S.geo.djSpot(wait), S.geo.djSpot(back) }, S.geo.boothFacing)
	task.wait(math.max(0, to - workspace:GetServerTimeNow()))
	if request ~= d.guestRequest then
		return
	end
	if gen == S.eventGen and d.slot == S.geo.NorthSide and not d.moving and d.model.Parent ~= nil then
		Dj.djWalk(S, d, { S.geo.djSpot(back), S.geo.djSpot(wait) }, S.geo.boothFacing)
	end
	if request == d.guestRequest then
		d.aside = nil
		Dj.showSlot(d)
	end
end

-- a trip for each B2B DJ wanted in the club
local function startTrips(S: S, b2bLooks: { Cast.DancerLook }, wants: { boolean })
	for i, look in b2bLooks do
		S.early[look] = wants[i]
		if i < B.Djs and (S.eventOn or S.early[look]) and not S.trips[look] and not S.benched[look] then
			-- its own side when free, else the other (the guest set may hold one); none free while the guest has the
			-- booth: it stays out for the set
			local side = GuestSet.freeSide(Guest.heldSides(S), (i - 1) % #B.Wait + 1, #B.Wait)
			if side ~= nil then
				S.trips[look], S.tripSide[look] = true, side
				task.spawn(Trip.trip, S, look, side)
			elseif Booth.guestOn(S) then
				S.benched[look] = true
			end
		end
	end
end

local function publishHandover(S: S, l: Loop, at: number?)
	if at ~= l.handoverAt then
		l.handoverAt = at
		S.config:SetAttribute(CL.DjHandoverAt, at)
	end
end

-- the event's B2B, with n DJs in the booth: the playing track's schedule, its next swap and the handover due
local function eventTick(S: S, l: Loop, p: Music.Playing?, n: number)
	local track = l.track
	if track ~= nil and track.n ~= n then
		track.times = nil -- a DJ joined: the schedule's base again, for the new count
	end
	if p == nil or n <= 1 then
		publishHandover(S, l, nil)
		return
	end
	local _, change = CueClock.step(l.clock, p.key, p.pos, p.now, p.paused, {}, CL.SeekJump)
	if change ~= nil or track == nil then
		track = { key = p.key, times = nil, base = S.primary, n = n }
		l.track = track
	end
	local t = track :: Track
	if t.times == nil and p.length > 0 then
		local times = Music.trackHandovers(S, p)
		t.times = times
		-- the primary now is the one at pos: the schedule's base is that many handovers back
		t.base = Rules.scheduleBase(S.primary, B2B.passed(times, p.pos), n)
		t.n = n
	end
	local times = t.times
	publishHandover(S, l, if times ~= nil then Rules.nextHandoverAt(times, p.pos, p.now) else nil)
	if times ~= nil then
		local want = B2B.primaryAt(times, p.pos, t.base, n)
		if want ~= S.primary then
			Booth.handover(S, want)
		end
	end
end

-- off the event: nobody but Hina is primary, but a guest at the deck for its set (eventEnded runs on the change; this
-- catches a start without one)
local function offTick(S: S, l: Loop)
	l.track = nil
	publishHandover(S, l, nil)
	l.clock = CueClock.new()
	local g = Booth.guestIndex(S)
	if B2B.primaryFor(false, S.primary, #S.djs, if g == S.primary then g else nil) ~= S.primary then
		Booth.eventEnded(S)
	end
end

-- one Tick of the controller
local function tick(S: S, l: Loop, b2bLooks: { Cast.DancerLook })
	-- early arrivals before an auto event night (EarlyDjs; a dark event night with no auto event running is
	-- cancelled); a trip for each DJ wanted in the club
	local left, locked = nightClock(S)
	local wants = EarlyDjs.step(l.early, left, left == 0 and not locked, l.earlyRng, B, #b2bLooks)
	Guest.step(S)
	startTrips(S, b2bLooks, wants)
	-- the north waiting DJ's stand-aside for each laptop load, whenever another DJ is in the booth
	local p = Music.playing(S)
	local n = #S.djs
	local nextStart = if p ~= nil then p.nextStart else nil
	local load = C.Anim.DjgLoad
	if n > 1 and type(nextStart) == "number" and nextStart ~= l.asideFor and load ~= nil and load ~= 0 then
		l.asideFor = nextStart
		task.spawn(standAside, S, nextStart)
	end
	-- a player holds the deck (or Hina is walking back to it), or the guest has the booth: the rotation holds (its
	-- schedule made again from the primary after the set, and resuming from now after a player's turn)
	if Deck.step(S) or (S.eventOn and Booth.guestOn(S)) then
		l.track = nil
		publishHandover(S, l, nil)
	elseif S.eventOn then
		eventTick(S, l, p, n)
	else
		offTick(S, l)
	end
	Booth.markNext(S)
end

function ClubLifeB2BLoop.run(S: S, b2bLooks: { Cast.DancerLook })
	local l: Loop = {
		clock = CueClock.new(), -- the drop signal's timing: its track changes are the B2B's
		track = nil,
		handoverAt = nil, -- the DjHandoverAt published
		asideFor = nil, -- the NextStart a stand-aside is scheduled for
		early = EarlyDjs.new(),
		-- EarlyDjs.Rng, the venue's Random's NextNumber: its arguments passed on as given, so the draws are S.rng's own
		earlyRng = {
			NextNumber = function(_, ...: number?): number
				return S.rng:NextNumber(...)
			end,
		},
	}
	-- an error in one tick costs that tick, not the controller: each error warned once, the next tick runs
	local function once(): unknown
		tick(S, l, b2bLooks)
		return nil
	end
	while S.script.Parent ~= nil do
		local ok, err = pcall(once)
		if not ok and Rules.firstTime(S.warned, N.Warn.B2BTick .. tostring(err)) then
			warn("ClubLifeB2BLoop: a tick failed (" .. tostring(err) .. "); the controller runs on, said once")
		end
		task.wait(C.Tick)
	end
end

return table.freeze(ClubLifeB2BLoop)
