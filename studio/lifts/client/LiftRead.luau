--!strict
-- The lift client's reckoning on plain values (LiftClient's parts read the server's attributes and pass them here):
-- how far a car's doors are open, the floor number a ride's counter shows, list attributes and the held strips' pulse.
-- Pure Luau, no Roblox API, so the offline tests (studio/lifts/tests/liftread.luau) drive it.
--
--   LiftRead.doorFrac(state, from, t0, duration, t, door) -> number   the fraction a car's doors are open at time t:
--       1 Open; Opening from `from` (the fraction open at t0) to 1, Closing from `from` to 0, linear over duration (at
--       once with none); 0 otherwise. door: the door state names (LiftNames.Door's)
--   LiftRead.rideNumber(na, nb, t0, duration, t) -> number   the floor number a ride from floor number na to nb shows
--       at time t: rounded, running linearly over duration; never -0
--   LiftRead.listed(list, key, sep) -> boolean   whether key is one of list's keys (joined by sep); false for no key
--   LiftRead.set(list, sep) -> { [string]: boolean }   list's keys (joined by sep) as a set
--   LiftRead.pulse(t, period) -> number   0 to 1 and back every period seconds (a cosine, 0 at t = 0)
--   LiftRead.floorTables(cfg, names) -> FloorTables   the floors' tables from Config's attributes (cfg: one by name;
--       names: those it reads, LiftNames'): every live key (Moonlight's Floors, lowest first, then each tower bank's
--       Tower_<bank>, the banks Towers lists), key -> counter number (N_<key>), the keys of each group (Moonlight's,
--       then each tower bank's), key -> its group's number -> key map and the street's counter number (GroundN; nil
--       when Config has none)
--   LiftRead.counter(tables, from, to, t0, duration, t) -> (number?, string?)   a ride's counter at time t from floor
--       from to floor to (keys): the number it passes (rideNumber) and the key of the floor whose figure it shows:
--       the floor of to's group with that number; where none has it and the number is at or below the street's, the
--       ride's own stop nearer the counter's unrounded position (from or to, a tie to), so a below-street ride shows
--       only its stops' figures; else nil and the bare number shows (an above-street run). Both nil when either floor
--       is unknown or there is no duration. Numbers map within to's group only, so another bank's floor never stands in
--       for one
-- Types: Doors (the door state names it compares), FloorNames, FloorTables.
-- ModuleScript at ReplicatedStorage.DalbitLifts.LiftRead. Mirror of studio/lifts/client/LiftRead.luau in the project
-- folder.
local LiftRead = {}

export type Doors = { Open: string, Opening: string, Closing: string }
-- the Config attributes and prefixes floorTables reads (LiftNames': Config.Floors, Config.Towers, Config.GroundN,
-- Prefix.Number, Prefix.Tower) and the list separator
export type FloorNames = {
	Floors: string,
	Towers: string,
	Ground: string,
	Number: string,
	Tower: string,
	Separator: string,
}
export type FloorTables = {
	floors: { string },
	number: { [string]: number },
	groups: { { string } },
	labelIn: { [string]: { [number]: string } },
	street: number?,
}

local NO_TEXT = ""

function LiftRead.doorFrac(
	state: string?,
	from: number?,
	t0: number?,
	duration: number?,
	t: number,
	door: Doors
): number
	if state == door.Open then
		return 1
	elseif state == door.Opening or state == door.Closing then
		local f = if from ~= nil then from else 0
		local start = if t0 ~= nil then t0 else t
		local d = if duration ~= nil then duration else 0
		local k = if d > 0 then math.clamp((t - start) / d, 0, 1) else 1
		return if state == door.Opening then f + (1 - f) * k else f * (1 - k)
	end
	return 0
end

-- the unrounded counter position of a ride from floor number na to nb at time t, linear over duration
local function position(na: number, nb: number, t0: number, duration: number, t: number): number
	return na + (nb - na) * math.clamp((t - t0) / duration, 0, 1)
end

function LiftRead.rideNumber(na: number, nb: number, t0: number, duration: number, t: number): number
	-- math.round of a position just below 0 gives -0, which tostring writes "-0"; adding 0 makes it +0
	return math.round(position(na, nb, t0, duration, t)) + 0
end

function LiftRead.listed(list: string, key: string?, sep: string): boolean
	return key ~= nil and string.find(sep .. list .. sep, sep .. key .. sep, 1, true) ~= nil
end

function LiftRead.set(list: string, sep: string): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, key in string.split(list, sep) do
		out[key] = true
	end
	return out
end

function LiftRead.pulse(t: number, period: number): number
	return (1 - math.cos(2 * math.pi * t / period)) / 2
end

-- a list attribute's keys (joined by sep), none for an empty or missing one
local function keysOf(list: string?, sep: string): { string }
	if list == nil or list == NO_TEXT then
		return {}
	end
	return string.split(list, sep)
end

function LiftRead.floorTables(cfg: (string) -> any, names: FloorNames): FloorTables
	local sep = names.Separator
	local groups: { { string } } = { keysOf(cfg(names.Floors), sep) }
	for _, id in keysOf(cfg(names.Towers), sep) do
		table.insert(groups, keysOf(cfg(names.Tower .. id), sep))
	end
	local out: FloorTables = { floors = {}, number = {}, groups = groups, labelIn = {}, street = cfg(names.Ground) }
	for _, keys in groups do
		local label: { [number]: string } = {}
		for _, key in keys do
			table.insert(out.floors, key)
			local n = cfg(names.Number .. key)
			out.number[key] = n
			label[n] = key
			out.labelIn[key] = label
		end
	end
	return out
end

function LiftRead.counter(
	tables: FloorTables,
	from: string?,
	to: string?,
	t0: number?,
	duration: number?,
	t: number
): (number?, string?)
	if from == nil or to == nil or t0 == nil or duration == nil or duration <= 0 then
		return nil, nil
	end
	local na, nb, label = tables.number[from], tables.number[to], tables.labelIn[to]
	if na == nil or nb == nil or label == nil then
		return nil, nil
	end
	local n = LiftRead.rideNumber(na, nb, t0, duration, t)
	local key = label[n]
	local street = tables.street
	if key == nil and street ~= nil and n <= street then
		local at = position(na, nb, t0, duration, t)
		key = if math.abs(at - na) < math.abs(at - nb) then from else to
	end
	return n, key
end

return table.freeze(LiftRead)
