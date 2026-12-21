--!strict
-- Service panels in a full-screen GUI. Edge owners can mount rows in their
-- HudEdgePanel body. Live instrument slots retain their original controller.
-- Pass nil to show to end an opening, including its anchor and modal hold.
local Fusion = require("../Packages/Fusion")
local HudAmount = require("./HudAmount")
local HudButton = require("./HudButton")
local HudControlRules = require("./HudControlRules")
local HudFocus = require("./HudFocus")
local HudHost = require("./HudHost")
local HudLayout = require("./HudLayout")
local HudLook = require("./HudLook")
local HudModal = require("./HudModal")
local N = require("./HudNames")
local HudPaneHeader = require("./HudPaneHeader")
local Props = require("./HudProps")
local HudRail = require("./HudRail")
local Regions = require("./HudRegions")
local HudText = require("./HudText")
local HudType = require("./HudType")
local Types = require("./HudTypes")
local Viewport = require("./HudViewport")
local Sheet = require("./WorkSheet")
local Summary = require("./WorkSummary")
local EdgeSlot = require("./EdgeSlot")
local Kit = require("../DalbitShared/Kit")
local PlayerNames = require("./PlayerNames")
local Players = game:GetService("Players")
local Surface = {}
type Scope = Props.Scope
function Surface.right(screen: Viewport.Snapshot): number
	local D = Kit.Display
	local shown = EdgeSlot.shown(Players.LocalPlayer, D.EdgePresence)
	local _, count = EdgeSlot.index(D.EdgeButtons, "", shown)
	local jump = screen.movement.Jump
	local safe = screen.safe
	local extent = EdgeSlot.extent(
		count,
		screen.h - safe.top - safe.bottom,
		screen.scale,
		D,
		if jump ~= nil then jump.y - safe.top else nil,
		safe.right
	)
	return screen.w - safe.right - extent - D.ScreenGap
end
function Surface.gui(scope: Scope, name: string, order: number): ScreenGui
	return scope:New("ScreenGui")({
		Name = name,
		ScreenInsets = Enum.ScreenInsets.None,
		ResetOnSpawn = false,
		DisplayOrder = order,
		Parent = Players.LocalPlayer:WaitForChild(PlayerNames.Roblox.PlayerGui),
	}) :: ScreenGui
end
type Slot = (Scope, Frame, string) -> ()
export type Options = {
	name: string,
	gui: ScreenGui,
	back: () -> (),
	side: boolean?,
	slot: Slot?,
	disc: string?,
	invoker: GuiButton?,
	visible: ((boolean, boolean) -> ())?,
}
export type Window = {
	show: (Sheet.Page?) -> (),
	destroy: () -> (),
	body: ScrollingFrame,
	root: Frame,
	button: (Sheet.Action) -> GuiButton?,
}
type Drawn = {
	summary: Fusion.Value<string>?,
	owner: string?,
	frame: Frame,
	slot: string?,
	button: Fusion.Value<Sheet.Action>?,
	left: Fusion.Value<Types.TextSpec>?,
	detail: Fusion.Value<Types.TextSpec>?,
	amount: Fusion.Value<Types.AmountSpec>?,
	keep: string?,
	life: Scope,
}
local function line(row: Sheet.Row): Types.TextSpec
	return { text = row.label or "", tier = row.tier or N.Tier.Heading, keep = row.keep }
end
local function detail(text: string): Types.TextSpec
	return { text = text, tier = N.Tier.Meta, align = N.Align.Right }
