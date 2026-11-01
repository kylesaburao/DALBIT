--!strict
-- The STAFF panel's BANNER section (README section 15): a black-glass box with its ring, for at most the Panel's
-- BannerMax characters (Kit.Atmosphere.Banner), in the staff's own words (HudText.Keep.Typed), and SEND below it. SEND
-- or Enter asks for ("Banner", the text) and clears the box; the server filters it and shows it to everyone. Nothing in
-- it follows a state: SEND lights for nothing.
--   PanelBanner.new(ui, parent) -> PanelUi.Section
--     ui: PanelUi's kit; parent: the panel's list. Its connections are in ui.scope.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelBanner. Mirror of studio/sky/client/PanelBanner.luau in the project
-- folder.
local N = require("./SkyNames")
local PanelUi = require("./PanelUi")

local PanelBanner = {}

local TEXT = "Text" -- the TextBox property the length cap follows

-- the box: a flush black-glass pill across the content width, the typed words left, cut at its end
local function boxOf(ui: PanelUi.Ui, parent: Instance): TextBox
	local v, k, hud = ui.values, ui.look, ui.hud
	local box: TextBox = hud.new(N.Class.TextBox, nil, { keep = hud.Keep.Typed })
	box.Size = UDim2.fromOffset(ui.contentW, v.ChipHeight)
	box.LayoutOrder = ui.nextOrder()
	box.BackgroundColor3 = k.Button
	box.BackgroundTransparency = k.ButtonTransparency
	box.BorderSizePixel = 0
	hud.placeholder(box, PanelUi.WORDS.BannerHint)
	box.ClearTextOnFocus = false
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.TextTruncate = Enum.TextTruncate.AtEnd
	ui.corner(box, PanelUi.ROUND)
	ui.pad(box, v.ChipPaddingX, 0)
	ui.hairline(box, k.Ring, k.RingTransparency)
	box.Parent = parent
	return box
end

function PanelBanner.new(ui: PanelUi.Ui, parent: Instance): PanelUi.Section
	local hud, max = ui.hud, ui.values.BannerMax
	local section = ui.section(parent)
	ui.row(section, PanelUi.WORDS.Banner)
	local box = boxOf(ui, section)
	ui.scope:add(box:GetPropertyChangedSignal(TEXT):Connect(function()
		local n = utf8.len(box.Text)
		if n ~= nil and n > max then
			hud.text(box, string.sub(box.Text, 1, (utf8.offset(box.Text, max + 1) :: number) - 1))
		end
	end))
	local function send()
		if string.match(box.Text, "%S") ~= nil then
			ui.ask(N.Request.Banner, box.Text)
			hud.text(box, "")
		end
	end
	ui.scope:add(box.FocusLost:Connect(function(enter: boolean)
		if enter then
			send()
		end
	end))
	local sendChip = ui.pill(ui.chipRow(section), PanelUi.WORDS.Send)
	sendChip.Size = UDim2.fromOffset(ui.contentW, ui.values.ChipHeight)
	ui.scope:add(sendChip.Activated:Connect(send))
	return {
		refresh = function() end, -- nothing here follows a state
	}
end

return table.freeze(PanelBanner)
