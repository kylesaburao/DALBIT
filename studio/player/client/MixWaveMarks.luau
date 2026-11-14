--!strict
-- MixWaveMarks: the marks without words on one deck's wave strip lane and slim overview in the hall DJ panel (brief 61 items
-- 217 and 222; the WaveStrip board): on the lane's scrolling marks strip the loop region (Led at MixStripConfig.Line.LoopFill
-- between two Line.LoopEdge edges with Line.LoopCap bracket caps at its top and foot), the cue point (a Line.Hot notch on the
-- lane's outer edge) and each set hot cue (a Line.Hot line the lane's height); over the overview the cue line and a dot per
-- set hot cue. Their words (the hot cue flags, the LOOP chip) are MixWaveLabels', in lane space. Roblox glue over
-- MixWaveRules.laneMarks; the strip scrolls, so these move with the song. Every look value is Kit.Display's through HudLook or
-- MixStripConfig's, lengths along the lane scaled by the panel's scale.
--   MixWaveMarks.new(strip, created, layer, outerBottom) -> Marks   makes every mark once on the strip at ZIndex layer (each
--                                               Frame also goes in created, which MixWave destroys)
--   MixWaveMarks.size(marks, profile, scale)    the marks' lengths for a profile and panel scale
--   MixWaveMarks.update(marks, deck, duration)  moves and shows the marks for the deck's cue, loop and hot cues (nothing is
--                                               written while they hold); deck nil or duration 0 hides them
--   MixWaveMarks.newOverview(lane, created, layer) -> Over, MixWaveMarks.updateOverview(over, deck, duration)   the cue line
--                                               and hot cue dots over the deck's overview
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixWaveMarks. Mirror of studio/player/client/MixWaveMarks.luau.
local HudLook = require("./HudLook")
local MixConfig = require("../DalbitMix/MixConfig")
local MixStripConfig = require("../DalbitMix/MixStripConfig")
local MixWaveRules = require("../DalbitMix/MixWaveRules")

local Name, Look, Line = HudLook.Name, MixWaveRules.Look, MixStripConfig.Line
local OPAQUE, HALF = 0, 0.5

export type Over = { cue: Frame, dots: { Frame }, key: string? }
export type Marks = {
	loop: Frame,
	caps: { Frame }, -- the loop's four bracket caps
	cue: Frame,
	hots: { Frame },
	outerBottom: boolean,
	key: string?,
}
type Make = { strip: Frame, created: { Instance }, layer: number }

local MixWaveMarks = {}

local function mark(make: Make, parent: Instance, transparency: number): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = HudLook.color(Name.Led)
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	frame.ZIndex = make.layer
	frame.Visible = false
	frame.Parent = parent
	table.insert(make.created, frame)
	return frame
end

-- The loop region: its fill, two edges and four bracket caps (a top and a foot at each edge, reaching inward).
local function loopRegion(make: Make): (Frame, { Frame })
	local loop = mark(make, make.strip, 1 - Line.LoopFill)
	local caps: { Frame } = {}
	for _, side in { 0, 1 } do
		local edge = mark(make, loop, OPAQUE)
		edge.AnchorPoint = Vector2.new(side, 0)
		edge.Position = UDim2.fromScale(side, 0)
		edge.Size = UDim2.new(0, Line.LoopEdge, 1, 0)
		edge.Visible = true
		for _, foot in { 0, 1 } do
			local cap = mark(make, loop, OPAQUE)
			cap.AnchorPoint = Vector2.new(side, foot)
			cap.Position = UDim2.fromScale(side, foot)
			cap.Visible = true
			table.insert(caps, cap)
		end
	end
	return loop, caps
end

function MixWaveMarks.new(strip: Frame, created: { Instance }, layer: number, outerBottom: boolean): Marks
	local make: Make = { strip = strip, created = created, layer = layer }
	local cue = mark(make, strip, OPAQUE)
	cue.AnchorPoint = Vector2.new(HALF, if outerBottom then 1 else 0)
	local loop, caps = loopRegion(make)
	local marks: Marks = { loop = loop, caps = caps, cue = cue, hots = {}, outerBottom = outerBottom, key = nil }
	for index = 1, MixConfig.HotCue.Count do
		local line = mark(make, strip, OPAQUE)
		line.AnchorPoint = Vector2.new(HALF, 0)
		line.Size = UDim2.new(0, Line.Hot, 1, 0)
		marks.hots[index] = line
	end
	return marks
