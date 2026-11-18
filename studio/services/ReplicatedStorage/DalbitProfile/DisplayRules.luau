-- The catalogue on show (phase 6c1; docs/detail-notes/6c-design.md decision 27; Kit.Profile.Display): which items the
-- boutique's anchors and the 151 lift hall's vitrine show. Pure Luau on plain values, no Roblox API; it requires
-- nothing and is passed the catalogue (ServerStorage.DalbitBuild.Catalogue). Used by the profile server's Displays and
-- driven by the offline tests (studio/services/ReplicatedStorage/DalbitProfile/tests/display.luau).
--
--   DisplayRules.slots(catalogue) -> { string }              the slots with parts (Catalogue.PartSlots: a wearable's
--                                                            `on`, table flair's `house`) in Catalogue.Slots' order
--   DisplayRules.slotItems(slot, catalogue) -> { string }    the slot's sold items (with a price) in the catalogue's
--                                                            order: the boutique's anchors of that slot take them in
--                                                            their Index order, one each
--   DisplayRules.boutiqueItems(slot, catalogue) -> { string }  slotItems less the items Catalogue.inBoutique leaves out,
--                                                            then the ownerOnly items whose `case` is that slot (on
--                                                            show, never for sale: brief 74 item 36): what the
--                                                            boutique's anchors of that slot take
--   DisplayRules.cases(catalogue) -> { string }              the cases of slots that have gone (the ownerOnly items'
--                                                            `case`s, in the catalogue's order), each still filled
--   DisplayRules.promptItem(slot, catalogue) -> string?      the item a boutique case's prompt opens SHOP at: its
--                                                            first sold item, nil for a case of display-only items
--   DisplayRules.featured(day, catalogue, count) -> { string }  the vitrine's items on that day, in its Index order
--   DisplayRules.monthKey(day) -> string                     the "YYYY-MM" month (UTC) of a UTC day number, the key
--                                                            Catalogue.isNew compares an item's `new` with
--   DisplayRules.fit(lo, hi, room, most) -> number           the scale that fills an anchor's room with an item, up
--                                                            to most: lo and hi its lowest and highest points in the
--                                                            anchor's frame, room the room it may fill ({ X, Y, Z }
--                                                            each); a small item scales up (to most), a large one down;
--                                                            the item scaled about the anchor keeps its base on it
--
-- The featured items. The day is the UTC day number, ProfileRules.day(now, R) (DAILY's day, turning at 00:00 UTC), so
-- every server shows the same items on the same night: SkySync's NightCount counts nights since each server started,
-- so it can't. From the day a fixed generator (Park-Miller's, exact in a double) shuffles the wearable slots and the
-- flair slots apart; the vitrine takes them alternately, a seeded kind first, so six of ten slots are three wearables
-- and three flair, never two from one slot while slots remain. Each slot's item steps through its sold items one a
-- day from the slot's own start (its name's hash), so a slot shown on two days running shows two items, and as every
-- slot but one has two or more, the night after shows a different six. Past one item per slot (a count over the slots) the next round takes
-- each slot's next item, until the count or the sold items run out. The items new in the day's month (Catalogue.isNew,
-- sold, one a slot) come first, in the slots' order, in place of their slots' picks, so the vitrine leads with the
-- month's new items and still shows one item a slot.
-- ModuleScript at ReplicatedStorage.DalbitProfile.DisplayRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/DisplayRules.luau in the project folder.
local DisplayRules = {}

-- Park-Miller's minimal standard generator: x' = A x mod M. A x stays under 2^53, so it is exact in a double; its
-- state is never 0 (a start at 0 would stay there), so a seed maps into 1 .. M - 1
local M, A = 2147483647, 16807

local function generator(seed: number): () -> number
	local x = seed % (M - 1) + 1
	return function()
		x = A * x % M
		return x
	end
end

-- a string's number under the same modulus: each byte folded in by A, so a slot's start is its own
local function hash(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * A + string.byte(s, i)) % M
	end
	return h
end

-- the list shuffled in place (Fisher-Yates) by the generator's draws
local function shuffle(list, draw)
	for i = #list, 2, -1 do
		local j = draw() % i + 1
		list[i], list[j] = list[j], list[i]
	end
	return list
end

function DisplayRules.slots(catalogue): { string }
	local out = {}
	for _, slot in catalogue.Slots do
		local d = catalogue.PartSlots[slot]
		if d and (d.on or d.house) then
			table.insert(out, slot)
		end
	end
	return out
end

function DisplayRules.slotItems(slot: string, catalogue): { string }
	local out = {}
	for _, item in catalogue.List do
		if item.slot == slot and item.price ~= nil then
			table.insert(out, item.id)
		end
	end
	return out
