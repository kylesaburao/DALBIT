--!strict
-- LaserSync: how one laser of a shape moves with the rest (brief 76 items 1, 14 and 20), by the shape's sync mode
-- (LaserNames.Sync), from each laser's place (layout.syncPlace, LaserFieldLayout's header). A laser's place in a mode is
-- its lag (beats it runs behind the move's own time) and its sign: 1, -1 where its move is the mirror image (the move's
-- turn about its aim taken the other way), or 0 where it stays dark.
--   together      every laser the same move at once: no lag, sign 1
--   mirrored      the left half the right half's mirror image about the venue's axis, left and right as seen from the
--                 stage's front (syncPlace.side): no lag, the side's sign
--   wave          the move rolling round the room: each laser WaveLagBeats behind the one before it in azimuth order
--                 from the axis (syncPlace.waveRank), sign 1
--   kaleidoscope  four mirrored quarters round the floor's centre (syncPlace.quarter): no lag, the quarter's sign, 0 for
--                 a laser with no counterpart in every other quarter, which stays dark
-- API:
--   LaserSync.offset(tuning, sync, layout, i) -> (lagBeats, sign)   emitter i's lag in beats and its sign under sync
--                                                                  (nil: together); sign 0: dark
-- Types: Tuning (Kit.LaserEngine.Shapes.Sync, a layout's tuning.Sync).
-- Pure: no Roblox API, no Kit, no random source. Allocation: none. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserSync. Mirror of studio/club/client/Show/Laser/LaserSync.luau. Test:
-- studio/club/tests/show/laser_sync.luau.
local LaserFieldTypes = require("./LaserFieldTypes")
local LaserNames = require("./LaserNames")

-- Kit.LaserEngine.Shapes.Sync
export type Tuning = { WaveLagBeats: number }

local SYNC = LaserNames.Sync

local LaserSync = {}

function LaserSync.offset(
	tuning: Tuning,
	sync: LaserNames.Sync?,
	layout: LaserFieldTypes.Layout,
	i: number
): (number, number)
	local place = layout.syncPlace
	if sync == SYNC.Mirrored then
		return 0, place.side[i]
	elseif sync == SYNC.Wave then
		return place.waveRank[i] * tuning.WaveLagBeats, 1
	elseif sync == SYNC.Kaleidoscope then
		return 0, place.quarter[i]
	end
	return 0, 1
end

return table.freeze(LaserSync)
