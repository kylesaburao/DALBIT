-- Carried tools move between TABLE folders and sibling surfaces. Exercise entry lookup, local
-- occupancy and the surface filter used by pickup and vacancy after put-back and scrap.
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/carried_surfaces.luau
local Stage = require("./wrap_stage")
local Tables = require("../Tables")
local CarriedItems = require("../CarriedItems")
local EatHandWorld = require("../EatHandWorld")
local TableItems = require("../../../ReplicatedStorage/DalbitFood/TableItems")
local Hand = require("../../../ReplicatedStorage/DalbitFood/Hand")
local Spots = require("../../../ReplicatedStorage/DalbitFood/Spots")
local ToolHit = require("../../../ReplicatedStorage/DalbitFood/ToolHit")
local ToolIntent = require("../../../ReplicatedStorage/DalbitFood/ToolIntent")

local function folder(name, parent)
	local f = Stage.Instance.new("Folder")
	f.Name, f.Parent = name, parent
	return f
end
local workspaceRoot = folder("world", nil)
local storage = folder("storage", nil)
local kit: { [string]: any } = {
	Food = {
		Table = { Class = Spots.CLASS, SurfaceAttribute = "Local", SettingsFolder = "settings" },
		Eat = { WorkspaceFolder = "food", TablesFolder = "tables" },
		Detail = { Attr = { Recipe = "recipe", Held = "held", Pivot = "pivot" } },
		Tools = { CarriedFolder = "carry", SpotKeyAttribute = "origin" },
	},
}
local T, V, A = kit.Food.Table, kit.Food.Eat, kit.Food.Detail.Attr
local root = folder(V.TablesFolder, folder(V.WorkspaceFolder, workspaceRoot))
local cart = folder("cart", root)
folder("bar", root)
folder("ledge", root)
local services = { ServerStorage = storage, CollectionService = {
	HasTag = function()
		return false
	end,
} }
local function child(self)
	return self
end
local mock = {
	WaitForChild = child,
	GetService = function(self, name)
		return services[name] or self
	end,
}
for _, fn in { TableItems.find, EatHandWorld.install, CarriedItems.new } do
	local env = getfenv(fn)
	env.game, env.workspace, env.Instance = mock, workspaceRoot, Stage.Instance
end
getfenv(TableItems.find).require = function()
	return kit
end

Tables.configure(T, {}, {}, nil)
Tables.reset()
local function top(group, id)
	return {
		key = group,
		surface = id,
		class = Spots.CLASS.Open,
		seats = {},
		tablet = id == group,
		place = group,
		anchor = { Parent = root },
		pivot = {},
		size = {},
	}
end
Tables.setPlaces({ top("cart", "cart"), top("bar", "bar"), top("bar", "booth") })
local function height()
	return 0
end
local world: { tablesFolder: (string) -> (Instance?, string?), standing: (string, string) -> number } = {
	tablesFolder = function(_)
		error("missing tablesFolder")
	end,
	standing = function(_, _)
		error("missing standing")
	end,
}
local deps = {
	ToolRules = require("../../../ReplicatedStorage/DalbitFood/ToolRules"),
	Kit = kit,
	TableItems = TableItems,
	Spots = Spots,
	Hand = Hand,
	V = V,
	A = A,
	Tables = Tables,
	ToolNames = { GEAR = {} },
	FoodModels = { wellTop = height, scrapFloor = height },
}
EatHandWorld.install(world, deps)
deps.tablesFolder = world.tablesFolder
local tools = CarriedItems.new(deps)
local glass = Stage.Instance.new("Configuration")
glass.Name, glass.Parent = "1", cart
glass:SetAttribute(T.SurfaceAttribute, cart.Name)
glass:SetAttribute(A.Recipe, Hand.ITEM.Glass)
local function transfer(id, group, spot)
	assert(tools.carry({ UserId = 1 }, glass), "pickup failed")
	assert(tools.lay(glass, id, Stage.CFrame.identity, spot), "landing failed")
	local entry = TableItems.find(group, glass.Name)
	assert(entry and Stage.unwrap(entry) == Stage.unwrap(glass), "wrong group folder")
	assert(Tables.entrySurface(group, entry) == id, "wrong cleanup and reach surface")
	assert(world.standing(id, spot) == 1, "wrong local occupancy")
end
transfer("booth", "bar", Spots.KIND.Stand)
assert(world.standing("bar", Spots.KIND.Stand) == 0, "sibling capacity")
local hit = ToolHit.hit({
	ownTable = true,
	key = "booth",
	spots = {},
	standing = {},
	radius = 1,
	pick = {
		key = glass.Parent.Name,
		id = glass.Name,
		kind = Hand.ITEM.Glass,
		ownPlate = false,
		x = 0,
		z = 0,
		top = 0,
		radius = 1,
	},
	bottleKind = Hand.ITEM.Bottle,
	beerItem = "beer",
	pickItem = "beer",
})
for kind, action in { [Hand.ITEM.Bottle] = ToolIntent.INTENT.Pour, [Hand.ITEM.Glass] = ToolIntent.INTENT.Mix } do
	local intent = ToolIntent.press(
		{ tool = { kind = kind, fullShot = kind == Hand.ITEM.Glass, empty = false }, busy = false, bottle = false },
		hit,
		ToolIntent.INPUT.Click
	)
	assert(intent.intent == action, "wrong action")
	assert(Stage.unwrap(TableItems.find(intent.key, intent.id)) == Stage.unwrap(glass), "sibling glass lookup")
end
transfer("bar", "bar", Spots.KIND.Scrap)
assert(world.standing("booth", Spots.KIND.Stand) == 0, "old spot still occupied")
transfer("ledge", "ledge", Spots.KIND.Ledge)
assert(glass:GetAttribute(T.SurfaceAttribute) == nil, "obsolete surface retained")
transfer("booth", "bar", Spots.KIND.Stand)
print("PASS carried surfaces, sibling pour and mix")
