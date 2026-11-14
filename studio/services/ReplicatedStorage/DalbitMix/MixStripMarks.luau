--!strict
-- MixStripMarks: the worded marks inside one lane of the wave strip, pure (values passed in, no Roblox API; requires
-- MixConfig, MixStripAxis, MixStripConfig and MixStripState). Every one is a box in the lane's own space (px at scale 1 from
-- the lane's top left, inside its ring), so none rides the scrolling waveform and a mark that leaves the window is hidden,
-- never parked off the lane (HUD overlap gate): the hot cue flags (numbered, packed to the right of their lines in cue order
-- and flipped to a line's left at the lane's end, none over another), the edge chips (a hot cue outside the window joins the
-- chip on its side), the LOOP chip (centred in the loop's visible stretch; hidden where it would meet another mark or on a
-- lane too short for it) and the status tag (PAUSED, or EMPTY with the crescent, off the flags' edge and slid clear of every
-- other box). The outer edge is the lane's top for deck A and its bottom for deck B. Boxes are made once (new) and rewritten in
-- place by place, so a frame allocates nothing.
--   MixStripMarks.new() -> Placed
--   MixStripMarks.place(into, input)       rewrites `into`: every box's rect and visible, the edge chips' masks
--   MixStripMarks.edgeText(mask) -> string the edge chip's numbers for a bit mask of hot cue indices ("1 2"; the arrow is drawn)
-- Types: Box, Edge, Placed, Input. Tested by tests/mix_strip_marks.luau.
local MixConfig = require("./MixConfig")
local MixStripAxis = require("./MixStripAxis")
local MixStripConfig = require("./MixStripConfig")
local MixStripState = require("./MixStripState")

local Chip, Line, Words = MixStripConfig.Chip, MixStripConfig.Line, MixStripConfig.Words
local HOT = MixConfig.HotCue.Count
local LINE_HALF = Line.Hot / 2 -- a hot cue line's half width: its flag keeps FlagOffset from the line's left
local SLIDES = 8 -- boxes a slide can pass: every box in the lane, and one more

export type Box = { x: number, y: number, w: number, h: number, visible: boolean }
export type Edge = { x: number, y: number, w: number, h: number, visible: boolean, mask: number }
export type Placed = {
	flags: { Box }, -- by hot cue index
	cuesAt: { number }, -- each hot cue's line x in the lane (the window's), by index; scratch
	order: { number }, -- the visible flags' indices by x; scratch
	boxes: { Box }, -- every box a status tag or the LOOP chip must keep clear of; scratch
	before: Edge, -- the cues before the window (left)
	after: Edge, -- the cues after it (right)
	loop: Box, -- the LOOP chip
	status: Box,
	statusWord: string, -- Words.Paused, Words.Empty, or "" with the tag hidden
}
export type Input = {
	profile: MixStripConfig.Profile,
	laneW: number, -- the lane's outer width, px at scale 1
	ring: number, -- the lane's ring width (Kit.Display.RingWidth)
	outerBottom: boolean, -- the outer edge is the lane's bottom (deck B)
	pos: number, -- the deck's song position
	speed: number, -- MixStripAxis.speed
	duration: number,
	hotCues: { [number]: number },
	loop: { start: number, length: number }?,
	lane: MixStripState.Lane,
	textSize: number, -- the chips' text size, px at scale 1
	advance: number, -- Kit.Display.TextAdvanceEstimate
}

local MixStripMarks = {}

local function box(): Box
	return { x = 0, y = 0, w = 0, h = 0, visible = false }
end

function MixStripMarks.new(): Placed
	local flags: { Box } = {}
	local cuesAt: { number } = {}
	local order: { number } = {}
	for index = 1, HOT do
		flags[index] = box()
		cuesAt[index] = 0
		order[index] = index
	end
	local before: Edge = { x = 0, y = 0, w = 0, h = 0, visible = false, mask = 0 }
	local after: Edge = { x = 0, y = 0, w = 0, h = 0, visible = false, mask = 0 }
	local loop, status = box(), box()
	local boxes: { Box } = { before, after, loop }
	for _, flag in flags do
		table.insert(boxes, flag)
	end
	return {
		flags = flags,
		cuesAt = cuesAt,
		order = order,
		boxes = boxes,
		before = before,
		after = after,
		loop = loop,
		status = status,
		statusWord = "",
	}
