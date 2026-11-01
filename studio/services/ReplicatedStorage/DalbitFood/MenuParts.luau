--!strict
-- The MENU panel's drawing seam (brief 36 panels 09 and 11): every shared HUD component the panel draws goes through one
-- Parts table over b3's shared components (ReplicatedStorage.DalbitPlayer; docs/detail-notes/36/hud-components.md): the
-- category tab track with its ghost tabs (HudTracks.tabs), the stepper (HudInputs.stepper), the row actions and the
-- cancel (HudChips.chip), the tag (HudChips.tag) and the icons (HudIcons.new; a menu glyph's icon by MenuIcons). The
-- components' connections are on their own instances and end when their roots are destroyed (b3's rule).
--
--   MenuParts.Kind, MenuParts.State  b3's HudNames.ChipKind and HudNames.State
--   MenuParts.Icon                   b3's HudIcons.Name
--   MenuParts.new() -> Parts
--   parts.chip(parent, opts) -> Chip            opts: text, kind (Kind), state (State, default Rest), onActivated
--   parts.chipState(chip, state)
--   parts.tabs(parent, opts) -> Tabs            opts: labels, selected, columns, ghost (label -> true), onSelect(index,
--                                    label); its width is the caller's, its height follows its rows (parts.tabsHeight)
--   parts.select(tabs, index)
--   parts.tabsHeight(rows) -> number            a track of `rows` rows' height (HudLayout.tabsHeight, as HudTracks draws it)
--   parts.stepper(parent, opts) -> Stepper      opts: value, max, onChange(value): RowActionWidth wide, ChipHeight tall
--   parts.setValue(stepper, value)
--   parts.tag(parent, text) -> Frame            an item's tag
--   parts.icon(parent, name, size) -> Frame     the icon `name` (MenuParts.Icon), `size` px square
--   parts.glyph(parent, glyph, size) -> Frame?  a menu glyph's icon (MenuIcons.of); nil, with a warning, for a glyph
--                                    with none
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuParts. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuParts.luau in the project folder.
local HudChips = require("../DalbitPlayer/HudChips")
local HudIcons = require("../DalbitPlayer/HudIcons")
local HudInputs = require("../DalbitPlayer/HudInputs")
local HudLayout = require("../DalbitPlayer/HudLayout")
local HudLook = require("../DalbitPlayer/HudLook")
local HudNames = require("../DalbitPlayer/HudNames")
local HudTracks = require("../DalbitPlayer/HudTracks")
local MenuIcons = require("./MenuIcons")

local MenuParts = {}

MenuParts.Kind = HudNames.ChipKind
MenuParts.State = HudNames.State
MenuParts.Icon = HudIcons.Name

local N = HudLook.Name

export type ChipOpts = {
	text: string?,
	kind: HudNames.ChipKind?,
	state: HudNames.State?,
	onActivated: (() -> ())?,
}
export type Chip = HudChips.Chip
export type TabsOpts = {
	labels: { string },
	selected: number?,
	columns: number?,
	ghost: { [string]: boolean }?,
	onSelect: (index: number, label: string) -> (),
}
export type Tabs = HudTracks.Tabs
export type StepperOpts = { value: number, max: number, onChange: (value: number) -> () }
export type Stepper = HudInputs.Stepper

export type Parts = {
	chip: (parent: Instance, opts: ChipOpts) -> Chip,
	chipState: (chip: Chip, state: HudNames.State) -> (),
	tabs: (parent: Instance, opts: TabsOpts) -> Tabs,
	select: (tabs: Tabs, index: number) -> (),
	tabsHeight: (rows: number) -> number,
	stepper: (parent: Instance, opts: StepperOpts) -> Stepper,
	setValue: (stepper: Stepper, value: number) -> (),
	tag: (parent: Instance, text: string) -> Frame,
	icon: (parent: Instance, name: string, size: number) -> Frame,
	glyph: (parent: Instance, glyph: string, size: number) -> Frame?,
}

function MenuParts.new(): Parts
	local warned: { [string]: boolean } = {}
	local P = {} :: Parts

	function P.chip(parent: Instance, opts: ChipOpts): Chip
		return HudChips.chip(parent, {
			text = opts.text,
			kind = opts.kind,
			state = opts.state,
			onActivated = opts.onActivated,
		})
	end
	function P.chipState(chip: Chip, state: HudNames.State)
		HudChips.state(chip, state)
	end
	function P.tabs(parent: Instance, opts: TabsOpts): Tabs
		return HudTracks.tabs(parent, {
			labels = opts.labels,
			selected = opts.selected,
			columns = opts.columns,
			ghost = opts.ghost,
			onSelect = opts.onSelect,
		})
	end
	function P.select(tabs: Tabs, index: number)
		HudTracks.select(tabs, index)
	end
	function P.tabsHeight(rows: number): number
		local padding = HudLook.number(N.TrackPadding)
		return HudLayout.tabsHeight(rows, HudLook.number(N.TabHeight), padding, padding, HudLook.number(N.RingWidth))
	end
	function P.stepper(parent: Instance, opts: StepperOpts): Stepper
		return HudInputs.stepper(parent, { value = opts.value, max = opts.max, onChange = opts.onChange })
	end
	function P.setValue(stepper: Stepper, value: number)
		HudInputs.setValue(stepper, value)
	end
	function P.tag(parent: Instance, text: string): Frame
		return HudChips.tag(parent, text).root
	end
	function P.icon(parent: Instance, name: string, size: number): Frame
		return HudIcons.new(parent, name, { size = size })
	end
	function P.glyph(parent: Instance, glyph: string, size: number): Frame?
		local name = MenuIcons.of(glyph, HudIcons.Name)
		if name == nil then
			if not warned[glyph] then
				warned[glyph] = true
				warn("MenuParts: the menu glyph " .. glyph .. " has no icon (MenuIcons); its row shows none")
			end
			return nil
		end
		return P.icon(parent, name, size)
	end

	return P
end

return table.freeze(MenuParts)
