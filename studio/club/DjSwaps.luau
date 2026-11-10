--!strict
-- One venue's DJ swaps under way (brief 46 items 25 and 27, brief 53 item 14): the DJ coming up sets off the walk's length
-- before the track change, the DJ going leaves at the change, and the one takes the other's stand. Pure Luau: every Roblox
-- call goes through the adapters, so the offline test (studio/club/tests/djswaps.luau) drives it with fakes. No module
-- state.
--
--   DjSwaps.REASON
--   DjSwaps.new(o) -> Swaps
--   Swaps.trackChanged()         -- the show's next play started: its swap's DJ going leaves now
--   Swaps.clock(left, now)       -- each tick: left, the seconds to the next track's start, nil while unknown; now, seconds
--   Swaps.onCounter(cast) -> boolean -- whether hype DJ cast stands at its stand now
--   Swaps.slotOf(cast) -> (number?, number?) -- the slot hype DJ cast stands at now and the set it stands at, nil off stage
--   Swaps.setChanged(set)        -- the DJs on stage have set off for set: the stage, and each of them, stands there now
--   Swaps.stop()                 -- ends everything: no adapter is called after, and a door held is let go
--
-- The sets: each DJ at a stand stands at one of the venue's DJ sets (o.set at the start; each setChanged moves them all).
-- The DJ going walks down from the set it stands at; the DJ coming up walks to the set o.setOf gives for the later of its
-- swap's play and the play now, the set the stage stands at when it steps in. A set change between its setting off and
-- its arrival (two changes inside one walk up) leaves it at the set it walked to, warned once.
-- The swap into play t (DjRoster.change):
--   the DJ coming up sets off when left <= the walk to its ready point / its body's speed, and any wait for the door; if the
--   change comes first (a skip, or no next start published), it sets off at the change;
--   it walks to its ready point (DjSwapRoute's Path.ready), and if the change has not come it stands there with its act on;
--   it walks back to its spot (warned once) when no change is coming: the next start moved beyond the lead, or the start has
--   been unknown or past for the lead's seconds. It sets off again once the next start is beyond the lead, or at a change.
--   at the change the DJ going walks down to the spot the other left, and the one coming walks onto the stand.
--   Arriving restarts a DJ's act (adapters.settle); the one coming first takes a move no DJ at a stand uses
--   (adapters.pickAct).
-- One swap runs at a time: a change while a swap is under way waits, and its swap starts, change passed, as that one ends.
-- The walks are the server's (adapters.walk: DjSwapWalk along the route's points), so the timing is exact and no walk fails.
-- The door: held by route position, doorTime before the walker reaches the Path's holdBefore point (a walker starting nearer
-- than that waits out the difference, which the lead counts), let go as the walker reaches its releaseAfter point; a DoorHold
-- counts those holding it, so two walkers share one hold.
-- ModuleScript at ServerScriptService.DalbitClub.DjSwaps. Mirror of studio/club/DjSwaps.luau in the project folder.
local DjRoster = require("./DjRoster")
local DoorHold = require("./DoorHold")
local DjRotation = require("./DjRotation")
local DjSwapRoute = require("./DjSwapRoute")

local DjSwaps = {}

type Point = DjRotation.Point
type Path = DjSwapRoute.Path

DjSwaps.REASON = table.freeze({
	NO_SPEED = "a swapping DJ's body has no walk speed: it arrives at once, setting off at the change",
	NO_CHANGE = "no track change came for the DJ waiting at its ready point: it walks back to its spot",
	LEFT_SET = "a DJ coming up reached a set the stage had left: it stands there",
})

