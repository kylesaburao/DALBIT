-- A table's setting and food as data (brief 22 items 22 and 25; docs/detail-notes/6b/interfaces.md, "Item 22:
-- TableDetail"): the one writer and reader of the entries. An entry is a Configuration named by a unique id under a
-- table folder, Workspace.DalbitFood/Tables/<key> (delivered food, the runtime's) or Settings/<key> (the live setting,
-- Setting's), carrying its Recipe, its Pivot (a CFrame, the piece's foot) and the attributes that apply (Seed, Food,
-- Cut, Class, Pieces, Level, Fill, FoodKind, FoodItem, MeatClass, GiftName, GiftFrom, FlairId; Held while a server
-- copy is in a hand), with an ObjectValue child "Seat" for a diner's piece. The names are Kit.Food.Detail.Attr's.
-- The server writes them; each client's TableDetail builds them (full near, simple far).
--
--   TableItems.add(folder, recipe, pivot, attrs) -> entry   a new entry in that table folder (attrs may omit Seed:
--                                                           the entry's id number is its seed)
--   TableItems.set(entry, attrs)                            writes attributes; TableItems.NONE clears one
--   TableItems.remove(entry)                                the entry goes
--   TableItems.read(entry) -> attrs                         its attributes, and Seat (the Seat it names) when it has one
--   TableItems.entries(folder) -> { entry }                 a table folder's entries
--   TableItems.seat(entry, seat)                            names the entry's diner's Seat (its "Seat" ObjectValue)
--   TableItems.find(key, id) -> entry?                      the entry of that id at that table (Tables', else Settings')
--   TableItems.table(parent, key, centre?) -> folder        the table folder <key> under parent (a root: Tables,
--                                                           Settings or Grills; or the table folder itself), with its
--                                                           Centre (Vector3) and Floor written; with centre nil, both
--                                                           cleared: a folder without a Centre is judged per entry
--                                                           (each entry by its own Pivot and floor; TableDetail)
--   TableItems.floorOf(position) -> floor key?              the Kit.Lifts floor nearest the position's height
--   TableItems.pivot(x, y, z, yaw) -> CFrame                a plan point and yaw as a Pivot (FoodModels' foot)
--   TableItems.planOf(pivot) -> x, y, z, yaw                a Pivot as the plan point and yaw the constructors take
-- Pure (no Roblox API, the offline tests drive them):
--   TableItems.nearestFloor(floors, y0, height) -> key?     floors { [key] = { z } } (plan heights over the datum y0)
-- Kit (ReplicatedStorage.DalbitShared.Kit) is read when first needed, so the pure parts load without a game.
-- ModuleScript at ReplicatedStorage.DalbitFood.TableItems. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/TableItems.luau in the project folder.
local TableItems = {}

-- the value that clears an attribute in set (a table cannot hold nil)
TableItems.NONE = table.freeze({})

-- ---------------------------------------------------------------- pure

function TableItems.nearestFloor(floors: { [string]: { z: number } }, y0: number, height: number): string?
	local best, bestD = nil, math.huge
	local keys = {}
	for key in floors do
		table.insert(keys, key)
	end
	table.sort(keys) -- a tie goes the same way every run
	for _, key in keys do
		local d = math.abs(height - (y0 + floors[key].z))
		if d < bestD then
			best, bestD = key, d
		end
	end
	return best
end

-- ---------------------------------------------------------------- the game's

local kitCache
local function Kit()
	if not kitCache then
		local ReplicatedStorage = game:GetService("ReplicatedStorage")
		kitCache = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit")) :: any
	end
	return kitCache
end

local function A()
	return Kit().Food.Detail.Attr
end

local nextId = 0

function TableItems.add(folder: Instance, recipe: string, pivot: CFrame, attrs: { [string]: any }?): Configuration
	local names = A()
	nextId += 1
	while folder:FindFirstChild(tostring(nextId)) do -- another require of this module (a command bar's) laid it
		nextId += 1
	end
	local entry = Instance.new("Configuration")
	entry.Name = tostring(nextId)
	entry:SetAttribute(names.Recipe, recipe)
	entry:SetAttribute(names.Pivot, pivot)
	entry:SetAttribute(names.Seed, nextId)
	for k, v in attrs or {} do
		entry:SetAttribute(k, if v == TableItems.NONE then nil else v)
	end
	entry.Parent = folder
	return entry
end

function TableItems.set(entry: Instance, attrs: { [string]: any })
	for k, v in attrs do
		entry:SetAttribute(k, if v == TableItems.NONE then nil else v)
	end
end

function TableItems.remove(entry: Instance)
	entry:Destroy()
end

function TableItems.read(entry: Instance): { [string]: any }
	local attrs = entry:GetAttributes()
	local ref = entry:FindFirstChild(Kit().Food.Detail.SeatRef)
	if ref and ref:IsA("ObjectValue") then
		attrs[ref.Name] = ref.Value
	end
	return attrs
end

function TableItems.entries(folder: Instance?): { Instance }
	local out = {}
	if not folder then
		return out
	end
	local recipe = A().Recipe
	for _, c in folder:GetChildren() do
		if c:IsA("Configuration") and c:GetAttribute(recipe) ~= nil then
			table.insert(out, c)
		end
	end
	return out
end

function TableItems.seat(entry: Instance, seat: Instance)
	local name = Kit().Food.Detail.SeatRef
	local ref = entry:FindFirstChild(name)
	if not ref then
		ref = Instance.new("ObjectValue")
		ref.Name = name
		ref.Parent = entry
	end
	(ref :: ObjectValue).Value = seat
end

function TableItems.find(key: string, id: string): Instance?
	local K = Kit()
	local root = workspace:FindFirstChild(K.Food.Eat.WorkspaceFolder)
	if not root then
		return nil
	end
	for _, name in { K.Food.Eat.TablesFolder, K.Food.Table.SettingsFolder } do
		local f = root:FindFirstChild(name)
		local t = f and f:FindFirstChild(key)
		local entry = t and t:FindFirstChild(id)
		if entry and entry:IsA("Configuration") then
			return entry
		end
	end
	return nil
end

function TableItems.floorOf(position: Vector3): string?
	local K = Kit()
	return TableItems.nearestFloor(K.Lifts.Floors, K.Y0, position.Y)
end

function TableItems.table(parent: Instance, key: string, centre: Vector3?): Folder
	local f = if parent.Name == key then parent else parent:FindFirstChild(key)
	if not f then
		f = Instance.new("Folder")
		f.Name = key
		f.Parent = parent
	end
	local names = A()
	f:SetAttribute(names.Centre, centre)
	f:SetAttribute(names.Floor, if centre then TableItems.floorOf(centre) else nil)
	return f :: Folder
end

function TableItems.pivot(x: number, y: number, z: number, yaw: number): CFrame
	local K = Kit()
	return CFrame.new(K.world(x, y, z)) * K.yaw(yaw)
end

function TableItems.planOf(pivot: CFrame): (number, number, number, number)
	local p, x = pivot.Position, pivot.XVector
	return p.X, -p.Z, p.Y - Kit().Y0, math.deg(math.atan2(-x.Z, x.X))
end

return TableItems
