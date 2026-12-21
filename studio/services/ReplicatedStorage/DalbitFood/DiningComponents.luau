--!strict
-- Fusion dining components. The parent owns a snapshot's scope and scroll canvas.
-- Body rows have individual scopes so a scroll only mounts and releases boundary rows.
local Fusion = require("../Packages/Fusion")
local HudEndCap = require("../DalbitPlayer/HudEndCap")
local HousePromptRules = require("../DalbitPlayer/HousePromptRules")
local HudProps = require("../DalbitPlayer/HudProps")
local HudLook = require("../DalbitPlayer/HudLook")
local HudNames = require("../DalbitPlayer/HudNames")
local HudText = require("../DalbitPlayer/HudText")
local HudFocus = require("../DalbitPlayer/HudFocus")
local HudChips = require("../DalbitPlayer/HudChips")
local HudButton = require("../DalbitPlayer/HudButton")
local HudLines = require("../DalbitPlayer/HudLines")
local Font = require("../DalbitPlayer/HudFontMetrics")
local TypeRules = require("../DalbitPlayer/HudTypeRules")
local Art = require("./DiningArt")
local Page = require("./DiningPage")
local Layout = require("./DiningLayout")
local Components = {}
type Scope = HudProps.Scope
type Look = HudLook.Screen
function Components.measure(text: string, size: number): number
	return TypeRules.box(text, size, Font.width)
end
local function place(root: GuiObject, parent: GuiObject, b: Layout.Box)
	root.Position = UDim2.fromOffset(b.x, b.y)
	root.Size = UDim2.fromOffset(b.w, b.h)
	root.Parent = parent
end
function Components.button(
	scope: Scope,
	parent: GuiObject,
	action: Page.Action,
	box: Layout.Box,
	compact: boolean
): TextButton
	local role, state = HudNames.Role, HudNames.ButtonState
	local button = HudButton.Button(scope, {
		spec = {
			text = action.text,
			icon = action.icon,
			onActivated = action.run,
			role = if action.danger then role.Danger elseif action.primary then role.Primary else role.Secondary,
			state = if action.pending
				then state.Pending
				elseif action.disabled then state.Unavailable
				elseif action.lit then state.Lit
				else state.Rest,
		},
		width = HudNames.Width.Panel,
		screenCompact = scope:Value(compact),
	})
	local slot = scope:New("Frame")({ BackgroundTransparency = 1 }) :: Frame
	place(slot, parent, box)
	button.Parent = slot
	return button
end
-- Row and category hit surface, transparent between interactions.
local function pick(scope: Scope, parent: GuiObject, box: Layout.Box, run: () -> (), m: Look): TextButton
	local button: TextButton = HudText.new("TextButton", parent, { text = "" })
	table.insert(scope, button)
	place(button, parent, box)
	button.AutoButtonColor = false
	button.BackgroundColor3 = HudLook.color(HudLook.Name.Led)
	button.BackgroundTransparency = 1
	HudChips.focus(button, nil, true, m.ControlRadius)
	-- The engine draws selection images outside the scroll clip. Keep the house ring inside the tile.
	local ring: GuiObject? = button.SelectionImageObject
	if ring ~= nil then
		button.SelectionImageObject = scope:New("Frame")({ BackgroundTransparency = 1 }) :: Frame
		ring.Visible = false
		ring.Parent = button
		table.insert(
			scope,
			button.SelectionGained:Connect(function()
				ring.Visible = true
			end)
		)
		table.insert(
			scope,
			button.SelectionLost:Connect(function()
				ring.Visible = false
			end)
		)
	end
	table.insert(scope, HudFocus.bind(button, run))
	table.insert(
		scope,
		button:GetPropertyChangedSignal("GuiState"):Connect(function()
			button.BackgroundTransparency = if button.GuiState == Enum.GuiState.Press
				then HudLook.number(HudLook.Name.SelectedFillTransparency)
				elseif button.GuiState == Enum.GuiState.Hover then HudLook.number(
					HudLook.Name.HighlightTransparency
				)
				else 1
		end)
	)
	return button
