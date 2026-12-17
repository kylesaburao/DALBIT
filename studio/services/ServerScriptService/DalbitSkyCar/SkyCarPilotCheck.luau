--!strict
-- The pilot remote's checks (brief 69; docs/ops/rules.md "Remotes trust nothing"): what a client sent, read into a
-- typed request or refused, and the server's own truth about a player car that the pilot's reports are checked
-- against. Pure Luau with no Roblox API: SkyCarPilotProbe measures the car and passes the numbers in; SkyCarPilotRemotes
-- reads the requests.
--   SkyCarPilotCheck.request(verb, arg) -> (Request?, string?)
--       verb a SkyCarPilotNames.Verb, else Refusal.Verb. SendAway's arg is nil (the sender's own car) or a car's
--       registry number (a whole number from 1: staff naming another player's car), else Refusal.Arg. Touchdown's arg is
--       a boolean (the pilot's client's roof), else Refusal.Arg. Every other verb takes no arg (anything else is
--       Refusal.Arg). The request never carries the client's string: verb is the names table's own value
--   SkyCarPilotCheck.low(height, flight) -> boolean     the surface below within flight.ExitDrop (item 18: step out)
--   SkyCarPilotCheck.stopped(speed, flight) -> boolean  slower than flight.StillSpeed (item 13: boarding)
--   SkyCarPilotCheck.roof(surfaceY, street, flight) -> boolean
--       the surface stands over the street's height by flight.RoofAbove (item 38's LAND ON A ROOFTOP); false with no
--       street published
--   SkyCarPilotCheck.observe(motion, moving, displaced, height, flight) returns start and landing edges
--       for one pilot tenure. Height is needed only while stopped after a confirmed start.
--   SkyCarPilotCheck.boardable checks identity and prompt availability again at seat commit
--   SkyCarPilotCheck.promptsOn(flying, leaving) -> boolean
--       a player car's FLY and RIDE prompts show exactly while it has no scripted flight under way and is not Leaving
--       (items 13, 31 and 59: after a sink or a drop-in rests it, or a pilot retakes it mid-sink, they are live again)
--   SkyCarPilotCheck.summon(mayFly, waitLeft, found) -> Reason?
--       a SUMMON's answer before it fires (items 26 and 69): NoAccess without VIP or staff, Cooldown while waitLeft is
--       above 0, NoSpot when no spot was found (none qualifies, no character, or the search threw); nil only when it
--       may fire, so every refused Summon is answered and starts no cooldown
--   SkyCarPilotCheck.reason(refusal) -> Reason
--       the Failed reply's reason (SkyCarPilotNames.Reason) for a SkyCarPilots or SkyCarPilotRules refusal: the
--       machine's sentence never reaches a client. A refusal with no reason of its own (no row in the car's state, no
--       running reserve) is NoCar
-- These are the same rules SkyCarFlight applies on the pilot's client, by the same Kit.SkyCar.Flight values, measured
-- again on the server so a client's word alone pays no goal and frees no seat.
-- Test: tests/skycar_pilot_glue.luau. ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarPilotCheck. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotCheck.luau.
local SkyCarPilotNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPilotNames")
local SkyCarPilotRules = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPilotRules")
local SkyCarPilots = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPilots")

type Verb = SkyCarPilotNames.Verb
type Reason = SkyCarPilotNames.Reason

export type Request = { verb: Verb, car: number?, roof: boolean? }
export type Motion = { moving: boolean, travelling: boolean }
export type Flight = { ExitDrop: number, StillSpeed: number, RoofAbove: number }

local VERB = SkyCarPilotNames.Verb
-- the verbs by their own name: the request carries the names table's value, never the client's string
local VERBS: { [string]: Verb } = {}
for _, v: Verb in
	{
		VERB.Summon,
		VERB.SendAway,
		VERB.Lock,
		VERB.Unlock,
		VERB.Exit,
		VERB.Flew,
		VERB.Touchdown,
		VERB.Section,
		VERB.Rows,
	}
