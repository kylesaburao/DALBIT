--!strict
-- Social sheet content, in reading order. Each row is divided into equal cells
-- unless a cell requests multiple shares. Only the body scrolls.
local Names = require("./HudNames")
local Types = require("./HudTypes")
local HudFontMetrics = require("./HudFontMetrics")
local Layout = require("./HudLayout")

local Sheet = {}
export type Cell = {
	focus: boolean?,
	typed: boolean?,
	tile: boolean?,
	wallet: { figure: string?, nextGoal: string?, balance: number, mission: Types.ButtonSpec?, progress: number? }?,
	card: { key: string, name: string, amount: Types.AmountSpec?, tag: string?, onActivated: () -> () }?,
	button: Types.ButtonSpec?,
	label: Types.TextSpec?,
	amount: Types.AmountSpec?,
	slider: Types.SliderSpec?,
	art: string?,
	shares: number?,
}
export type Row = { cells: { Cell }, targets: number?, reading: boolean? }
export type Tabs = { labels: { string }, selected: number, pick: (number) -> () }
export type Page = {
	review: boolean?,
	innerScroll: boolean?,
	lead: Cell?,
	header: Types.HeaderSpec,
	tabs: Tabs?,
	rows: { Row },
	footer: { Row },
	wide: boolean?,
}
export type Metrics = { ControlRadius: number?, Meta: number?, Inner: number, Target: number, Gap: number, Pad: number }
export type Box = { x: number, y: number, w: number, h: number }
export type Plan = { body: number, footer: number, width: number, height: number, minimum: Layout.Minimum }

function Sheet.page(title: string, parent: string?, back: (() -> ())?): Page
	return { header = { title = title, parent = parent, back = back }, rows = {}, footer = {} }
end
function Sheet.button(text: string, press: () -> (), role: Names.Role?, enabled: boolean?): Cell
	return {
		button = {
			text = text,
			onActivated = press,
			role = role or Names.Role.Secondary,
			state = if enabled == false then Names.ButtonState.Unavailable else Names.ButtonState.Rest,
		},
	}
end
function Sheet.label(text: string, tier: Names.Tier?, right: boolean?): Cell
	return {
		label = {
			text = text,
			tier = tier or Names.Tier.Value,
			align = if right then Names.Align.Right else Names.Align.Left,
		},
	}
end
function Sheet.fact(page: Page, name: string, value: string)
	table.insert(
		page.rows,
		{ cells = { Sheet.label(name, Names.Tier.Meta), Sheet.label(value, Names.Tier.Value, true) } }
	)
