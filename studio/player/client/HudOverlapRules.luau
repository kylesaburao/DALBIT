--!strict
-- The open screen's real layout as a pass or fail (docs/ops/ui-loop.md stage 4): the maths of the Studio gate
-- studio/gates/hud_overlap.luau, which walks a Play client's GUI and hands each visible leaf here as plain numbers.
-- Pure Luau, no Roblox API. Offline tests: studio/player/tests/hud_overlap.luau.
-- A leaf is an element a player reads or presses (a button, a text box, a label with words). Its box is its
-- AbsolutePosition and AbsoluteSize, cut to the window of every scroller it sits in (`clip`): a row scrolled out of
-- its list is not on screen, so a leaf whose cut box is empty is dropped. Three faults:
--   Overlap       two leaves' boxes intersect by more than TOLERANCE on both axes, unless one leaf holds the other
--                 (a leaf's `holder` chain names the leaves it sits inside)
--   OutsidePane   a leaf's box leaves its pane's (the nearest ancestor the gate finds marked as a pane, else the
--                 screen's root) by more than TOLERANCE on any side
--   TextOverflow  a text leaf whose words don't fit (`text.fits` false) or whose text bounds exceed its box by more
--                 than TOLERANCE
--   HudOverlapRules.TOLERANCE                  1 px, the only threshold: sub-pixel rounding of the engine's layout
--   HudOverlapRules.MAX_LISTED                 the fault lines a report names; a count covers the rest
--   HudOverlapRules.Fault.<k>                  the faults' kinds: Overlap, OutsidePane, TextOverflow
--   HudOverlapRules.cut(a, b) -> Rect?         the part of box `a` inside box `b`, nil when they share no area
--   HudOverlapRules.visibleBox(leaf) -> Rect?  the leaf's box cut to its `clip`, nil when nothing of it is on screen
--   HudOverlapRules.check(leaves, panes) -> { Finding }   every fault, in leaf order; `leaf.pane` indexes `panes`
--   HudOverlapRules.report(header, leaves, panes, findings) -> string   the header lines, then PASS, or FAIL with up
--                                              to MAX_LISTED findings, each naming its paths and boxes; FAIL too when
--                                              no leaf is on screen (an empty walk proves nothing)
-- Boxes are HudRegions.Rect (screen px from the top left), compared with HudRegions.overlaps and HudRegions.inside.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudOverlapRules. Mirror of studio/player/client/HudOverlapRules.luau.
local HudRegions = require("./HudRegions")

export type Rect = HudRegions.Rect
export type FaultKind = "Overlap" | "OutsidePane" | "TextOverflow"
-- a text leaf's fit: the engine's TextFits and the TextBounds it reports
export type TextFit = { fits: boolean, w: number, h: number }
export type Pane = { path: string, box: Rect }
export type Leaf = {
	path: string, -- the element's path from the walked root, for the report
	box: Rect,
	clip: Rect?, -- the window of the scrollers it sits in, nil outside any scroller
	holder: number?, -- the index of the nearest leaf it sits inside, nil when none
	pane: number, -- the index of its pane in `panes`
	text: TextFit?, -- nil for a leaf without words
}
export type Finding = { kind: FaultKind, leaf: number, other: number?, box: Rect, otherBox: Rect? }

local TOLERANCE = 1 -- px: the engine's layout rounds to sub-pixel positions, so a 1 px overlap or overhang is not a fault
local MAX_LISTED = 20 -- findings named per report: enough to find the elements at fault; the count covers the rest

local Fault: { Overlap: FaultKind, OutsidePane: FaultKind, TextOverflow: FaultKind } = table.freeze({
	Overlap = "Overlap" :: FaultKind,
	OutsidePane = "OutsidePane" :: FaultKind,
	TextOverflow = "TextOverflow" :: FaultKind,
})

local PASS, FAIL = "PASS", "FAIL"
local NONE = "-" -- a report field with no value
local NO_LEAVES = "  no leaves: the screen is not open, or the path names nothing"

local HudOverlapRules = {}

HudOverlapRules.TOLERANCE = TOLERANCE
HudOverlapRules.MAX_LISTED = MAX_LISTED
HudOverlapRules.Fault = Fault

function HudOverlapRules.cut(a: Rect, b: Rect): Rect?
	local x0, y0 = math.max(a.x, b.x), math.max(a.y, b.y)
	local x1, y1 = math.min(a.x + a.w, b.x + b.w), math.min(a.y + a.h, b.y + b.h)
	if x1 <= x0 or y1 <= y0 then
		return nil
	end
	return { x = x0, y = y0, w = x1 - x0, h = y1 - y0 }
end

function HudOverlapRules.visibleBox(leaf: Leaf): Rect?
	local clip = leaf.clip
	if clip == nil then
		return leaf.box
	end
	return HudOverlapRules.cut(leaf.box, clip)
end

-- whether leaf `inner` sits inside leaf `outer` (along `inner`'s holder chain)
local function holds(leaves: { Leaf }, outer: number, inner: number): boolean
	local at = leaves[inner].holder
	while at ~= nil do
		if at == outer then
			return true
		end
		at = leaves[at].holder
	end
	return false
end

local function grown(r: Rect, by: number): Rect
	return { x = r.x - by, y = r.y - by, w = r.w + 2 * by, h = r.h + 2 * by }
end

local function overflows(text: TextFit, box: Rect): boolean
	return not text.fits or text.w > box.w + TOLERANCE or text.h > box.h + TOLERANCE
end

function HudOverlapRules.check(leaves: { Leaf }, panes: { Pane }): { Finding }
	local findings: { Finding } = {}
	local shown: { [number]: Rect } = {}
	for i, leaf in leaves do
		local box = HudOverlapRules.visibleBox(leaf)
		if box ~= nil then
			shown[i] = box
		end
	end
	for i, leaf in leaves do
		local box = shown[i]
		if box ~= nil then
			for j = i + 1, #leaves do
				local other = shown[j]
				if
					other ~= nil
					and HudRegions.overlaps(box, other, -TOLERANCE)
					and not holds(leaves, i, j)
					and not holds(leaves, j, i)
				then
					table.insert(findings, { kind = Fault.Overlap, leaf = i, other = j, box = box, otherBox = other })
				end
			end
			local pane = panes[leaf.pane]
			if not HudRegions.inside(box, grown(pane.box, TOLERANCE)) then
				table.insert(findings, { kind = Fault.OutsidePane, leaf = i, box = box, otherBox = pane.box })
			end
			local text = leaf.text
			if text ~= nil and overflows(text, leaf.box) then
				local bounds = { x = leaf.box.x, y = leaf.box.y, w = text.w, h = text.h }
				table.insert(findings, { kind = Fault.TextOverflow, leaf = i, box = leaf.box, otherBox = bounds })
			end
		end
	end
	return findings
end

local function rect(r: Rect): string
	return string.format("[%.0f,%.0f %.0fx%.0f]", r.x, r.y, r.w, r.h)
end

local function line(leaves: { Leaf }, panes: { Pane }, f: Finding): string
	local leaf = leaves[f.leaf]
	local head = string.format("  %s %s %s", f.kind, leaf.path, rect(f.box))
	local otherBox = f.otherBox
	if otherBox == nil then
		return head
	end
	local other = f.other
	if f.kind == Fault.Overlap and other ~= nil then
		return string.format("%s  x  %s %s", head, leaves[other].path, rect(otherBox))
	end
	if f.kind == Fault.OutsidePane then
		return string.format("%s  outside pane  %s %s", head, panes[leaf.pane].path, rect(otherBox))
	end
	local text = leaf.text
	local fits = if text ~= nil then tostring(text.fits) else NONE
	return string.format("%s  text bounds %.0fx%.0f fits %s", head, otherBox.w, otherBox.h, fits)
end

function HudOverlapRules.report(header: { string }, leaves: { Leaf }, panes: { Pane }, findings: { Finding }): string
	local out = table.clone(header)
	for k = 1, math.min(#findings, MAX_LISTED) do
		table.insert(out, line(leaves, panes, findings[k]))
	end
	if #findings > MAX_LISTED then
		table.insert(out, string.format("  ... and %d more", #findings - MAX_LISTED))
	end
	local onScreen = 0
	for _, leaf in leaves do
		if HudOverlapRules.visibleBox(leaf) ~= nil then
			onScreen += 1
		end
	end
	if onScreen == 0 then
		table.insert(out, NO_LEAVES)
		table.insert(out, FAIL)
	else
		table.insert(out, if #findings == 0 then PASS else string.format("%s %d", FAIL, #findings))
	end
	return table.concat(out, "\n")
end

return table.freeze(HudOverlapRules)
