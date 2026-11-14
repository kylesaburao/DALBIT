--!strict
-- MixWaveLabels: the words inside one lane of the hall DJ panel's wave strip (brief 61 item 217; WaveStrip.dc.html): the hot
-- cue flags, the edge chips for cues outside the window (a drawn arrow and the numbers), the LOOP chip and the PAUSED or EMPTY tag. Roblox glue over
-- MixStripMarks, which decides every box (inside the lane, none over another); this copies a box to its label, so a label that
-- is not shown is Visible false (the HUD overlap gate counts every visible label) and none is ever parked off the lane. Every
-- word is HudText's, every look value Kit.Display's through HudLook.
--   MixWaveLabels.new(clip, make) -> Labels   clip: MixWaveLane's clip Frame, labels at its Layer.Labels;
--                                    make: { created } (each Instance made also goes in it, which MixWave destroys)
--   MixWaveLabels.update(labels, input, scale)   places the labels for MixStripMarks.Input (laneW and the lengths at scale 1)
--                                    at the panel's scale: a box moves only when its px change
--   MixWaveLabels.advance(textSize) -> number    the px per character of the strip's words at textSize at scale 1, from the
--                                    HUD face's measured advances (the input's `advance`)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixWaveLabels. Mirror of studio/player/client/MixWaveLabels.luau.
local HudIcons = require("./HudIcons")
local HudLook = require("./HudLook")
local HudText = require("./HudText")
local MixConfig = require("../DalbitMix/MixConfig")
local MixPanelText = require("./MixPanelText")
local MixStripConfig = require("../DalbitMix/MixStripConfig")
local MixStripMarks = require("../DalbitMix/MixStripMarks")
local MixWaveArrow = require("./MixWaveArrow")
local MixWaveLane = require("./MixWaveLane")

local Name, Chip, Words = HudLook.Name, MixStripConfig.Chip, MixStripConfig.Words
local LAYER = MixWaveLane.Layer.Labels
local CLEAR = 1 -- the status plate's fill when it shows no plate (EMPTY, or hidden)
local CORNER = 2 -- the LOOP chip's corner radius, px
local SQUARE, FULL = UDim.new(0, 0), UDim.new(0.5, 0) -- the status plate's corners

type Plate = { label: TextLabel, corner: UICorner, x: number, y: number, w: number, h: number, shown: boolean }
export type Labels = {
	flags: { Plate },
	before: Plate,
	after: Plate,
	arrows: { Frame }, -- the edge chips' drawn arrows (before, after), each a child of its chip
	pads: { UIPadding }, -- the edge chips' padding at the arrow's side (before, after)
	loop: Plate,
	status: Plate,
	ring: UIStroke, -- the status tag's ring (PAUSED)
	moon: Frame, -- the EMPTY crescent
	statusPad: UIPadding, -- the status plate's right padding (EMPTY's words stand off its edge)
	placed: MixStripMarks.Placed,
	masks: { before: number, after: number },
	word: string,
	scale: number,
	ringWidth: number,
}

local MixWaveLabels = {}

-- one label on a dark plate (a flag, a chip), shown by its box
local function plate(clip: Frame, created: { Instance }, text: string, filled: boolean, radius: number?): Plate
	local label: TextLabel = HudText.new("TextLabel", clip, { text = text, size = HudText.Size.Label })
	label.ZIndex = LAYER
	label.Visible = false
	if filled then
		label.BackgroundColor3 = HudLook.color(Name.PlateSolid)
		label.BackgroundTransparency = HudLook.number(Name.PlateSolidTransparency)
	end
	label.BorderSizePixel = 0
	local corner = HudLook.corner(label, if radius ~= nil then radius else CORNER)
	table.insert(created, label)
	return { label = label, corner = corner, x = 0, y = 0, w = 0, h = 0, shown = false }
end

