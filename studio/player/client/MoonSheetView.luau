--!strict
-- A sheet is mounted once per edge owner. Replace the page on navigation.
-- Art belongs to the feature's preview owner and is scoped to its visible cell.
local RunService = game:GetService("RunService")
local Gui = game:GetService("GuiService")
local Input = game:GetService("UserInputService")
local Fusion = require("../Packages/Fusion")
local Button = require("./HudButton")
local Card = require("./HudCard")
local Tile = require("./MoonHomeTile")
local Wallet = require("./MoonWallet")
local Amount = require("./HudAmount")
local HudText = require("./HudText")
local Type = require("./HudType")
local Slider = require("./HudSlider")
local Track = require("./HudTrack")
local Header = require("./HudPaneHeader")
local Names = require("./HudNames")
local Props = require("./HudProps")
local Types = require("./HudTypes")
local Layout = require("./HudLayout")
local Look = require("./HudLook")
local Rail = require("./HudRail")
local EdgePanel = require("./HudEdgePanel")
local Host = require("./HudHost")
local Regions = require("./HudRegions")
local Viewport = require("./HudViewport")
local EdgeSlot = require("./EdgeSlot")
local Sheet = require("./MoonSheet")
local View = {}
type Art = (Props.Scope, string, Frame) -> ()
export type Meters = { [string]: Props.UsedAs<Types.SliderSpec> }
export type Options = {
	name: string,
	key: string,
	player: Player,
	page: Props.UsedAs<Sheet.Page>,
	right: (Viewport.Snapshot) -> number,
	art: Art,
	meters: Meters?,
	accent: Color3?,
	ringColor: Color3?,
	onOpen: (boolean) -> (),
	onVisible: (Frame, boolean) -> (),
}
local function mount(
	scope: Props.Scope,
	cell: Sheet.Cell,
	box: Sheet.Box,
	parent: Frame,
	compact: boolean,
	art: Art,
	options: Options?
): GuiObject?
	local meters = if options ~= nil then options.meters else nil
	local holder = scope:New("Frame")({
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(box.x, box.y),
		Size = UDim2.fromOffset(box.w, box.h),
		Parent = parent,
	}) :: Frame
	local content: GuiObject
	local card = cell.card
	if cell.wallet ~= nil then
		return Wallet.mount(scope, holder, cell.wallet, compact)
	elseif cell.tile and cell.button ~= nil then
		content = Tile.new(scope, cell.button, compact, box.w)
	elseif card ~= nil then
		local preview = scope:New("Frame")({ BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }) :: Frame
		art(scope, card.key, preview)
		content = Card.shop(scope, {
			size = Vector2.new(box.w, box.h),
			spec = {
				name = card.name,
				amount = card.amount,
				tag = card.tag,
				preview = preview :: Instance,
				state = Names.PickState.Rest,
				onActivated = card.onActivated,
			},
		}, compact)
	elseif cell.button ~= nil then
		content = Button.Button(scope, {
			spec = cell.button,
			screenCompact = compact,
			width = Names.Width.Panel,
			ringColor = if options ~= nil and cell.button.role == Names.Role.Secondary then options.ringColor else nil,
		})
	elseif cell.slider ~= nil then
		content = Slider.Slider(scope, {
			spec = if meters ~= nil then meters[cell.slider.label] else cell.slider,
			compact = compact,
			accent = if options ~= nil then options.accent else nil,
		})
	elseif cell.label ~= nil then
		local spec = table.clone(cell.label)
		if cell.typed then
			spec.keep = HudText.Keep.Typed
		end
		content = Type.Label(scope, { spec = spec, compact = compact, fit = { width = box.w } })
	elseif cell.amount ~= nil then
		local amount = Amount.Amount(scope, { spec = cell.amount, compact = compact })
		amount.AnchorPoint = Vector2.new(1, 0.5)
		amount.Position = UDim2.fromScale(1, 0.5)
		amount.Parent = holder
		return nil
	else
		art(scope, assert(cell.art, "missing art key"), holder)
		return nil
	end
	content.Size = UDim2.fromScale(1, 1)
	content.Parent = holder
	return content
end

-- A compact, non-scrolling group within a feature-owned surface (photo controls).
function View.group(scope: Props.Scope, content: { Sheet.Row }, width: number, compact: boolean, art: Art): Frame
	local style = Look.screen(compact)
	local root = scope:New("Frame")({ BackgroundTransparency = 1 }) :: Frame
	local h = Sheet.layout(content, style, width, function(cell, box)
		mount(scope, cell, box, root, compact, art, nil)
	end)
	root.Size = UDim2.fromOffset(width, h)
	return root
