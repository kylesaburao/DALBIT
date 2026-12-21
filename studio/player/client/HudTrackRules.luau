--!strict
-- Split a single row of tabs into whole, reachable groups. The selected
-- group determines the visible labels and the adjacent navigation targets.
local Metrics = require("./HudFontMetrics")
local Rules = {}
export type Style = { Action: number, Support: number, Target: number, Gap: number }
export type Cell = { x: number, w: number }
export type Group = { cells: { [number]: Cell }, previous: number?, following: number? }

function Rules.layout(labels: { string }, selected: number, width: number, style: Style): Group
	local sizes: { number } = {}
	local widest = 0
	local total = 0
	local gap = style.Gap
	for i, label in labels do
		local w = math.max(
			style.Target,
			math.ceil(Metrics.width(string.upper(label), math.max(style.Action, style.Support))) + 2 * gap
		)
		sizes[i] = w
		widest = math.max(widest, w)
		total += w + gap
	end
	local count = #labels
	local paged = total - gap > width
	local inset = if paged then style.Target + gap else 0
	local room = width - 2 * inset
	local first, last = 1, 0
	local used = 0
	for i, w in sizes do
		if i > first and used + gap + w > room then
			if selected < i then
				break
			end
			first = i
			used = 0
		end
		used += w + (if i > first then gap else 0)
		last = i
	end
	local cells: { [number]: Cell } = {}
	local even = (widest + gap) * count - gap <= width
	local n = last - first + 1
	local x = inset
	for i = first, last do
		local w = if even then (room + gap) / n - gap else sizes[i] + (room - used) / n
		cells[i] = { x = math.round(x), w = math.max(0, math.round(x + w) - math.round(x)) }
		x += w + gap
	end
	return {
		cells = cells,
		previous = if first > 1 then first - 1 else nil,
		following = if last < count then last + 1 else nil,
	}
end
return table.freeze(Rules)
