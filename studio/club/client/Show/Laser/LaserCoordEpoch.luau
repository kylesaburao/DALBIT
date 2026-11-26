--!strict
-- LaserCoordEpoch: the shapes epoch of a frame the coordination layer's looks draw (brief 85; LaserDraw's Out.epoch
-- contract, which the renderer's clearance latch reads). The epoch moves exactly when the looks drawn change: the set
-- of looks (each a shape and its beams list, compared by reference as CoordResolve's lookIndex makes them), or the look
-- any laser draws (its lookOf entry's shape and beams, so the same looks moved onto other lasers move it too). It holds
-- while they stay the same, so a latch keeps its dark lasers for the look. Its values count down from below the floor
-- given to new (the engine's between epoch, below which no stretch, REDUCE MOTION, force or between epoch lies), so a
-- look's epoch never equals one of the engine's own and a frame with no look (the stretch's own epoch) always differs.
--   LaserCoordEpoch.new(floor, lasers) -> State
--     a record for an engine of lasers emitters (allocated once; nothing after)
--   LaserCoordEpoch.at(state, looks, count, lookOf) -> number
--     the epoch for a frame drawing looks[1 .. count], lookOf each laser's index into looks (0: none); records them
-- Pure: no Roblox API, no Kit. Allocation: none after new. State: each record's own. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserCoordEpoch. Mirror of studio/club/client/Show/Laser/LaserCoordEpoch.luau.
-- Test: studio/club/tests/show/coord_prep.luau.

-- a look as the frame gives it (LaserDraw.CoordLook)
export type Look = { shape: string, beams: { number }? }

-- the looks and each laser's look the epoch was last given for (NO_SHAPE: no look; NO_BEAMS: every beam, or no look)
export type State = {
	epoch: number,
	-- false until the first frame
	seen: boolean,
	count: number,
	shapes: { string },
	beams: { { number } },
	laserShape: { string },
	laserBeams: { { number } },
}

-- a laser with no look, and a look's every beam (its beams nil), as recorded
local NO_SHAPE = ""
local NO_BEAMS: { number } = table.freeze({})

local LaserCoordEpoch = {}

function LaserCoordEpoch.new(floor: number, lasers: number): State
	return {
		epoch = floor,
		seen = false,
		count = 0,
		shapes = {},
		beams = {},
		laserShape = table.create(lasers, NO_SHAPE),
		laserBeams = table.create(lasers, NO_BEAMS),
	}
end

-- whether looks[1 .. count] is the recorded set (CoordResolve gives each look once a frame)
local function sameSet(state: State, looks: { Look }, count: number): boolean
	if count ~= state.count then
		return false
	end
	for k = 1, count do
		local look = looks[k]
		local beams = look.beams or NO_BEAMS
		local found = false
		for j = 1, state.count do
			if state.shapes[j] == look.shape and state.beams[j] == beams then
				found = true
				break
			end
		end
		if not found then
			return false
		end
	end
	return true
end

-- records each laser's look; whether any laser's changed
local function lasersMoved(state: State, looks: { Look }, count: number, lookOf: { number }): boolean
	local moved = false
	for i = 1, #state.laserShape do
		local k = lookOf[i]
		local look = if k ~= nil and k >= 1 and k <= count then looks[k] else nil
		local shape = if look ~= nil then look.shape else NO_SHAPE
		local beams = if look ~= nil and look.beams ~= nil then look.beams else NO_BEAMS
		if state.laserShape[i] ~= shape or state.laserBeams[i] ~= beams then
			moved = true
			state.laserShape[i], state.laserBeams[i] = shape, beams
		end
	end
	return moved
end

function LaserCoordEpoch.at(state: State, looks: { Look }, count: number, lookOf: { number }): number
	local same = sameSet(state, looks, count)
	local moved = lasersMoved(state, looks, count, lookOf)
	if state.seen and same and not moved then
		return state.epoch
	end
	state.seen = true
	if not same then
		table.clear(state.shapes)
		table.clear(state.beams)
		for k = 1, count do
			local look = looks[k]
			state.shapes[k], state.beams[k] = look.shape, look.beams or NO_BEAMS
		end
		state.count = count
	end
	state.epoch -= 1
	return state.epoch
end

return table.freeze(LaserCoordEpoch)
