--!strict
-- The STAFF panel's rail (brief 54 items 6 and 11; README section 15): the column of categories. Its header holds the
-- STAFF title (the Panel's Title at RailTitleTextSize) and the close button (a Square chip, HudIcons' plus turned to a
-- cross), which closes the whole panel. Then each group's heading (PanelLayout.GROUPS: EVERYWHERE, VENUES, PEOPLE; a
-- LabelHeight line of LabelTextSize in Secondary at the foot of its GroupHeadHeight band, raised RingWidth so a lit
-- first row's ring, which stands RingWidth outside its row, keeps RailGap clear of it as of the row beside it) and its
-- category rows (PanelControls.row, CategoryHeight tall, RailGap apart): the name left at ChipTextSize, its state right at LabelTextSize in Secondary, cut short at its end when long;
-- the open category's row outlined (its ring and a light fill). The build version stands small at the foot (a
-- LabelTextSize line SectionGap under the last row, filled in by PanelVersion). Every place comes from
-- StaffLayout.rail; the rail's content is `rail.height` tall, from its column's content top.
--   PanelRail.new(ui, parent, titles, icons, onPress, onClose) -> Rail
--     ui: PanelUi's kit; parent: the rail column's content frame (ColumnPadding inside it is the frame's); titles: each
--     category's name on screen, by PanelLayout.Section; icons: ReplicatedStorage.DalbitPlayer.HudIcons (its names);
--     onPress(section): a category row pressed; onClose(): the close button pressed. Measures the names (yields).
--   rail.state(section, text)   the row's state on the right ("" for none)
--   rail.select(section?)       the outlined row: the open category's, or none
--   rail.band(section) -> Band? a category row's band in the rail's content (PanelFrame.revealRail scrolls to it)
--   rail.version: TextLabel     the foot's build line (PanelVersion's label)
--   rail.height: number         the content's height, the version line included
-- Every connection is in ui.scope. Types: Rail.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelRail. Mirror of studio/sky/client/PanelRail.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLayout = require("./PanelLayout")
local PanelControls = require("./PanelControls")
local StaffLayout = require("./StaffLayout")

type HudIconsApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudIcons))

local ROLE, CLASS, SIZE = N.Role, N.Class, N.Size

export type Rail = {
	state: (section: string, text: string) -> (),
	select: (section: string?) -> (),
	band: (section: string) -> StaffLayout.Band?,
	version: TextLabel,
	height: number,
}

local PanelRail = {}

-- a frame of the rail at a band's place
local function at(parent: Instance, band: StaffLayout.Band): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Position = UDim2.fromOffset(0, band.y)
	f.Size = UDim2.new(1, 0, 0, band.h)
	f.Parent = parent
	return f
end

-- the header: STAFF left, the close button right
local function header(ui: PanelUi.Ui, frame: Frame, icons: HudIconsApi, onClose: () -> ())
	local v = ui.values
	local title = PanelControls.title(ui, frame, v.Title, v.RailTitleTextSize)
	title.Size = UDim2.new(1, -(v.ChipHeight + v.RowGap), 1, 0)
	title.TextXAlignment = Enum.TextXAlignment.Left
	local close = PanelControls.close(ui, frame, icons)
	ui.scope:add(close.root.Activated:Connect(onClose))
end

-- a category row: its name left (measured), its state right in the room left
local function categoryRow(ui: PanelUi.Ui, frame: Frame, name: string): (PanelControls.Row, TextLabel)
	local v = ui.values
	local row = PanelControls.row(ui, frame, v.CategoryHeight)
	row.button.Size = UDim2.fromScale(1, 1)
	local nameW = ui.width(name)
	local left = ui.hud.new(CLASS.TextLabel, row.button, { text = name, size = SIZE.Chip, role = ROLE.Primary })
	left.Size = UDim2.new(0, nameW, 1, 0)
	left.TextXAlignment = Enum.TextXAlignment.Left
	local state = ui.label(row.button, "", UDim2.new(1, -(nameW + v.RowGap), 1, 0), ROLE.Secondary)
	state.Position = UDim2.fromOffset(nameW + v.RowGap, 0)
	state.TextXAlignment = Enum.TextXAlignment.Right
	state.TextTruncate = Enum.TextTruncate.AtEnd
	return row, state
end

function PanelRail.new(
	ui: PanelUi.Ui,
	parent: Frame,
	titles: { [string]: string },
	icons: HudIconsApi,
	onPress: (section: string) -> (),
	onClose: () -> ()
): Rail
	local v, W = ui.values, PanelUi.WORDS
	local groupWords: { [string]: string } = {
		[PanelLayout.Group.Everywhere] = W.Everywhere,
		[PanelLayout.Group.Venues] = W.Venues,
		[PanelLayout.Group.People] = W.People,
	}
	local counts: { StaffLayout.RailGroup } = {}
	for _, group in PanelLayout.GROUPS do
		table.insert(counts, { rows = #group.sections })
	end
	local bands = StaffLayout.rail(counts, v.CategoryHeight, v.ChipHeight, v.GroupHeadHeight, v.RailGap)
	header(ui, at(parent, bands.head), icons, onClose)
	local rows: { [string]: PanelControls.Row } = {}
	local states: { [string]: TextLabel } = {}
	local rowBands: { [string]: StaffLayout.Band } = {}
	for g, group in PanelLayout.GROUPS do
		local gb = bands.groups[g]
		local line = UDim2.new(1, 0, 0, v.LabelHeight)
		local head = ui.label(at(parent, gb.head), groupWords[group.name], line, ROLE.Secondary)
		head.Position = UDim2.fromOffset(0, gb.head.h - ui.look.RingWidth - v.LabelHeight)
		head.TextXAlignment = Enum.TextXAlignment.Left
		for r, section in group.sections do
			local row, state = categoryRow(ui, at(parent, gb.rows[r]), titles[section])
			rows[section], states[section], rowBands[section] = row, state, gb.rows[r]
			ui.scope:add(row.button.Activated:Connect(function()
				onPress(section)
			end))
		end
	end
	local foot: StaffLayout.Band = { y = bands.height + v.SectionGap, h = v.LabelHeight }
	local version = ui.label(at(parent, foot), "", UDim2.fromScale(1, 1), ROLE.Disabled)
	version.TextXAlignment = Enum.TextXAlignment.Left
	version.TextTruncate = Enum.TextTruncate.AtEnd
	return {
		state = function(section: string, text: string)
			local label: TextLabel? = states[section]
			if label ~= nil then
				ui.hud.text(label, text)
			end
		end,
		select = function(section: string?)
			for name, row in rows do
				PanelControls.selectRow(ui, row, name == section)
			end
		end,
		band = function(section: string): StaffLayout.Band?
			return rowBands[section]
		end,
		version = version,
		height = foot.y + foot.h,
	}
end

return table.freeze(PanelRail)
