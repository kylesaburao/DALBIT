--!strict
-- The food on the tables (part of the food loop, Food.server): delivered trays laid as TableItems entries (data; each
-- client's TableDetail builds them) in Workspace.<folder>.Tables.<GrillKey>, at the spots Setting.spot gives for each
-- model's footprint (FoodModels.footprint), clear of the places; entries laid again on another table; the finished
-- dishes cleared.
--
--   FoodLay.new(m, world) -> Lay   m: { Kit, Tables, Setting, FoodRules, FoodModels, TableItems, LineRules, LineNames }; world: FoodWorld's
--   Lay.spotFor(key, kind, cutKind?, n?) -> x, y, z, yaw   the next spot on the table for a model of a kind
--   Lay.banchanOf(key)          the table's banchan dishes: the setting's (Settings/<key>) and any laid (Tables/<key>)
--   Lay.plan(tray) -> Plan      what a tray lays, decided once: FoodRules.layPieces' pieces (each with its Seed), whether
--                               the table's banchan dishes fill again, the gift (a payload with giftFrom) and the owner (a
--                               player's tray: the Player). For a tray with no string key, a plan with nothing in it
--   Lay.place(key, plan, indices?) -> { entry }   the plan's pieces (those indices, else all) laid at key's grill table
--                               at the setting's spots; the first place of a plan fills the banchan dishes again when it
--                               says so; a gift's entries carry GiftFrom and GiftName, and its card (a GiftCard entry) goes
--                               on the spot after the plan's first piece; a tray for a player whose payload names its
--                               cook or bartender (Kit.Food.Models.GiftCard.KitchenKey, TEAM) lays a KitchenCard entry
--                               there the same way, carrying GiftName only (it is no gift); a player's entries carry Owner
--                               (their UserId); a tray whose payload
--                               marks its dish Perfect (m.LineRules.payloadKey() = m.LineNames.Mark.Perfect) lays entries
--                               carrying the boolean m.LineNames.GlintAttr.
--                               Returns the entries it laid; lays nothing for a key with no grill (a tablet place's
--                               tray, which DalbitBars lays at the seat). A stew pot is laid with its Bowl spot
--                               (SettingSpots.bowl)
--   Lay.lay(tray) -> { entry }  a delivered tray at its grill table: place(tray.key, plan(tray)); nothing for a key with
--                               no grill
--   Lay.relayEntry(entry, toKey)   an entry laid again under toKey's Tables folder at the spot its footprint gets
--                               (FoodRules.footprintOf), its Pivot there; one with no footprint stays, with a warning.
--                               A stew pot's Bowl spot moves with it (SettingSpots.bowlMove)
--   Lay.clearFinished(key, surface?)      on one Open surface or the entire group, the finished dishes, glasses and plates on a table go (FoodRules.finished)
-- Values: Kit.Food.Table, Kit.Food.Detail.Attr, Kit.Food.Models.Levels.
local FoodNames = require("./FoodNames")
local SettingSpots = require("./SettingSpots")

local KIND, RECIPE = FoodNames.KIND, FoodNames.RECIPE

-- TableItems entries, typed as any so the offline luau-analyze, which has no Roblox type definitions, reports only
-- real problems
type Entry = any

-- one of FoodRules.layPieces' pieces, its attrs carrying the Seed it is laid and shown with
export type Planned = { recipe: string, kind: string, cutKind: string?, count: number?, attrs: { [string]: any } }
export type Plan = {
	pieces: { Planned },
	refill: boolean, -- the table's banchan dishes fill again
	refilled: boolean, -- a place of this plan has filled them
	gift: any?, -- the gift's payload ({ giftFrom, giftName }), else nil
	kitchen: string?, -- the display name of the player cook or bartender a tray for a player carries a card of, else nil
	owner: any?, -- the Player of a player's tray, else nil
	glint: boolean, -- the tray's payload marks its dish Perfect (THE LINE): its entries carry LineNames.GlintAttr
}

export type Lay = {
	spotFor: (key: string, kind: string, cutKind: string?, n: number?) -> (number, number, number, number),
	banchanOf: (key: string) -> { Entry },
	plan: (tray: any) -> Plan,
	place: (key: string, plan: Plan, indices: { number }?) -> { Entry },
	lay: (tray: any) -> { Entry },
	relayEntry: (entry: Entry, toKey: string) -> (),
	clearFinished: (key: string, surface: string?) -> (),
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

	-- lays one planned piece at the next spot for its footprint (FoodModels.footprint's kind, cutKind and count), with its
	-- attrs (its Seed among them)
	local function layEntry(key: string, piece: Planned): Entry
		local x, y, z, yaw = spotFor(key, piece.kind, piece.cutKind, piece.count)
		local entry = TableItems.add(
			world.tableFolder(key),
			piece.recipe,
			TableItems.pivot(x, y, z, yaw),
			table.clone(piece.attrs)
		)
		if piece.attrs[A.FoodKind] == KIND.Stew then
			SettingSpots.bowl(m, key, entry) -- the pot's Bowl spot, where it stands
		end
		return entry
	end

	-- a card on the spot after a tray's first item's: a gift's (from its sender), or the kitchen's (from its cook)
	local function layCard(key: string, recipe: string, attrs: { [string]: any })
		local x, y, z, yaw = spotFor(key, KIND.GiftCard)
		TableItems.add(world.tableFolder(key), recipe, TableItems.pivot(x, y, z, yaw), attrs)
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

	local function plan(tray: any): Plan
		local out: Plan =
			{ pieces = {}, refill = false, refilled = false, gift = nil, kitchen = nil, owner = nil, glint = false }
		local key = tray.key
		if type(key) ~= "string" then
			return out
		end
		local payload = tray.payload
		out.gift = if type(payload) == "table" and payload.giftFrom ~= nil then payload else nil
		local from = if type(payload) == "table" then payload[MODELS.GiftCard.KitchenKey] else nil
		out.kitchen = if type(from) == "string" and from ~= "" then from else nil
		out.glint = type(payload) == "table" and payload[m.LineRules.payloadKey()] == m.LineNames.Mark.Perfect
		local owner = tray.owner
		out.owner = if typeof(owner) == "Instance" and owner:IsA("Player") then owner else nil
		local pieces, refill, unknown = FoodRules.layPieces(tray, world.menuItems, Kit, #banchanOf(key) > 0, pick)
		if #unknown > 0 then
			warn("FoodLay: no laying rule for " .. table.concat(unknown, ", ") .. " at " .. key)
		end
		out.refill = refill
		for _, piece in pieces do
			local attrs = { [A.Seed] = rng:NextInteger(1, 1e6) }
			for k, v in piece.attrs do
				attrs[k] = v
			end
			table.insert(out.pieces, {
				recipe = piece.recipe,
				kind = piece.kind,
				cutKind = piece.cutKind,
				count = piece.count,
				attrs = attrs,
			})
		end
		return out
	end

	local function place(key: string, p: Plan, indices: { number }?): { Entry }
		local laid: { Entry } = {}
		if not Tables.grillOf(key) then
			return laid
		end
		if p.refill and not p.refilled then
			p.refilled = true
			for _, entry in banchanOf(key) do
				TableItems.set(entry, { [A.Level] = MODELS.Levels[1] })
			end
		end
		local gift = p.gift
		local marks: { [string]: any } = {}
		if gift ~= nil then
			marks[A.GiftFrom], marks[A.GiftName] = gift.giftFrom, gift.giftName
		end
		if p.glint then
			marks[m.LineNames.GlintAttr] = true
		end
		-- a player's tray: each entry carries its orderer's UserId (their own drinks follow them to another table)
		if p.owner ~= nil then
			marks[A.Owner] = p.owner.UserId
		end
		local function layOne(i: number)
			local entry = layEntry(key, p.pieces[i])
			if next(marks) ~= nil then
				TableItems.set(entry, marks)
			end
			table.insert(laid, entry)
			if gift ~= nil and i == 1 then
				layCard(key, RECIPE.GiftCard, { [A.GiftFrom] = gift.giftFrom, [A.GiftName] = gift.giftName })
			elseif p.kitchen ~= nil and i == 1 then
				layCard(key, RECIPE.KitchenCard, { [A.GiftName] = p.kitchen })
			end
		end
		if indices ~= nil then
			for _, i in indices do
				layOne(i)
			end
		else
			for i = 1, #p.pieces do
				layOne(i)
			end
		end
		return laid
	end

	local function lay(tray: any): { Entry }
		local key = tray.key
		if type(key) ~= "string" or not Tables.grillOf(key) then
			return {}
		end
		return place(key, plan(tray))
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
		local fromFolder = entry.Parent
		TableItems.set(entry, { [A.Pivot] = TableItems.pivot(x, y, z, yaw), [T.SurfaceAttribute] = TableItems.NONE })
		entry.Parent = world.tableFolder(toKey)
		if entry:GetAttribute(A.FoodKind) == KIND.Stew and fromFolder ~= nil then
			SettingSpots.bowlMove(m, fromFolder.Name, toKey, entry)
		end
	end

	local function clearFinished(key: string, surface: string?)
		for _, entry in TableItems.entries(tablesRoot:FindFirstChild(key)) do
			if
				(surface == nil or (Tables.entrySurface(key, entry) == surface and entry:GetAttribute(A.Held) ~= true))
				and FoodRules.finished(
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
		plan = plan,
		place = place,
		lay = lay,
		relayEntry = relayEntry,
		clearFinished = clearFinished,
	}
end

return table.freeze(FoodLay)