end
-- Keep neighbours mounted so pad selection can scroll past the viewport.
local function rows(
	scope: Props.Scope,
	scroll: ScrollingFrame,
	body: Frame,
	footer: Frame,
	options: Options,
	compact: Props.UsedAs<boolean>,
	active: Props.UsedAs<boolean>
)
	local offset = scope:Value(scroll.CanvasPosition.Y)
	local window = scope:Value(scroll.AbsoluteWindowSize)
	table.insert(
		scope,
		scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			offset:set(scroll.CanvasPosition.Y)
		end)
	)
	table.insert(
		scope,
		scroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(function()
			window:set(scroll.AbsoluteWindowSize)
		end)
	)
	local history: { [string]: string } = {}
	local generation = scope:Computed(function(use, inner: Props.Scope): Sheet.Page?
		if not use(active) then
			table.clear(history)
			return nil
		end
		local phone = use(compact)
		local m = Look.screen(phone)
		local page = use(options.page)
		local size = use(window)
		if size.X <= 0 or size.Y <= 0 then
			return nil
		end
		local first: GuiObject? = nil
		local restored: GuiObject? = nil
		local previous = history[page.header.title]
		local function returning(cell: Sheet.Cell): boolean
			return previous ~= nil and previous == Sheet.choice(cell)
		end
		local priority: GuiObject? = nil
		local function remember(owner: Props.Scope, cell: Sheet.Cell, object: GuiObject?)
			if object ~= nil and object.Selectable then
				table.insert(owner, function()
					if Gui.SelectedObject == object then
						Gui.SelectedObject = nil
					end
				end)
				local key = Sheet.choice(cell)
				if key ~= nil then
					table.insert(
						owner,
						object.SelectionGained:Connect(function()
							history[page.header.title] = key
						end)
					)
				end
				if returning(cell) then
					restored = object
				end
				if cell.focus then
					priority = object
				end
				if first == nil then
					first = object
				end
			end
		end
		local live: { [Sheet.Cell]: Props.Scope } = {}
		local function update()
			local y = Fusion.peek(offset)
			Sheet.body(page, m, size.X, function(cell, box)
				local item = live[cell]
				local overscan = m.Target + m.Gap
				if
					returning(cell)
					or cell.focus
					or (box.y + box.h > y - overscan and box.y < y + size.Y + overscan)
				then
					if item == nil then
						local sub: Props.Scope = Fusion.scoped(Fusion)
						live[cell] = sub
						remember(sub, cell, mount(sub, cell, box, body, phone, options.art, options))
					end
				elseif item ~= nil then
					live[cell] = nil
					Fusion.doCleanup(item)
				end
			end)
		end
		table.insert(inner, function()
			for _, item in live do
				Fusion.doCleanup(item)
			end
		end)
		inner:Observer(offset):onBind(update)
		Sheet.layout(page.footer, m, size.X, function(cell, box)
			remember(inner, cell, mount(inner, cell, box, footer, phone, options.art, options))
		end)

		-- Replacement rows destroy the old selection. Restore keyboard and pad
		-- focus after Fusion retires the old tree, without stealing pointer input.
		task.defer(function()
			RunService.PreRender:Wait()
			local target = priority or restored or first
			if
				target == nil
				or not target:IsDescendantOf(game)
				or target.AbsoluteSize.X <= 0
				or Gui.SelectedObject ~= nil
			then
				return
			end
			if
				Input.PreferredInput == Enum.PreferredInput.Gamepad
				or Input:GetLastInputType() == Enum.UserInputType.Keyboard
			then
				Gui.SelectedObject = target
			end
		end)
		return page
	end)
	scope:Observer(generation):onBind(function()
		Fusion.peek(generation)
	end)
end

local function layer(scope: Props.Scope): Frame
	return scope:New("Frame")({ BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }) :: Frame
