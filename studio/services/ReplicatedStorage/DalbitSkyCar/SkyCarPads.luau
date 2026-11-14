--!strict
-- The sky car's bays (brief 68 items 45 and 46; docs/detail-notes/68/runtime.md "Pads"): the bays built from pad records,
-- each car's destinations, the Arrival pads' reservations and the deck spots a rider is set out on. Pure Luau with no
-- Roblox API: the glue (SkyCarWorld) pulls each pad's attributes into a Record and owns the reservations table.
--   SkyCarPads.read(records, cfg) -> (Bays, { Problem })
--                         the bays by key; a pad's climb is its own or cfg.Climb (Kit.SkyCar.Climb), its out direction
--                         the record's made flat and unit. A malformed bay is left out, with one Problem per reason
--                         (SkyCarPads.Reason), sorted by bay key then reason
--   SkyCarPads.homes(bays) -> { Pad }   every Home pad, one car each, by bay key then pad id
--   SkyCarPads.destinations(bays, carBay, homeBay, atArrival) -> { string }
--                         the bay keys a car can ride to: from its home every other bay, by key; from an Arrival pad only
--                         its home bay
--   SkyCarPads.arrival(bays, bayKey) -> Pad?   the bay's Arrival pad; nil for a bay that is not in bays
--   SkyCarPads.reserve(res, bayKey, carId) -> boolean   takes the bay's Arrival pad for the car; false when another car
--                                                       holds it
--   SkyCarPads.free(res, bayKey, carId)                 gives it back, only from its holder
--   SkyCarPads.holder(res, bayKey) -> string?           the car holding it
--   SkyCarPads.exitPoints(pad, n, cfg) -> { Pose }
--                         n deck spots in a row on the pad's lobby side: cfg.ExitBack (Kit.SkyCar) behind its centre
--                         against out, cfg.ExitGap apart along the row, centred, each facing the lobby (-out) with pos on
--                         the deck
-- Types: Record, Bay, Bays, Problem, Reservations (a bay key's holding car id; the glue's own table).
-- Test: tests/skycar_pads.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarPads. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPads.luau.
local SkyCarNames = require("./SkyCarNames")
local SkyCarTypes = require("./SkyCarTypes")
local SkyCarVec = require("./SkyCarVec")

type Vec = SkyCarTypes.Vec
type Pose = SkyCarTypes.Pose
type Pad = SkyCarTypes.Pad
type Config = SkyCarTypes.Config

local Role = SkyCarNames.Role

export type Record = {
	id: string,
	bay: string,
	bayName: string,
	role: string,
	pos: Vec,
	out: Vec,
	climb: number?,
}
export type Bay = { key: string, name: string, homes: { Pad }, arrival: Pad }
export type Bays = { [string]: Bay }
export type Problem = { bay: string, reason: string }
export type Reservations = { [string]: string }

-- why a bay was left out, in the order a bay's Problems list them
local Reason = table.freeze({
	Role = "a pad's Role is neither Home nor Arrival",
	Out = "a pad's out direction has no horizontal part",
	Names = "its pads' BayNames disagree",
	NoHome = "it has no Home pad",
	NoArrival = "it has no Arrival pad",
	Arrivals = "it has more than one Arrival pad",
})
local REASON_ORDER = table.freeze({
	Reason.Role,
	Reason.Out,
	Reason.Names,
	Reason.NoHome,
	Reason.NoArrival,
	Reason.Arrivals,
})

-- world up: the exit row runs square to it and to the pad's out direction
local UP = SkyCarVec.UP

local SkyCarPads = {}
SkyCarPads.Reason = Reason

local function sortedKeys(t: { [string]: any }): { string }
	local keys: { string } = {}
	for key in t do
		table.insert(keys, key)
	end
	table.sort(keys)
	return keys
end

local function byId(a: Pad, b: Pad): boolean
	return a.id < b.id
end