end

local function bitOf(index: number): number
	return bit32.lshift(1, index - 1)
end

local function count(mask: number): number
	local n = 0
	for index = 1, HOT do
		if bit32.band(mask, bitOf(index)) ~= 0 then
			n += 1
		end
	end
	return n
end

function MixStripMarks.edgeText(mask: number): string
	local parts: { string } = {}
	for index = 1, HOT do
		if bit32.band(mask, bitOf(index)) ~= 0 then
			table.insert(parts, tostring(index))
		end
	end
	return table.concat(parts, " ")
end

local function setBox(b: Box, x: number, y: number, w: number, h: number, visible: boolean)
	b.x, b.y, b.w, b.h, b.visible = x, y, w, h, visible
end

local function meets(a: Box, b: Box): boolean
	return a.visible and b.visible and a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

-- a box's y at the lane's outer edge (its top, or its bottom for deck B) or at the other, `inset` in from the ring
local function edgeY(input: Input, h: number, outer: boolean, inset: number): number
	if input.outerBottom == outer then
		return input.profile.Lane - input.ring - inset - h
	end
	return input.ring + inset
end

-- A song time's x in the lane (px at scale 1): the strip scrolls inside the clip, inset by the ring, so a share of the clip's
-- width from the ring.
local function xOf(input: Input, time: number): number
	return input.ring + (input.laneW - 2 * input.ring) * MixStripAxis.laneShare(time, input.pos, input.speed)
end

local function chipWidth(input: Input, chars: number): number
	return math.ceil(chars * input.textSize * input.advance) + 2 * Chip.EdgePad
end

-- An edge chip: padding, the drawn arrow, a gap, then the numbers ("1 2": a digit and a space each, the last without one).
local function edgeWidth(input: Input, cues: number): number
	return chipWidth(input, 2 * cues - 1) + Chip.ArrowDepth + Chip.Gap
end

-- Each hot cue's line x; the cues outside the window become the edge chips' masks, the rest are given a flag to place.
local function readCues(input: Input, placed: Placed, left: number, right: number): number
	placed.before.mask, placed.after.mask = 0, 0
	local shown = 0
	for index = 1, HOT do
		local flag = placed.flags[index]
		flag.visible = false
		local at = input.hotCues[index]
		if at ~= nil and input.duration > 0 then
			local x = xOf(input, at)
			if x < left then
				placed.before.mask = bit32.bor(placed.before.mask, bitOf(index))
			elseif x > right then
				placed.after.mask = bit32.bor(placed.after.mask, bitOf(index))
			else
				placed.cuesAt[index] = x
				shown += 1
				placed.order[shown] = index
			end
		end
	end
	return shown
end

local function placeEdges(input: Input, placed: Placed, left: number, right: number)
	local before, after = placed.before, placed.after
	local w = if before.mask ~= 0 then edgeWidth(input, count(before.mask)) else 0
	setBox(before, left + Chip.EdgeInset, edgeY(input, Chip.EdgeH, true, Chip.EdgeInset), w, Chip.EdgeH, w > 0)
	w = if after.mask ~= 0 then edgeWidth(input, count(after.mask)) else 0
	setBox(after, right - Chip.EdgeInset - w, edgeY(input, Chip.EdgeH, true, Chip.EdgeInset), w, Chip.EdgeH, w > 0)
end