end
function Components.categories(scope: Scope, parent: GuiObject, page: Page.Page, plan: Layout.Plan, m: Look)
	local track = scope:New("ScrollingFrame")({
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.fromOffset(plan.tabWidth, 0),
		ScrollBarThickness = 0,
		ScrollingDirection = Enum.ScrollingDirection.X,
		Parent = parent,
	}) :: ScrollingFrame
	for i, a in page.tabs do
		local box = plan.tabs[i]
		local button = pick(scope, track, box, a.run, m)
		HudText.text(button, a.text)
		HudText.pixels(button, m.Action)
		if a.lit then
			local line = HudLines.rule(button)
			line.BackgroundTransparency = 0
			line.Size = UDim2.new(1, 0, 0, m.FocusWidth)
			line.Position = UDim2.new(0, 0, 1, -m.FocusWidth)
			track.CanvasPosition = Vector2.new(math.max(0, box.x + box.w - track.AbsoluteSize.X), 0)
		else
			HudText.role(button, HudText.Role.Secondary)
		end
	end
end
local function label(
	parent: GuiObject,
	text: string,
	size: number,
	detail: boolean,
	align: Enum.TextXAlignment
): TextLabel
	local word: TextLabel = HudText.new(
		"TextLabel",
		parent,
		{ text = text, pixels = size, role = if detail then HudText.Role.Secondary else HudText.Role.Primary }
	)
	word.TextXAlignment = align
	return word
end
-- Prompt-opened pages retain the MENU exit even when their world anchor is off camera.
function Components.menuExit(
	scope: Scope,
	parent: Frame,
	box: Layout.Box,
	prompt: HousePromptRules.Layout,
	phone: boolean,
	close: () -> ()
)
	local style = HudLook.screen(phone)
	local button: TextButton = HudText.new("TextButton", parent, { text = "" })
	table.insert(scope, button)
	place(button, parent, box)
	button.AutoButtonColor = false
	button.BackgroundColor3 = style.Glass
	button.BackgroundTransparency = style.GlassTransparency
	HudLook.corner(button)
	HudLook.stroke(
		button,
		HudLook.color(HudLook.Name.Led),
		style.EndRingTransparency,
		HudLook.number(HudLook.Name.RingWidth)
	).BorderStrokePosition =
		Enum.BorderStrokePosition.Inner
	HudChips.focus(button, nil, true)
	local word = label(button, prompt.action, style.PromptText, false, Enum.TextXAlignment.Left)
	place(word, button, { x = prompt.start, y = 0, w = box.w - prompt.start - style.PromptPad, h = box.h })
	local compact = scope:Value(phone)
	local cap, route =
		HudEndCap.EndCap(scope, { button = button, compact = compact, content = HudEndCap.Arrow(scope, compact, true) })
	cap.Parent = button
	table.insert(
		scope,
		HudFocus.bind(button, function()
			route(close)
		end)
	)
