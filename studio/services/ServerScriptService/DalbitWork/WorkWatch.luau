--!strict
-- WorkWatch: finds another system's instance or module by its dotted path whenever it appears, never waiting, so a
-- place without it runs on as nothing (the WORK hooks: the host desk, the food's tables and setting, the music). Its
-- connections are the caller's Scope's. ModuleScript at ServerScriptService.DalbitWork.WorkWatch.
--
--   WorkWatch.at(scope, path, onFound)   path "Service.Folder.Name" (the first word a service): onFound(instance) at once if
--                                        it is there and again whenever it, or a folder on its path, is replaced
--   WorkWatch.module(instance, needs, say) -> table or nil (typed any: the caller states the shape)   the ModuleScript's table when every name in needs is a function in
--                                        it; nil (warned once through say) when it is no module, fails to load or lacks one
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)

local WorkWatch = {}

local PATH_SEPARATOR = "."
local FIRST = 1

function WorkWatch.at(scope: Scope.Scope, path: string, onFound: (Instance) -> ())
	local names = string.split(path, PATH_SEPARATOR)
	local function step(parent: Instance, i: number)
		if i > #names then
			onFound(parent)
			return
		end
		local conn: RBXScriptConnection? = nil
		local function try(child: Instance)
			if conn == nil or child.Name ~= names[i] then
				return
			end
			conn:Disconnect()
			conn = nil
			local gone: RBXScriptConnection? = nil
			gone = scope:add(child.AncestryChanged:Connect(function()
				if child.Parent ~= parent and gone ~= nil then
					gone:Disconnect()
					step(parent, i) -- look for its replacement under the same parent
				end
			end))
			step(child, i + 1)
		end
		conn = scope:add(parent.ChildAdded:Connect(try))
		local found = parent:FindFirstChild(names[i])
		if found ~= nil then
			try(found)
		end
	end
	step(game:GetService(names[FIRST]), FIRST + 1)
end

function WorkWatch.module(m: Instance, needs: { string }, say: SayOnce.Say): any
	if not m:IsA("ModuleScript") then
		return nil
	end
	local ok, loaded = pcall(require, m)
	if not ok or type(loaded) ~= "table" then
		say("load:" .. m:GetFullName(), "DalbitWork: " .. m:GetFullName() .. " not used: " .. tostring(loaded))
		return nil
	end
	for _, fn in needs do
		if type(loaded[fn]) ~= "function" then
			say("needs:" .. m:GetFullName(), "DalbitWork: " .. m:GetFullName() .. " not used: it has no " .. fn)
			return nil
		end
	end
	return loaded
end

return WorkWatch
