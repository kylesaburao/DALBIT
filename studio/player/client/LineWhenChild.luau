--!strict
-- LineWhenChild: run a callback for a named child of an instance, now when it is there or when it appears (ChildAdded,
-- once), with no yield and no polling: the way THE LINE's client waits for a remote or a folder that the server or another
-- client script creates later. The waiting connection is the scope's.
--
--   LineWhenChild(parent, name, scope, cb)    cb(child) once
local Scope = require("../DalbitShared/Scope")

local function whenChild(parent: Instance, name: string, scope: Scope.Scope, cb: (Instance) -> ())
	local existing = parent:FindFirstChild(name)
	if existing ~= nil then
		cb(existing)
		return
	end
	local waiting: RBXScriptConnection? = nil
	waiting = parent.ChildAdded:Connect(function(child)
		if child.Name == name and waiting ~= nil then
			waiting:Disconnect()
			waiting = nil
			cb(child)
		end
	end)
	scope:add(waiting)
end

return whenChild
