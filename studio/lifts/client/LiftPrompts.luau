--!strict
-- The call panels' prompts on each client (a part of LiftClient, over LiftWorld's call panels). While the player's
-- PlayerAttribute names a car (the server's Scan finds the player aboard it), every call panel's ProximityPrompts (one
-- a way, on the parts tagged CallTag) are turned off locally, and back on once it names none: no calls from inside a
-- car (the server ignores a rider's call too). Looked up each frame, as a panel streamed in again is a fresh copy with
-- its prompts on.
--
--   LiftPrompts.new(world) -> Prompts   prompts.set(on): every call panel's prompts on or off, each set only when it
--       changes
-- Types: Prompts.
-- ModuleScript at ReplicatedStorage.DalbitLifts.LiftPrompts. Mirror of studio/lifts/client/LiftPrompts.luau in the
-- project folder.
local N = require("./LiftNames")
local LiftWorld = require("./LiftWorld")

local LiftPrompts = {}

export type Prompts = { set: (on: boolean) -> () }

function LiftPrompts.new(w: LiftWorld.World): Prompts
	return {
		set = function(on: boolean)
			for part in w.callPanels do
				for _, prompt in part:GetDescendants() do
					if prompt:IsA(N.Class.ProximityPrompt) and (prompt :: ProximityPrompt).Enabled ~= on then
						(prompt :: ProximityPrompt).Enabled = on
					end
				end
			end
		end,
	}
end

return table.freeze(LiftPrompts)
