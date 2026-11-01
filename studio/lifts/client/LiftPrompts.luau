--!strict
-- The call panels' prompts on each client (a part of LiftClient, over LiftWorld's call panels). While the player's
-- PlayerAttribute names a car (the server's Scan finds the player aboard it), every call panel's ProximityPrompts (one
-- a way, on the parts tagged CallTag) are turned off locally, and back on once it names none: no calls from inside a
-- car (the server ignores a rider's call too).
-- Each panel's prompts are collected once, as the panel arrives (LiftWorld.follow on callPanels): its descendants then,
-- and any prompt added under it later (its DescendantAdded; one removed, its DescendantRemoving, is dropped). A panel
-- that streams in again is a fresh copy with its prompts on, so it is collected anew and takes the current state at
-- once; a panel that leaves is dropped with its two connections. Enabled is set only when the state changes (and on
-- arrival), never by a per-frame lookup.
--
--   LiftPrompts.new(world) -> Prompts   prompts.set(on): every call panel's prompts on or off; a no-op unless on
--       differs from the last state set
-- State: each present panel's prompts and its DescendantAdded and DescendantRemoving connections (disconnected as the
--   panel leaves), and the last state set, held in the Prompts it was made for and written only here.
-- Types: Prompts.
-- ModuleScript at ReplicatedStorage.DalbitLifts.LiftPrompts. Mirror of studio/lifts/client/LiftPrompts.luau in the
-- project folder.
local N = require("./LiftNames")
local LiftWorld = require("./LiftWorld")

local LiftPrompts = {}

export type Prompts = { set: (on: boolean) -> () }

-- a present call panel's prompts and the two connections that keep them current
type Panel = { prompts: { [ProximityPrompt]: boolean }, added: RBXScriptConnection, removing: RBXScriptConnection }

local function apply(prompt: ProximityPrompt, on: boolean)
	if prompt.Enabled ~= on then
		prompt.Enabled = on
	end
end

function LiftPrompts.new(w: LiftWorld.World): Prompts
	local panels: { [BasePart]: Panel } = {}
	local state: boolean? = nil -- the last state set (nil until the first set)

	-- o into prompts if it is a ProximityPrompt, taking the current state
	local function take(prompts: { [ProximityPrompt]: boolean }, o: Instance)
		if o:IsA(N.Class.ProximityPrompt) then
			local prompt = o :: ProximityPrompt
			prompts[prompt] = true
			if state ~= nil then
				apply(prompt, state)
			end
		end
	end

	local function drop(panel: BasePart)
		local entry = panels[panel]
		if entry ~= nil then
			entry.added:Disconnect()
			entry.removing:Disconnect()
			panels[panel] = nil
		end
	end

	local function arrive(panel: BasePart)
		drop(panel) -- the same part tagged again: collected anew
		local prompts: { [ProximityPrompt]: boolean } = {}
		local added = panel.DescendantAdded:Connect(function(o: Instance)
			take(prompts, o)
		end)
		local removing = panel.DescendantRemoving:Connect(function(o: Instance)
			if o:IsA(N.Class.ProximityPrompt) then
				prompts[o :: ProximityPrompt] = nil
			end
		end)
		for _, o in panel:GetDescendants() do
			take(prompts, o)
		end
		panels[panel] = { prompts = prompts, added = added, removing = removing }
	end

	w.follow(w.callPanels, arrive, drop)
	return {
		set = function(on: boolean)
			if on == state then
				return
			end
			state = on
			for _, entry in panels do
				for prompt in entry.prompts do
					apply(prompt, on)
				end
			end
		end,
	}
end

return table.freeze(LiftPrompts)
