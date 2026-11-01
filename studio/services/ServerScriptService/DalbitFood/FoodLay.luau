--!strict
-- The food on the tables (part of the food loop, Food.server): delivered trays laid as TableItems entries (data; each
-- client's TableDetail builds them) in Workspace.<folder>.Tables.<GrillKey>, at the spots Setting.spot gives for each
-- model's footprint (FoodModels.footprint), clear of the places; entries laid again on another table; the finished
-- dishes cleared.
--
--   FoodLay.new(m, world) -> Lay   m: { Kit, Tables, Setting, FoodRules, FoodModels, TableItems }; world: FoodWorld's
--   Lay.spotFor(key, kind, cutKind?, n?) -> x, y, z, yaw   the next spot on the table for a model of a kind
--   Lay.banchanOf(key)          the table's banchan dishes: the setting's (Settings/<key>) and any laid (Tables/<key>)
--   Lay.lay(tray) -> { entry }  a delivered tray at its grill table: FoodRules.layPieces' pieces (each with a Seed) at the
--                               setting's spots, and the table's banchan dishes full again when it says so; a gift's card
--                               (a GiftCard entry with GiftFrom and GiftName) on the spot after its first item's; a
--                               player's tray's entries carry Owner (their UserId). Returns the entries it laid; lays
--                               nothing for a key with no grill (a tablet place's tray, which 6b2 lays at the seat)
--   Lay.relayEntry(entry, toKey)   an entry laid again under toKey's Tables folder at the spot its footprint gets
--                               (FoodRules.footprintOf), its Pivot there; one with no footprint stays, with a warning
--   Lay.clearFinished(key)      the finished dishes, glasses and plates on a table go (FoodRules.finished)
-- Values: Kit.Food.Table, Kit.Food.Detail.Attr, Kit.Food.Models.Levels.
local FoodNames = (require(if script then script.Parent.FoodNames else "./FoodNames") :: any) :: typeof(require(
	"./FoodNames"
))

local KIND, RECIPE = FoodNames.KIND, FoodNames.RECIPE

-- TableItems entries, typed as any so the offline luau-analyze, which has no Roblox type definitions, reports only
-- real problems
type Entry = any

export type Lay = {
	spotFor: (key: string, kind: string, cutKind: string?, n: number?) -> (number, number, number, number),
	banchanOf: (key: string) -> { Entry },
	lay: (tray: any) -> { Entry },
	relayEntry: (entry: Entry, toKey: string) -> (),
	clearFinished: (key: string) -> (),
}

local FoodLay = {}

function FoodLay.new(m: any, world: any): Lay
	local Kit, Tables, Setting, FoodRules, FoodModels, TableItems =
		m.Kit, m.Tables, m.Setting, m.FoodRules, m.FoodModels, m.TableItems
	local T, A, MODELS = Kit.Food.Table, Kit.Food.Detail.Attr, Kit.Food.Models
	local rng, tablesRoot, settingsRoot = world.rng, world.tablesRoot, world.settingsRoot

	local function spotFor(key: string, kind: string, cutKind: string?, n: number?): (number, number, number, number)
		return Setting.spot(key, FoodModels.footprint(kind, cutKind, n))
	end

	-- lays one of FoodRules.layPieces' pieces at the next spot for its footprint (FoodModels.footprint's kind, cutKind
	-- and count), with its attrs and a seed, into `laid`; a gift's card stands on the spot after its first item's
	local function layEntry(key: string, piece: any, laid: { Entry }, gift: any?): Entry
		local x, y, z, yaw = spotFor(key, piece.kind, piece.cutKind, piece.count)
		local all = { [A.Seed] = rng:NextInteger(1, 1e6) }
		for k, v in piece.attrs do
			all[k] = v
		end
		local entry = TableItems.add(world.tableFolder(key), piece.recipe, TableItems.pivot(x, y, z, yaw), all)
		table.insert(laid, entry)
		if gift ~= nil and #laid == 1 then
			local cx, cy, cz, cyaw = spotFor(key, KIND.GiftCard)
			TableItems.add(
				world.tableFolder(key),
				RECIPE.GiftCard,
				TableItems.pivot(cx, cy, cz, cyaw),
				{ [A.GiftFrom] = gift.giftFrom, [A.GiftName] = gift.giftName }
			)
		end
		return entry
	end

	-- weighted key of { [key] = weight } (FoodRules.layPieces' pick)
	local function pick(weights: { [string]: number }): string
		local total, names = 0, {}
		for k, w in weights do
			total += w
			table.insert(names, k)
		end
		table.sort(names)
		local r = rng:NextNumber() * total
		for _, k in names do
			r -= weights[k]
			if r <= 0 then
				return k
			end
		end
		return names[#names]
	end

	local function banchanOf(key: string): { Entry }
		local out = {}
		for _, root in { tablesRoot, settingsRoot } do
			for _, entry in TableItems.entries(root:FindFirstChild(key)) do
				if entry:GetAttribute(A.FoodKind) == KIND.Banchan then
					table.insert(out, entry)
				end
			end
		end
		return out
	end

	local function lay(tray: any): { Entry }
		local laid: { Entry } = {}
		local key = tray.key
		if type(key) ~= "string" or not Tables.grillOf(key) then
			return laid
		end
		local payload = tray.payload
		local gift = if type(payload) == "table" and payload.giftFrom ~= nil then payload else nil
		local dishes = banchanOf(key)
		local pieces, refill, unknown = FoodRules.layPieces(tray, world.menuItems, Kit, #dishes > 0, pick)
		if #unknown > 0 then
			warn("FoodLay: no laying rule for " .. table.concat(unknown, ", ") .. " at " .. key)
		end
		if refill then
			for _, entry in dishes do
				TableItems.set(entry, { [A.Level] = MODELS.Levels[1] })
			end
		end
		for _, piece in pieces do
			layEntry(key, piece, laid, gift)
		end
		-- a player's tray: each entry carries its orderer's UserId (their own drinks follow them to another table)
		local owner = tray.owner
		if typeof(owner) == "Instance" and owner:IsA("Player") then
			for _, entry in laid do
				TableItems.set(entry, { [A.Owner] = owner.UserId })
			end
		end
		return laid
	end

	local function relayEntry(entry: Entry, toKey: string)
		local kind, cutKind, n = FoodRules.footprintOf(entry:GetAttributes(), T, A)
		local ok, x, y, z, yaw = pcall(spotFor, toKey, kind, cutKind, n)
		if not ok then
			warn(
				"FoodLay: " .. tostring(kind) .. " " .. entry.Name .. " has no spot at " .. toKey .. ": " .. tostring(x)
			)
			return
		end
		TableItems.set(entry, { [A.Pivot] = TableItems.pivot(x, y, z, yaw) })
		entry.Parent = world.tableFolder(toKey)
	end

	local function clearFinished(key: string)
		for _, entry in TableItems.entries(tablesRoot:FindFirstChild(key)) do
			if
				FoodRules.finished(
					entry:GetAttribute(A.Level),
					entry:GetAttribute(A.Fill),
					entry:GetAttribute(A.Pieces),
					MODELS.Levels
				)
			then
				TableItems.remove(entry)
			end
		end
	end

	return {
		spotFor = spotFor,
		banchanOf = banchanOf,
		lay = lay,
		relayEntry = relayEntry,
		clearFinished = clearFinished,
	}
end

return table.freeze(FoodLay)