-- Flags at their lines' right in cue order, flipped to the line's left at the end of the room, then sorted by x and packed so
-- none meets another and all stay in [lo, hi].
local function placeFlags(input: Input, placed: Placed, shown: number, lo: number, hi: number)
	local order = placed.order
	for slot = 1, shown do
		local index = order[slot]
		local line = placed.cuesAt[index] - LINE_HALF
		local x = line + Chip.FlagOffset
		if x + Chip.FlagW > hi then
			x = line - Chip.FlagW + 1
		end
		local y = edgeY(input, Chip.FlagH, true, 0)
		setBox(placed.flags[index], math.clamp(x, lo, hi - Chip.FlagW), y, Chip.FlagW, Chip.FlagH, true)
	end
	for slot = 2, shown do
		local held, at = order[slot], slot - 1
		while at >= 1 and placed.flags[order[at]].x > placed.flags[held].x do
			order[at + 1] = order[at]
			at -= 1
		end
		order[at + 1] = held
	end
	for slot = 2, shown do
		local flag = placed.flags[order[slot]]
		flag.x = math.max(flag.x, placed.flags[order[slot - 1]].x + Chip.FlagW)
	end
	for slot = shown, 1, -1 do
		local flag = placed.flags[order[slot]]
		local limit = if slot == shown then hi else placed.flags[order[slot + 1]].x
		flag.x = math.min(flag.x, limit - Chip.FlagW)
	end
end

local function placeLoop(input: Input, placed: Placed, left: number, right: number)
	local chip = placed.loop
	chip.visible = false
	local loop = input.loop
	if not input.profile.LoopChip or loop == nil or input.duration <= 0 then
		return
	end
	local from = xOf(input, loop.start)
	local to = xOf(input, loop.start + loop.length)
	local a, b = math.max(from, left), math.min(to, right)
	local w = chipWidth(input, #Words.Loop)
	if b - a < w + 2 * Chip.EdgeInset then
		return
	end
	setBox(chip, (a + b) / 2 - w / 2, edgeY(input, Chip.EdgeH, true, Chip.EdgeInset), w, Chip.EdgeH, true)
	for _, other in placed.boxes do
		if other ~= chip and meets(chip, other) then
			chip.visible = false
			return
		end
	end
end

-- The status tag slid right past each box it meets, hidden when it would leave the lane.
local function placeStatus(input: Input, placed: Placed, left: number, right: number)
	local lane, status = input.lane, placed.status
	placed.statusWord = ""
	status.visible = false
	if not lane.empty and not lane.paused then
		return
	end
	local word = if lane.empty then Words.Empty else Words.Paused
	placed.statusWord = word
	if lane.empty then
		local h = input.profile.EmptyH
		local w = math.ceil(#word * input.textSize * input.advance) + 2 * Chip.EmptyPad + Chip.Crescent + Chip.EmptyGap
		setBox(status, (input.laneW - w) / 2, (input.profile.Lane - h) / 2, w, h, true)
		return
	end
	-- PAUSED: a ring tag, centred between the lane's edges, its words 2 ring widths and StatusPad in from each end
	local w = math.ceil(#word * input.textSize * input.advance) + 2 * (Chip.StatusPad + input.ring)
	local start = if placed.before.visible
		then placed.before.x + placed.before.w + Chip.Gap
		else left + Chip.StatusInset
	setBox(status, start, (input.profile.Lane - Chip.StatusH) / 2, w, Chip.StatusH, true)
	for _ = 1, SLIDES do
		local moved = false
		for _, other in placed.boxes do
			if meets(status, other) then
				status.x = other.x + other.w + Chip.Gap
				moved = true
			end
		end
		if not moved then
			break
		end
	end
	if status.x + w > right then
		status.visible = false
	end
end

function MixStripMarks.place(into: Placed, input: Input)
	local left, right = input.ring, input.laneW - input.ring
	if input.lane.empty then
		for _, other in into.boxes do
			other.visible = false
		end
		into.before.mask, into.after.mask = 0, 0
		placeStatus(input, into, left, right)
		return
	end
	local shown = readCues(input, into, left, right)
	placeEdges(input, into, left, right)
	local lo = if into.before.visible then into.before.x + into.before.w + Chip.Gap else left
	local hi = if into.after.visible then into.after.x - Chip.Gap else right
	placeFlags(input, into, shown, lo, hi)
	placeLoop(input, into, left, right)
	placeStatus(input, into, left, right)
end

return table.freeze(MixStripMarks)