end
local function create(row: Sheet.Row, action: Sheet.Action?, compact: Fusion.Value<boolean>, slot: Slot?): Drawn
	local life: Scope = Fusion.scoped(Fusion)
	local frame = life:New("Frame")({ BackgroundTransparency = 1 }) :: Frame
	local c: Drawn = { owner = row.owner, frame = frame, life = life, slot = row.slot, keep = row.keep }
	if row.slot ~= nil then
		assert(slot ~= nil, "WorkSurface: missing controller for " .. row.slot)
		slot(life, frame, row.slot)
	elseif action ~= nil then
		local spec = life:Value(action)
		c.button = spec
		if row.summaries then
			local summary = life:Value(row.summaries[action])
			c.summary = summary
			Summary.mount(life, frame, compact, spec, summary)
		else
			HudButton.Button(life, { spec = spec, width = N.Width.Panel, screenCompact = compact }).Parent = frame
		end
	else
		local left = life:Value(line(row))
		c.left = left
		local label = HudType.Label(life, { spec = left, compact = compact, fit = {} })
		label.Size = UDim2.fromScale(if row.detail ~= nil or row.amount ~= nil then 0.5 else 1, 1)
		label.Parent = frame
		if row.amount ~= nil then
			local value = life:Value(row.amount)
			c.amount = value
			local amount = HudAmount.Amount(life, { spec = value, compact = compact })
			amount.AnchorPoint = Vector2.new(1, 0.5)
			amount.Position = UDim2.fromScale(1, 0.5)
			amount.Parent = frame
		elseif row.detail ~= nil then
			local value = life:Value(detail(row.detail))
			c.detail = value
			local trailing = HudType.Label(life, { spec = value, compact = compact, fit = {} })
			trailing.Size = UDim2.fromScale(0.5, 1)
			trailing.Position = UDim2.fromScale(0.5, 0)
			trailing.Parent = frame
		end
	end
	return c
end
local function refresh(c: Drawn, r: Sheet.Row, a: Sheet.Action?): boolean
	if
		c.owner ~= r.owner
		or c.keep ~= r.keep
		or c.slot ~= r.slot
		or (c.summary ~= nil) ~= (r.summaries ~= nil)
		or (c.button ~= nil) ~= (a ~= nil)
		or (c.detail ~= nil) ~= (r.detail ~= nil)
		or (c.amount ~= nil) ~= (r.amount ~= nil)
	then
		return false
	end
	if c.button ~= nil and a ~= nil then
		if Fusion.peek(c.button).text ~= a.text then
			return false
		end
		c.button:set(a)
		if c.summary and r.summaries then
			c.summary:set(r.summaries[a])
		end
	end
	if c.left ~= nil then
		c.left:set(line(r))
	end
	if c.detail ~= nil and r.detail ~= nil then
		c.detail:set(detail(r.detail))
	end
	if c.amount ~= nil and r.amount ~= nil then
		c.amount:set(r.amount)
	end
	return true
