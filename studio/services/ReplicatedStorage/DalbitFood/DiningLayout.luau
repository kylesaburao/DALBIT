--!strict
-- DiningPage canvas in screen pixels. Every row owns its measured name and gloss.
-- The footer wraps as a unit before any button can lose its label.
local Page = require("./DiningPage")
local Layout = {}
export type Metrics = {
	Target: number,
	Gap: number,
	Pad: number,
	Name: number,
	Support: number?,
	Meta: number,
	Action: number,
	SectionGap: number,
	Feature: number,
}
export type Measure = (string, number) -> number
export type Box = { x: number, y: number, w: number, h: number }
export type Cell = Box & {
	line: number,
	nameSize: number,
	art: number,
	vertical: boolean,
	stack: boolean,
	action: number,
	detailWidth: number,
}
export type Plan = {
	rows: { Cell },
	actions: { Box },
	tabs: { Box },
	canvas: number,
	footer: number,
	tabWidth: number,
	scrollTabs: boolean?,
	scrollActions: boolean?,
	height: number,
	fixed: number,
	stepHeight: number?,
}
-- Use the full-height lane between touch controls when four controls and their gaps fit.
function Layout.menuRight(
	screen: { w: number, h: number, movement: { [string]: Box }, chat: Box? },
	right: number,
	m: Metrics
): number
	local jump, stick = screen.movement.Jump, screen.movement.Stick
	if jump ~= nil and stick ~= nil and screen.w > screen.h and screen.chat == nil then
		local edge = math.min(right, jump.x - m.Gap)
		local minimum = 4 * m.Target + 3 * m.Gap + 2 * m.Pad
		if edge - (stick.x + stick.w + m.Gap) >= minimum then
			return edge
		end
	end
	return right
end
-- Pin the exit independently of the page breadcrumb, scroll position and footer.
function Layout.menuHeader(width: number, m: Metrics, prompt: { w: number, h: number }): (number, Box)
	local x = width - prompt.w
	return x - m.Gap, { x = x, y = m.Target - prompt.h - m.Gap / 2, w = prompt.w, h = prompt.h }
end
-- All labels use measured advances. Pack contiguous actions before sharing spare width.
local function buttons(
	actions: { Page.Action },
	m: Metrics,
	width: number,
	measure: Measure,
	wrap: boolean,
	iconWidth: number?
): ({ Box }, number, number)
	local boxes: { Box } = {}
	local sum = 0
	for _, a in actions do
		local secondary = wrap and not a.primary and not a.danger
		local size = if secondary then m.Support or m.Action else m.Action
		local extra = if a.icon ~= nil then iconWidth or m.Target else 0
		local pad = if secondary and a.icon == nil then m.Gap else 2 * m.Gap
		local need = math.max(m.Target, math.ceil(measure(a.text, size)) + pad + extra)
		table.insert(boxes, { x = 0, y = 0, w = need, h = m.Target })
		sum += need + m.Gap
	end
	if #boxes == 0 then
		return boxes, 0, 0
	end
	sum -= m.Gap
	local first, y = 1, 0
	while first <= #boxes do
		local last, used = first, boxes[first].w
		while last < #boxes do
			local nextWidth = used + m.Gap + boxes[last + 1].w
			if wrap and nextWidth > width then
				break
			end
			last += 1
			used = nextWidth
		end
		local extra = math.max(0, width - used) / (last - first + 1)
		local x = 0
		for i = first, last do
			local b = boxes[i]
			b.x, b.y = x, y
			b.w = if wrap and i == last then width - x else b.w + extra
			x += b.w + m.Gap
		end
		first = last + 1
		y += m.Target + m.Gap
	end
	return boxes, y - m.Gap, math.max(width, sum)
end
local function cell(
	row: Page.Row,
	m: Metrics,
	width: number,
	measure: Measure,
	art: number,
	vertical: boolean,
	nameSize: number
): Cell
	local step = row.step
	local act = if row.action ~= nil
		then math.max(m.Target, math.ceil(measure(row.action.text, m.Action)) + 2 * m.Gap)
		else 0
	local room = width - (if act > 0 then act + m.Gap else 0)
	local name = measure(row.name, nameSize)
	local detail = measure(row.detail or "", m.Meta)
	if step ~= nil then
		local needed = 2 * (m.Target + m.Gap) + measure(step.count, m.Name)
		local space = room - m.SectionGap
		local caption = math.min(math.max(name, detail), space - m.Target)
		art = math.clamp(space - math.max(needed, caption), 0, art)
	elseif art > 0 and math.max(name, detail) + art + m.SectionGap > room then
		vertical = true
	end
	local stack = art > 0 or name + detail + m.Gap > room
	local lines = if stack and row.detail ~= nil then 2 else 1
	local words = math.max(m.Target, lines * (nameSize + m.Gap))
	if step ~= nil then
		words += m.Target + m.Gap
	end
	local height = if vertical then words + art + m.Gap else math.max(words, art)
	return {
		x = 0,
		y = 0,
		w = width,
		h = height,
		art = art,
		nameSize = nameSize,
		line = nameSize + m.Gap,
		vertical = vertical,
		stack = stack,
		action = act,
		detailWidth = if not stack and row.detail ~= nil then detail else 0,
	}