end

function DisplayRules.boutiqueItems(slot: string, catalogue): { string }
	local out = {}
	for _, id in DisplayRules.slotItems(slot, catalogue) do
		if catalogue.inBoutique(catalogue.Items[id]) then
			table.insert(out, id)
		end
	end
	for _, item in catalogue.List do
		if item.ownerOnly == true and item.case == slot then
			table.insert(out, item.id)
		end
	end
	return out
end

function DisplayRules.cases(catalogue): { string }
	local out = {}
	for _, item in catalogue.List do
		if item.ownerOnly == true and item.case ~= nil and table.find(out, item.case) == nil then
			table.insert(out, item.case)
		end
	end
	return out
end

function DisplayRules.promptItem(slot: string, catalogue): string?
	for _, id in DisplayRules.boutiqueItems(slot, catalogue) do
		if catalogue.Items[id].ownerOnly ~= true then
			return id
		end
	end
	return nil
end

-- the "YYYY-MM" month of a day number counted from 1970-01-01 (the proleptic Gregorian calendar, Hinnant's civil
-- from days: years of 400 years' 146097 days, the year starting in March)
function DisplayRules.monthKey(day: number): string
	local z = day + 719468
	local era = math.floor(z / 146097)
	local doe = z - era * 146097
	local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
	local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
	local mp = math.floor((5 * doy + 2) / 153)
	local month = if mp < 10 then mp + 3 else mp - 9
	local year = yoe + era * 400 + (if month <= 2 then 1 else 0)
	return string.format("%04d-%02d", year, month)
end

-- the day's picks with the month's new items first (one a slot), then the picks of the slots without a new item, then
-- the picks of the slots that have one (only past one item a slot), each pick once
local function newFirst(picks: { string }, day: number, catalogue, count: number): { string }
	local month = DisplayRules.monthKey(day)
	local out, shown, covered, later = {}, {}, {}, {}
	for _, slot in DisplayRules.slots(catalogue) do
		for _, id in DisplayRules.slotItems(slot, catalogue) do
			if catalogue.isNew(catalogue.Items[id], month) and covered[slot] == nil then
				covered[slot] = true
				shown[id] = true
				table.insert(out, id)
			end
		end
	end
	for _, id in picks do
		if shown[id] == nil then
			table.insert(if covered[catalogue.Items[id].slot] == nil then out else later, id)
		end
	end
	for _, id in later do
		table.insert(out, id)
	end
	while #out > count do
		table.remove(out)
	end
	return out
end

function DisplayRules.featured(day: number, catalogue, count: number): { string }
	local draw = generator(day)
	-- each kind's slots with a sold item, shuffled
	local wear, flair = {}, {}
	for _, slot in DisplayRules.slots(catalogue) do
		if #DisplayRules.slotItems(slot, catalogue) > 0 then
			table.insert(if catalogue.PartSlots[slot].on then wear else flair, slot)
		end
	end
	shuffle(wear, draw)
	shuffle(flair, draw)
	-- the kinds alternately, the seeded one first; the other's rest once one runs out
	local kinds = if draw() % 2 == 0 then { wear, flair } else { flair, wear }
	local order = {}
	for i = 1, math.max(#wear, #flair) do
		for _, kind in kinds do
			if kind[i] then
				table.insert(order, kind[i])
			end
		end
	end
	-- each slot's item: its sold items stepped one a day from the slot's own start, a round's further items next
	local out = {}
	local round = 0
	while #out < count do
		local added = false
		for _, slot in order do
			local items = DisplayRules.slotItems(slot, catalogue)
			if round < #items then
				local start = (hash(slot) + day) % #items
				table.insert(out, items[(start + round) % #items + 1])
				added = true
				if #out == count then
					break
				end
			end
		end
		if not added then
			break
		end
		round += 1
	end
	return newFirst(out, day, catalogue, count)
end

-- the room's share of what the item needs along one axis, or none when it needs nothing there
local function share(room: number, need: number): number
	return if need > 0 then room / need else math.huge
end

function DisplayRules.fit(lo, hi, room, most: number): number
	-- the room is centred on the anchor across (X) and in depth (Z), so the item needs twice its reach from it each
	-- way; it rises from the anchor (Y), so it needs its top's height
	local across = 2 * math.max(math.abs(lo.X), math.abs(hi.X))
	local deep = 2 * math.max(math.abs(lo.Z), math.abs(hi.Z))
	return math.min(most, share(room.X, across), share(room.Y, hi.Y), share(room.Z, deep))
end

return DisplayRules
