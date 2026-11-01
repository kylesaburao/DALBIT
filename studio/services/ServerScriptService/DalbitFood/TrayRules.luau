--!strict
-- The visible tray's pure rules (brief 22 item 42; docs/detail-notes/6b/interfaces.md "6b3" C6 "The visible tray"):
-- how a ticket's pieces share one or two hand-held boards, which C1 spot kind each piece lands on, what a set-down
-- does at the ticket's table, and what a table job's tray carries (SwapGrate, ReplaceWater). No Roblox API and no
-- requires: the runtime (FoodTray) passes every size and name in, so the offline test (tests/tray.luau) drives it.
--
--   TrayRules.TARGET                 what a set-down does: Lay (a grill table: the pieces become its TableItems
--                                    entries), Seat (a tablet place: the tray is emptied and DalbitBars lays the order at
--                                    the seat on Delivered), Table (an NPC party's table with no grill and no tablet
--                                    place, a seat group: the tray is emptied, as the food side lays nothing there),
--                                    Gone (no such table: the tray stays with its carrier)
--   TrayRules.FOOD_KIND              the FoodKind values (Kit.Food.Detail.Attr.FoodKind, FoodRules.layPieces') that land
--                                    on a C1 spot of their own
--   TrayRules.split(radii, board, gap, maxTrays) -> Split
--                                    radii: each piece's footprint radius (FoodModels.footprint), by the piece's index;
--                                    board: the board's usable top { l, w } (inside its border); gap: between pieces and
--                                    rows. Shelf packing, largest first (ties by index), each piece on the first tray
--                                    with room, at most maxTrays trays and always at least one. A piece is a square of
--                                    side 2 * radius; its slot's x (along l) and y (along w) are its centre from the
--                                    board's centre. Split.trays[i] lists the slots by index; Split.overflow the indices
--                                    no tray held (the caller lays them with the last tray and warns)
--   TrayRules.spotKind(foodKind, kinds) -> string?   the C1 spot kind a piece of that FoodKind goes to (kinds: Spots.KIND):
--                                    a glass to Drink, a bottle to Bottle, a stew to Bowl; nil for the dishes that take
--                                    a free spot on the top (Setting.spot)
--   TrayRules.target(isGrill, isPlace, isTable?) -> Target   a set-down's TARGET at a key with a grill, a tablet
--                                    place or a seat group (in that order)
--   TrayRules.holderPath(key) -> { string }   a seat group's key as the full-name path of the instance holding its
--                                    seats: the key less a trailing "#<digits>" (the chunk of a holder split into
--                                    several tables), split at "." (a name holding "." reads as two); {} for an empty key
--   TrayRules.LOAD                   what a table job's tray carries (FoodBus.trayForJob): Grate (the clean grate,
--                                    built as Kit.Npc.JobProps' fresh grate) or WaterBottle (the full steel bottle, its
--                                    recipe's full)
--   TrayRules.jobLoad(kind, jobs, spots) -> JobLoad?   a table job's load and the C1 spot kind it lands on (jobs: the
--                                    NPC runtime's Service.KIND; spots: Spots.KIND): SwapGrate the Grate to Grill,
--                                    ReplaceWater the WaterBottle to Bottle; nil for a kind that carries nothing
--   TrayRules.jobMatches(job, kind, key) -> boolean   whether a set-down's job record is the job a tray was filled for:
--                                    a table whose kind and key, where it carries them as strings, are kind and key (a
--                                    JobDone record carries both; Service's job record its kind only)
local TrayRules = {}

export type Target = "Lay" | "Seat" | "Table" | "Gone"
export type Board = { l: number, w: number }
export type Slot = { index: number, x: number, y: number }
export type Split = { trays: { { Slot } }, overflow: { number } }
export type SpotKinds = { Drink: string, Bottle: string, Bowl: string }
export type Load = "Grate" | "WaterBottle"
export type JobKinds = { SwapGrate: string, ReplaceWater: string }
export type JobSpots = { Grill: string, Bottle: string }
export type JobLoad = { load: Load, spotKind: string }

TrayRules.TARGET = table.freeze({
	Lay = "Lay" :: Target,
	Seat = "Seat" :: Target,
	Table = "Table" :: Target,
	Gone = "Gone" :: Target,
})

TrayRules.FOOD_KIND = table.freeze({
	Glass = "Glass",
	Bottle = "Bottle",
	Stew = "Stew",
})

-- a size compared with the board's: rounding never turns away a piece that fits exactly
local FIT_EPSILON = 1e-6

type Row = { y0: number, h: number, used: number }
type Tray = { rows: { Row }, used: number, slots: { Slot } }

-- puts a piece of side d on the tray (first row with room, else a new row); its slot, or nil when it has no room
local function place(tray: Tray, index: number, d: number, board: Board, gap: number): Slot?
	if d > board.l + FIT_EPSILON or d > board.w + FIT_EPSILON then
		return nil
	end
	local row: Row? = nil
	for _, r in tray.rows do
		if d <= r.h + FIT_EPSILON and r.used + d <= board.l + FIT_EPSILON then
			row = r
			break
		end
	end
	if row == nil then
		if tray.used + d > board.w + FIT_EPSILON then
			return nil
		end
		local new: Row = { y0 = tray.used, h = d, used = 0 }
		tray.used += d + gap
		table.insert(tray.rows, new)
		row = new
	end
	local r = row :: Row
	local slot = { index = index, x = -board.l / 2 + r.used + d / 2, y = -board.w / 2 + r.y0 + d / 2 }
	r.used += d + gap
	table.insert(tray.slots, slot)
	return slot
end

function TrayRules.split(radii: { number }, board: Board, gap: number, maxTrays: number): Split
	local order: { number } = {}
	for i = 1, #radii do
		table.insert(order, i)
	end
	table.sort(order, function(a: number, b: number): boolean
		if radii[a] ~= radii[b] then
			return radii[a] > radii[b]
		end
		return a < b
	end)
	local trays: { Tray } = { { rows = {}, used = 0, slots = {} } }
	local overflow = {}
	for _, i in order do
		local d = 2 * radii[i]
		local placed = false
		for _, tray in trays do
			if place(tray, i, d, board, gap) ~= nil then
				placed = true
				break
			end
		end
		if not placed and #trays < maxTrays then
			local tray: Tray = { rows = {}, used = 0, slots = {} }
			if place(tray, i, d, board, gap) ~= nil then
				table.insert(trays, tray)
				placed = true
			end
		end
		if not placed then
			table.insert(overflow, i)
		end
	end
	local out: { { Slot } } = {}
	for _, tray in trays do
		table.sort(tray.slots, function(a: Slot, b: Slot): boolean
			return a.index < b.index
		end)
		table.insert(out, tray.slots)
	end
	table.sort(overflow)
	return { trays = out, overflow = overflow }
end

function TrayRules.spotKind(foodKind: string?, kinds: SpotKinds): string?
	local F = TrayRules.FOOD_KIND
	if foodKind == F.Glass then
		return kinds.Drink
	elseif foodKind == F.Bottle then
		return kinds.Bottle
	elseif foodKind == F.Stew then
		return kinds.Bowl
	end
	return nil
end

function TrayRules.target(isGrill: boolean, isPlace: boolean, isTable: boolean?): Target
	if isGrill then
		return TrayRules.TARGET.Lay
	elseif isPlace then
		return TrayRules.TARGET.Seat
	elseif isTable == true then
		return TrayRules.TARGET.Table
	end
	return TrayRules.TARGET.Gone
end

-- a seat group's key: its holder's full name, then "#" and the chunk's number when the holder makes several tables
local CHUNK_SUFFIX = "^(.-)#%d+$"
local PATH_SEP = "."

function TrayRules.holderPath(key: string): { string }
	local path = string.match(key, CHUNK_SUFFIX)
	local full = if path ~= nil then path else key
	if full == "" then
		return {}
	end
	return string.split(full, PATH_SEP)
end

TrayRules.LOAD = table.freeze({
	Grate = "Grate" :: Load,
	WaterBottle = "WaterBottle" :: Load,
})

function TrayRules.jobLoad(kind: string?, jobs: JobKinds, spots: JobSpots): JobLoad?
	if kind == nil then
		return nil
	elseif kind == jobs.SwapGrate then
		return { load = TrayRules.LOAD.Grate, spotKind = spots.Grill }
	elseif kind == jobs.ReplaceWater then
		return { load = TrayRules.LOAD.WaterBottle, spotKind = spots.Bottle }
	end
	return nil
end

function TrayRules.jobMatches(job: any, kind: string, key: string): boolean
	if type(job) ~= "table" then
		return false
	end
	if type(job.kind) == "string" and job.kind ~= kind then
		return false
	end
	if type(job.key) == "string" and job.key ~= key then
		return false
	end
	return true
end

return table.freeze(TrayRules)