end
function Surface.rows(
	scope: Scope,
	body: GuiObject,
	footer: Frame,
	compact: Fusion.Value<boolean>,
	slot: Slot?,
	buttons: { [Sheet.Action]: GuiButton }?
): (Sheet.Page, Sheet.Plan) -> ()
	local drawn: { Drawn } = {}
	local function trim(n: number)
		for i = #drawn, n + 1, -1 do
			Fusion.doCleanup(drawn[i].life)
			drawn[i] = nil
		end
	end
	table.insert(scope, function()
		trim(0)
	end)
	return function(page: Sheet.Page, plan: Sheet.Plan)
		if buttons ~= nil then
			table.clear(buttons)
		end
		for i, cell in plan.cells do
			local row: Sheet.Row = if cell.row == 0 then { actions = page.footer } else page.rows[cell.row]
			local action = if row.actions ~= nil and cell.index ~= nil then row.actions[cell.index] else nil
			local old = drawn[i]
			if old == nil or not refresh(old, row, action) then
				if old ~= nil then
					Fusion.doCleanup(old.life)
				end
				drawn[i] = create(row, action, compact, slot)
			end
			local frame = drawn[i].frame
			if buttons ~= nil and action ~= nil then
				buttons[action] = assert(frame:FindFirstChildWhichIsA("GuiButton"), "WorkSurface: missing action")
			end
			frame.Size = UDim2.fromOffset(cell.w, cell.h)
			frame.Position = UDim2.fromOffset(cell.x, cell.y)
			frame.Parent = if cell.fixed or (cell.row == 0 and plan.footer > 0) then footer else body
		end
		trim(#plan.cells)
	end
end
function Surface.new(opts: Options): Window
	local life: Scope = Fusion.scoped(Fusion)
	local root = life:New("Frame")({ Name = opts.name, Parent = opts.gui, Visible = false }) :: Frame
	local edge = HudText.plate(root, HudText.PlateRole.Panel)
	local corner = HudLook.corner(root)
	local compact = life:Value(false)
	local heading = life:Value({ title = "" } :: Types.HeaderSpec)
	local header = HudPaneHeader.PaneHeader(life, { spec = heading, compact = compact })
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
	local footer = life:New("Frame")({ Parent = root, BackgroundTransparency = 1 }) :: Frame
	local buttons: { [Sheet.Action]: GuiButton } = {}
	local render = Surface.rows(life, body, footer, compact, opts.slot, buttons)
	local page: Sheet.Page? = nil
	local anchor = HudLayout.anchor()
	local plan: Sheet.Plan? = nil
	local function measure(screen: Viewport.Snapshot): Regions.Claim?
		local current = page
		if current == nil then
			return nil
		end
		local phone = screen.phone == true
		compact:set(phone)
		local s = HudLook.screen(phone)
		local right = Surface.right(screen)
		local w = Sheet.width(current, s, phone)
		local minW = 2 * (s.Pad + s.Target) + s.Gap
		local first = Sheet.plan(current, s, w)
		if opts.side then
			local claim, fitted =
				Sheet.side(screen, screen.movement, Kit.Display, current, s, right, minW, HudHost.Priority.Status)
			plan = fitted
			return claim
		end
		local minimum = { w = minW, h = first.minimum - first.footer }
		local probe = HudLayout.panel(screen, right, w, screen.h, s.Gap, table.clone(anchor), nil, minimum)
		if probe.w == 0 then
			return nil
		end
		local fitted = Sheet.plan(current, s, probe.w, probe.h)
		plan = fitted
		minimum.h = fitted.minimum
		local center = if anchor.top == nil
				or anchor.w ~= screen.w
				or anchor.h ~= screen.h
			then HudRail.midpoint(screen.origin)
			else nil
		local box = HudLayout.panel(screen, right, w, fitted.height, s.Gap, anchor, center, minimum)
		if box.h == 0 then
			return nil
		end
		return {
			region = Regions.Region.Panel,
			disc = opts.disc,
			priority = HudHost.Priority.Panel,
			visible = true,
			size = {
				w = box.w,
				h = box.h,
			},
			at = box,
		}
	end
	local function back()
		local current = page
		if current ~= nil then
			(current.header.back or opts.back)()
		end
	end
	local function apply(box: Regions.Rect?)
		local current, layout = page, plan
		if box == nil or current == nil or layout == nil then
			if root.Visible then
				root.Visible = false
				if opts.visible ~= nil then
					opts.visible(false, Fusion.peek(compact))
				end
				if not opts.side then
					HudFocus.leave(root)
					HudModal.shared().hold(opts.name, false)
				end
			end
			return
		end
		local s = HudLook.screen(Fusion.peek(compact))
		root.Position = UDim2.fromOffset(box.x, box.y)
		root.Size = UDim2.fromOffset(box.w, box.h)
		root.BackgroundColor3 = s.Glass
		root.BackgroundTransparency = s.GlassTransparency
		edge.Transparency = s.EdgeTransparency
		corner.CornerRadius = UDim.new(0, s.Radius)
		local width = box.w - 2 * s.Pad
		local foot = math.max(0, layout.footer - s.Gap)
		local top, h, footTop = HudControlRules.body(box.h, s.Pad, 1, s.Target, s.Gap, foot)
		header.Position = UDim2.fromOffset(s.Pad, s.Pad)
		header.Size = UDim2.fromOffset(width, s.Target)
		body.Position = UDim2.fromOffset(s.Pad, top)
		body.Size = UDim2.fromOffset(width + body.ScrollBarThickness, h)
		body.CanvasSize = UDim2.fromOffset(0, layout.body)
		footer.Position = UDim2.fromOffset(s.Pad, footTop)
		footer.Size = UDim2.fromOffset(width, foot)
		render(current, layout)
		if opts.visible ~= nil then
			opts.visible(true, Fusion.peek(compact))
		end
		if not root.Visible then
			root.Visible = true
			if not opts.side then
				HudModal.shared().hold(opts.name, true)
				HudFocus.enter(root, opts.invoker, back, nil)
			end
		end
	end
	table.insert(life, HudHost.claim(opts.name, measure, apply))
	local function show(nextPage: Sheet.Page?)
		if page == nil and nextPage == nil then
			return
		end
		if nextPage ~= nil then
			if page == nil then
				anchor = HudLayout.anchor()
			end
			if page == nil or page.header.title ~= nextPage.header.title then
				body.CanvasPosition = Vector2.zero
			end
			heading:set(nextPage.header)
		end
		page = nextPage
		HudHost.flush()
	end
	return {
		show = show,
		button = function(action: Sheet.Action)
			return buttons[action]
		end,
		root = root,
		body = body,
		destroy = function()
			apply(nil)
			Fusion.doCleanup(life)
		end,
	}
end
return table.freeze(Surface)
