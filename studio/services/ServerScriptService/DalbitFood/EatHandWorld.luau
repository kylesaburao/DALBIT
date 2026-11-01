--!strict
-- The game's side of the hand's acts (part of Eat; phase 6b3-B2): EatHand's world functions on Instances, added to
-- EatWorld's world (with EatHeldModel's held model). Entries are TableItems'; spots are TableItems.spotsOf's (C1); a
-- grill piece lifted into a hand becomes a frozen Piece entry in the table's Tables/<key> folder, held.
--
--   EatHandWorld.install(world, m)   adds actor, entryOf, liftFacts, nearestFree, spotInfo, standing, landing, holdTool,
--       holdCarried (an entry carried whole on the utensil: Held, its holder EatHeldModel's, the morsel on the pair),
--       mintPiece, pieceOf, isHeld, moveEntry, layEntry, setHand, positionOf and distanceTo (EatHand.HandWorld); m: { V (Kit.Food.Eat),
--       A (Kit.Food.Detail.Attr), Kit, Tables, Grill, TableItems, Hand, Spots }
-- An entry laid from a dish (a morsel, a side or a leaf on a plate) carries its Hand.ITEM kind as Hand.ENTRY.Item and
-- as its FoodKind, its dish's FoodItem and Food, and the spot it stands on; its recipe is EatNames.RECIPE's for its kind.
-- Values: Kit.Food.Eat (WorkspaceFolder, TablesFolder, Piece), Kit.Food.Table.SettingsFolder, Kit.Food.Hand (Tools,
-- KimchiBanchan), Kit.Food.Detail.Attr.
-- ModuleScript at ServerScriptService.DalbitFood.EatHandWorld. Mirror of
-- studio/services/ServerScriptService/DalbitFood/EatHandWorld.luau.
local EatNames = require("./EatNames")

local RECIPE = EatNames.RECIPE

-- Instances and Roblox values, typed as any so the offline luau-analyze, which has no Roblox type definitions, reports
-- only real problems
type Inst = any

local EatHandWorld = {}

function EatHandWorld.install(world: any, m: any)
	local V, A, Kit, Tables, Grill, TableItems, Hand, Spots =
		m.V, m.A, m.Kit, m.Tables, m.Grill, m.TableItems, m.Hand, m.Spots
	local H, SA = Kit.Food.Hand, Spots.ATTR
	local Players = game:GetService("Players")

	local function foodFolder(name: string, key: string): Inst?
		local root = workspace:FindFirstChild(V.WorkspaceFolder)
		local f = if root ~= nil then root:FindFirstChild(name) else nil
		return if f ~= nil then f:FindFirstChild(key) else nil
	end
	local function tableFolders(key: string): { Inst }
		local out = {}
		for _, name in { V.TablesFolder, Kit.Food.Table.SettingsFolder } do
			local f = foodFolder(name, key)
			if f ~= nil then
				table.insert(out, f)
			end
		end
		return out
	end
	local function isType(v: any, name: string): boolean
		return typeof(v) == name
	end

	function world.actor(char: Inst): any
		local player = Players:GetPlayerFromCharacter(char)
		return if player ~= nil then player.UserId else char.Name
	end

	function world.isHeld(entry: Inst): boolean
		return entry:GetAttribute(A.Held) == true
	end

	function world.entryOf(key: string, id: string): Inst?
		return TableItems.find(key, id)
	end

	function world.liftFacts(entry: Inst): any
		local kind = entry:GetAttribute(A.FoodKind)
		return {
			foodKind = kind,
			recipe = entry:GetAttribute(A.Recipe),
			item = world.item(entry),
			frozenPiece = entry:GetAttribute(Grill.ATTR.Id) ~= nil and entry:GetAttribute(Grill.ATTR.Frozen) == true,
			kimchi = kind == EatNames.KIND.Banchan and entry:GetAttribute(A.Food) == H.KimchiBanchan,
		}
	end

	-- a free entry like this one (its recipe and kind) at its table, nearest it within radius
	function world.nearestFree(entry: Inst, radius: number): Inst?
		local at = entry:GetAttribute(A.Pivot)
		local folder = entry.Parent
		if not isType(at, "CFrame") or folder == nil then
			return nil
		end
		local recipe, kind = entry:GetAttribute(A.Recipe), entry:GetAttribute(A.FoodKind)
		local best, bestD = nil, radius
		for _, other in TableItems.entries(folder) do
			local p = other:GetAttribute(A.Pivot)
			if
				other ~= entry
				and other:GetAttribute(A.Held) ~= true
				and other:GetAttribute(A.Recipe) == recipe
				and other:GetAttribute(A.FoodKind) == kind
				and isType(p, "CFrame")
			then
				local d = (p.Position - at.Position).Magnitude
				if d <= bestD then
					best, bestD = other, d
				end
			end
		end
		return best
	end

	function world.spotInfo(key: string, spotId: string): any
		return TableItems.spotsOf(key)[spotId]
	end

	function world.standing(key: string, spotId: string): number
		local n = 0
		for _, f in tableFolders(key) do
			for _, e in TableItems.entries(f) do
				if e:GetAttribute(SA.Spot) == spotId and e:GetAttribute(A.Held) ~= true then
					n += 1
				end
			end
		end
		return n
	end

	-- a point spot lands at its Pivot; an area spot (Spots.AREA) at the hand's point clamped into its Size
	function world.landing(spot: any, at: any): any
		local pivot = spot.pivot
		if not isType(at, "Vector3") or Spots.AREA[spot.kind] ~= true then
			return pivot
		end
		local rel = pivot:PointToObjectSpace(at)
		local hx, hz = spot.size3.X / 2, spot.size3.Z / 2
		return pivot * CFrame.new(math.clamp(rel.X, -hx, hx), 0, math.clamp(rel.Z, -hz, hz))
	end

	function world.holdTool(char: Inst, source: Inst, utensil: string): Inst?
		return world.holdFood(char, source, H.Tools[utensil])
	end

	function world.holdCarried(char: Inst, entry: Inst, utensil: string): Inst?
		local model = world.holdFood(char, entry, H.Tools[utensil])
		if model == nil then
			return nil
		end
		world.holders[entry] = char
		TableItems.set(entry, { [A.Held] = true })
		return model
	end

	function world.mintPiece(char: Inst, key: string, piece: any): Inst?
		local root = workspace:FindFirstChild(V.WorkspaceFolder)
		local tables = if root ~= nil then root:FindFirstChild(V.TablesFolder) else nil
		local plane = Tables.plane(key)
		if tables == nil or plane == nil then
			warn("EatHandWorld: no table folder or grill plane at " .. key .. "; the lifted piece is lost")
			return nil
		end
		local attrs = Grill.encode(piece)
		attrs[A.FoodKind], attrs[A.FoodItem], attrs[A.Seed] = V.Piece, piece.cut, piece.id
		local entry = TableItems.add(TableItems.table(tables, key), RECIPE.Piece, plane, attrs)
		return world.hold(char, entry)
	end

	function world.pieceOf(entry: Inst): any
		return Grill.decode(entry:GetAttributes())
	end

	function world.moveEntry(entry: Inst, at: any, spotId: string)
		TableItems.set(entry, { [A.Pivot] = at, [SA.Spot] = spotId })
	end

	function world.layEntry(key: string, kind: string, source: Inst, at: any, spotId: string): Inst?
		local recipe = RECIPE[kind]
		local f = source.Parent
		if recipe == nil or f == nil or f.Name ~= key then
			warn("EatHandWorld: nothing to lay a " .. kind .. " as at " .. key)
			return nil
		end
		return TableItems.add(f, recipe, at, {
			[A.FoodKind] = kind,
			[A.FoodItem] = world.item(source),
			[A.Food] = source:GetAttribute(A.Food),
			[SA.Spot] = spotId,
			[Hand.ENTRY.Item] = kind,
		})
	end

	function world.setHand(char: Inst, utensil: string?, from: string?)
		char:SetAttribute(Hand.ATTR.Utensil, if utensil ~= nil then utensil else Hand.UTENSIL.Chopsticks)
		char:SetAttribute(Hand.ATTR.HeldFrom, from)
	end

	function world.positionOf(at: any): any
		return if isType(at, "CFrame") then at.Position else at
	end

	function world.distanceTo(char: Inst, at: any): number?
		local root = if char ~= nil then char.PrimaryPart or char:FindFirstChild(EatNames.RIG.Root) else nil
		local p = if at ~= nil then world.positionOf(at) else nil
		return if root ~= nil and p ~= nil then (root.Position - p).Magnitude else nil
	end
end

return table.freeze(EatHandWorld)
