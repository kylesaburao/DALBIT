--!strict
-- The BiteMoment remote on a client (brief 74 items 2, 4 and 15): one listener for the scripts that hear it (EatFxClient,
-- the Hotbar). The server fires (character, moment) to every client for each bite; the remote is made by the server, so
-- until it exists the link waits for it (a warning, once) and nothing errors. A payload that does not parse
-- (EatFxRules.parse) is dropped, so a handler only ever sees a character Model and a valid Moment.
--
--   BiteMomentLink.listen(folder, kit, session, handler)   connects once the remote is there (now, or when the server
--       makes it); folder is ReplicatedStorage.DalbitFood; session is a Scope that ends the connections; handler is
--       called with (character, moment) for each valid bite.
-- Types: Handler. Values: Kit.Food.Eat.RemotesName and React.Sounds.
-- ModuleScript at ReplicatedStorage.DalbitFood.BiteMomentLink. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/BiteMomentLink.luau.
local EatDepthNames = require("./EatDepthNames")
local EatFxRules = require("./EatFxRules")
local Scope = require("./Scope")

type KitT = typeof(require("../DalbitShared/Kit")) -- a type only, never run
export type Handler = (character: Model, moment: EatFxRules.Moment) -> ()

local BiteMomentLink = {}

local NAME = EatDepthNames.REMOTE.BiteMoment
local CLASS = EatDepthNames.REMOTE_CLASS[NAME]
local MODEL = "Model"

function BiteMomentLink.listen(folder: Instance, kit: KitT, session: Scope.Scope, handler: Handler)
	local E = kit.Food.Eat
	local function connect(r: RemoteEvent)
		session:add(r.OnClientEvent:Connect(function(character: unknown, raw: unknown)
			local model = if typeof(character) == "Instance" and (character :: Instance):IsA(MODEL)
				then character :: Model
				else nil
			local moment = EatFxRules.parse(model ~= nil, raw, E.React.Sounds)
			if model ~= nil and moment ~= nil then
				handler(model, moment)
			end
		end))
	end
	local function try(): boolean
		local remotes = folder:FindFirstChild(E.RemotesName)
		local r = if remotes ~= nil then remotes:FindFirstChild(NAME) else nil
		if r ~= nil and r:IsA(CLASS) then
			connect(r :: RemoteEvent)
			return true
		end
		return false
	end
	if try() then
		return
	end
	warn("BiteMomentLink: no Remotes." .. NAME .. " (" .. CLASS .. ") yet: listening for it")
	local watch: RBXScriptConnection? = nil
	watch = session:add(folder.DescendantAdded:Connect(function(d: Instance)
		if d.Name == NAME and try() and watch ~= nil then
			watch:Disconnect()
		end
	end))
end

return table.freeze(BiteMomentLink)