end
function Layout.plan(
	p: Page.Page,
	m: Metrics,
	width: number,
	compact: boolean,
	measure: Measure,
	iconWidth: number?,
	available: number?
): Plan
	local actions, footer = buttons(p.actions, m, width, measure, true, iconWidth)
	local tabs, tabHeight, tabWidth = buttons(p.tabs, m, width, measure, false)
	local fixed = 2 * m.Pad + m.Target + m.Gap
	if footer > 0 then
		fixed += footer + m.Gap
	end
	if tabHeight > 0 then
		fixed += tabHeight + m.Gap
	end
	local rows: { Cell } = {}
	width -= m.Gap -- clear the scrolling thumb
	local nameSize = if compact and p.grid then m.Support or m.Name else m.Name
	local half = (width - m.SectionGap) / 2
	local grid = p.grid == true
	for _, r in p.rows do
		if not compact and math.max(measure(r.name, nameSize), measure(r.detail or "", m.Meta)) > half then
			grid = false
		end
	end
	local FEATURE_COUNT = 5 -- One featured illustration beside four dishes on the dining board.
	local feature = grid and p.feature == true and not compact and #p.rows > 1
	local y = 0
	local tile = if compact then m.Target else 2 * m.Target
	if feature and available ~= nil then
		local sideCount = FEATURE_COUNT - 1
		tile = math.clamp(math.floor((available - fixed + m.Gap) / sideCount) - m.Gap, m.Target, tile)
	end
	-- A long caption occupies one full row without changing earlier pairs.
	local function fits(entry: Page.Row): boolean
		local caption = math.max(measure(entry.name, nameSize), measure(entry.detail or "", m.Meta))
		return caption + m.SectionGap + m.Target / 2 <= half
	end
	local i = 1
	while i <= #p.rows do
		local lead = feature and i == 1
		local side = feature and i > 1 and i <= FEATURE_COUNT
		local pair = grid
			and not lead
			and not side
			and i < #p.rows
			and (not compact or (fits(p.rows[i]) and fits(p.rows[i + 1])))
		local h = 0
		for column = 1, if pair then 2 else 1 do
			local row = p.rows[i]
			local w = if pair or lead or side then half else width
			local art = if row.art == nil
				then 0
				elseif lead or row.hero then math.min(w, if compact then 2 * m.Target else 5 * m.Target)
				else tile
			if compact and pair and row.art ~= nil then
				art = math.min(
					tile,
					w - m.SectionGap - math.max(measure(row.name, nameSize), measure(row.detail or "", m.Meta))
				)
			end
			local box = cell(row, m, w, measure, art, lead, nameSize)
			box.x = if side or column == 2 then half + m.SectionGap else 0
			box.y = y
			table.insert(rows, box)
			h = math.max(h, box.h)
			i += 1
		end
		if not lead then
			y += h + m.Gap
		end
		if side and (i > FEATURE_COUNT or i > #p.rows) then
			y = math.max(y, rows[1].h + m.Gap)
			rows[1].h = y - m.Gap
		end
	end
	local canvas = math.max(m.Target, y - m.Gap)
	return {
		rows = rows,
		actions = actions,
		tabs = tabs,
		canvas = canvas,
		footer = footer,
		tabWidth = tabWidth,
		height = canvas + fixed,
		fixed = fixed,
		stepHeight = if p.rows[1] ~= nil and p.rows[1].step ~= nil then rows[1].h else nil,
	}
end
function Layout.visible(rows: { Cell }, index: number, offset: number, height: number): boolean
	local box = rows[index]
	local before = rows[index - 1]
	local after = rows[index + 1]
	return (box.y + box.h >= offset or (after ~= nil and after.y + after.h >= offset))
		and (box.y <= offset + height or (before ~= nil and before.y <= offset + height))
end
-- Preserve full targets on short screens. Move the horizontal strip into the
-- scrolling content first. Only unpin the action row when even that is too tall.
function Layout.fit(plan: Plan, m: Metrics, available: number)
	if plan.fixed + m.Target > available and #plan.tabs > 0 then
		local delta = m.Target + m.Gap
		plan.scrollTabs = true
		plan.fixed -= delta
		plan.canvas += delta
		for _, entry in plan.rows do
			entry.y += delta
		end
	end
	if plan.fixed + (plan.stepHeight or m.Target) > available and plan.footer > 0 then
		local delta = plan.footer + m.Gap
		plan.scrollActions = true
		for _, box in plan.actions do
			box.y += plan.canvas + m.Gap
		end
		plan.fixed -= delta
		plan.canvas += delta
		plan.footer = 0
	end
end
return table.freeze(Layout)
