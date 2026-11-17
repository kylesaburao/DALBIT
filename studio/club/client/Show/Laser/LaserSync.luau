--!strict
-- LaserSync: how one laser of a shape moves with the rest (brief 76 items 1, 14 and 20), by the shape's sync mode
-- (LaserNames.Sync): together, every laser the same move at once; mirrored, the left half the right half's mirror
-- image about the venue's axis (left and right as seen from the stage's front); wave, the move rolling round the room,
-- each laser WaveLagBeats behind the one before it in azimuth order; kaleidoscope, four mirrored quarters round the
-- floor's centre. A laser's place in a mode is its lag (beats it runs behind the move's own time) and its sign (1, or
-- -1 where its move is the mirror image).
--
-- offset returns together's identity (no lag, sign 1) for every mode for now. The sync package fills in the modes; the
-- shape modules read only offset.
--
-- API:
--   LaserSync.offset(tuning, sync, layout, i) -> (lagBeats, sign)   emitter i's lag in beats and its sign under sync
--                                                                  (nil: together)
-- Types: Tuning (Kit.LaserEngine.Sync).
-- Pure: no Roblox API, no Kit, no random source. Allocation: none. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserSync. Mirror of studio/club/client/Show/Laser/LaserSync.luau. Test:
-- studio/club/tests/show/laser_shape_wiring.luau.
local LaserFieldTypes = require("./LaserFieldTypes")
local LaserNames = require("./LaserNames")

-- Kit.LaserEngine.Sync
export type Tuning = { WaveLagBeats: number }

local LaserSync = {}

function LaserSync.offset(
	_tuning: Tuning,
	_sync: LaserNames.Sync?,
	_layout: LaserFieldTypes.Layout,
	_i: number
): (number, number)
	return 0, 1
end

return table.freeze(LaserSync)
