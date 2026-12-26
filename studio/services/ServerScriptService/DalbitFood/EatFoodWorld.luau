--!strict
-- The game's world for the hand's food acts (part of Eat; phase 6b3-B3, brief 31; docs/detail-notes/6b/interfaces.md
-- "6b3" C1, C2, C3 and C8): the Roblox side of EatFood.FoodWorld beyond EatWorld's and EatHeldModel's. Spots are the
-- Configurations under Workspace.<Eat.WorkspaceFolder>/<Hand.SpotsFolder>/<key>/<spotId> (Spots.ATTR); what lies on a
-- table is TableItems entries under its Tables and Settings folders; the held state's attributes are Hand.ATTR's.
--
--   EatFoodWorld.install(world, m, deps)   adds to EatWorld's world: apart(a, b) (studs between two diners' roots),
--       atTable(char, key) (Tables.inReach, C8; seated at that table where Tables has none), spot(key, spotId) ->
--       EatFood.Spot?, spotOf(entry), entriesOf(key), idOf(entry), hide(entry, hidden) (the entry's Held: the clients
--       hide it), hidden(entry), attrs(entry), setAttrs(entry, attrs), setDipped(char, dipped), setWrap(char, wrap?) and
--       pause(char, untilAt) (Hand.ATTR.HandPause: the toast's raise pauses the IK hand, C2); m is EatWorld.new's,
--       deps EatFood.deps'
-- Values: Kit.Food.Eat (WorkspaceFolder, TablesFolder), Kit.Food.Table.SettingsFolder, Kit.Food.Hand (SpotsFolder, Root),
-- Kit.Food.Detail.Attr (Held).
-- typeof's names for a spot's Pivot and Size
local TYPE = table.freeze({ CFrame = "CFrame", Vector3 = "Vector3" })

type Diner = any -- a character Model
type Entry = any -- a TableItems entry
type Inst = any -- any other Instance

local EatFoodWorld = {}

function EatFoodWorld.install(world: any, m: any, deps: any)
	local V, A, Kit, Tables, TableItems = m.V, m.A, m.Kit, m.Tables, m.TableItems
	local Hand, Spots, say = deps.Hand, deps.Spots, deps.warn
	local SA, ROOT = Spots.ATTR, Kit.Food.Hand.Root

	local function root(char: Diner?): Inst?
		if char == nil then
			return nil
		end
		return char.PrimaryPart or char:FindFirstChild(ROOT)
	end
	local function foodFolder(name: string): Inst?
		local f = workspace:FindFirstChild(V.WorkspaceFolder)
		return if f ~= nil then f:FindFirstChild(name) else nil
	end

	function world.apart(a: Diner, b: Diner): number?
		local ra, rb = root(a), root(b)
		return if ra ~= nil and rb ~= nil then (ra.Position - rb.Position).Magnitude else nil
	end
	function world.atTable(char: Diner, key: string): boolean
		local inReach: any = Tables.inReach
		if inReach ~= nil then
			return inReach(char, key) == true
		end
		-- Tables without C8's inReach: a seat at that table is the access
		return world.seatKey(char) == key
	end
	function world.spot(key: string, spotId: string): any?
		local spots = foodFolder(Kit.Food.Hand.SpotsFolder)
		local folder = if spots ~= nil then spots:FindFirstChild(key) else nil
		local c = if folder ~= nil then folder:FindFirstChild(spotId) else nil
		if c == nil then
			return nil
		end
		local pivot, size = c:GetAttribute(SA.Pivot), c:GetAttribute(SA.Size)
		local kind, capacity = c:GetAttribute(SA.Kind), c:GetAttribute(SA.Capacity)
		if typeof(pivot) ~= TYPE.CFrame or typeof(size) ~= TYPE.Vector3 or type(kind) ~= "string" then
			say("EatFoodWorld: spot " .. key .. Hand.SEP .. spotId .. " has no SpotKind, Pivot or Size")
			return nil
		end
		return {
			id = spotId,
			kind = kind,
			centre = { x = pivot.Position.X, z = pivot.Position.Z },
			size = { x = size.X, z = size.Z },
			capacity = if type(capacity) == "number" then capacity else 0,
		}
	end
	function world.spotOf(entry: Entry): string?
		local s = entry:GetAttribute(SA.Spot)
		return if type(s) == "string" then s else nil
	end
	function world.entriesOf(key: string): { Entry }
		local out = {}
		local surface = Tables.surface(key)
		for _, name in { V.TablesFolder, Kit.Food.Table.SettingsFolder } do
			local rootFolder = foodFolder(name)
			local group = if name == V.TablesFolder and surface ~= nil then surface.key else key
			for _, e in TableItems.entries(if rootFolder ~= nil then rootFolder:FindFirstChild(group) else nil) do
				if Tables.entrySurface(group, e) == key then
					table.insert(out, e)
				end
			end
		end
		return out
	end
	function world.idOf(entry: Entry): string
		return entry.Name
	end
	function world.hide(entry: Entry, hidden: boolean)
		if entry.Parent ~= nil then
			TableItems.set(entry, { [A.Held] = if hidden then true else TableItems.NONE })
		end
	end
	function world.hidden(entry: Entry): boolean
		return entry:GetAttribute(A.Held) == true
	end
	function world.attrs(entry: Entry): { [string]: any }
		return TableItems.read(entry)
	end
	function world.setAttrs(entry: Entry, attrs: { [string]: any })
		TableItems.set(entry, attrs)
	end
	function world.setDipped(char: Diner, dipped: boolean)
		char:SetAttribute(Hand.ATTR.Dipped, if dipped then true else nil)
	end
	function world.setWrap(char: Diner, wrap: string?)
		char:SetAttribute(Hand.ATTR.Wrap, wrap)
	end
	function world.pause(char: Diner, untilAt: number)
		char:SetAttribute(Hand.ATTR.HandPause, untilAt)
	end
end

return EatFoodWorld
