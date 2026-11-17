--!strict
-- LaserChaseCommon: what the chase shapes share (brief 76 items 3 and 14; LaserChaseShapes' header is the contract):
-- their tuning, read from the layout (Kit.LaserEngine.Shapes.Room.Chase), the members' places round the room and across
-- it (the layout's syncPlace, LaserFieldTypes.SyncPlace: waveRank round the room from the stage bearing, side 1 left and
-- -1 right of the stage axis as seen from the stage front), counted over the drawing members only (LaserField.select's
-- marks), so a thinned layer chases over its own lasers with no gaps, and the beam writes: one beam of a laser lit, the
-- rest dark.
--
-- A lit beam lies on the laser's own fan (LaserField.fanAim: its facing, at the meeting point's elevation and
-- distance), at its fan place with the frame's hold step (LaserField.place, as group_chase's: a beam held still steps
-- at each hold's end), raised or lowered by a pitch offset (the waterfall's cascade), and goes through LaserField.put
-- (the clearance, the headroom and the aim window). Its level (Beam.level, nil reading as 1) is set after put, which
-- clears it.
--
-- API:
--   LaserChaseCommon.tuning(layout) -> Tuning           the chase shapes' Kit block from the layout's tuning
--   LaserChaseCommon.beats(frame) -> number             beats into the shape: the one clock every chase shape reads
--                                                       (frame.bar times frame.barBeats; REDUCE MOTION holds bar still)
--   LaserChaseCommon.ringRank(place, layout, list, i) -> (rank, count)
--     member i's place 0.. round the room among list's drawing members (by waveRank, ties by index), and their count
--   LaserChaseCommon.sideRank(place, layout, list, i, outward) -> (rank, count, others)
--     member i's place 0.. among the drawing members on its side, outward from the stage (left by rising waveRank,
--     right by falling, so both run from the stage toward the room's back), its side's count and the other side's
--   LaserChaseCommon.sideCount(place, layout, list, side) -> number   the drawing members on a side
--   LaserChaseCommon.middle(layout, i) -> number        the fan place (1..count) of a fan's middle beam
--   LaserChaseCommon.light(layout, frame, i, c, pitch, level)
--     emitter i's fan beam c (1..count, LaserField.fanBeams) lit at its fan place raised pitch degrees, at level (1:
--     full, written nil); every other beam of i dark
--   LaserChaseCommon.dark(layout, i)                    every beam of emitter i dark
-- Pure: no Roblox API, no Kit, no random source. Allocation: none. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserChaseCommon. Mirror of
-- studio/club/client/Show/Laser/LaserChaseCommon.luau. Test: studio/club/tests/show/laser_chase_shapes.luau.
local LaserField = require("./LaserField")
local LaserFieldTypes = require("./LaserFieldTypes")

type Layout = LaserFieldTypes.Layout
type Frame = LaserFieldTypes.Frame
type SyncPlace = LaserFieldTypes.SyncPlace

-- Kit.LaserEngine.Shapes.Room.Chase
export type Tuning = {
	RoomChaseLaps: number,
	CallBars: number,
	AnswerBars: number,
	TogetherBars: number,
	ZigzagStepBeats: number,
	WaterfallFallShare: number,
	WaterfallLagSteps: number,
	StarfieldStepBeats: number,
	StarfieldTwinkleSteps: number,
}

local LaserChaseCommon = {}

function LaserChaseCommon.tuning(layout: Layout): Tuning
	local block: Tuning = layout.tuning.Room.Chase
	return block
end

function LaserChaseCommon.beats(frame: Frame): number
	return frame.bar * frame.barBeats
end

-- whether member j stands before member i round the room
local function before(place: SyncPlace, j: number, i: number): boolean
	local a, b = place.waveRank[j], place.waveRank[i]
	return a < b or (a == b and j < i)
end

function LaserChaseCommon.ringRank(place: SyncPlace, layout: Layout, list: { number }, i: number): (number, number)
	local rank, count = 0, 0
	for _, j in list do
		if layout.member[j] then
			count += 1
			if j ~= i and before(place, j, i) then
				rank += 1
			end
		end
	end
	return rank, count
end

function LaserChaseCommon.sideRank(
	place: SyncPlace,
	layout: Layout,
	list: { number },
	i: number,
	outward: boolean
): (number, number, number)
	local side = place.side[i]
	local rank, count, others = 0, 0, 0
	for _, j in list do
		if not layout.member[j] then
			continue
		end
		if place.side[j] ~= side then
			others += 1
			continue
		end
		count += 1
		-- left runs out by rising waveRank, right by falling (outward), or the reverse
		local rising = (side > 0) == outward
		if j ~= i and (if rising then before(place, j, i) else before(place, i, j)) then
			rank += 1
		end
	end
	return rank, count, others
end

function LaserChaseCommon.sideCount(place: SyncPlace, layout: Layout, list: { number }, side: number): number
	local count = 0
	for _, j in list do
		if layout.member[j] and place.side[j] == side then
			count += 1
		end
	end
	return count
end

function LaserChaseCommon.middle(layout: Layout, i: number): number
	local _, count = LaserField.fanBeams(layout, i)
	return (count + 1) // 2
end

function LaserChaseCommon.dark(layout: Layout, i: number)
	for _, b in layout.beams[i] do
		b.lit, b.hit, b.level = false, false, nil
	end
end

function LaserChaseCommon.light(layout: Layout, frame: Frame, i: number, c: number, pitch: number, level: number)
	local first, count = LaserField.fanBeams(layout, i)
	local k = first + c - 1
	local e = layout.emitters[i]
	local yaw, base, reach = LaserField.fanAim(layout, i, frame.meet)
	local u = LaserField.spread(LaserField.place(frame, c), count) * math.rad(layout.tuning.Fan.Spread) / 2
	local x, y, z = LaserField.along(e.position, yaw + u, base + math.rad(pitch), reach)
	for kk, b in layout.beams[i] do
		if kk ~= k then
			b.lit, b.hit, b.level = false, false, nil
		end
	end
	LaserField.put(layout, i, k, x, y, z, true, false, false)
	layout.beams[i][k].level = if level < 1 then level else nil
end

return table.freeze(LaserChaseCommon)
