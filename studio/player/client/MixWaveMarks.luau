--!strict
-- MixWaveMarks: the marks on one deck's waveform lane in the hall DJ panel (brief 61 BC-DJ-6; the Main, Tablet and
-- PhoneCompact boards): the loop region (Led at MixWaveRules.Look.LoopFillTransparency between two lit TickPixels edges), the
-- cue point (CuePixels wide, CueShare of the lane tall, at its foot) and each set hot cue (a CuePixels line the lane's height
-- with its number on a dark square tag at its top, HotTagShare of the lane). Roblox glue over MixWaveRules.laneMarks; they
-- sit on MixWave's strip, so they scroll with the song. Every look value is Kit.Display's through HudLook or
-- MixWaveRules.Look's, every text HudText's.
--   MixWaveMarks.new(strip, created, layer) -> Marks   makes every mark once on the strip at ZIndex layer (each Frame
--                                               also goes in created, which MixWave destroys)
--   MixWaveMarks.newOverview(lane, created, layer) -> Over, MixWaveMarks.updateOverview(over, deck, duration)   the same
--                                               marks over the deck's overview (BC-DJ-20; the Main board): the cue a CuePixels
--                                               line its height, each set hot cue a DotPixels square at its top
--   MixWaveMarks.update(marks, deck, duration)  moves and shows the marks for the deck's cue, loop and hot cues (nothing is
--                                               written while they hold); deck nil or duration 0 hides them
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixWaveMarks. Mirror of studio/player/client/MixWaveMarks.luau.
local HudLook = require("./HudLook")
local HudText = require("./HudText")
local MixConfig = require("../DalbitMix/MixConfig")
local MixWaveRules = require("../DalbitMix/MixWaveRules")

local Name, Look = HudLook.Name, MixWaveRules.Look
local OPAQUE, HALF = 0, 0.5
local SQUARE = 1 -- a hot cue tag's aspect

export type Over = { cue: Frame, dots: { Frame }, key: string? }
export type Marks = { loop: Frame, cue: Frame, hots: { Frame }, tags: { Frame }, numbers: { TextLabel }, key: string? }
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

local function loopRegion(make: Make): Frame
	local loop = mark(make, make.strip, Look.LoopFillTransparency)
	for _, side in { 0, 1 } do
		local edge = mark(make, loop, OPAQUE)
		edge.AnchorPoint = Vector2.new(side, 0)
		edge.Position = UDim2.fromScale(side, 0)
		edge.Size = UDim2.new(0, Look.TickPixels, 1, 0)
		edge.Visible = true
	end
	return loop
end

local function hotTag(make: Make, index: number): (Frame, TextLabel)
	local tag = mark(make, make.strip, HudLook.number(Name.PlateSolidTransparency))
	tag.BackgroundColor3 = HudLook.color(Name.PlateSolid)
	tag.Size = UDim2.fromScale(1, Look.HotTagShare)
	local square = Instance.new("UIAspectRatioConstraint")
	square.AspectRatio = SQUARE
	square.DominantAxis = Enum.DominantAxis.Height
	square.Parent = tag
	local number: TextLabel = HudText.new("TextLabel", tag, {
		text = tostring(index),
		size = HudText.Size.Label,
		scaled = true,
	})
	number.Size = UDim2.fromScale(1, 1)
	return tag, number
end

function MixWaveMarks.new(strip: Frame, created: { Instance }, layer: number): Marks
	local make: Make = { strip = strip, created = created, layer = layer }
	local cue = mark(make, strip, OPAQUE)
	cue.AnchorPoint = Vector2.new(HALF, 1)
	cue.Size = UDim2.new(0, Look.CuePixels, Look.CueShare, 0)
	local marks: Marks = {
		loop = loopRegion(make),
		cue = cue,
		hots = {},
		tags = {},
		numbers = {},
		key = nil,
	}
	for index = 1, MixConfig.HotCue.Count do
		local line = mark(make, strip, OPAQUE)
		line.AnchorPoint = Vector2.new(HALF, 0)
		line.Size = UDim2.new(0, Look.CuePixels, 1, 0)
		local tag, number = hotTag(make, index)
		marks.hots[index], marks.tags[index], marks.numbers[index] = line, tag, number
	end
	return marks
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
	for index, line in marks.hots do
		line.Visible, marks.tags[index].Visible = false, false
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
		marks.cue.Position = UDim2.fromScale(cue, 1)
		marks.cue.Visible = true
	end
	if loop ~= nil then
		marks.loop.Position = UDim2.fromScale(loop.x, 0)
		marks.loop.Size = UDim2.fromScale(loop.w, 1)
		marks.loop.Visible = true
	end
	for _, hot in m.hots do
		local line, tag = marks.hots[hot.index], marks.tags[hot.index]
		line.Position = UDim2.fromScale(hot.x, 0)
		tag.Position = UDim2.new(hot.x, Look.CuePixels, 0, 0)
		line.Visible, tag.Visible = true, true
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
