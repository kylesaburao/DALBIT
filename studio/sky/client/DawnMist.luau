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
--   DawnMist.toward(shown, target, dt, inS, outS)
--                                         -- the fog shown `dt` seconds on: from `shown` toward `target` at most
--                                         -- 1/inS a second up and 1/outS down (the rain's fades, Kit.Atmosphere.Rain),
--                                         -- so a staff cue that moves the sky into or out of the dawn fades the fog
--                                         -- in or out on the weather's timing; `target` itself with no `shown` (a
--                                         -- client's first look). The dawn's own rise and clear are slower than
--                                         -- these, so they pass unchanged
--   DawnMist.clearOf(fog, rain)           -- the fog with the rain's level `rain` (0..1) taken out, fog * (1 - rain): the
--                                         -- mist never adds to a shower still falling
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

function DawnMist.toward(shown: number?, target: number, dt: number, inS: number, outS: number): number
	if shown == nil then
		return target
	elseif target > shown then
		return math.min(target, shown + math.max(dt, 0) / inS)
	end
	return math.max(target, shown - math.max(dt, 0) / outS)
end

function DawnMist.clearOf(fog: number, rain: number): number
	return fog * (1 - math.clamp(rain, 0, 1))
end

return table.freeze(DawnMist)
