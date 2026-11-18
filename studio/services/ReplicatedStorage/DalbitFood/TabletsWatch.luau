--!strict
-- The tablets on this client, watched (brief 74 item 13): every tablet Model under Workspace.<Kit.Food.Eat.
-- WorkspaceFolder>.<Kit.Food.Table.TabletsFolder>, those there now and those added later, handed to a callback that
-- returns what undoes its work. The folder may be made (or replaced) after this client starts, so the watch looks for it
-- again when a folder of that name or the food folder is added to Workspace, and moves its connection to the new one.
--
--   TabletsWatch.watch(onTablet) -> stop   onTablet(model) -> undo: called once per tablet Model; undo runs when the tablet
--       leaves the folder or the watch stops. stop() ends the watch (every tablet's undo runs, every connection goes).
-- ModuleScript at ReplicatedStorage.DalbitFood.TabletsWatch. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/TabletsWatch.luau.
local Kit = require("../DalbitShared/Kit")
local Scope = require("./Scope")

export type OnTablet = (model: Instance) -> () -> ()

local E, T = Kit.Food.Eat, Kit.Food.Table

local TabletsWatch = {}

function TabletsWatch.watch(onTablet: OnTablet): () -> ()
	local scope = Scope.new() -- the watch's own connections
	local rootScope = Scope.new() -- the connections on the folder now watched
	local undone: { [Instance]: () -> () } = {}
	local watchedRoot: Instance? = nil

	local function add(model: Instance)
		if not model:IsA("Model") or undone[model] ~= nil then
			return
		end
		undone[model] = onTablet(model)
		rootScope:add(model.AncestryChanged:Connect(function(_, parent: Instance?)
			local undo = undone[model]
			if parent == nil and undo ~= nil then
				undone[model] = nil
				undo()
			end
		end))
	end

	local function watchRoot()
		local food = workspace:FindFirstChild(E.WorkspaceFolder)
		local root = if food ~= nil then food:FindFirstChild(T.TabletsFolder) else nil
		if root == nil or root == watchedRoot then
			return
		end
		watchedRoot = root
		rootScope:clean()
		for _, child in root:GetChildren() do
			add(child)
		end
		rootScope:add(root.ChildAdded:Connect(add))
	end

	scope:add(workspace.DescendantAdded:Connect(function(d: Instance)
		if d.Name == T.TabletsFolder or d.Name == E.WorkspaceFolder then
			task.defer(watchRoot)
		end
	end))
	watchRoot()

	return function()
		scope:clean()
		rootScope:clean()
		for model, undo in undone do
			undone[model] = nil
			undo()
		end
	end
end

return table.freeze(TabletsWatch)