export type Adapters<Body> = {
	-- body's walking speed, studs a second
	speedOf: (body: Body) -> number,
	-- moves body along points[from] .. points[upto] at speed (DjSwapWalk), then done
	walk: (body: Body, points: { Point }, from: number, upto: number, speed: number, done: () -> ()) -> (),
	-- calls fn after seconds
	delay: (seconds: number, fn: () -> ()) -> (),
	-- stands body still facing yaw with its act on
	settle: (body: Body, yaw: number) -> (),
	-- gives body a move none of others is using, when it has to
	pickAct: (body: Body, others: { Body }) -> (),
	-- holds the door open; it has swung o.doorTime later
	holdDoor: () -> (),
	releaseDoor: () -> (),
	warn: (message: string) -> (),
}
-- ways[set][slot][spot]: DJ up to that slot's stand at that set from that waiting spot, and back
export type Ways = { [number]: { [number]: { [number]: { up: Path, down: Path } } } }
export type Opts<Body> = {
	id: string, -- the venue's id, in warnings
	start: number, -- the play the bodies stand for (DjRoster.at)
	hype: number,
	onHype: number,
	bodies: { [number]: Body }, -- by cast index
	ways: Ways,
	set: number, -- the set the stage stands at for the start
	setOf: (play: number) -> number, -- the set the stage stands at for a play
	standYaw: { [number]: number }, -- by set: the way its DJs face
	spotYaw: { [number]: number }, -- by spot
	doorTime: number, -- seconds a held door takes to swing and settle
	adapters: Adapters<Body>,
}
export type Swaps = {
	trackChanged: () -> (),
	clock: (left: number?, now: number) -> (),
	onCounter: (cast: number) -> boolean,
	slotOf: (cast: number) -> (number?, number?),
	setChanged: (set: number) -> (),
	stop: () -> (),
}

type Swap = {
	change: DjRoster.Change,
	set: number, -- the set the DJ coming up walks to
	up: Path,
	down: Path, -- up reversed: the DJ coming up's way back
	changed: boolean, -- the track change has come
	ready: boolean, -- the DJ coming up stands on its ready point
	comingIn: boolean,
	goingIn: boolean,
	overdue: number?, -- when the start the DJ waits for became unknown or past
	recalled: boolean, -- it is walking back to its spot
}

local MODULE = "DjSwaps "

