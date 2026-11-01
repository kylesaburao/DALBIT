--!strict
-- The STAFF panel's build version, its runtime half (README section 15; brief 39): the header row's right half (the
-- label PanelFrame keeps as frame.version) shows VersionText.header of the StringValue BuildVersion
-- (SkyNames.Inst.BuildVersion) in the sky's ReplicatedStorage folder, as BUILD <count>  <sha8> in the Disabled text
-- role at LabelTextSize (the row's own size), the dimmest of Kit.Display's text roles; it shows nothing while the
-- value is missing, empty or malformed. The value is found without waiting (FindFirstChild, then the folder's
-- ChildAdded for one that arrives later, ChildRemoved for one that goes) and followed by its Changed, so a sync updates
-- an open panel. A value that is present but malformed warns once per distinct text; a missing one is the expected
-- state where no file is synced (a worktree) and stays quiet.
--   PanelVersion.new(ui, label, folder)
--     ui: PanelUi's kit (its connections go in ui.scope, the value's own in a ui.subscope); label: the header row's
--     right half; folder: ReplicatedStorage.DalbitSky, where Rojo puts the value.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelVersion. Mirror of studio/sky/client/PanelVersion.luau in the
-- project folder.
local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local VersionText = require("./VersionText")

local ROLE, INST = N.Role, N.Inst

local PanelVersion = {}

-- the header's text for the value in force (nil while there is none), warning once per distinct malformed text
local function textOf(value: StringValue?, warned: { [string]: boolean }): string?
	if value == nil then
		return nil
	end
	local text = VersionText.header(value.Value, PanelUi.WORDS.Build)
	local raw = value.Value
	if text == nil and string.match(raw, "%S") ~= nil and warned[raw] == nil then
		warned[raw] = true
		warn(
			string.format(
				"PanelVersion: %s %q is not <count> <sha8>; the STAFF header shows no build",
				INST.BuildVersion,
				raw
			)
		)
	end
	return text
end

function PanelVersion.new(ui: PanelUi.Ui, label: TextLabel, folder: Instance)
	ui.hud.role(label, ROLE.Disabled)
	local valueScope = ui.subscope()
	local warned: { [string]: boolean } = {}
	local current: StringValue? = nil

	local function show()
		local text = textOf(current, warned)
		ui.hud.text(label, if text ~= nil then text else "")
	end
	local function follow(child: Instance)
		if child.Name ~= INST.BuildVersion or child == current then
			return
		end
		if not child:IsA(N.Class.StringValue) then
			warn(
				string.format(
					"PanelVersion: %s is a %s, not a %s; ignored",
					child.Name,
					child.ClassName,
					N.Class.StringValue
				)
			)
			return
		end
		valueScope:clean()
		local value = child :: StringValue
		current = value
		valueScope:add(value.Changed:Connect(show))
		show()
	end
	ui.scope:add(folder.ChildAdded:Connect(follow))
	ui.scope:add(folder.ChildRemoved:Connect(function(child: Instance)
		if child == current then
			valueScope:clean()
			current = nil
			show()
		end
	end))
	local found = folder:FindFirstChild(INST.BuildVersion)
	if found ~= nil then
		follow(found)
	else
		show()
	end
end

return table.freeze(PanelVersion)
