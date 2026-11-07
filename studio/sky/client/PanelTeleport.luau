--!strict
-- The STAFF panel's TELEPORT category and its fade (README section 15; brief 54 item 7): its pane holds an action pill
-- per teleport target, group by group (TeleportTargets.groups over the Panel's Teleports, TeleportLabels and
-- TeleportGroupOf, in TeleportGroupIds' order: Moonlight's lift floors lowest first, labelled by the key and the English
-- name as the lift HUD shows them, then each Seoul tower's floors under its own name (SkyTeleports), the stadium's
-- street-level stops and the levels below),
-- each group's pills in a flow (PanelControls). Each group with chips stands under its heading (TeleportGroupLabels)
-- while more than one group has chips (TeleportTargets.headed); a group with none draws nothing. A chip the published
-- lists can't place warns once and is left out. An action asks for ("Teleport", its key) and lights for nothing; the
-- rail shows no state. The server fires Request back with ("Fade", "Out") once it takes a teleport (from a chip or /tp
-- in chat) and ("Fade", "In") once the character stands on the new floor: a full-screen sheet (the Panel's
-- TeleportFadeColor, black) in its own ScreenGui (TeleportFade, above the panel) fades in over the Panel's
-- TeleportFadeOut and out over its TeleportFadeIn (ui.fadeOver). The fade's ScreenGui is enabled only from a fade Out
-- until its fade In ends, so at rest nothing stands over the panel or the HUD.
--   PanelTeleport.new(ui, page, gui) -> Teleport
--     ui: PanelUi's kit; page: the category's page in the pane; gui: the panel's ScreenGui (the fade stands one DisplayOrder above
--     it, beside it). The fade's ScreenGui is in ui.scope.
--   teleport.refresh(), teleport.rail()   nothing: no action follows a state, and the rail shows none
--   teleport.fade(way)             the fade one way (SkyNames.Fade: Out or In); any other way warns and fades nothing
-- Types: Teleport.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelTeleport. Mirror of studio/sky/client/PanelTeleport.luau in the
-- project folder.
local TweenService = game:GetService("TweenService")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelControls = require("./PanelControls")
local TeleportTargets = require("./TeleportTargets")

local PanelTeleport = {}

export type Teleport = { refresh: () -> (), rail: () -> string, opened: (() -> ())?, fade: (way: string) -> () }

-- the black sheet over the whole screen, clear, in its ScreenGui disabled until the server fires the fade
local function sheetOf(ui: PanelUi.Ui, gui: ScreenGui): (ScreenGui, Frame)
	local fadeGui = Instance.new("ScreenGui")
	fadeGui.Name = N.Inst.TeleportFade
	fadeGui.ResetOnSpawn = false
	fadeGui.IgnoreGuiInset = true
	fadeGui.DisplayOrder = gui.DisplayOrder + 1
	fadeGui.Enabled = false
	fadeGui.Parent = gui.Parent
	ui.scope:add(fadeGui)
	local black = Instance.new("Frame")
	black.Size = UDim2.fromScale(1, 1)
	black.BackgroundColor3 = ui.values.TeleportFadeColor
	black.BackgroundTransparency = 1
	black.BorderSizePixel = 0
	black.Parent = fadeGui
	return fadeGui, black
end

-- each group under its heading (while more than one has chips), its pills in a flow, each asking for its key
local function chipsOf(ui: PanelUi.Ui, page: Frame)
	local v = ui.values
	local split = PanelUi.split
	local groups, skipped = TeleportTargets.groups(
		split(v.Teleports),
		split(v.TeleportLabels),
		split(v.TeleportGroupOf),
		split(v.TeleportGroupIds),
		split(v.TeleportGroupLabels)
	)
	if #skipped > 0 then
		warn("PanelTeleport: teleports with no label or group are left out: " .. table.concat(skipped, " "))
	end
	local headed = TeleportTargets.headed(groups)
	for _, group in groups do
		if #group.chips > 0 then
			local box = PanelControls.group(ui, page, if headed then group.label else nil)
			local labels: { string } = {}
			for i, chip in group.chips do
				labels[i] = chip.label
			end
			PanelControls.chips(ui, box, labels, PanelControls.Kind.Action, function(index: number)
				ui.ask(N.Request.Teleport, group.chips[index].key)
			end)
		end
	end
end

function PanelTeleport.new(ui: PanelUi.Ui, page: Frame, gui: ScreenGui): Teleport
	local v = ui.values
	chipsOf(ui, page)
	local fadeGui, black = sheetOf(ui, gui)
	local times: { [string]: number } = { [N.Fade.Out] = v.TeleportFadeOut, [N.Fade.In] = v.TeleportFadeIn }
	local rest: thread? = nil -- the fade In's end, when the fade's ScreenGui is disabled again
	local function stopRest()
		if rest ~= nil then
			task.cancel(rest)
			rest = nil
		end
	end
	ui.scope:add(stopRest)
	return {
		refresh = function() end, -- no action here follows a state
		rail = function(): string
			return ""
		end,
		opened = nil,
		fade = function(way: string)
			local time = times[way]
			if time == nil then
				warn("PanelTeleport: the server fired a fade way that isn't Out or In; no fade: " .. way)
				return
			end
			stopRest()
			fadeGui.Enabled = true
			TweenService:Create(black, ui.fadeOver(time), {
				BackgroundTransparency = if way == N.Fade.Out then 0 else 1,
			}):Play()
			if way == N.Fade.In then
				rest = task.delay(time, function()
					rest = nil
					fadeGui.Enabled = false
				end)
			end
		end,
	}
end

return table.freeze(PanelTeleport)
