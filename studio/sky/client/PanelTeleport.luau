--!strict
-- The STAFF panel's TELEPORT section and its fade (README section 15; the HUD spec's 04 Staff): a card-footer action
-- per teleport target, group by group (TeleportTargets.groups over the Panel's Teleports, TeleportLabels and
-- TeleportGroupOf, in TeleportGroupIds' order: Moonlight's lift floors lowest first, labelled by the key and the English
-- name as the lift HUD shows them, then the Seoul towers' floors, the stadium's street-level stops and the levels below),
-- each group's actions two to a row in an equal grid (ui.actions: 2 x 2 for Moonlight's four floors). Each group with
-- chips stands under its sub-heading (TeleportGroupLabels, Secondary) while more than one group has chips (TeleportTargets.headed); a group
-- with none draws nothing. A chip the published lists can't place warns once and is left out. An action asks for
-- ("Teleport", its key) and lights for nothing. The server fires Request back with ("Fade",
-- "Out") once it takes a teleport (from a chip or /tp in chat) and ("Fade", "In") once the character stands on the new
-- floor: a full-screen sheet (the Panel's TeleportFadeColor, black) in its own ScreenGui (TeleportFade, above the
-- panel) fades in over the Panel's TeleportFadeOut and out over its TeleportFadeIn (ui.fadeOver). The fade's ScreenGui
-- is enabled only from a fade Out until its fade In ends, so at rest nothing stands over the panel or the HUD.
--   PanelTeleport.new(ui, parent, gui) -> Teleport
--     ui: PanelUi's kit; parent: the panel's list; gui: the panel's ScreenGui (the fade stands one DisplayOrder above
--     it, beside it). The fade's ScreenGui is in ui.scope.
--   teleport.refresh()             nothing: no action follows a state
--   teleport.fade(way)             the fade one way (SkyNames.Fade: Out or In); any other way warns and fades nothing
-- Types: Teleport.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelTeleport. Mirror of studio/sky/client/PanelTeleport.luau in the
-- project folder.
local TweenService = game:GetService("TweenService")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local TeleportTargets = require("./TeleportTargets")

local PanelTeleport = {}

export type Teleport = { refresh: () -> (), fade: (way: string) -> () }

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

-- each group's sub-heading (while more than one has chips) and its chips, two to a row, each asking for its key
local function chipsOf(ui: PanelUi.Ui, box: Frame)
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
		if headed then
			local heading = ui.label(box, group.label, UDim2.new(1, 0, 0, v.LabelHeight), N.Role.Secondary)
			heading.TextXAlignment = Enum.TextXAlignment.Left
			heading.LayoutOrder = ui.nextOrder()
		end
		local labels: { string } = {}
		for i, chip in group.chips do
			labels[i] = chip.label
		end
		ui.actions(box, labels, function(index: number)
			ui.ask(N.Request.Teleport, group.chips[index].key)
		end)
	end
end

function PanelTeleport.new(ui: PanelUi.Ui, parent: Instance, gui: ScreenGui): Teleport
	local v = ui.values
	local box = ui.section(parent)
	ui.row(box, PanelUi.WORDS.Teleport)
	chipsOf(ui, box)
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
