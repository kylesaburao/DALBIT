--!strict
-- A venue's crowd flow (brief 42 answer 39 item 8): holds a dancer count at its target through entrances and exits,
-- so a level change ramps (dancers walk in and out a few a second) rather than popping. Pure: no Roblox API, no Kit,
-- no module state; a point is a plan point { x, y, z } (z the height), and every value is passed in, so the offline
-- tests (studio/club/tests/crowdflow.luau) drive it. The runtime spawns arrivals out of sight at the entrance it is
-- given (its own sight check) and walks leavers to their exit.
--
--   CrowdFlow.new(params) -> Flow
--       -- a flow's state; params: { ArriveRate, LeaveRate } (dancers per second, the venue's Crowd values)
--   flow:step(now, present, target) -> Delta
--       -- this tick's { arrive, leave }: at most the rate's dancers per second (a fractional credit carries between
--       -- ticks, at most one second's worth, and clears once the count is held), never past target and never below
--       -- 0; present counts the dancers staying (arriving or dancing, not those walking out). The first step only
--       -- starts the clock (both 0); now going back counts as no time.
--   CrowdFlow.pickEntrance(entrances, i, seed, keyed) -> (Point?, number?)
--       -- arrival i's entrance and its index: a stable keyed choice, keyed({ seed, i }) (a unit value in [0, 1) from
--       -- text fields, the show core's KeyedRandom.unit, passed in since it lives with the clients), so the same
--       -- arrival on the same seed always takes the same entrance; nil when there is none
--   CrowdFlow.pickExit(exits, from) -> (Point?, number?)
--       -- the exit nearest from (the leaver's point) and its index, ties to the lower index; nil when there is none
-- Mirror of studio/club/CrowdFlow.luau in the project folder.

local CrowdFlow = {}

export type Point = { x: number, y: number, z: number }
export type Params = { ArriveRate: number, LeaveRate: number }
export type Delta = { arrive: number, leave: number }
export type Keyed = (fields: { string }) -> number
export type Flow = {
	params: Params,
	last: number?,
	arriveCredit: number,
	leaveCredit: number,
	step: (self: Flow, now: number, present: number, target: number) -> Delta,
}

-- the credit a direction may bank: one second of its rate, at least one dancer so a slow rate still moves
local CREDIT_SECONDS = 1
local MIN_CREDIT = 1

-- the integer key fields as Python's str(int) writes them, so a key hashes as the reference's int field does
local INT_FORMAT = "%d"

local function bank(credit: number, rate: number, dt: number): number
	return math.min(credit + rate * dt, math.max(rate * CREDIT_SECONDS, MIN_CREDIT))
end

local function step(self: Flow, now: number, present: number, target: number): Delta
	local last = self.last
	self.last = now
	local goal = math.max(0, math.floor(target))
	local have = math.max(0, math.floor(present))
	if last == nil then
		return { arrive = 0, leave = 0 }
	end
	local dt = math.max(0, now - last)
	if have < goal then
		self.leaveCredit = 0
		self.arriveCredit = bank(self.arriveCredit, self.params.ArriveRate, dt)
		local n = math.min(math.floor(self.arriveCredit), goal - have)
		self.arriveCredit -= n
		return { arrive = n, leave = 0 }
	elseif have > goal then
		self.arriveCredit = 0
		self.leaveCredit = bank(self.leaveCredit, self.params.LeaveRate, dt)
		local n = math.min(math.floor(self.leaveCredit), have - goal)
		self.leaveCredit -= n
		return { arrive = 0, leave = n }
	end
	self.arriveCredit = 0
	self.leaveCredit = 0
	return { arrive = 0, leave = 0 }
end

function CrowdFlow.new(params: Params): Flow
	return {
		params = params,
		last = nil,
		arriveCredit = 0,
		leaveCredit = 0,
		step = step,
	}
end

function CrowdFlow.pickEntrance(entrances: { Point }, i: number, seed: number, keyed: Keyed): (Point?, number?)
	local n = #entrances
	if n == 0 then
		return nil, nil
	end
	local u = keyed({ string.format(INT_FORMAT, seed), string.format(INT_FORMAT, i) })
	local index = math.clamp(math.floor(u * n) + 1, 1, n)
	return entrances[index], index
end

function CrowdFlow.pickExit(exits: { Point }, from: Point): (Point?, number?)
	local best: number? = nil
	local bestD = math.huge
	for index, p in exits do
		local dx, dy, dz = p.x - from.x, p.y - from.y, p.z - from.z
		local d = dx * dx + dy * dy + dz * dz
		if d < bestD then
			best, bestD = index, d
		end
	end
	if best == nil then
		return nil, nil
	end
	return exits[best], best
end

return table.freeze(CrowdFlow)
