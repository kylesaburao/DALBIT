--!strict
-- MixLayoutDeck: a deck's controls in the hall player DJ panel, the face and the TOOLS page that replaces part of it
-- (brief 61 items 213 to 216, 222 to 226; the boards WaveStrip, Main, Phone, PhoneDeck and PhoneCompact in
-- docs/detail-notes/61/dj-ui/). Pure numbers, no Roblox API; requires MixLayoutCtx, MixPanelNames and MixLayoutParts.
--   Full panel (a deck column w wide): the face is the hot cue pads 1 to 4 and TOOLS in one row of five equal slots, over
--     the pad grid by column, LOAD, CUE, PLAY then SYNC, LOOP, BRAKE. The page keeps the row's five slots and the grid's two
--     columns and swaps what is in them: JUMP BACK, SIZE, JUMP FORWARD, HALVE, DOUBLE over BACK (where LOAD stood), CUE, PLAY
--     then BRAKE length, KEY, QUANTIZE. The two jump pads are equal and narrow (a target and a unit, drawn as the strip's
--     arrows). A control's width is its words and a label's padding either side, never under a
--     target; the five slots share what is left equally, and the grid's right column takes what its words need.
--   Tabs (the cluster's grid and hot cue footprint): the face is LOAD, BRAKE, LOOP over CUE (two cells) and SYNC beside the
--     hot cue pads; the page is five columns across the same footprint, JUMP BACK, SIZE, JUMP FORWARD, HALVE, DOUBLE over CUE,
--     SYNC, BRAKE length, KEY, QUANTIZE, the columns sharing what is left equally. TOOLS is a header button there.
--   The screen, jog, tempo fader and PLAY stay where the face has them: only the row and the grid change.
--   addFullControls(ctx, id, x, rowY, w, gridY, cell)       the Full panel's row and grid; ctx.tools[id] picks the page
--   addTabsControls(ctx, id, x, y, cell, hot)               the Tabs cluster's grid and hot cue pads (hot: { x, w, columns, gap }
--                                                           from the profile); the page across their footprint
--   addToolsToggle(ctx, id, right, y, band) -> width        the header's TOOLS button, BACK while the page is open
--   fit(mins, total, gap, floor) -> widths                  widths no under their mins that fill total, the room shared equally;
--                                                           over-full, each shrinks toward floor in proportion to what it has over it
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLayoutDeck. Tested by tests/mix_layout_deck.luau.
local MixLayoutCtx = require("./MixLayoutCtx")
local MixLayoutParts = require("./MixLayoutParts")
local MixPanelNames = require("./MixPanelNames")

local DeckPart, Kind, Text, Tone = MixPanelNames.DeckPart, MixPanelNames.Kind, MixPanelNames.Text, MixPanelNames.Tone
local put, textWidth, chipWidth, deckName =
	MixLayoutCtx.put, MixLayoutCtx.textWidth, MixLayoutCtx.chipWidth, MixLayoutCtx.deckName
local addHotPads, addTransport = MixLayoutParts.addHotPads, MixLayoutParts.addTransport

type Ctx = MixLayoutCtx.Ctx
type Metrics = MixLayoutCtx.Metrics

-- the page's controls: the row of five, then the grid's two rows by column (full) or by row (tabs, five columns)
local PAGE_ROW: { string } =
	table.freeze({ DeckPart.JumpBack, DeckPart.Size, DeckPart.JumpFwd, DeckPart.Halve, DeckPart.Double })
local PAGE_FULL_LEFT: { string } = table.freeze({ DeckPart.Back, DeckPart.Cue, DeckPart.Play })
local PAGE_FULL_RIGHT: { string } = table.freeze({ DeckPart.BrakeLength, DeckPart.Key, DeckPart.Quantize })
local PAGE_TABS_BELOW: { string } =
	table.freeze({ DeckPart.Cue, DeckPart.Sync, DeckPart.BrakeLength, DeckPart.Key, DeckPart.Quantize })
-- the controls drawn as a small word over a value (a 12 px hint over a 14 px value), and each one's hint
local HINTS: { [string]: string } = table.freeze({
	[DeckPart.Size] = Text.SizeHint,
	[DeckPart.BrakeLength] = Text[DeckPart.Brake],
})

local MixLayoutDeck = {}

-- a control's least width: its words (a hint over a value: the wider) and a label's padding (one RowGap) either side, never
-- under a target
local function leastWidth(m: Metrics, part: string): number
	local words = textWidth(m, Text[part], if HINTS[part] ~= nil then m.valueSize else m.textSize)
	if HINTS[part] ~= nil then
		words = math.max(words, textWidth(m, HINTS[part]))
	end
	return math.max(m.rowH, words + 2 * m.gap)
end

local function columnLeast(m: Metrics, parts: { string }): number
	local least = m.rowH
	for _, part in parts do
		least = math.max(least, leastWidth(m, part))
	end
	return least
end

-- The page row's widths: the two jump pads equal and narrow (a target and a unit, the board's 48 px, or what the words
-- under them in `below` need), the other columns taking their words and sharing what is left (fit); over-full they shrink
-- as fit does.
local function pageWidths(m: Metrics, mins: { number }, total: number, jumpW: number): { number }
	local rest = {}
	for index, least in mins do
		if PAGE_ROW[index] ~= DeckPart.JumpBack and PAGE_ROW[index] ~= DeckPart.JumpFwd then
			table.insert(rest, least)
		end
	end
	local shared = MixLayoutDeck.fit(rest, total - 2 * jumpW - 2 * m.gap, m.gap, m.rowH)
	local widths: { number } = {}
	local next = 1
	for index, part in PAGE_ROW do
		if part == DeckPart.JumpBack or part == DeckPart.JumpFwd then
			widths[index] = jumpW
		else
			widths[index] = shared[next]
			next += 1
		end
	end
	return widths
