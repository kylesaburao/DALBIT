--!strict
-- The MENU panel's drawing seam (brief 36 panels 09 and 11): every shared HUD component the panel draws (the category tab
-- track with its ghost tab, the stepper, the row action, the cancel, the icons) goes through one Parts table, typed to b3's
-- shared components (docs/detail-notes/36/hud-components.md: HudTracks.tabs, HudInputs.stepper, HudChips.chip,
-- HudIcons.new), so the panel switches to them by passing them here in place of the stand-in. The stand-in draws each from
-- today's blocks (MenuChrome's chips, MenuGlyphs' Frames glyphs): a row action and a cancel are chips RowActionWidth wide
-- (Kit.Display), the track a grid of chips (a ghost one Disabled and not selectable), the stepper a - chip, the count
-- (CountFormat) and a + chip across RowActionWidth, an icon MenuGlyphs' shape at its size (a name it has no shape for, the
-- check and the table, its plain square).
-- A handle's connections are on its own instances and end with them (b3's rule: destroying `root` ends them); each one
-- the stand-in makes is disconnected when its root is destroyed.
--
--   MenuParts.Kind, MenuParts.State, MenuParts.Icon   the component kinds, states and icon names the panel uses
--                                    (b3's HudNames.ChipKind, HudNames.State, HudIcons.Name)
--   MenuParts.standIn(deps) -> Parts   deps: chrome (MenuChrome), glyphs (MenuGlyphs), HudText, V (Kit.Food.Menu), look
--                                    (Kit.Display by name)
--   parts.chip(parent, opts) -> Chip            opts: text, kind (Kind), state (State, default Rest), onActivated
--   parts.chipState(chip, state), parts.chipText(chip, text)
--   parts.tabs(parent, opts) -> Tabs            opts: labels, selected, columns, ghost (label -> true), onSelect(index,
--                                    label); its width is the caller's, its height follows its rows (parts.tabsHeight)
--   parts.select(tabs, index)
--   parts.tabsHeight(rows) -> number            a track of `rows` rows' height
--   parts.stepper(parent, opts) -> Stepper      opts: value, max, onChange(value): RowActionWidth wide, ChipHeight tall
--   parts.setValue(stepper, value)
--   parts.icon(parent, name, size) -> Frame     the icon `name`, `size` px square
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuParts. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuParts.luau in the project folder.
local MenuChrome = require("./MenuChrome")
local MenuGlyphs = require("./MenuGlyphs")

local MenuParts = {}

-- b3's HudNames.ChipKind and HudNames.State, the ones the panel uses
MenuParts.Kind = table.freeze({ Chip = "Chip", RowAction = "RowAction", Cancel = "Cancel" })
MenuParts.State = table.freeze({ Rest = "Rest", Lit = "Lit", Unavailable = "Unavailable" })
-- b3's HudIcons.Name, the ones the panel uses
MenuParts.Icon = table.freeze({ Check = "check", Table = "table" })

-- the Kit.Display names the stand-in reads (b5's)
local LOOK = table.freeze({ RowActionWidth = "RowActionWidth" })
local NAMES = table.freeze({ Track = "Tabs", Stepper = "Stepper", Count = "Count", Icon = "Icon" })
local LABEL = "TextLabel" -- HudText's class

export type ChipOpts = { text: string?, kind: string?, state: string?, onActivated: (() -> ())? }
-- a handle: its root, and the stand-in's own way to show a state or a value (the panel calls the Parts functions)
export type Chip = { root: TextButton, show: (state: string) -> () }
export type TabsOpts = {
	labels: { string },
	selected: number?,
	columns: number?,
	ghost: { [string]: boolean }?,
	onSelect: (index: number, label: string) -> (),
}
export type Tabs = { root: Frame, show: (index: number) -> () }
export type StepperOpts = { value: number, max: number, onChange: (value: number) -> () }
export type Stepper = { root: Frame, show: (value: number) -> () }

export type Parts = {
	chip: (parent: Instance, opts: ChipOpts) -> Chip,
	chipState: (chip: Chip, state: string) -> (),
	chipText: (chip: Chip, text: string) -> (),
	tabs: (parent: Instance, opts: TabsOpts) -> Tabs,
	select: (tabs: Tabs, index: number) -> (),
	tabsHeight: (rows: number) -> number,
	stepper: (parent: Instance, opts: StepperOpts) -> Stepper,
	setValue: (stepper: Stepper, value: number) -> (),
	icon: (parent: Instance, name: string, size: number) -> Frame,
}

export type Deps = {
	chrome: MenuChrome.Chrome,
	glyphs: MenuGlyphs.Glyphs,
	HudText: MenuChrome.HudText,
	V: any,
	look: (name: string) -> any,
}

-- the chip ring role for a component state
local function ring(state: string?): string
	if state == MenuParts.State.Lit then
		return MenuChrome.Ring.Lit
	elseif state == MenuParts.State.Unavailable then
		return MenuChrome.Ring.Disabled
	end
	return MenuChrome.Ring.Rest
end

-- `connection` ends when `root` is destroyed
local function endsWith(root: Instance, connection: RBXScriptConnection)
	root.Destroying:Once(function()
		connection:Disconnect()
	end)
end

function MenuParts.standIn(deps: Deps): Parts
	local chrome, glyphs, HudText, V = deps.chrome, deps.glyphs, deps.HudText, deps.V
	local actionW: number = deps.look(LOOK.RowActionWidth)
	local chipH: number, gap: number, glyphSize: number = V.ChipHeight, V.RowGap, V.GlyphSize
	assert(actionW ~= nil, "MenuParts: Kit.Display." .. LOOK.RowActionWidth .. " is not published (b5's names)")
	local P = {} :: Parts

	function P.chip(parent: Instance, opts: ChipOpts): Chip
		local kind = if opts.kind ~= nil then opts.kind else MenuParts.Kind.Chip
		local w = if kind == MenuParts.Kind.Chip then 0 else actionW
		local c = chrome.chip(parent, if opts.text ~= nil then opts.text else "", UDim2.fromOffset(w, chipH))
		if kind == MenuParts.Kind.Chip then
			c.button.AutomaticSize = Enum.AutomaticSize.X
		end
		c.set(ring(opts.state))
		local onActivated = opts.onActivated
		if onActivated ~= nil then
			endsWith(c.button, c.button.Activated:Connect(onActivated))
		end
		return {
			root = c.button,
			show = function(state: string)
				c.set(ring(state))
			end,
		}
	end
	function P.chipState(chip: Chip, state: string)
		chip.show(state)
	end
	function P.chipText(chip: Chip, text: string)
		HudText.text(chip.root, text)
	end

	function P.tabsHeight(rows: number): number
		return rows * chipH + math.max(0, rows - 1) * gap
	end
	function P.tabs(parent: Instance, opts: TabsOpts): Tabs
		local columns = if opts.columns ~= nil then opts.columns else #opts.labels
		local rows = math.max(1, math.ceil(#opts.labels / math.max(1, columns)))
		local root = chrome.frame(parent, UDim2.new(1, 0, 0, P.tabsHeight(rows)), NAMES.Track)
		local cells = Instance.new("UIGridLayout")
		cells.SortOrder = Enum.SortOrder.LayoutOrder
		cells.FillDirectionMaxCells = columns
		cells.CellPadding = UDim2.fromOffset(gap, gap)
		cells.CellSize = UDim2.new(1 / columns, -gap * (columns - 1) / columns, 0, chipH)
		cells.Parent = root
		local ghost: { [string]: boolean } = if opts.ghost ~= nil then opts.ghost else {}
		local list: { MenuChrome.Chip } = {}
		for i, label in opts.labels do
			local c = chrome.chip(root, label, UDim2.new())
			c.button.LayoutOrder = i
			if ghost[label] == true then
				c.set(MenuChrome.Ring.Disabled)
				c.button.Active = false
			else
				c.set(if i == opts.selected then MenuChrome.Ring.Lit else MenuChrome.Ring.Rest)
				endsWith(
					c.button,
					c.button.Activated:Connect(function()
						opts.onSelect(i, label)
					end)
				)
			end
			list[i] = c
		end
		return {
			root = root,
			show = function(index: number)
				for i, c in list do
					if c.button.Active then
						c.set(if i == index then MenuChrome.Ring.Lit else MenuChrome.Ring.Rest)
					end
				end
			end,
		}
	end
	function P.select(tabs: Tabs, index: number)
		tabs.show(index)
	end

	function P.stepper(parent: Instance, opts: StepperOpts): Stepper
		local root = chrome.frame(parent, UDim2.fromOffset(actionW, chipH), NAMES.Stepper)
		local value = opts.value
		local minus = chrome.chip(root, V.MinusText, UDim2.fromOffset(chipH, chipH))
		local plus = chrome.chip(root, V.PlusText, UDim2.fromOffset(chipH, chipH))
		plus.button.AnchorPoint, plus.button.Position = Vector2.new(1, 0), UDim2.fromScale(1, 0)
		local count = HudText.new(LABEL, root, { size = MenuChrome.Size.Label, role = MenuChrome.Role.Secondary })
		count.Name = NAMES.Count
		count.Size = UDim2.new(1, -2 * (chipH + gap), 1, 0)
		count.Position = UDim2.fromOffset(chipH + gap, 0)
		count.TextXAlignment = Enum.TextXAlignment.Center
		local function show(v: number)
			value = v
			HudText.text(count, string.format(V.CountFormat, v, opts.max))
			HudText.role(count, if v > 0 then MenuChrome.Role.Primary else MenuChrome.Role.Secondary)
			minus.set(if v > 0 then MenuChrome.Ring.Rest else MenuChrome.Ring.Disabled)
			plus.set(if v < opts.max then MenuChrome.Ring.Rest else MenuChrome.Ring.Disabled)
		end
		endsWith(
			root,
			minus.button.Activated:Connect(function()
				if value > 0 then
					opts.onChange(value - 1)
				end
			end)
		)
		endsWith(
			root,
			plus.button.Activated:Connect(function()
				if value < opts.max then
					opts.onChange(value + 1)
				end
			end)
		)
		show(value)
		return { root = root, show = show }
	end
	function P.setValue(stepper: Stepper, value: number)
		stepper.show(value)
	end

	function P.icon(parent: Instance, name: string, size: number): Frame
		local holder = chrome.frame(parent, UDim2.fromOffset(glyphSize, glyphSize), NAMES.Icon)
		local scale = Instance.new("UIScale")
		scale.Scale = size / glyphSize
		scale.Parent = holder
		glyphs.glyph(holder, name)
		return holder
	end

	return P
end

return table.freeze(MenuParts)
