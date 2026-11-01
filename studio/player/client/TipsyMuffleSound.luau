--!strict
-- Tipsy's muffle as the sound effects' settings (brief 37 answers 105 to 115): pure Luau, no Roblox API, every value
-- passed in. TipsyMuffleRules says how muffled the drinker hears (a low-pass cutoff in Hz and an echo's wet share,
-- 0 to 1); this turns those into what the effects take: an echo's wet level in dB, and for the legacy Sounds, which
-- have no low-pass, the three band gains of an EqualizerSoundEffect that follow the cutoff's slope. The applier is
-- ReplicatedStorage.DalbitPlayer.TipsyMuffle. Driven by the offline tests
-- (studio/player/tests/tipsy_muffle_sound.luau).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.TipsyMuffleSound. Mirror of studio/player/client/TipsyMuffleSound.luau
-- in the project folder.
--
-- API:
--   ENGINE.<e>                          Roblox's fixed limits for the effects (engine facts, not look values): MinDb,
--                                       the floor of every dB property the muffle writes (AudioEcho.WetLevel,
--                                       EchoSoundEffect.WetLevel, EqualizerSoundEffect's gains); LowTop and HighBottom,
--                                       the EqualizerSoundEffect's band edges in Hz (LowGain below LowTop, MidGain
--                                       between, HighGain above HighBottom)
--   slope(filterName) -> number?        a low-pass AudioFilterType's slope in dB per octave, read from its name
--                                       (Lowpass24dB is 24); nil for a name without one
--   wetDb(wet, minDb) -> number?        a wet share (0 to 1) as a level in dB; nil when it is silent (0, not a number,
--                                       or at or under minDb): the echo is then bypassed
--   bands(cutoffHz, clearHz, slopeDb, engine) -> (low, mid, high)
--                                       the equalizer's three gains in dB for a low-pass at cutoffHz: each band's
--                                       gain is the slope's fall at its frequency (the low band's top edge, the
--                                       others their edges' geometric middle, the high band's top being clearHz),
--                                       0 at or under the cutoff, never under engine.MinDb; all 0 when clear
--   nearClear(clearHz, cutoffHz, wet, eps) -> boolean
--                                       the muffle is within eps of none: the cutoff under eps octaves below clearHz
--                                       and the wet share under eps
local TipsyMuffleSound = {}

export type Engine = { MinDb: number, LowTop: number, HighBottom: number }

TipsyMuffleSound.ENGINE = table.freeze({
	MinDb = -80,
	LowTop = 400,
	HighBottom = 4000,
}) :: Engine

local SLOPE_PATTERN = "^Lowpass(%d+)dB$" -- an AudioFilterType's name: its slope in dB per octave
local DB_PER_DECADE = 20 -- an amplitude ratio in dB: 20 log10 (the definition of the decibel for amplitudes)

local function finite(x: number): boolean
	return x == x and math.abs(x) ~= math.huge
end

function TipsyMuffleSound.slope(filterName: string): number?
	local digits = string.match(filterName, SLOPE_PATTERN)
	if digits == nil then
		return nil
	end
	return tonumber(digits)
end

function TipsyMuffleSound.wetDb(wet: number, minDb: number): number?
	if not finite(wet) or wet <= 0 then
		return nil
	end
	local db = DB_PER_DECADE * math.log10(math.min(wet, 1))
	if db <= minDb then
		return nil
	end
	return db
end

-- the low-pass's fall in dB at frequency hz
local function fall(hz: number, cutoffHz: number, slopeDb: number, minDb: number): number
	if hz <= cutoffHz then
		return 0
	end
	return math.max(-slopeDb * math.log(hz / cutoffHz, 2), minDb)
end

function TipsyMuffleSound.bands(
	cutoffHz: number,
	clearHz: number,
	slopeDb: number,
	engine: Engine
): (number, number, number)
	if not finite(cutoffHz) or cutoffHz <= 0 or cutoffHz >= clearHz then
		return 0, 0, 0
	end
	local mid = math.sqrt(engine.LowTop * engine.HighBottom)
	local high = math.sqrt(engine.HighBottom * clearHz)
	return fall(engine.LowTop, cutoffHz, slopeDb, engine.MinDb),
		fall(mid, cutoffHz, slopeDb, engine.MinDb),
		fall(high, cutoffHz, slopeDb, engine.MinDb)
end

function TipsyMuffleSound.nearClear(clearHz: number, cutoffHz: number, wet: number, eps: number): boolean
	local octaves = if finite(cutoffHz) and cutoffHz > 0 then math.log(clearHz / cutoffHz, 2) else 0
	local share = if finite(wet) then wet else 0
	return octaves < eps and share < eps
end

return table.freeze(TipsyMuffleSound)
