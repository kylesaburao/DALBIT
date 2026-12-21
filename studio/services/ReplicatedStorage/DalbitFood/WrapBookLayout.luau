--!strict
-- Two-column wrap book in screen pixels. The book sizes its illustrations to
-- show whole rows on entry. Only the public captions take part in measurement.
local Page = require("./DiningPage")
local Layout = {}
export type Grid = {
	width: number,
	height: number,
	pitch: number,
	art: number,
	gap: number,
	label: number,
	canvas: number,
	captions: { { string } },
}
type Measure = (string, number) -> number
type Metrics = { Gap: number, Support: number, Target: number }
local function lines(text: string, width: number, m: Metrics, measure: Measure): { string }
	local result: { string } = {}
	local current = ""
	for word in string.gmatch(text, "%S+") do
		local nextLine = if current == "" then word else current .. " " .. word
		if current ~= "" and measure(nextLine, m.Support) > width then
			table.insert(result, current)
			current = word
		else
			current = nextLine
		end
	end
	table.insert(result, current)
	return result
end
function Layout.grid(rows: { Page.Row }, width: number, height: number, m: Metrics, measure: Measure): Grid
	local gap = if height < 2 * m.Target + 3 * m.Gap then m.Gap / 2 else m.Gap
	local tile = math.floor((width - 3 * gap) / 2)
	local captions: { { string } } = {}
	local count = 1
	for _, row in rows do
		local words = lines(row.name, tile - 2 * gap, m, measure)
		count = math.max(count, #words)
		table.insert(captions, words)
	end
	local label = m.Support + gap
	local fixed = 3 * gap + label * count
	local usable = math.max(0, height - 2 * gap)
	local visible = math.max(1, math.floor((usable + gap) / (fixed + m.Target + gap)))
	local size = math.floor((usable + gap) / visible) - gap
	local art = math.max(1, math.min(tile - 2 * gap, 2 * m.Target, math.max(2 * m.Support, size - fixed)))
	local h = math.max(art + fixed, size)
	local pitch = h + gap
	return {
		width = tile,
		height = h,
		pitch = pitch,
		art = art,
		gap = gap,
		label = label,
		canvas = math.ceil(#rows / 2) * pitch + gap,
		captions = captions,
	}
end
function Layout.range(grid: Grid, offset: number, height: number): (number, number)
	local start = math.floor(offset / grid.pitch)
	local last = math.ceil((offset + height) / grid.pitch)
	return math.max(1, 2 * (start - 1) + 1), math.min(#grid.captions, 2 * (last + 1))
end
return table.freeze(Layout)
