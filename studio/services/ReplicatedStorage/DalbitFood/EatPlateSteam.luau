--!strict
-- Steam on a frozen grill piece laid on a plate (brief 74 item 1), on every client: a table entry under
-- Workspace.DalbitFood/Tables/<key> that is a piece taken off the grill (EatFxRules.entryHotUntil: Grill.ATTR's seconds,
-- Frozen and Since, not blown cool, not in a hand) steams from its Pivot until Kit.Food.Eat.Hot.Seconds after it left
-- the grill. The steam stands on Terrain at the entry's point, not on its model, which TableDetailClient builds
-- again whenever the entry changes. An entry's attributes changing, or the entry going, is all that moves it; the
-- heat's end is EatSteam's timer.
--
--   EatPlateSteam.watch(kit, steams, session)   watches the tables' entries now and as they come and go; session (a
--       Scope) ends every connection
-- Values: Kit.Food.Eat (WorkspaceFolder, TablesFolder, Hot.Seconds), Kit.Food.Detail.Attr (Pivot, Held),
-- EatDepthNames.ATTR.CooledAt.
-- ModuleScript at ReplicatedStorage.DalbitFood.EatPlateSteam. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/EatPlateSteam.luau.
local EatDepthNames = require("./EatDepthNames")
local EatFxRules = require("./EatFxRules")
local EatSteam = require("./EatSteam")
local Scope = require("./Scope")

type KitT = typeof(require("../DalbitShared/Kit")) -- a type only, never run

local EatPlateSteam = {}

local CONFIGURATION = "Configuration" -- a table entry's class (TableDetailClient)

local function watchEntry(kit: KitT, steams: EatSteam.Steams, entry: Instance, scope: Scope.Scope)
	local A = kit.Food.Detail.Attr
	local function refresh()
		local attrs = entry:GetAttributes()
		local hotUntil = EatFxRules.entryHotUntil(
			attrs,
			EatDepthNames.ATTR.CooledAt,
			A.Held,
			kit.Food.Eat.Hot.Seconds,
			workspace:GetServerTimeNow()
		)
		local pivot = attrs[A.Pivot]
		if hotUntil == nil or typeof(pivot) ~= "CFrame" then
			steams:show(entry, nil)
			return
		end
		steams:show(entry, { parent = workspace.Terrain, at = (pivot :: CFrame).Position, untilAt = hotUntil })
	end
	scope:add(entry.AttributeChanged:Connect(refresh))
	scope:add(function()
		steams:show(entry, nil)
	end)
	refresh()
end

function EatPlateSteam.watch(kit: KitT, steams: EatSteam.Steams, session: Scope.Scope)
	local E = kit.Food.Eat
	local owned: { [Instance]: () -> () } = {} -- one per entry, dropped when it goes
	session:add(function()
		for _, clean in owned do
			clean()
		end
		table.clear(owned)
	end)
	local function release(entry: Instance)
		local clean = owned[entry]
		if clean ~= nil then
			owned[entry] = nil
			clean()
		end
	end
	local function adopt(entry: Instance)
		if not entry:IsA(CONFIGURATION) or owned[entry] ~= nil then
			return
		end
		local mine = Scope.new()
		owned[entry] = function()
			mine:clean()
		end
		watchEntry(kit, steams, entry, mine)
		mine:add(entry.AncestryChanged:Connect(function()
			if not entry:IsDescendantOf(workspace) then
				release(entry)
			end
		end))
	end
	local function adoptTable(tableFolder: Instance)
		session:add(tableFolder.ChildAdded:Connect(adopt))
		for _, entry in tableFolder:GetChildren() do
			adopt(entry)
		end
	end
	local function adoptRoot(tables: Instance)
		session:add(tables.ChildAdded:Connect(adoptTable))
		for _, tableFolder in tables:GetChildren() do
			adoptTable(tableFolder)
		end
	end
	local function adoptWorld(root: Instance)
		local tables = root:FindFirstChild(E.TablesFolder)
		if tables ~= nil then
			adoptRoot(tables)
			return
		end
		local watch: RBXScriptConnection? = nil
		watch = session:add(root.ChildAdded:Connect(function(child: Instance)
			if child.Name == E.TablesFolder and watch ~= nil then
				watch:Disconnect()
				adoptRoot(child)
			end
		end))
	end
	local root = workspace:FindFirstChild(E.WorkspaceFolder)
	if root ~= nil then
		adoptWorld(root)
		return
	end
	local watch: RBXScriptConnection? = nil
	watch = session:add(workspace.ChildAdded:Connect(function(child: Instance)
		if child.Name == E.WorkspaceFolder and watch ~= nil then
			watch:Disconnect()
			adoptWorld(child)
		end
	end))
end

return table.freeze(EatPlateSteam)
