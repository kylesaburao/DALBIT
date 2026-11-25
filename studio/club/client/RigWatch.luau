--!strict
-- One watcher of a show rig's descendants as they stream in and out, shared by the session's readers of them
-- (StadiumStrips' bars, StadiumFixtures' washes and cabinets), so a session connects the rig's two signals once. Any
-- model can be watched the same way (StadiumStrips' watch of the rig's Frame).
--   RigWatch.new(rig, scope) -> Watch
--     over the model; scope takes the two connections, made at the first add
--   RigWatch.add(w, take, drop)
--     take(inst) for every descendant present now and each one added after; drop(inst) for each one leaving. Every
--     reader hears every descendant and picks its own
--   RigWatch.whenChild(scope, parent, name, found)
--     found(child) once, for parent's child of that name: at once when it is there, else when it arrives. scope ends the
--     wait. A model beside the rig streams in on its own, so its reader starts here
-- State: each Watch's own; the module holds none. ModuleScript at ReplicatedStorage.DalbitClub.RigWatch. Mirror of
-- studio/club/client/RigWatch.luau. Test: studio/club/tests/stadium_strips_stream.luau.
local Scope = require("../DalbitShared/Scope")

type Reader = (inst: Instance) -> ()
export type Watch = { rig: Instance, scope: Scope.Scope, takes: { Reader }, drops: { Reader }, connected: boolean }

local RigWatch = {}

function RigWatch.new(rig: Instance, scope: Scope.Scope): Watch
	return { rig = rig, scope = scope, takes = {}, drops = {}, connected = false }
end

local function connect(w: Watch)
	w.connected = true
	w.scope:add(w.rig.DescendantAdded:Connect(function(d: Instance)
		for _, take in w.takes do
			take(d)
		end
	end))
	w.scope:add(w.rig.DescendantRemoving:Connect(function(d: Instance)
		for _, drop in w.drops do
			drop(d)
		end
	end))
end

function RigWatch.add(w: Watch, take: Reader, drop: Reader)
	table.insert(w.takes, take)
	table.insert(w.drops, drop)
	for _, d in w.rig:GetDescendants() do
		take(d)
	end
	if not w.connected then
		connect(w)
	end
end

function RigWatch.whenChild(scope: Scope.Scope, parent: Instance, name: string, found: Reader)
	local child = parent:FindFirstChild(name)
	if child ~= nil then
		found(child)
		return
	end
	local waiting = Scope.new()
	scope:add(function()
		waiting:clean()
	end)
	waiting:add(parent.ChildAdded:Connect(function(arrived: Instance)
		if arrived.Name == name then
			waiting:clean()
			found(arrived)
		end
	end))
end

return table.freeze(RigWatch)