end
function Sheet.grid(rows: { Row }, cells: { Cell }, columns: number)
	for i = 1, #cells, columns do
		local row: Row = { cells = {} }
		for j = i, math.min(#cells, i + columns - 1) do
			table.insert(row.cells, cells[j])
		end
		table.insert(rows, row)
	end
end
function Sheet.layout(rows: { Row }, m: Metrics, width: number, place: ((Cell, Box) -> ())?): number
	local y = 0
	for _, row in rows do
		-- Adjacent lines of the review are read-only. Interactive rows
		-- always keep their full target and gap.
		local h = if row.reading then (m.Meta or m.Target) + 2 else math.round(m.Target * (row.targets or 1))
		if row.cells[1] ~= nil and row.cells[1].card ~= nil and m.ControlRadius ~= nil then
			h = 2 * m.Target + (if m.Pad <= 2 * m.Gap then -m.ControlRadius else m.ControlRadius)
		end
		local total = 0
		for _, cell in row.cells do
			total += cell.shares or 1
		end
		local used = 0
		for _, cell in row.cells do
			local x = math.round((width + m.Gap) * used / total)
			used += cell.shares or 1
			local edge = math.round((width + m.Gap) * used / total) - m.Gap
			if place ~= nil then
				place(cell, { x = x, y = y, w = edge - x, h = h })
			end
		end
		y += h + (if row.reading then 0 else m.Gap)
	end
	return math.max(0, y - (if #rows > 0 and rows[#rows].reading then 0 else m.Gap))
end
-- The home board gives the wallet 45 percent of the content width.
local WALLET_SHARE = 0.45
function Sheet.body(page: Page, m: Metrics, width: number, place: ((Cell, Box) -> ())?): number
	local lead = page.lead
	if lead == nil then
		return Sheet.layout(page.rows, m, width, place)
	end
	local compact = m.Pad <= 2 * m.Gap
	local gutter = m.Pad - m.Gap / 2
	local w = math.floor((width - gutter) * WALLET_SHARE)
	local x = w + gutter
	if lead.art ~= nil then
		local h = math.max(
			2 * m.Target,
			Sheet.layout(
				page.rows,
				m,
				width - x,
				if place == nil
					then nil
					else function(cell, box)
						box.x += x
						place(cell, box)
					end
			)
		)
		if place ~= nil then
			place(lead, { x = 0, y = 0, w = w, h = h })
		end
		return h
	end
	local h = if compact then 200 else 284
	local n = #page.rows
	if place ~= nil then
		place(lead, { x = 0, y = 0, w = w, h = h })
		for i, row in page.rows do
			local y = math.round((h + m.Gap) * (i - 1) / n)
			local edge = math.round((h + m.Gap) * i / n) - m.Gap
			local cols = #row.cells
			for j, cell in row.cells do
				local left = math.round((width - x + m.Gap) * (j - 1) / cols)
				local right = math.round((width - x + m.Gap) * j / cols) - m.Gap
				place(cell, { x = x + left, y = y, w = right - left, h = edge - y })
			end
		end
	end
	return h
end
-- A compact two-column directory and catalogue can use the gap
-- between the thumbstick and jump button at full height.
function Sheet.right(page: Page, screen: Layout.PanelScreen, right: number, m: Metrics): number
	local jump, stick = screen.movement.Jump, screen.movement.Stick
	if
		jump ~= nil
		and stick ~= nil
		and page.wide
		and not page.review
		and screen.w > screen.h
		and screen.chat == nil
	then
		local edge = math.min(right, jump.x - m.Gap)
		if edge - (stick.x + stick.w + m.Gap) >= 232 + 2 * m.Pad then
			return edge
		end
	end
	return right
end
function Sheet.plan(page: Page, m: Metrics): Plan
	local body = Sheet.body(page, m, m.Inner, nil)
	local footer = Sheet.layout(page.footer, m, m.Inner, nil)
	local fixed = 2 * m.Pad + (if page.tabs ~= nil then 2 else 1) * (m.Target + m.Gap)
	if footer > 0 then
		fixed += footer + m.Gap
	end
	return {
		body = body,
		footer = footer,
		width = if page.lead ~= nil and page.lead.wallet ~= nil
			then (if m.Pad <= 2 * m.Gap then 548 else 680)
			else m.Inner + 2 * m.Pad + (if page.wide then m.Inner / 2 else 0),
		height = fixed + body,
		minimum = {
			w = 4 * m.Target + 2 * m.Pad,
			h = 2 * m.Pad + m.Target + m.Gap + math.min(body, m.Target),
		},
	}
end
-- Keep a target-height scroll window on short landscapes. Move the first
-- actions into reading order until the remaining pinned controls fit.
function Sheet.fit(page: Page, m: Metrics, height: number, width: number): Page
	local fixed = 2 * m.Pad + m.Target + m.Gap + math.min(m.Target, Sheet.body(page, m, width, nil))
	local out = table.clone(page)
	out.rows = table.clone(page.rows)
	if page.innerScroll and #out.rows == 1 then
		local row = table.clone(out.rows[1])
		row.targets = math.max(1, math.min(row.targets or 1, (height - 2 * m.Pad - m.Target - m.Gap) / m.Target))
		out.rows[1] = row
	end
	if width - 2 * m.Pad < 2 * (4 * m.Target + m.Gap) then
		local rows: { Row } = {}
		for _, row in out.rows do
			if #row.cells > 1 and row.cells[1].card ~= nil then
				for _, cell in row.cells do
					table.insert(rows, { cells = { cell }, targets = row.targets })
				end
			else
				table.insert(rows, row)
			end
		end
		out.rows = rows
	end
	local tabs = page.tabs
	if page.lead ~= nil and page.lead.wallet ~= nil and width - 2 * m.Pad < 232 then
		out.lead = nil
		table.insert(
			out.rows,
			1,
			{ cells = { page.lead }, targets = (if m.Pad <= 2 * m.Gap then 200 else 284) / m.Target }
		)
	end
	if tabs ~= nil then
		if fixed + m.Target + m.Gap > height then
			out.tabs = nil
			local cells: { Cell } = {}
			for i, label in tabs.labels do
				table.insert(
					cells,
					Sheet.button(label, function()
						tabs.pick(i)
					end, if tabs.selected == i then Names.Role.Primary else Names.Role.Secondary)
				)
			end
			local list: { Row } = {}
			Sheet.grid(list, cells, 2)
			for _, row in out.rows do
				table.insert(list, row)
			end
			out.rows = list
		else
			fixed += m.Target + m.Gap
		end
	end
	if page.rows[1] ~= nil and page.rows[1].cells[1] ~= nil and page.rows[1].cells[1].card ~= nil then
		fixed += math.max(0, Sheet.layout({ page.rows[1] }, m, m.Inner, nil) - m.Target)
	end
	out.footer = table.clone(page.footer)
	if page.review then
		-- If chat or a smaller viewport crowds out the identifying text or the
		-- full review, keep Cancel available and withhold the spend action.
		local fits = Sheet.plan(page, m).height <= height
		Sheet.body(page, m, width - 2 * m.Pad, function(cell, box)
			if cell.label ~= nil and HudFontMetrics.width(cell.label.text, m.Meta or m.Target) + 1 > box.w then
				fits = false
			end
		end)
		if not fits and out.footer[1] ~= nil then
			out.footer = { { cells = { out.footer[1].cells[1] } } }
		end
	end
	while #out.footer > 0 and fixed + m.Gap + Sheet.layout(out.footer, m, m.Inner, nil) > height do
		table.insert(out.rows, table.remove(out.footer, 1) :: Row)
	end
	return out
end
-- Stable choices survive a rebuilt grid, including pagination and changes
-- in ownership. A confirmation's explicit safe choice always wins.
function Sheet.figureFit(
	figure: string,
	room: number,
	compact: boolean,
	meta: number,
	support: number,
	name: number,
	gap: number
): (number, number, number, boolean)
	local px = if compact then 28 else 40
	local unit = math.ceil(HudFontMetrics.width("MOON", support)) + 2
	local stacked = HudFontMetrics.width(figure, name) + unit + gap + 2 > room
	while px > meta and HudFontMetrics.width(figure, px) + (if stacked then 0 else unit + gap) + 2 > room do
		px -= 1
	end
	return px, math.ceil(HudFontMetrics.width(figure, px)) + 2, unit, stacked
end
function Sheet.choice(cell: Cell): string?
	if cell.card ~= nil then
		return cell.card.key
	end
	if cell.button ~= nil then
		return cell.button.text
	end
	if cell.slider ~= nil then
		return cell.slider.label
	end
	return nil
end
function Sheet.shortcut(menu: boolean, typing: boolean): boolean
	return not menu and not typing
end
return table.freeze(Sheet)
