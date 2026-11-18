--!strict
-- Runs a function once when an Instance leaves the game, for a script that keeps its own record per Instance in a strong
-- table and drops the record then. A table with weak keys is no substitute: it loses an entry once no Lua value holds the
-- Instance, though the Instance is still in the game (a server-built one nothing on the client references), and an entry
-- whose value holds its key never goes (README section 29, the Mixer).
--   InstanceGone.when(inst, fn)   fn() runs once, when inst is destroyed or taken out of the game (Destroying, or an
--                                 ancestry change that leaves it outside the game); its connections end then. An
--                                 Instance outside the game when this is called is watched until it joins and leaves.
-- A streamed-out Instance that returns comes back as a new Instance, so a record dropped here is not wanted again.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.InstanceGone. Mirror of studio/player/client/InstanceGone.luau in the
-- project folder.
local InstanceGone = {}

function InstanceGone.when(inst: Instance, fn: () -> ())
	local connections: { RBXScriptConnection } = {}
	local done = false
	local function gone()
		if done then
			return
		end
		done = true
		for _, connection in connections do
			connection:Disconnect()
		end
		fn()
	end
	table.insert(connections, inst.Destroying:Connect(gone))
	table.insert(
		connections,
		inst.AncestryChanged:Connect(function()
			if not inst:IsDescendantOf(game) then
				gone()
			end
		end)
	)
end

return table.freeze(InstanceGone)
