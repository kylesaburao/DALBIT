--!strict
-- DjGear's values as a venue's Configuration publishes them (Kit.ClubLife.Client, the Gear* ones from Kit.ClubLife.Gear;
-- brief 46 item 53): the attributes' names and DjPlan's cfg read from them. Pure (no Roblox API, the reader passed in), so
-- the offline test (studio/club/tests/venueconfig.luau) reads the real stadium's published values.
--   DjGearConfig.Life                 -- the attributes DjGear reads (those other club files use too are ClubNames')
--   DjGearConfig.read(a) -> DjPlan.Cfg
--       -- DjPlan's cfg from the Gear* attributes, a reading one by name. An idle entry whose Anim_<name> id is 0 or missing
--       -- is left out (not uploaded yet), so the draw is over the rest; the free deck's prep has no id of its own (its
--       -- steps' variants do)
--   DjGearConfig.players(a) -> { string } -- the two players by DjOnAir's names (DjPlayers)
-- State: none.
-- ModuleScript at ReplicatedStorage.DalbitClub.DjGearConfig. Mirror of studio/club/client/DjGearConfig.luau in the project
-- folder.
local ClubNames = require("./ClubNames")
local ClientNames = require("./ClubClientNames")
local DjPlan = require("./DjPlan")

local Config = ClubNames.Config

-- a reader of a Configuration's attribute: any, as each holds its own kind (a number, a string or a list joined in one)
export type Read = (name: string) -> any

local LIFE = table.freeze({
	Players = "DjPlayers",
	DropWeights = "GearDropWeights",
	Idle = "GearIdle",
	StepGap = "GearStepGap",
	PhonesHold = "GearPhonesHold",
	MixPhrases = "GearMixPhrases",
	PeakDrop = "GearPeakDrop",
	DropClear = "GearDropClear",
	PhraseBeats = Config.PhraseBeats,
	BarBeats = Config.BarBeats,
	PrepYield = "GearPrepYield",
	HypeBeats = "GearHypeBeats",
	LateShare = "GearLateShare",
	Fade = "GearFade",
	IdleRest = "GearIdleRest",
	OnAir = "DjOnAir",
	SeekJump = Config.SeekJump,
	MixEnd = "DjMixEnd",
	GearUntil = Config.DjGearUntil,
	CrowdFolder = Config.CrowdFolder,
	Slot = "DjSlot",
	Role = Config.DjRole,
	Primary = Config.DjPrimary,
	Deck = "DjDeck",
	Next = "DjNext",
	Scan = "GearScan",
	LockTick = Config.LockTick,
	ShowBeat = ClientNames.Config.ShowBeatDjs,
})
-- how the Configuration joins its lists: entries, a name from its value, an idle entry's values (club/hyped/low/high)
local SEP = table.freeze({ List = ClubNames.ListSep, Pair = ClubNames.PairSep, Values = "/" })

local DjGearConfig = {}

DjGearConfig.Life = LIFE

-- DjPlan's idle entries (name=club/hyped/low/high)
local function readIdle(a: Read): { [string]: DjPlan.IdleEntry }
	local idle = {}
	for _, pair in string.split(a(LIFE.Idle), SEP.List) do
		local parts = string.split(pair, SEP.Pair)
		local v = string.split(parts[2], SEP.Values)
		local id = a(ClubNames.AnimPrefix .. parts[1])
		if parts[1] == DjPlan.FREE_DECK or (type(id) == "number" and id ~= 0) then
			idle[parts[1]] = {
				club = tonumber(v[1]) :: number,
				hyped = tonumber(v[2]) :: number,
				beats = { tonumber(v[3]) :: number, tonumber(v[4]) :: number },
			}
		end
	end
	return idle
end

function DjGearConfig.read(a: Read): DjPlan.Cfg
	local weights = {}
	for _, pair in string.split(a(LIFE.DropWeights), SEP.List) do
		local parts = string.split(pair, SEP.Pair)
		weights[parts[1]] = tonumber(parts[2]) :: number
	end
	return {
		stepGap = a(LIFE.StepGap),
		phonesHold = a(LIFE.PhonesHold),
		mixPhrases = a(LIFE.MixPhrases),
		peakDrop = a(LIFE.PeakDrop),
		dropWeights = weights,
		idle = readIdle(a),
		dropClear = a(LIFE.DropClear),
		phraseBeats = a(LIFE.PhraseBeats),
		barBeats = a(LIFE.BarBeats),
		prepYield = a(LIFE.PrepYield),
		hypeBeats = a(LIFE.HypeBeats),
		lateShare = a(LIFE.LateShare),
	}
end

function DjGearConfig.players(a: Read): { string }
	return string.split(a(LIFE.Players), SEP.List)
end

return table.freeze(DjGearConfig)
