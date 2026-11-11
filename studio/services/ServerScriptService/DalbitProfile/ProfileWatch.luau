--!strict
-- ProfileWatch: how the profile server finds 6b's modules and events, which may appear after it starts or be replaced
-- (Kit.Profile.Hooks' dotted paths). Nothing here ever waits on anything.
--
--   ProfileWatch.new(scope, warn) -> Watch   scope: DalbitShared.Scope that holds every connection made
--   watch.watch(path, onFound)   calls onFound with the instance at the dotted path (its first name a service) whenever
--                                it appears, again if it (or a folder on its path) is replaced
--   watch.module(m, needs) -> table?   a ModuleScript's table, or nil: a module that errors, or lacks a function in
--                                needs, is left out with one warning (naming what it lacks) per module instance
-- Types: Watch. Owner: the profile server. Offline test: none (Instances only).
-- ModuleScript at ServerScriptService.DalbitProfile.ProfileWatch. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/ProfileWatch.luau.
local Scope = require("../../ReplicatedStorage/DalbitShared/Scope")

local ProfileWatch = {}

export type Watch = {
	watch: (path: string, onFound: (Instance) -> ()) -> (),
	module: (m: Instance, needs: { string }) -> { [string]: any }?,
}

local PATH_SEPARATOR = "."
local MISSING_SEPARATOR = ", "

function ProfileWatch.new(scope: Scope.Scope, warn: (message: string) -> ()): Watch
	local function watch(path: string, onFound: (Instance) -> ())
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
					if child.Parent ~= parent then
						if gone ~= nil then
							gone:Disconnect()
						end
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
		step(game:GetService(names[1]), 2)
	end

	local unused: { [Instance]: boolean } = {}
	local function module(m: Instance, needs: { string }): { [string]: any }?
		if not m:IsA("ModuleScript") then
			return nil
		end
		local ok, t = pcall(require, m)
		local why
		if ok and type(t) == "table" then
			local missing = {}
			for _, fn in needs do
				if type(t[fn]) ~= "function" then
					table.insert(missing, fn)
				end
			end
			if #missing == 0 then
				return t
			end
			why = "it lacks " .. table.concat(missing, MISSING_SEPARATOR)
		else
			why = tostring(t)
		end
		if unused[m] == nil then
			unused[m] = true
			warn("DalbitProfile: " .. m:GetFullName() .. " not used: " .. why)
		end
		return nil
	end

	return { watch = watch, module = module }
end

return table.freeze(ProfileWatch)
