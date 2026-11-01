--!strict
-- The misty dawn (brief 34; docs/detail-notes/b5-features-design.md item 10): after a night it rained in, the cloud
-- deck rises into fog round the tower through sunrise and clears by mid-morning. Pure Luau, no Roblox API: SkyCycle
-- passes the sky's place and the keys' starts, and the offline tests (studio/sky/tests/storm.luau) drive it.
--   DawnMist.marks(keyAt, morning, mist)  -- the fog's window, seconds into the cycle: rise (mist.riseFrom's start),
--                                         -- full (mist.fullAt's), hold and clear (mist.hold and mist.clearBy shares of
--                                         -- `morning`, the seconds of the segment from mist.fullAt); nil when a key
--                                         -- is missing
--   DawnMist.weight(at, marks)            -- the fog at `at` seconds into the cycle, 0..1: smoothly up from rise to
--                                         -- full, held to hold, smoothly down to 0 by clear; 0 elsewhere
--   DawnMist.armed(mistNight, nightCount) -- whether the dawn shown is misty: SkySync's MistNight is the night count
--                                         -- (both numbers)
-- ModuleScript at ReplicatedStorage.DalbitSky.DawnMist. Mirror of studio/sky/client/DawnMist.luau in the project
-- folder.
local DawnMist = {}

export type Marks = { rise: number, full: number, hold: number, clear: number }
export type MistCfg = { riseFrom: string, fullAt: string, hold: number, clearBy: number }

function DawnMist.marks(keyAt: { [string]: number }, morning: number, mist: MistCfg): Marks?
	local rise, full = keyAt[mist.riseFrom], keyAt[mist.fullAt]
	if rise == nil or full == nil then
		return nil
	end
	return { rise = rise, full = full, hold = full + morning * mist.hold, clear = full + morning * mist.clearBy }
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

function DawnMist.weight(at: number, marks: Marks): number
	if at < marks.rise or at >= marks.clear then
		return 0
	elseif at < marks.full then
		return smooth((at - marks.rise) / (marks.full - marks.rise))
	elseif at < marks.hold then
		return 1
	end
	return 1 - smooth((at - marks.hold) / (marks.clear - marks.hold))
end

function DawnMist.armed(mistNight: unknown, nightCount: unknown): boolean
	return type(mistNight) == "number" and type(nightCount) == "number" and mistNight == nightCount
end

return table.freeze(DawnMist)