end

function MixLayoutDeck.fit(mins: { number }, total: number, gap: number, floor: number): { number }
	local count = #mins
	local sum, over = (count - 1) * gap, 0
	for _, least in mins do
		sum += least
		over += math.max(0, least - floor)
	end
	local widths: { number } = {}
	for index, least in mins do
		if sum <= total then
			widths[index] = least + (total - sum) / count
		elseif over > 0 then
			widths[index] = least - (sum - total) * math.max(0, least - floor) / over
		else
			widths[index] = least
		end
	end
	return widths
end

local function putControl(ctx: Ctx, id: string, part: string, x: number, y: number, w: number)
	local hint = HINTS[part]
	put(ctx, deckName(id, part), Kind.Button, x, y, w, ctx.m.rowH, {
		text = Text[part],
		hint = hint,
		tone = if hint ~= nil then Tone.Value else nil,
	})
end

-- a run of controls left to right from x at their widths; returns nothing
local function putRun(ctx: Ctx, id: string, parts: { string }, x: number, y: number, widths: { number })
	for index, part in parts do
		putControl(ctx, id, part, x, y, widths[index])
		x += widths[index] + ctx.m.gap
	end
end

local function rowMins(m: Metrics): { number }
	local mins: { number } = {}
	for _, part in PAGE_ROW do
		table.insert(mins, leastWidth(m, part))
	end
	return mins
end

-- The Full panel's row of five and its grid: the face, or (ctx.tools[id]) the TOOLS page.
function MixLayoutDeck.addFullControls(
	ctx: Ctx,
	id: string,
	x: number,
	rowY: number,
	w: number,
	gridY: number,
	cell: number
)
	local m = ctx.m
	local gridW = 2 * cell + m.gap
	if ctx.tools[id] ~= true then
		local slotW = (w - #PAGE_ROW * m.gap + m.gap) / #PAGE_ROW
		addHotPads(ctx, id, x, rowY, slotW, #PAGE_ROW)
		putControl(ctx, id, DeckPart.Tools, x + #MixPanelNames.PadParts * (slotW + m.gap), rowY, slotW)
		addTransport(ctx, id, MixPanelNames.TransportFull, x, gridY, cell, true)
		return
	end
	putRun(ctx, id, PAGE_ROW, x, rowY, pageWidths(m, rowMins(m), w, m.rowH + m.unit))
	-- the grid's right column takes what its words need, the left the rest
	local right = columnLeast(m, PAGE_FULL_RIGHT)
	local left = math.max(columnLeast(m, PAGE_FULL_LEFT), gridW - m.gap - right)
	for index, part in PAGE_FULL_LEFT do
		putControl(ctx, id, part, x, gridY + (index - 1) * (m.rowH + m.gap), left)
	end
	for index, part in PAGE_FULL_RIGHT do
		putControl(ctx, id, part, x + left + m.gap, gridY + (index - 1) * (m.rowH + m.gap), right)
	end
end

-- The Tabs cluster's grid and hot cue pads, or across their footprint the TOOLS page's two rows of five columns.
function MixLayoutDeck.addTabsControls(
	ctx: Ctx,
	id: string,
	grid: { x: number, y: number, cell: number },
	hot: { x: number, w: number, columns: number }
)
	local m = ctx.m
	if ctx.tools[id] ~= true then
		addTransport(ctx, id, MixPanelNames.TransportTabs, grid.x, grid.y, grid.cell, false)
		addHotPads(ctx, id, hot.x, grid.y, (hot.w - (hot.columns - 1) * m.gap) / hot.columns, hot.columns)
		return
	end
	local mins: { number } = {}
	for index, above in PAGE_ROW do
		table.insert(mins, math.max(leastWidth(m, above), leastWidth(m, PAGE_TABS_BELOW[index])))
	end
	local jumpW = m.rowH + m.unit
	for index, above in PAGE_ROW do
		if above == DeckPart.JumpBack or above == DeckPart.JumpFwd then
			jumpW = math.max(jumpW, mins[index]) -- the words under a jump pad fit its column
		end
	end
	local widths = pageWidths(m, mins, hot.x + hot.w - grid.x, jumpW)
	putRun(ctx, id, PAGE_ROW, grid.x, grid.y, widths)
	putRun(ctx, id, PAGE_TABS_BELOW, grid.x, grid.y + m.rowH + m.gap, widths)
end

-- The header's TOOLS button right-aligned to right, centred in band from y, as wide as the wider of TOOLS and BACK so it
-- does not change size as the page opens; returns its width.
function MixLayoutDeck.addToolsToggle(ctx: Ctx, id: string, right: number, y: number, band: number): number
	local m = ctx.m
	local w = math.max(chipWidth(m, Text[DeckPart.Tools]), chipWidth(m, Text[DeckPart.Back]))
	local open = ctx.tools[id] == true
	put(ctx, deckName(id, DeckPart.Tools), Kind.Button, right - w, y + (band - m.rowH) / 2, w, m.rowH, {
		text = if open then Text[DeckPart.Back] else Text[DeckPart.Tools],
	})
	return w
end

return table.freeze(MixLayoutDeck)