-- one bay's pads as Pads, with the reasons it is malformed (in REASON_ORDER, each once)
local function bayFrom(key: string, records: { Record }, climb: number): (Bay?, { string })
	local found: { [string]: boolean } = {}
	local homes, arrivals = {} :: { Pad }, {} :: { Pad }
	for _, r in records do
		local out = SkyCarVec.unit(SkyCarVec.flat(r.out))
		if out == nil then
			found[Reason.Out] = true
		end
		if r.bayName ~= records[1].bayName then
			found[Reason.Names] = true
		end
		local pad: Pad = {
			id = r.id,
			bay = r.bay,
			bayName = r.bayName,
			role = r.role,
			pos = r.pos,
			out = if out ~= nil then out else r.out,
			climb = if r.climb ~= nil then r.climb else climb,
		}
		if r.role == Role.Home then
			table.insert(homes, pad)
		elseif r.role == Role.Arrival then
			table.insert(arrivals, pad)
		else
			found[Reason.Role] = true
		end
	end
	if #homes == 0 then
		found[Reason.NoHome] = true
	end
	if #arrivals == 0 then
		found[Reason.NoArrival] = true
	elseif #arrivals > 1 then
		found[Reason.Arrivals] = true
	end
	local reasons: { string } = {}
	for _, reason in REASON_ORDER do
		if found[reason] == true then
			table.insert(reasons, reason)
		end
	end
	if #reasons > 0 then
		return nil, reasons
	end
	table.sort(homes, byId)
	return { key = key, name = records[1].bayName, homes = homes, arrival = arrivals[1] }, reasons
end

function SkyCarPads.read(records: { Record }, cfg: { Climb: number }): (Bays, { Problem })
	local byBay: { [string]: { Record } } = {}
	for _, r in records do
		local list = byBay[r.bay]
		if list == nil then
			list = {}
			byBay[r.bay] = list
		end
		table.insert(list, r)
	end
	local bays: Bays, problems: { Problem } = {}, {}
	for _, key in sortedKeys(byBay) do
		local bay, reasons = bayFrom(key, byBay[key], cfg.Climb)
		if bay ~= nil then
			bays[key] = bay
		end
		for _, reason in reasons do
			table.insert(problems, { bay = key, reason = reason })
		end
	end
	return bays, problems
end

function SkyCarPads.homes(bays: Bays): { Pad }
	local pads: { Pad } = {}
	for _, key in sortedKeys(bays) do
		table.move(bays[key].homes, 1, #bays[key].homes, #pads + 1, pads)
	end
	return pads
end

function SkyCarPads.destinations(bays: Bays, carBay: string, homeBay: string, atArrival: boolean): { string }
	if atArrival then
		return if bays[homeBay] ~= nil then { homeBay } else {}
	end
	local keys: { string } = {}
	for _, key in sortedKeys(bays) do
		if key ~= carBay then
			table.insert(keys, key)
		end
	end
	return keys
end

function SkyCarPads.arrival(bays: Bays, bayKey: string): Pad?
	local bay = bays[bayKey]
	return if bay ~= nil then bay.arrival else nil
end

function SkyCarPads.reserve(res: Reservations, bayKey: string, carId: string): boolean
	local holder = res[bayKey]
	if holder ~= nil and holder ~= carId then
		return false
	end
	res[bayKey] = carId
	return true
end

function SkyCarPads.free(res: Reservations, bayKey: string, carId: string)
	if res[bayKey] == carId then
		res[bayKey] = nil
	end
end

function SkyCarPads.holder(res: Reservations, bayKey: string): string?
	return res[bayKey]
end

function SkyCarPads.exitPoints(pad: Pad, n: number, cfg: Config): { Pose }
	local centre = SkyCarVec.sub(pad.pos, SkyCarVec.scale(pad.out, cfg.ExitBack))
	local side = SkyCarVec.cross(pad.out, UP)
	local lobby = SkyCarVec.scale(pad.out, -1)
	local poses: { Pose } = {}
	for i = 1, n do
		local along = (i - (n + 1) / 2) * cfg.ExitGap
		table.insert(poses, { pos = SkyCarVec.add(centre, SkyCarVec.scale(side, along)), look = lobby, up = UP })
	end
	return poses
end

return table.freeze(SkyCarPads)
