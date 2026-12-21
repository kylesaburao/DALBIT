--!strict
-- Keep the original mixer instruments and pointer bindings. A scrolling bank
-- lets both decks remain reachable even beside phone movement controls.
local Fusion = require("../Packages/Fusion")
local Scope = require("../DalbitShared/Scope")
local Names = require("../DalbitMix/MixNames")
local Parts = require("../DalbitMix/MixPanelNames")
local Config = require("../DalbitMix/MixConfig")
local Layout = require("../DalbitMix/MixPanelLayout")
local HudLayout = require("./HudLayout")
local HudLook = require("./HudLook")
local HudRail = require("./HudRail")
local HudViewport = require("./HudViewport")
local HudTrack = require("./HudTrack")
local Header = require("./HudPaneHeader")
local Types = require("./HudTypes")
local Surface = require("./WorkSurface")
local Console = require("./MixConsole")
local Sheet = require("./WorkSheet")
local View = {}
local E = Parts.Element
local labels = { "DECKS", "MIXER", "TRACKS" }
type Frames = { [string]: GuiObject }
export type Mounted = {
	title: (string) -> (),
	hints: ScrollingFrame,
	layout: (Layout.Input) -> Layout.Result,
	draw: (Frames) -> (),
}
function View.new(gui: ScreenGui, scope: Scope.Scope, close: () -> (), face: () -> (), back: () -> ()): Mounted
	local life = Fusion.scoped(Fusion)
	scope:add(function()
		Fusion.doCleanup(life)
	end)
	local root = life:New("Frame")({ Parent = gui, Visible = false, BackgroundTransparency = 1 }) :: Frame
	local compact = life:Value(false)
	local selected = life:Value(1)
	local heading = life:Value({ title = "" } :: Types.HeaderSpec)
	local header = Header.PaneHeader(life, { spec = heading, compact = compact })
	header.Parent = root
	local body = life:New("ScrollingFrame")({
		Parent = root,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = HudLook.number(HudLook.Name.ScrollBarWidth),
		ScrollBarImageColor3 = HudLook.color(HudLook.Name.Led),
		ScrollBarImageTransparency = 0,
		VerticalScrollBarInset = Enum.ScrollBarInset.Always,
	}) :: ScrollingFrame
	local hints = life:New("ScrollingFrame")({
		Parent = body,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollingDirection = Enum.ScrollingDirection.X,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 0,
	}) :: ScrollingFrame
	local jumps = { 0, 0, 0 }
	local tabs = HudTrack.Track(life, {
		compact = compact,
		selected = selected,
		labels = labels,
		onPick = function(i)
			if i == #labels then
				face()
			end
			body.CanvasPosition = Vector2.new(0, jumps[i])
			selected:set(i)
		end,
	})
	tabs.Parent = root
	table.insert(
		life,
		body:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			local y = body.CanvasPosition.Y
			selected:set(if y >= jumps[3] then 3 elseif y >= jumps[2] then 2 else 1)
		end)
	)
	local anchor = HudLayout.anchor()
	local overlay: string? = nil
	local tools = false
	local function title(word: string)
		local detail = if overlay
			then (if overlay == E.GuestPicker then Parts.Text[E.MoreInvite] else labels[3])
			elseif tools then Parts.Text[Parts.DeckPart.Tools]
			else nil
		local previous = Fusion.peek(heading)
		if previous.title == (detail or word) and previous.parent == (if detail then word else nil) then
			return
		end
		local spec = Sheet.page(detail or word, nil, close, "CLOSE").header
		if detail then
			spec.parent = word
			spec.back = back
		end
		heading:set(spec)
	end
	local function layout(input: Layout.Input): Layout.Result
		if not input.open then
			anchor = HudLayout.anchor()
			root.Visible = false
			body.CanvasPosition = Vector2.zero
			return Layout.compute(input)
		end
		local screen = HudViewport.snapshot()
		local phone = screen.phone == true
		compact:set(phone)
		local s = HudLook.screen(phone)
		local width = if phone then s.Inner else 2 * s.Inner + s.Gap
		local mid = if anchor.top == nil
				or anchor.w ~= screen.w
				or anchor.h ~= screen.h
			then HudRail.midpoint(screen.origin)
			else nil
		local box = HudLayout.panel(screen, Surface.right(screen), width + 2 * s.Pad, screen.h, s.Gap, anchor, mid)
		-- The mixer already holds movement. In a narrow column use the safe rectangle.
		if box.w < 2 * (s.Target + s.Pad) or box.h < 3 * s.Target + 2 * (s.Gap + s.Pad) then
			local safe = screen.safe
			box = {
				x = safe.left + s.Gap,
				y = safe.top + s.Gap,
				w = screen.w - safe.left - safe.right - 2 * s.Gap,
				h = screen.h - safe.top - safe.bottom - 2 * s.Gap,
			}
		end
		local source = table.clone(input)
		source.viewport = {
			w = math.max(input.viewport.w, Layout.fullMinWidth(input.display, input.rail, input.hud)),
			h = math.max(input.viewport.h, Config.Input.TabsBelowHeight),
		}
		source.display = table.clone(input.display)
		source.display.MaxScale = 1
		local result = Layout.compute(source)
		local rows = result.elements
		result.panel = box
		rows[E.Panel].rect = box
		local inner = box.w - 2 * s.Pad
		local top = s.Pad + 2 * (s.Target + s.Gap)
		local h = box.h - top - s.Pad
		local bank = Console.place(Parts, Names, function(name)
			local entry = rows[name]
			return if entry then entry.rect else nil
		end, input.tools, inner, s)
		jumps = { 0, bank.mixer, math.max(bank.mixer, bank.tracks - h + s.Target) }
		overlay = if input.pickerOpen
			then E.GuestPicker
			elseif input.listDeck then Parts.deck(input.listDeck, Parts.DeckPart.TrackList)
			else nil
		if overlay and rows[overlay] then
			rows[overlay].rect =
				{ x = box.x + s.Pad, y = box.y + s.Pad + s.Target + s.Gap, w = inner, h = h + s.Target + s.Gap }
		end
		for _, name in
			{ E.Chat, Parts.deck(Names.Deck.A, Parts.DeckPart.Back), Parts.deck(Names.Deck.B, Parts.DeckPart.Back) }
		do
			rows[name] = nil
			local index = table.find(result.order, name)
			if index then
				table.remove(result.order, index)
			end
		end
		root.Position = UDim2.fromOffset(box.x, box.y)
		root.Size = UDim2.fromOffset(box.w, box.h)
		header.Position = UDim2.fromOffset(s.Pad, s.Pad)
		header.Size = UDim2.fromOffset(inner, s.Target)
		local pages = input.tools
		tools = pages ~= nil and (pages[Names.Deck.A] == true or pages[Names.Deck.B] == true)
		title(if input.title then input.title.words else Names.Words.PanelTitle)
		tabs.Visible = overlay == nil
		tabs.Position = UDim2.fromOffset(s.Pad, s.Pad + s.Target + s.Gap)
		tabs.Size = UDim2.fromOffset(inner, s.Target)
		body.Position = UDim2.fromOffset(s.Pad, top)
		body.Size = UDim2.fromOffset(inner + body.ScrollBarThickness, h)
		local keys = rows[E.KeyRow]
		hints.Visible = keys ~= nil
		if keys then
			keys.rect.x, keys.rect.y = 0, 0
			hints.Position = UDim2.fromOffset(0, bank.height + s.Gap)
			hints.Size = UDim2.fromOffset(inner, keys.rect.h)
		end
		body.CanvasSize = UDim2.fromOffset(0, bank.height + (if keys then keys.rect.h + s.Gap else 0))
		body.Visible = overlay == nil
		root.Visible = true
		return result
	end
	local function draw(frames: Frames)
		if not root.Visible then
			return
		end
		local panel = frames[E.Panel]
		local s = HudLook.screen(Fusion.peek(compact))
		panel.BackgroundColor3 = s.Glass
		panel.BackgroundTransparency = s.GlassTransparency
		local corner = panel:FindFirstChildWhichIsA("UICorner")
		if corner then
			corner.CornerRadius = UDim.new(0, s.Radius)
		end
		root.Parent = panel.Parent
		root.ZIndex = panel.ZIndex + 1
		for name, frame in frames do
			if name == E.Panel then
				continue
			end
			if name == overlay then
				frame.Parent = panel.Parent
				frame.ZIndex = root.ZIndex + 1
			elseif
				name == E.Title
				or name == E.MoreMenu
				or name == E.MixerRuleLeft
				or name == E.MixerRuleRight
				or name == Parts.deck(Names.Deck.A, Parts.DeckPart.Screen)
				or name == Parts.deck(Names.Deck.B, Parts.DeckPart.Screen)
			then
				frame.Visible = false
			else
				frame.Parent = body
			end
		end
	end
	return { layout = layout, draw = draw, hints = hints, title = title }
end
return table.freeze(View)
