--!strict
-- MixWavePhase: the words and cells beside the hall DJ panel's wave strip lanes (brief 61 item 217; WaveStrip.dc.html): the
-- 21 phase meter cells with the open-end arrow of a pegged lead, the phase readout, each deck's tag (A a solid chip, B a ring)
-- and each deck's beats-to-next-phrase count (ringed from MixStripConfig.Phase.RingAt, dimmed while the deck is paused). Roblox
-- glue over MixStripPhase and MixStripState, which decide every value; the tag, count and readout labels are the panel's own
-- Text pieces (MixPanelView), decorated here once and written only when they change.
--   MixWavePhase.new(meter, slots, make) -> Phase   meter: the PhaseMeter Frame the cells go in; slots: { readout, tags, counts }
--                                    (labels by deck id; any may be nil); make: { created }
--   MixWavePhase.show(phase, state)  the cells, the arrow and the readout for a MixStripPhase.Phase
--   MixWavePhase.count(phase, id, count)   a deck's count for a MixStripState.Count
-- Every look value is Kit.Display's through HudLook, every text HudText's.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixWavePhase. Mirror of studio/player/client/MixWavePhase.luau.
local HudLook = require("./HudLook")
local HudText = require("./HudText")
local MixNames = require("../DalbitMix/MixNames")
local MixStripConfig = require("../DalbitMix/MixStripConfig")
local MixStripPhase = require("../DalbitMix/MixStripPhase")
local MixStripState = require("../DalbitMix/MixStripState")

local Name, Cfg, Words = HudLook.Name, MixStripConfig.Phase, MixStripConfig.Words
local Deck = MixNames.Deck
local Ink = MixStripPhase.Ink
local CELL_RADIUS = 2 -- a phase cell's corners, px
local CELL_ALPHA = table.freeze({
	[Ink.Lit] = 0,
	[Ink.Centre] = HudLook.number(Name.RingTransparency),
	[Ink.Off] = HudLook.number(Name.TextDisabledTransparency),
})

export type Slots = {
	readout: TextLabel?,
	tags: { [string]: TextLabel },
	counts: { [string]: TextLabel },
}
type Counted = { label: TextLabel, ring: UIStroke, ringed: boolean, frozen: boolean }
export type Phase = {
	cells: { Frame },
	inks: { string }, -- each cell's ink as drawn
	arrow: TextLabel,
	readout: TextLabel?,
	counts: { [string]: Counted },
	arrowOn: string?, -- the pegged arrow's words as shown, nil hidden
}

local MixWavePhase = {}

-- A deck's tag: A a solid chip with dark words, B a ring with lit words. What it adds to the label goes in `created`.
local function decorated(label: TextLabel, solid: boolean, created: { Instance })
	table.insert(created, HudLook.corner(label, MixStripConfig.Chip.Radius))
	if solid then
		label.BackgroundColor3 = HudLook.color(Name.Led)
		label.BackgroundTransparency = 0
		HudText.role(label, HudText.Role.Inverted)
	else
		table.insert(created, HudText.ring(label, HudText.RingRole.Lit))
	end
end

-- A layout writes a label's own words again (MixPanelView's fit), so the words are compared with the label's, not with the last
-- ones this wrote.
local function setWords(label: TextLabel, words: string)
	if label.Text ~= HudText.upper(words) then
		HudText.text(label, words)
	end
end

function MixWavePhase.new(meter: Frame, slots: Slots, make: { created: { Instance } }): Phase
	local count, gap = Cfg.Cells, MixStripConfig.Seam
	local cells: { Frame } = {}
	local inks: { string } = {}
	for i = 1, count do
		local cell = Instance.new("Frame")
		cell.BackgroundColor3 = HudLook.color(Name.Led)
		cell.BackgroundTransparency = CELL_ALPHA[Ink.Off]
		cell.BorderSizePixel = 0
		cell.Position = UDim2.new((i - 1) / count, (i - 1) * gap / count, 0, 0)
		cell.Size = UDim2.new(1 / count, -(count - 1) * gap / count, 1, 0)
		HudLook.corner(cell, CELL_RADIUS)
		cell.Parent = meter
		table.insert(make.created, cell)
		cells[i], inks[i] = cell, Ink.Off
	end
	local arrow: TextLabel = HudText.new(
		"TextLabel",
		meter,
		{ text = Words.ArrowAfter, size = HudText.Size.Label, role = HudText.Role.Inverted }
	)
	arrow.Size = UDim2.fromScale(1 / count, 1)
	arrow.ZIndex = 2
	arrow.Visible = false
	table.insert(make.created, arrow)
	local counts: { [string]: Counted } = {}
	for id, label in slots.counts do
		local ring = HudText.ring(label, HudText.RingRole.Lit)
		ring.Enabled = false
		table.insert(make.created, ring)
		table.insert(make.created, HudLook.corner(label, MixStripConfig.Chip.Radius))
		counts[id] = { label = label, ring = ring, ringed = false, frozen = false }
	end
	for id, label in slots.tags do
		decorated(label, id == Deck.A, make.created)
	end
	return { cells = cells, inks = inks, arrow = arrow, readout = slots.readout, counts = counts, arrowOn = nil }
end

function MixWavePhase.show(self: Phase, phase: MixStripPhase.Phase)
	for index, cell in self.cells do
		local ink = MixStripPhase.cellInk(phase, index)
		if ink ~= self.inks[index] then
			self.inks[index] = ink
			cell.BackgroundTransparency = CELL_ALPHA[ink]
		end
	end
	local arrowOn: string? = nil
	if phase.pegged and phase.lead ~= nil then
		arrowOn = if phase.lead == Deck.A then Words.ArrowBefore else Words.ArrowAfter
	end
	if arrowOn ~= self.arrowOn then
		self.arrowOn = arrowOn
		self.arrow.Visible = arrowOn ~= nil
		if arrowOn ~= nil then
			HudText.text(self.arrow, arrowOn)
			local atA = arrowOn == Words.ArrowBefore
			self.arrow.Position = UDim2.fromScale(if atA then 0 else 1 - 1 / Cfg.Cells, 0)
		end
	end
	local readout = self.readout
	if readout ~= nil then
		setWords(readout, phase.text)
	end
end

function MixWavePhase.count(self: Phase, id: string, count: MixStripState.Count)
	local shown = self.counts[id]
	if shown == nil then
		return
	end
	setWords(shown.label, count.text)
	if count.ringed ~= shown.ringed then
		shown.ringed = count.ringed
		shown.ring.Enabled = count.ringed
	end
	if count.frozen ~= shown.frozen then
		shown.frozen = count.frozen
		HudText.role(shown.label, if count.frozen then HudText.Role.Secondary else HudText.Role.Primary)
	end
end

return table.freeze(MixWavePhase)
