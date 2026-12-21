--!strict
-- Service windows. The feature owns actions and live controls, this plan owns their
-- order and wrapping. All distances are physical pixels. See tests/work_sheet.luau.
local Metrics = require("./HudFontMetrics")
local HudNames = require("./HudNames")
local HudTypes = require("./HudTypes")

local Regions = require("./HudRegions")
local Sheet = {}
export type Style = {
	Target: number,
	Pad: number,
	Gap: number,
	SectionGap: number,
	Action: number,
	Meta: number,
	Inner: number,
}
export type Action = HudTypes.ButtonSpec
export type Row = {
	summaries: { [Action]: string }?,
	tray: boolean?,
	owner: string?,
	label: string?,
	detail: string?,
	tier: HudNames.Tier?,
	keep: string?,
	amount: HudTypes.AmountSpec?,
	actions: { Action }?,
	columns: number?,
	section: boolean?,
	slot: string?,
	height: number?,
}
export type Page = { header: HudTypes.HeaderSpec, rows: { Row }, wide: boolean?, footer: { Action }? }
export type Cell = { fixed: boolean?, row: number, index: number?, x: number, y: number, w: number, h: number }
export type Plan = { cells: { Cell }, body: number, height: number, footer: number, minimum: number }
function Sheet.action(word: string, press: (() -> ())?, role: HudNames.Role?, lit: boolean?): Action
	return {
		text = word,
		role = role or HudNames.Role.Secondary,
		state = if press == nil
			then HudNames.ButtonState.Unavailable
			elseif lit then HudNames.ButtonState.Lit
			else HudNames.ButtonState.Rest,
		onActivated = press or function() end,
	}
end
function Sheet.page(title: string, tag: string?, dismiss: (() -> ())?, close: string?): Page
	return {
		header = {
			title = title,
			tag = tag,
			trailing = if dismiss ~= nil and close ~= nil
				then Sheet.action(close, dismiss, HudNames.Role.Tertiary)
				else nil,
		},
		rows = {},
	}
end
function Sheet.grid(page: Page, columns: number): { Action }
	local actions: { Action } = {}
	table.insert(page.rows, { actions = actions, columns = columns })
	return actions
