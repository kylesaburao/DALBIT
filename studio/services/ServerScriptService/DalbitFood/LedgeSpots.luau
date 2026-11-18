--!strict
-- The bare ledges' and rails' spots (phase 6b3, contract C1 and C8; brief 70 item 6): where a held glass, bottle, cup or
-- dish can be set down on a ledge with no seats and no device. Each set-down anchor Tables registers (Tables.setDownKeys:
-- an Attachment Kit.setDowns built on the ledge's top, tagged Kit.Food.Table.SetDownTag) is its own Open surface, its
-- key the anchor's: its Spots/<key> folder carries the extent (Pivot at the anchor, Y up, and Size, the area its
-- Attachment's Size attribute names) and Class Open, and one Ledge spot (Spots.KIND.Ledge, spot id the kind's name) with
-- that Pivot and Size and Kit.Food.Spot.Capacity's Ledge capacity. The hand's area spots (Spots.AREA) clamp a landing
-- into Size. A ledge shows only the hover glow the hand gives every spot; it draws nothing of its own.
-- FoodTablets calls sync every pass beside Tables.syncSetDowns and reset with a new Building; the state it keeps (the
-- keys written) is the caller's table.
--
--   LedgeSpots.sync(d, written)   writes the spots of every set-down Tables now holds that is new or moved, and drops
--                                 those of a key Tables no longer holds; d: { Tables, TableItems, Spots, Kit }; written:
--                                 the caller's { [key]: Ledge } record of what is written
--   LedgeSpots.reset(d, written)  every written key's spots go and the record is cleared
-- Pure (no Roblox API; the offline tests drive it):
--   LedgeSpots.diff(written, wanted) -> write, drop   the keys to write (new, or with another pivot or size) and the keys
--                                 to drop (written, no longer wanted), each sorted
-- Values: Kit.Food.Spot.Capacity.
-- ModuleScript at ServerScriptService.DalbitFood.LedgeSpots. Mirror of
-- studio/services/ServerScriptService/DalbitFood/LedgeSpots.luau.

-- Roblox values (a CFrame, a Vector3), typed as any so the offline luau-analyze, which has no Roblox type definitions,
-- reports only real problems
type Value = any

-- what is written for one set-down key
export type Ledge = { pivot: Value, size: Value }
export type Written = { [string]: Ledge }

-- the modules sync works through (ReplicatedStorage.DalbitFood's Spots and TableItems, this folder's Tables, Kit)
export type Deps = { Tables: any, TableItems: any, Spots: any, Kit: any }

local LedgeSpots = {}

local function sorted(keys: { string }): { string }
	table.sort(keys)
	return keys
end

function LedgeSpots.diff(written: Written, wanted: Written): ({ string }, { string })
	local write, drop = {}, {}
	for key, want in wanted do
		local had = written[key]
		if had == nil or had.pivot ~= want.pivot or had.size ~= want.size then
			table.insert(write, key)
		end
	end
	for key in written do
		if wanted[key] == nil then
			table.insert(drop, key)
		end
	end
	return sorted(write), sorted(drop)
end

local function wantedNow(d: Deps): Written
	local out: Written = {}
	for _, key in d.Tables.setDownKeys() do
		local setDown = d.Tables.setDownOf(key)
		if setDown ~= nil then
			out[key] = { pivot = setDown.pivot, size = setDown.size }
		end
	end
	return out
end

local function lay(d: Deps, key: string, ledge: Ledge)
	local SA, kind = d.Spots.ATTR, d.Spots.KIND.Ledge
	local class = d.Spots.CLASS.Open
	local capacity = d.Kit.Food.Spot.Capacity[kind]
	if capacity == nil then
		warn("LedgeSpots: Kit.Food.Spot.Capacity has no " .. kind .. "; the spot at " .. key .. " takes none")
	end
	d.TableItems.spotsExtent(key, ledge.pivot, ledge.size, class)
	d.TableItems.spot(key, kind, {
		[SA.Kind] = kind,
		[SA.Pivot] = ledge.pivot,
		[SA.Size] = ledge.size,
		[SA.Capacity] = capacity or 0,
		[SA.Class] = class,
	})
end

function LedgeSpots.sync(d: Deps, written: Written)
	local wanted = wantedNow(d)
	local write, drop = LedgeSpots.diff(written, wanted)
	for _, key in drop do
		d.TableItems.unspot(key, nil)
		written[key] = nil
	end
	for _, key in write do
		lay(d, key, wanted[key])
		written[key] = wanted[key]
	end
end

function LedgeSpots.reset(d: Deps, written: Written)
	for key in written do
		d.TableItems.unspot(key, nil)
	end
	table.clear(written)
end

return table.freeze(LedgeSpots)