-- A hot cue flag: a plate with Chip.FlagRadius corners on its far side from the lane's outer edge and square corners on it (a
-- UICorner rounds all four, so a square strip of the plate's colour, FlagRadius deep, covers the two on the outer edge).
local function flagPlate(clip: Frame, created: { Instance }, text: string, outerBottom: boolean): Plate
	local flag = plate(clip, created, text, true, Chip.FlagRadius)
	local square = Instance.new("Frame")
	square.BackgroundColor3 = flag.label.BackgroundColor3
	square.BackgroundTransparency = flag.label.BackgroundTransparency
	square.BorderSizePixel = 0
	square.AnchorPoint = Vector2.new(0, if outerBottom then 1 else 0)
	square.Position = UDim2.fromScale(0, if outerBottom then 1 else 0)
	square.Size = UDim2.new(1, 0, 0, Chip.FlagRadius)
	square.Parent = flag.label
	table.insert(created, square)
	return flag
end

function MixWaveLabels.new(clip: Frame, make: { created: { Instance } }, outerBottom: boolean): Labels
	local created = make.created
	local flags: { Plate } = {}
	for index = 1, MixConfig.HotCue.Count do
		flags[index] = flagPlate(clip, created, tostring(index), outerBottom)
	end
	local status = plate(clip, created, Words.Paused, false)
	-- PAUSED is a ring tag: a full-round dark plate with a 55% ring (the secondary words' share), shown with the word
	local ring = HudText.ring(status.label, HudText.RingRole.Rest)
	ring.Transparency = HudLook.number(Name.TextSecondaryTransparency)
	ring.Enabled = false
	table.insert(created, ring)
	status.label.TextXAlignment = Enum.TextXAlignment.Center
	status.label.BackgroundColor3 = HudLook.color(Name.PlateSolid)
	local statusPad = Instance.new("UIPadding")
	statusPad.Parent = status.label
	table.insert(created, statusPad)
	local moon = HudIcons.new(clip, HudIcons.Name.moon, { size = Chip.Crescent })
	moon.ZIndex = LAYER
	moon.Visible = false
	table.insert(created, moon)
	local before = plate(clip, created, "", true, Chip.FlagRadius)
	local after = plate(clip, created, "", true, Chip.FlagRadius)
	local led = HudLook.color(Name.Led)
	local arrows =
		{ MixWaveArrow.new(before.label, true, led, created), MixWaveArrow.new(after.label, false, led, created) }
	before.label.TextXAlignment, after.label.TextXAlignment = Enum.TextXAlignment.Right, Enum.TextXAlignment.Left
	local pads = { Instance.new("UIPadding"), Instance.new("UIPadding") }
	pads[1].Parent, pads[2].Parent = before.label, after.label
	table.insert(created, pads[1])
	table.insert(created, pads[2])
	return {
		flags = flags,
		before = before,
		after = after,
		arrows = arrows,
		pads = pads,
		loop = plate(clip, created, Words.Loop, true),
		status = status,
		ring = ring,
		moon = moon,
		statusPad = statusPad,
		placed = MixStripMarks.new(),
		masks = { before = 0, after = 0 },
		word = "",
		scale = 0,
		ringWidth = HudLook.number(Name.RingWidth),
	}
end

-- The px per character the strip's words take: the widest of them, in the HUD face.
function MixWaveLabels.advance(textSize: number): number
	local widest = 0
	for _, words in { Words.Loop, Words.Paused, Words.Empty, "1 2 3 4" } do
		widest = math.max(widest, MixPanelText.rowWidth(words, textSize) / #words)
	end
	return widest / textSize
end

-- Copies a rect (scale 1 lane px) to its plate: shown only where `visible`, written only where its px changed.
local function putRect(self: Labels, p: Plate, rx: number, ry: number, rw: number, rh: number, visible: boolean)
	if not visible then
		if p.shown then
			p.shown = false
			p.label.Visible = false
		end
		return
	end
	local s, ring = self.scale, self.ringWidth
	local x, y = math.floor((rx - ring) * s + 0.5), math.floor((ry - ring) * s + 0.5)
	local w, h = math.floor(rw * s + 0.5), math.floor(rh * s + 0.5)
	if x ~= p.x or y ~= p.y or w ~= p.w or h ~= p.h then
		p.x, p.y, p.w, p.h = x, y, w, h
		p.label.Position = UDim2.fromOffset(x, y)
		p.label.Size = UDim2.fromOffset(w, h)
	end
	if not p.shown then
		p.shown = true
		p.label.Visible = true
	end
end

local function put(self: Labels, p: Plate, box: MixStripMarks.Box)
	putRect(self, p, box.x, box.y, box.w, box.h, box.visible)
end

local function setWords(label: TextLabel, words: string)
	if label.Text ~= HudText.upper(words) then
		HudText.text(label, words)
	end
end

local function rescale(self: Labels, scale: number)
	self.scale = scale
	local all: { Plate } = { self.before, self.after, self.loop, self.status }
	for _, flag in self.flags do
		table.insert(all, flag)
	end
	for _, p in all do
		HudText.scale(p.label, scale)
		p.w, p.h = -1, -1 -- sized again
	end
	self.moon.Size = UDim2.fromOffset(Chip.Crescent * scale, Chip.Crescent * scale)
	-- the arrow at the chip's far end inside its padding, the numbers at the other side
	local pad = UDim.new(0, Chip.EdgePad * scale)
	self.pads[1].PaddingRight, self.pads[2].PaddingLeft = pad, pad
	for index, arrow in self.arrows do
		arrow.Size = MixWaveArrow.size(scale)
		arrow.AnchorPoint = Vector2.new(if index == 1 then 0 else 1, 0.5)
		arrow.Position = UDim2.new(if index == 1 then 0 else 1, (if index == 1 then 1 else -1) * pad.Offset, 0.5, 0)
	end
end

-- EMPTY: the crescent and the word after it, bare on the lane (no plate, no ring); PAUSED: the word on a full-round plate in a
-- ring.
local function updateStatus(self: Labels, box: MixStripMarks.Box, word: string)
	local status, label = self.status, self.status.label
	local empty = word == Words.Empty
	putRect(self, status, box.x, box.y, box.w, box.h, box.visible)
	self.ring.Enabled = box.visible and not empty
	local fill = if not box.visible or empty then CLEAR else HudLook.number(Name.PlateSolidTransparency)
	if label.BackgroundTransparency ~= fill then
		label.BackgroundTransparency = fill
	end
	local align = if empty then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center
	if label.TextXAlignment ~= align then
		label.TextXAlignment = align
	end
	local round = if empty then SQUARE else FULL
	if status.corner.CornerRadius ~= round then
		status.corner.CornerRadius = round
	end
	self.statusPad.PaddingRight = UDim.new(0, if empty then Chip.EmptyPad * self.scale else 0)
	if word ~= "" then
		setWords(label, word)
	end
	local show = box.visible and empty
	if self.moon.Visible ~= show then
		self.moon.Visible = show
	end
	if show then
		local ring = self.ringWidth
		self.moon.Position = UDim2.fromOffset(
			math.floor((box.x - ring + Chip.EmptyPad) * self.scale + 0.5),
			math.floor((box.y - ring + (box.h - Chip.Crescent) / 2) * self.scale + 0.5)
		)
	end
end

function MixWaveLabels.update(self: Labels, input: MixStripMarks.Input, scale: number)
	if scale ~= self.scale then
		rescale(self, scale)
	end
	local placed = self.placed
	MixStripMarks.place(placed, input)
	for index, flag in self.flags do
		put(self, flag, placed.flags[index])
	end
	put(self, self.before, placed.before)
	put(self, self.after, placed.after)
	if placed.before.mask ~= self.masks.before then
		self.masks.before = placed.before.mask
		setWords(self.before.label, MixStripMarks.edgeText(placed.before.mask))
	end
	if placed.after.mask ~= self.masks.after then
		self.masks.after = placed.after.mask
		setWords(self.after.label, MixStripMarks.edgeText(placed.after.mask))
	end
	put(self, self.loop, placed.loop)
	updateStatus(self, placed.status, placed.statusWord)
end

return table.freeze(MixWaveLabels)