do
	VERBS[v] = v
end
table.freeze(VERBS)

local Refusal = table.freeze({
	Verb = "no such verb",
	Arg = "the verb's argument is of the wrong type or out of range",
})

local R, PR, RR = SkyCarPilotNames.Reason, SkyCarPilots.Refusal, SkyCarPilotRules.Refusal
local REASONS: { [string]: Reason } = table.freeze({
	[PR.NoAccess] = R.NoAccess,
	[PR.Cooldown] = R.Cooldown,
	[PR.NotDocked] = R.Busy,
	[PR.Booked] = R.Busy,
	[PR.Occupied] = R.Busy,
	[PR.Traffic] = R.NotYours,
	[PR.NotYours] = R.NotYours,
	[RR.NotYours] = R.NotYours,
	[RR.Moving] = R.Moving,
	[RR.Full] = R.Full,
	[RR.Locked] = R.Locked,
	[RR.TooHigh] = R.TooHigh,
})

local SkyCarPilotCheck = {}
SkyCarPilotCheck.Refusal = Refusal

local function carId(arg: unknown): (boolean, number?)
	if arg == nil then
		return true, nil
	end
	if type(arg) ~= "number" or arg ~= arg or arg < 1 or arg ~= math.floor(arg) or arg == math.huge then
		return false, nil
	end
	return true, arg
end

function SkyCarPilotCheck.request(verb: unknown, arg: unknown): (Request?, string?)
	local known: Verb? = if type(verb) == "string" then VERBS[verb] else nil
	if known == nil then
		return nil, Refusal.Verb
	end
	if known == VERB.SendAway then
		local ok, car = carId(arg)
		return if ok then { verb = known, car = car } else nil, if ok then nil else Refusal.Arg
	elseif known == VERB.Touchdown then
		if type(arg) ~= "boolean" then
			return nil, Refusal.Arg
		end
		return { verb = known, roof = arg }, nil
	elseif arg ~= nil then
		return nil, Refusal.Arg
	end
	local request: Request = { verb = known }
	return request, nil
end

function SkyCarPilotCheck.low(height: number, flight: Flight): boolean
	return height <= flight.ExitDrop
end

function SkyCarPilotCheck.stopped(speed: number, flight: Flight): boolean
	return speed <= flight.StillSpeed
end

function SkyCarPilotCheck.roof(surfaceY: number, street: number?, flight: Flight): boolean
	return street ~= nil and surfaceY - street >= flight.RoofAbove
end

function SkyCarPilotCheck.observe(
	motion: Motion,
	moving: boolean,
	displaced: boolean,
	height: number,
	flight: { LandHeight: number }
): (boolean, boolean)
	local started = moving and not motion.moving and displaced
	if started then
		motion.travelling = true
	end
	motion.moving = moving and (motion.moving or displaced)
	local landed = motion.travelling and not moving and height <= flight.LandHeight
	if landed then
		motion.travelling = false
	end
	return started, landed
end

function SkyCarPilotCheck.promptsOn(flying: boolean, leaving: boolean): boolean
	return not flying and not leaving
end

function SkyCarPilotCheck.boardable(
	original: SkyCarPilots.Car,
	current: SkyCarPilots.Car?,
	flying: boolean,
	sameRider: boolean,
	near: boolean
): boolean
	return current == original
		and sameRider
		and near
		and SkyCarPilotCheck.promptsOn(flying, original.state == SkyCarPilots.State.Leaving)
end

function SkyCarPilotCheck.summon(mayFly: boolean, waitLeft: number, found: boolean): Reason?
	local reason: Reason? = nil
	if not mayFly then
		reason = R.NoAccess
	elseif waitLeft > 0 then
		reason = R.Cooldown
	elseif not found then
		reason = R.NoSpot
	end
	return reason
end

function SkyCarPilotCheck.reason(refusal: string): Reason
	local reason: Reason? = REASONS[refusal]
	if reason == nil then
		return R.NoCar
	end
	return reason
end

return table.freeze(SkyCarPilotCheck)
