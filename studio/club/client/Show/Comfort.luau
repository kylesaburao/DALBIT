--!strict
-- The show core's comfort filter (brief 41 item 6): it applies the player's ComfortPolicy to the show, and may only
-- lower intensities, rates and speeds, never raise them or lift either cap. The policy holds the flash cap
-- (flashMaxRate, flashes a second) and reduced motion; the adapter fills both from its own settings and passes in its
-- venue's calm motion share. It counts timing only: it is not a screen-space flash evaluator and makes no
-- accessibility-compliance claim (archive docs/16-accessibility-and-player-comfort.md).
--
-- API:
--   subdivision(beatSeconds: number, every: number, flashMaxRate: number) -> number: the effect subdivision, in
--     beats, to use for a pulse asked for every `every` beats at `beatSeconds` a beat: the smallest every * 2^k
--     (k >= 0) whose rate 1 / (every * 2^k * beatSeconds) is at most flashMaxRate. It returns `every` unchanged when
--     that is already within the cap, and never a value below `every`. It changes the effect's subdivision only,
--     never the BPM or the downbeat numbering (I04, A10): the caller keeps its beat map and passes the result as the
--     envelope's `every`;
--   motionScale(policy: ComfortPolicy, calmShare: number) -> number: the factor on motion speeds and extents: 1
--     normally, calmShare (in (0, 1]) under reduced motion;
--   allowsPulse(policy: ComfortPolicy) -> boolean: false under reduced motion, where pulses hold at their floor and
--     nothing flashes.
-- Invalid input (a non-positive or non-finite beatSeconds, every or flashMaxRate; a calmShare outside (0, 1], which
-- would hold or raise speed) raises an error naming the function: these are configuration errors the adapter checks
-- when it reads its settings.
-- Pure: no Roblox API, no Kit, no state. ModuleScript at ReplicatedStorage.DalbitClub.Show.Comfort. Mirror of
-- studio/club/client/Show/Comfort.luau.
local ShowTypes = require("./ShowTypes")

type ComfortPolicy = ShowTypes.ComfortPolicy

-- a venue's Show.Flash, the two rates flashRate chooses between
export type FlashRates = { MaxRate: number, CalmRate: number }

local Comfort = {}

-- the subdivision steps by musical doubling (a beat, two beats, a bar of four), so a slowed pulse stays on the grid
local SUBDIVISION_STEP = 2
-- full motion: the factor without reduced motion, and the largest a calm share may be (comfort never speeds up)
local FULL_MOTION = 1

local function fail(name: string, what: string): never
	error("Comfort." .. name .. ": " .. what, 3)
end

local function finitePositive(x: number): boolean
	return x > 0 and x < math.huge -- false for NaN
end

function Comfort.subdivision(beatSeconds: number, every: number, flashMaxRate: number): number
	if not (finitePositive(beatSeconds) and finitePositive(every) and finitePositive(flashMaxRate)) then
		fail("subdivision", "beatSeconds, every and flashMaxRate must be finite and positive")
	end
	-- finite positive inputs bound the loop: each pass doubles the period until its rate is under the cap
	local slowed = every
	while 1 / (slowed * beatSeconds) > flashMaxRate do
		slowed *= SUBDIVISION_STEP
	end
	return slowed
end

function Comfort.flashRate(flash: FlashRates, reduceMotion: boolean): number
	return if reduceMotion then flash.CalmRate else flash.MaxRate
end

function Comfort.motionScale(policy: ComfortPolicy, calmShare: number): number
	if not (calmShare > 0 and calmShare <= FULL_MOTION) then
		fail("motionScale", "calmShare must be in (0, 1]")
	end
	if policy.reduceMotion then
		return calmShare
	end
	return FULL_MOTION
end

function Comfort.allowsPulse(policy: ComfortPolicy): boolean
	return not policy.reduceMotion
end

return table.freeze(Comfort)