end
function View.mount(scope: Props.Scope, options: Options): (Frame, EdgeSlot.Panel)
	local source = options.page
	local compact = scope:Value(false)
	local open, active = scope:Value(false), scope:Value(false)
	local width, height = scope:Value(0), scope:Value(0)
	local page = scope:Computed(function(use)
		return Sheet.fit(use(source), Look.screen(use(compact)), use(height), use(width))
	end)
	local content = table.clone(options)
	content.page = page
	local plan = scope:Computed(function(use)
		return Sheet.plan(use(page), Look.screen(use(compact)))
	end)
	local body, footer = layer(scope), layer(scope)
	local anchor = Layout.anchor()
	local scroll: ScrollingFrame? = nil
	local selectedTab: TextButton? = nil
	local panel, edge = EdgePanel.EdgePanel(scope, {
		name = options.name,
		player = options.player,
		width = width,
		height = height,
		scale = 1,
		compact = compact,
		header = Header.PaneHeader(scope, {
			spec = scope:Computed(function(use)
				return use(page).header
			end),
			compact = compact,
			accent = options.accent,
		}),
		tabsVisible = scope:Computed(function(use)
			return use(page).tabs ~= nil
		end),
		tabs = scope:Computed(function(use, inner: Props.Scope): Fusion.Child
			local tabs = use(page).tabs
			if tabs == nil then
				return {}
			end
			local track, buttons = Track.Track(inner, {
				labels = tabs.labels,
				selected = tabs.selected,
				onPick = function(index)
					local fromPad = Input.PreferredInput == Enum.PreferredInput.Gamepad
						or Input:GetLastInputType() == Enum.UserInputType.Keyboard
					tabs.pick(index)
					if fromPad then
						task.defer(function()
							RunService.PreRender:Wait()
							local target = selectedTab
							if
								target ~= nil
								and target.Visible
								and target:IsDescendantOf(game)
								and Fusion.peek(active)
							then
								Gui.SelectedObject = target
							end
						end)
					end
				end,
				compact = compact,
				accent = options.accent,
			})
			selectedTab = buttons[tabs.selected]
			track.Size = UDim2.fromScale(1, 1)
			return track
		end),
		body = body,
		bodyHeight = scope:Computed(function(use)
			return use(plan).body
		end),
		footer = footer,
		footerHeight = scope:Computed(function(use)
			return use(plan).footer
		end),
		onScrollFrame = function(frame)
			scroll = frame
		end,
		onOpen = function(shown)
			if shown then
				anchor = Layout.anchor()
			end
			open:set(shown)
			options.onOpen(shown)
			Host.flush()
		end,
	})
	local canvas = assert(scroll, "MoonSheetView needs a scrolling body")
	rows(scope, canvas, body, footer, content, compact, active)
	local positions: { [string]: Vector2 } = {}
	local previous = Fusion.peek(source)
	scope:Observer(source):onChange(function()
		local nextPage = Fusion.peek(source)
		if
			previous.header.title ~= nextPage.header.title
			or (nextPage.tabs ~= nil and (previous.tabs == nil or previous.tabs.selected ~= nextPage.tabs.selected))
		then
			positions[previous.header.title] = canvas.CanvasPosition
			local to = if previous.header.title ~= nextPage.header.title then positions[nextPage.header.title] else nil
			canvas.CanvasPosition = to or Vector2.zero
			if to ~= nil then
				task.defer(function()
					if canvas.Parent ~= nil and Fusion.peek(source) == nextPage then
						canvas.CanvasPosition = to
					end
				end)
			end
		end
		previous = nextPage
		Host.invalidate()
	end)
	local function measure(screen: Viewport.Snapshot): Regions.Claim?
		local right = options.right(screen)
		if not Fusion.peek(open) then
			return nil
		end
		compact:set(screen.phone == true)
		local style = Look.screen(Fusion.peek(compact))
		local p = Sheet.plan(Fusion.peek(source), style)
		right = Sheet.right(Fusion.peek(source), screen, right, style)
		local at = Layout.panel(
			screen,
			right,
			p.width,
			p.height,
			Look.screen(Fusion.peek(compact)).Gap,
			anchor,
			Rail.midpoint(screen.origin),
			p.minimum
		)
		if at.w == 0 or at.h == 0 then
			return nil
		end
		return {
			region = Regions.Region.Panel,
			visible = true,
			size = { w = at.w, h = at.h },
			at = at,
			priority = Host.Priority.Panel,
			disc = options.name,
		}
	end
	local function apply(box: Regions.Rect?)
		panel.Visible = box ~= nil
		if box ~= nil then
			width:set(box.w)
			height:set(box.h)
			panel.Position = UDim2.fromOffset(box.x, box.y)
		end
		if Fusion.peek(active) ~= panel.Visible then
			active:set(panel.Visible)
			options.onVisible(panel, panel.Visible)
		end
	end
	table.insert(scope, function()
		if Fusion.peek(active) then
			options.onVisible(panel, false)
		end
	end)
	table.insert(scope, Host.claim(options.key, measure, apply))
	return panel, edge
end
return table.freeze(View)
