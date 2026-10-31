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
--   DisplayRules.featured(day, catalogue, count) -> { string }  the vitrine's items on that day, in its Index order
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
-- each slot's next item, until the count or the sold items run out.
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
	return out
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