end

function MixWaveMarks.size(marks: Marks, profile: MixStripConfig.Profile, scale: number)
	marks.cue.Size = UDim2.fromOffset(Line.Hot, profile.CueNotch * scale)
	marks.cue.Position = UDim2.fromScale(0, if marks.outerBottom then 1 else 0)
	local cap = UDim2.fromOffset(Line.LoopCap * scale, Line.LoopEdge)
	for _, frame in marks.caps do
		frame.Size = cap
	end
end

-- a key of what the marks show, so a held picture writes nothing
local function keyOf(m: MixWaveRules.LaneMarks): string
	local parts = { tostring(m.cue) }
	local loop = m.loop
	table.insert(parts, if loop ~= nil then `{loop.x}:{loop.w}` else "")
	for _, hot in m.hots do
		table.insert(parts, `{hot.index}@{hot.x}`)
	end
	return table.concat(parts, ",")
end

local function hideAll(marks: Marks)
	marks.loop.Visible, marks.cue.Visible = false, false
	for _, line in marks.hots do
		line.Visible = false
	end
end

function MixWaveMarks.update(marks: Marks, deck: MixWaveRules.MarkDeck?, duration: number)
	if deck == nil or duration <= 0 then
		if marks.key ~= nil then
			marks.key = nil
			hideAll(marks)
		end
		return
	end
	local m = MixWaveRules.laneMarks(deck, duration)
	local key = keyOf(m)
	if key == marks.key then
		return
	end
	marks.key = key
	hideAll(marks)
	local cue, loop = m.cue, m.loop
	if cue ~= nil then
		marks.cue.Position = UDim2.fromScale(cue, if marks.outerBottom then 1 else 0)
		marks.cue.Visible = true
	end
	if loop ~= nil then
		marks.loop.Position = UDim2.fromScale(loop.x, 0)
		marks.loop.Size = UDim2.fromScale(loop.w, 1)
		marks.loop.Visible = true
	end
	for _, hot in m.hots do
		local line = marks.hots[hot.index]
		line.Position = UDim2.fromScale(hot.x, 0)
		line.Visible = true
	end
end

function MixWaveMarks.newOverview(lane: Frame, created: { Instance }, layer: number): Over
	local make: Make = { strip = lane, created = created, layer = layer }
	local cue = mark(make, lane, OPAQUE)
	cue.AnchorPoint = Vector2.new(HALF, 0)
	cue.Size = UDim2.new(0, Look.CuePixels, 1, 0)
	local over: Over = { cue = cue, dots = {}, key = nil }
	for index = 1, MixConfig.HotCue.Count do
		local dot = mark(make, lane, OPAQUE)
		dot.AnchorPoint = Vector2.new(HALF, 0)
		dot.Size = UDim2.fromOffset(Look.DotPixels, Look.DotPixels)
		over.dots[index] = dot
	end
	return over
end

function MixWaveMarks.updateOverview(over: Over, deck: MixWaveRules.MarkDeck?, duration: number)
	if deck == nil or duration <= 0 then
		if over.key ~= nil then
			over.key = nil
			over.cue.Visible = false
			for _, dot in over.dots do
				dot.Visible = false
			end
		end
		return
	end
	local m = MixWaveRules.laneMarks(deck, duration)
	local key = keyOf(m)
	if key == over.key then
		return
	end
	over.key = key
	local cue = m.cue
	over.cue.Visible = cue ~= nil
	if cue ~= nil then
		over.cue.Position = UDim2.fromScale(cue, 0)
	end
	for _, dot in over.dots do
		dot.Visible = false
	end
	for _, hot in m.hots do
		local dot = over.dots[hot.index]
		dot.Position = UDim2.fromScale(hot.x, 0)
		dot.Visible = true
	end
end

return table.freeze(MixWaveMarks)