function DjSwaps.new<Body>(o: Opts<Body>): Swaps
	local ad = o.adapters
	local played, done = o.start, o.start
	local current: Swap? = nil
	local stopped = false
	local warned: { [string]: boolean } = {}
	local counters: { [number]: number } = {} -- each hype DJ at a stand: its slot
	local standSet: { [number]: number } = {} -- and the set it stands at
	for _, seat in DjRoster.at(o.start, o.hype, o.onHype).on do
		counters[seat.cast], standSet[seat.cast] = seat.slot, o.set
	end
	local door = DoorHold.new(ad.holdDoor, ad.releaseDoor)
	local leadPlay, lead = 0, 0
	-- false from a walk back until the next start is beyond the lead, so a stale start doesn't send the DJ up again
	local armed = true

	local function warnOnce(why: string)
		if not warned[why] then
			warned[why] = true
			ad.warn(MODULE .. o.id .. ": " .. why)
		end
	end

	-- calls fn after seconds, unless stopped by then
	local function after(seconds: number, fn: () -> ())
		local function run()
			if not stopped then
				fn()
			end
		end
		if seconds > 0 then
			ad.delay(seconds, run)
		else
			run()
		end
	end

	-- whether a walk along path's points from + 1 .. upto goes through the door
	local function throughDoor(path: Path, from: number, upto: number): boolean
		return from < path.holdBefore and path.releaseAfter <= upto
	end

	-- the seconds a walker starting at point from waits for the door, walking at speed
	local function doorWait(path: Path, from: number, speed: number): number
		return math.max(0, o.doorTime - DjSwapRoute.length(path, path.holdBefore, from) / speed)
	end

	-- the body's speed; none is warned, and the walk arrives at once
	local function speedOf(body: Body): number
		local speed = ad.speedOf(body)
		if speed > 0 then
			return speed
		end
		warnOnce(DjSwaps.REASON.NO_SPEED)
		return math.huge
	end

	-- walks body along path's points from + 1 .. upto, the door held for it, then arrived()
	local function walk(body: Body, path: Path, from: number, upto: number, arrived: () -> ())
		local speed = speedOf(body)
		local wait = 0
		if throughDoor(path, from, upto) then
			wait = doorWait(path, from, speed)
			local toDoor = DjSwapRoute.length(path, path.holdBefore, from) / speed
			after(toDoor + wait - o.doorTime, door.take)
			after(DjSwapRoute.length(path, path.releaseAfter, from) / speed + wait, door.give)
		end
		after(wait, function()
			ad.walk(body, path.points, from, upto, speed, function()
				if not stopped then
					arrived()
				end
			end)
		end)
	end

	local kick: () -> ()

	local function tryFinish(s: Swap)
		if s.comingIn and s.goingIn then
			done = s.change.track
			current = nil
			kick()
		end
	end

	-- the DJ coming up's last leg, onto the counter the other has left
	local function stepIn(s: Swap)
		local body = o.bodies[s.change.coming]
		walk(body, s.up, s.up.ready, #s.up.points, function()
			local others = {}
			for cast in counters do
				table.insert(others, o.bodies[cast])
			end
			ad.pickAct(body, others)
			counters[s.change.coming], standSet[s.change.coming] = s.change.slot, s.set
			if o.setOf(played) ~= s.set then
				warnOnce(DjSwaps.REASON.LEFT_SET)
			end
			ad.settle(body, o.standYaw[s.set])
			s.comingIn = true
			tryFinish(s)
		end)
	end

	local function leave(s: Swap)
		local body = o.bodies[s.change.going]
		local from = standSet[s.change.going]
		counters[s.change.going], standSet[s.change.going] = nil, nil
		local down = o.ways[from][s.change.slot][s.change.spot].down
		walk(body, down, 1, #down.points, function()
			ad.settle(body, o.spotYaw[s.change.spot])
			s.goingIn = true
			tryFinish(s)
		end)
	end

	local function begin(track: number)
		local c = DjRoster.change(track, o.hype, o.onHype)
		local set = o.setOf(math.max(track, played))
		local way = o.ways[set][c.slot][c.spot]
		local s: Swap = {
			change = c,
			set = set,
			up = way.up,
			down = way.down,
			changed = played >= track,
			ready = false,
			comingIn = false,
			goingIn = false,
			overdue = nil,
			recalled = false,
		}
		armed = true
		current = s
		if s.changed then
			leave(s)
		end
		walk(o.bodies[c.coming], s.up, 1, s.up.ready, function()
			s.ready = true
			if s.changed then
				stepIn(s)
			else
				ad.settle(o.bodies[c.coming], o.standYaw[set])
			end
		end)
	end

	kick = function()
		if stopped then
			return
		end
		local s = current
		if s == nil then
			if done < played then
				begin(done + 1)
			end
		elseif not s.recalled and not s.changed and played >= s.change.track then
			s.changed = true
			leave(s)
			if s.ready then
				stepIn(s)
			end
		end
	end

	-- the seconds the next swap's DJ coming up needs: any wait for the door and its walk to the ready point
	local function leadOf(track: number): number
		if leadPlay ~= track then
			local c = DjRoster.change(track, o.hype, o.onHype)
			local up = o.ways[o.setOf(track)][c.slot][c.spot].up
			local speed = speedOf(o.bodies[c.coming])
			leadPlay = track
			if speed < math.huge then
				lead = doorWait(up, 1, speed) + DjSwapRoute.length(up, up.ready) / speed
			else
				lead = 0
			end
		end
		return lead
	end

	-- the DJ coming up, standing on its ready point, back down to its spot (Path.down's points from the ready point on)
	local function recall(s: Swap)
		warnOnce(DjSwaps.REASON.NO_CHANGE)
		s.recalled = true
		armed = false
		local body = o.bodies[s.change.coming]
		walk(body, s.down, 2, #s.down.points, function()
			ad.settle(body, o.spotYaw[s.change.spot])
			current = nil
			kick()
		end)
	end

	-- whether the DJ standing on its ready point has a change coming; recalled when not
	local function checkStanding(s: Swap, left: number?, now: number)
		local wait = leadOf(s.change.track)
		if left ~= nil and left > wait then
			recall(s)
		elseif left ~= nil and left > 0 then
			s.overdue = nil
		else
			local since = if s.overdue ~= nil then s.overdue else now
			s.overdue = since
			if now - since >= wait then
				recall(s)
			end
		end
	end

	return {
		trackChanged = function()
			if stopped then
				return
			end
			played += 1
			kick()
		end,
		clock = function(left: number?, now: number)
			if stopped then
				return
			end
			local s = current
			if s ~= nil then
				if s.ready and not s.changed and not s.recalled then
					checkStanding(s, left, now)
				end
			elseif left ~= nil and done == played then
				local wait = leadOf(played + 1)
				if left > wait then
					armed = true
				elseif armed then
					begin(played + 1)
				end
			end
		end,
		onCounter = function(cast: number): boolean
			return counters[cast] ~= nil
		end,
		slotOf = function(cast: number): (number?, number?)
			return counters[cast], standSet[cast]
		end,
		setChanged = function(set: number)
			for cast in counters do
				standSet[cast] = set
			end
		end,
		stop = function()
			if stopped then
				return
			end
			stopped = true
			current = nil
			door.drop()
		end,
	}
end

return table.freeze(DjSwaps)
