--!strict
-- MixPanelReopenPrompt: the DJ panel's reopen prompt on the client (brief 61 item 198), MixPanel's. A ProximityPrompt this
-- client makes, so only its player sees it, named MixPanelReopen.Name and reading MixNames.Words.OpenDecks, with the console
-- prompt's reach (MixLineConfig.Prompt: HoldSeconds, Distance; no line of sight needed). It hangs on the bound venue's console
-- part MixPanelReopen.anchor picks among those found under Workspace by the venue's MixVenues names.console (each part waited
-- for with LineWhenChild, so a deck part found after the JOIN point's moves it there, and a part destroyed drops out), and is
-- Enabled only while MixPanelReopen.shown holds. Its press runs `onPress`. The part it is shown on is MixReopenState's (nil
-- while hidden or none), so the line's console prompt on that part hides (one console prompt per state, brief 86 item 7.8).
--   MixPanelReopenPrompt.new(onPress) -> Reopen
--   Reopen.bind(entry, bound)   hang it at this venue's console (MixBound.watch's entry and session); cleaning `bound` destroys
--                               it, so a change of venue drops it and the next bind finds the new venue's parts
--   Reopen.show(owns, open)     Enabled by MixPanelReopen.shown(owns, open), kept for a prompt made later
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixPanelReopenPrompt. Mirror of studio/player/client/MixPanelReopenPrompt.luau.
-- Its rules are tested offline by ReplicatedStorage's DalbitMix/tests/mix_panel_reopen.luau.
local Workspace = game:GetService("Workspace")

local LineWhenChild = require("./LineWhenChild")
local MixBound = require("./MixBound")
local MixLineConfig = require("../DalbitMix/MixLineConfig")
local MixNames = require("../DalbitMix/MixNames")
local MixPanelReopen = require("../DalbitMix/MixPanelReopen")
local MixReopenState = require("./MixReopenState")
local Scope = require("../DalbitShared/Scope")

local MixPanelReopenPrompt = {}

export type Reopen = {
	bind: (entry: MixBound.Entry, bound: Scope.Scope) -> (),
	show: (owns: boolean, open: boolean) -> (),
}

function MixPanelReopenPrompt.new(onPress: () -> ()): Reopen
	local enabled = false
	local current: ProximityPrompt? = nil -- the prompt on the anchored part, nil while none is found
	local pressed: RBXScriptConnection? = nil -- its Triggered

	-- the one place the shared state is set: the anchored part's name while the prompt is enabled on it
	local function publish()
		local prompt = current
		MixReopenState.set(if enabled and prompt ~= nil and prompt.Parent ~= nil then prompt.Parent.Name else nil)
	end

	local function make(part: Instance)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = MixPanelReopen.Name
		prompt.ActionText = MixNames.Words.OpenDecks
		prompt.HoldDuration = MixLineConfig.Prompt.HoldSeconds
		prompt.MaxActivationDistance = MixLineConfig.Prompt.Distance
		prompt.RequiresLineOfSight = false
		prompt.Enabled = enabled
		pressed = prompt.Triggered:Connect(onPress)
		prompt.Parent = part
		current = prompt
		publish()
	end

	local function drop()
		local prompt, connection = current, pressed
		current, pressed = nil, nil
		if connection ~= nil then
			connection:Disconnect()
		end
		if prompt ~= nil then
			prompt:Destroy()
		end
		publish()
	end

	local reopen = {} :: Reopen
	function reopen.bind(entry: MixBound.Entry, bound: Scope.Scope)
		local parts: { [string]: Instance } = {}
		local function hang()
			local present: { [string]: boolean } = {}
			for name in parts do
				present[name] = true
			end
			local name = MixPanelReopen.anchor(present)
			local part = if name ~= nil then parts[name] else nil
			local prompt = current
			if prompt ~= nil and part ~= nil and prompt.Parent == part then
				return
			end
			drop()
			if part ~= nil then
				make(part)
			end
		end
		bound:add(drop)
		LineWhenChild(Workspace, entry.names.console, bound, function(folder: Instance)
			for _, name in MixPanelReopen.Parts do
				LineWhenChild(folder, name, bound, function(part: Instance)
					parts[name] = part
					bound:add(part.Destroying:Connect(function()
						parts[name] = nil
						local prompt = current
						if prompt ~= nil and prompt.Parent == part then
							drop() -- it goes with its part
						end
						hang()
					end))
					hang()
				end)
			end
		end)
	end
	function reopen.show(owns: boolean, open: boolean)
		enabled = MixPanelReopen.shown(owns, open)
		local prompt = current
		if prompt ~= nil then
			prompt.Enabled = enabled
		end
		publish()
	end
	return reopen
end

return table.freeze(MixPanelReopenPrompt)