end
local function row(
	scope: Scope,
	parent: GuiObject,
	r: Page.Row,
	b: Layout.Cell,
	compact: boolean,
	index: number
): GuiObject?
	local m = HudLook.screen(compact)
	local root: GuiObject
	local selected: GuiObject? = nil
	if r.pick ~= nil then
		root = pick(scope, parent, b, r.pick, m)
		selected = root
	else
		root = scope:New("Frame")({ BackgroundTransparency = 1 }) :: Frame
		place(root, parent, b)
	end
	local x = 0
	local y = 0
	if r.art ~= nil then
		local image = Art.picture(scope, r.art, b.art, r.locked, if r.locked ~= nil then index else nil)
		image.Position = if b.vertical
			then UDim2.fromOffset(
				(b.w - b.art) / 2,
				(b.h - b.art - m.Gap - (if r.detail ~= nil then 2 * b.line else m.Target)) / 2
			)
			else UDim2.fromOffset(0, (b.h - b.art) / 2)
		image.Parent = root
		if b.vertical then
			if r.step ~= nil then
				image.Position = UDim2.fromOffset((b.w - b.art) / 2, 0)
			end
			y = image.Position.Y.Offset + b.art + m.Gap
		else
			x = b.art + m.SectionGap
		end
	end
	local width = b.w - x - (if b.action > 0 then b.action + m.Gap else 0)
	local align = Enum.TextXAlignment
	local center = if b.vertical then align.Center else align.Left
	local h = if b.stack and r.detail ~= nil then b.line else m.Target
	local words = if b.stack and r.detail ~= nil then 2 * h else h
	if not b.vertical then
		y = (b.h - words - (if r.step ~= nil then m.Target + m.Gap else 0)) / 2
	end
	local nameWidth = if b.detailWidth > 0 then width - b.detailWidth - m.Gap else width
	local name =
		label(root, TypeRules.cut(r.name, nameWidth, Font.width, b.nameSize), b.nameSize, r.locked == true, center)
	place(name, root, { x = x, y = y, w = nameWidth, h = h })
	if r.detail ~= nil then
		local detailWidth = if b.stack then width else b.detailWidth
		local detail = label(
			root,
			TypeRules.cut(r.detail, detailWidth, Font.width, m.Meta),
			m.Meta,
			true,
			if b.stack then center else align.Right
		)
		place(detail, root, { x = x + width - detailWidth, y = if b.stack then y + h else y, w = detailWidth, h = h })
	end
	if r.step ~= nil then
		local step = r.step
		local top = y + words + m.Gap
		local count = label(root, step.count, m.Name, false, align.Center)
		place(count, root, { x = x + m.Target, y = top, w = width - 2 * m.Target, h = m.Target })
		local less = Components.button(scope, root, step.less, { x = x, y = top, w = m.Target, h = m.Target }, compact)
		local more = Components.button(
			scope,
			root,
			step.more,
			{ x = x + width - m.Target, y = top, w = m.Target, h = m.Target },
			compact
		)
		selected = if step.less.disabled then more else less
	end
	if r.action ~= nil then
		selected = Components.button(
			scope,
			root,
			r.action,
			{ x = b.w - b.action, y = (b.h - m.Target) / 2, w = b.action, h = m.Target },
			compact
		)
	end
	HudLines.rule(root).Position = UDim2.fromOffset(0, b.h)
	return selected
end
function Components.body(
	scope: Scope,
	scroll: ScrollingFrame,
	page: Page.Page,
	plan: Layout.Plan,
	compact: boolean
): GuiObject?
	local mounted: { [number]: Scope } = {}
	local first: GuiObject? = nil
	local selected = page.selected
	local function update()
		local offset = scroll.CanvasPosition.Y
		for i, entry in page.rows do
			local current = mounted[i]
			if Layout.visible(plan.rows, i, offset, scroll.AbsoluteWindowSize.Y) then
				if current == nil then
					local child = Fusion.scoped(Fusion)
					mounted[i] = child
					local control = row(child, scroll, entry, plan.rows[i], compact, i)
					if control ~= nil then
						if first == nil or (selected ~= nil and selected == entry.key) then
							first = control
						end
						table.insert(
							child,
							control.SelectionGained:Connect(function()
								selected = entry.key
								if page.scroll ~= nil then
									page.scroll(scroll.CanvasPosition.Y, selected)
								end
							end)
						)
					end
				end
			elseif current ~= nil then
				Fusion.doCleanup(current)
				mounted[i] = nil
			end
		end
	end
	scroll.CanvasPosition = Vector2.new(0, page.offset)
	update()
	table.insert(scope, function()
		for _, child in mounted do
			Fusion.doCleanup(child)
		end
	end)
	table.insert(
		scope,
		scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			update()
			if page.scroll ~= nil then
				page.scroll(scroll.CanvasPosition.Y, selected)
			end
		end)
	)
	table.insert(scope, scroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(update))
	return first
end
return table.freeze(Components)