end
function Sheet.categories(page: Page): (string, string, () -> ()) -> Action
	local actions = Sheet.grid(page, 2)
	local values: { [Action]: string } = {}
	page.rows[#page.rows].summaries = values
	return function(label: string, state: string, press: () -> ()): Action
		local action = Sheet.action(label, press, HudNames.Role.Tertiary)
		values[action] = state
		table.insert(actions, action)
		return action
	end
end
function Sheet.line(page: Page, label: string, detail: string?, tier: HudNames.Tier?)
	table.insert(page.rows, { label = label, detail = detail, tier = tier })
end
function Sheet.width(page: Page, s: Style, compact: boolean): number
	return (if page.wide and not compact then 2 * s.Inner + s.Gap else s.Inner) + 2 * s.Pad
end
local function columns(actions: { Action }, n: number, w: number, s: Style, summaries: { [Action]: string }?): number
	local need = s.Target
	for _, a in actions do
		local text = a.text or ""
		-- Leave room for the coin and formatted price on priced controls.
		local extra = if a.price ~= nil then s.Target + Metrics.width(tostring(a.price.value), s.Action) else 0
		if summaries then
			extra = Metrics.width(string.upper(summaries[a]), s.Action) + s.Action + 2 * s.Gap
		end
		need = math.max(need, math.ceil(Metrics.width(string.upper(text), s.Action)) + 2 * s.Gap + extra)
	end
	return math.max(1, math.min(n, math.floor((w + s.Gap) / (need + s.Gap))))
end
local function grid(
	cells: { Cell },
	i: number,
	actions: { Action },
	n: number,
	w: number,
	s: Style,
	y: number,
	summaries: { [Action]: string }?
): number
	local cols = columns(actions, n, w, s, summaries)
	for j in actions do
		local col = (j - 1) % cols
		local x = math.floor(col * (w + s.Gap) / cols)
		local right = math.floor((col + 1) * (w + s.Gap) / cols) - s.Gap
		table.insert(cells, {
			row = i,
			index = j,
			x = x,
			y = y + math.floor((j - 1) / cols) * (s.Target + s.Gap),
			w = right - x,
			h = s.Target,
		})
	end
	return math.ceil(#actions / cols) * (s.Target + s.Gap)
end
function Sheet.plan(page: Page, s: Style, width: number, available: number?): Plan
	local w = width - 2 * s.Pad
	local cells: { Cell } = {}
	local y = 0
	for i, row in page.rows do
		if row.section and y > 0 then
			y += s.SectionGap - s.Gap
		end
		if row.actions ~= nil then
			y += grid(cells, i, row.actions, row.columns or 1, w, s, y, row.summaries)
		else
			local h = row.height or (if row.tier == HudNames.Tier.Meta then s.Meta + s.Gap else s.Target)
			table.insert(cells, { row = i, x = 0, y = y, w = w, h = h })
			y += h + s.Gap
		end
	end
	local footer = 0
	local tail = page.footer
	if tail ~= nil then
		footer = grid(cells, 0, tail, #tail, w, s, 0, nil)
	end
	local fixed = 2 * s.Pad + s.Target + footer
	-- Keep the bartender’s tray above the finish methods when a full shelf row fits.
	local trayTop, trayBottom = math.huge, 0
	for _, cell in cells do
		if cell.row > 0 and page.rows[cell.row].tray then
			trayTop = math.min(trayTop, cell.y)
			trayBottom = math.max(trayBottom, cell.y + cell.h + s.Gap)
		end
	end
	local tray = trayBottom - trayTop
	if tray > 0 and available and fixed + tray + s.Target + s.Gap <= available then
		for _, cell in cells do
			if cell.row == 0 then
				cell.y += tray
			elseif page.rows[cell.row].tray then
				cell.y -= trayTop
				cell.fixed = true
			elseif cell.y >= trayBottom then
				cell.y -= tray
			end
		end
		fixed += tray
		y -= tray
		footer += tray
	end
	-- A wrapped footer may otherwise consume the whole short-screen viewport.
	if available and footer > 0 and fixed + math.min(y, s.Target + s.Gap) > available then
		for _, cell in cells do
			if cell.row == 0 then
				cell.y += y
			end
		end
		y += footer
		fixed -= footer
		footer = 0
	end
	local categoryFoot = 0
	-- Open a scrolling dashboard at the end of a complete category row.
	-- Keep the full canvas so every later group and the version remain reachable.
	if available and fixed + y > available then
		for _, cell in cells do
			local bottom = fixed + s.Gap + cell.y + cell.h
			if cell.row > 0 and page.rows[cell.row].summaries and bottom <= available then
				categoryFoot = bottom
			end
		end
	end
	return {
		cells = cells,
		body = math.max(0, y - s.Gap),
		height = if categoryFoot > 0 then categoryFoot else fixed + y,
		footer = footer,
		minimum = fixed + math.min(y, s.Target + s.Gap),
	}
end
function Sheet.side(
	screen: Regions.Screen,
	movement: { [string]: Regions.Rect },
	d: Regions.Spacing,
	page: Page,
	s: Style,
	right: number,
	minimum: number,
	priority: number
): (Regions.Claim?, Plan?)
	local area = Regions.area(screen, d)
	local gap = math.max(s.Gap, d.TargetSpacing, d.RowGap * screen.scale)
	local stick = movement.Stick
	local left = if stick and screen.w > screen.h then math.max(area.x, stick.x + stick.w + gap) else area.x
	local width = math.min(Sheet.width(page, s, screen.phone == true), right - left, area.x + area.w - left)
	if width < minimum then
		return nil, nil
	end
	local bottom = area.y + area.h
	for _, box in movement do
		if box.x < left + width + gap and box.x + box.w + gap > left then
			bottom = math.min(bottom, box.y - gap)
		end
	end
	local available = math.floor(bottom - area.y)
	local fitted = Sheet.plan(page, s, width, available)
	if fitted.minimum > available then
		return nil, nil
	end
	return {
		region = Regions.Region.LeftStack,
		startX = left,
		priority = priority,
		visible = true,
		size = { w = width, h = math.min(fitted.height, available) },
	},
		fitted
end
return table.freeze(Sheet)
