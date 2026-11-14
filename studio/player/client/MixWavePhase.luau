--!strict
-- MixWavePhase: the words and cells beside the hall DJ panel's wave strip lanes (brief 61 item 217; WaveStrip.dc.html): the
-- 21 phase meter cells with the open-end arrow of a pegged lead (a drawn triangle in the zone of the deck that leads), the phase readout, each deck's tag (A a solid chip, B a ring)
-- and each deck's beats-to-next-phrase count (ringed from MixStripConfig.Phase.RingAt, dimmed while the deck is paused). Roblox
-- glue over MixStripPhase and MixStripState, which decide every value; the tag, count and readout labels are the panel's own
-- Text pieces (MixPanelView), decorated here once and written only when they change.
--   MixWavePhase.new(meter, slots, make) -> Phase   meter: the PhaseMeter Frame the cells go in; slots: { readout, tags, counts }
--                                    (labels by deck id; any may be nil); make: { created }
--   MixWavePhase.show(phase, state)  the cells, the arrow and the readout for a MixStripPhase.Phase
--   MixWavePhase.style(phase, scale) the arrows' size and place at the panel's scale (a change only)
--   MixWavePhase.count(phase, id, count)   a deck's count for a MixStripState.Count
-- Every look value is Kit.Display's through HudLook, every text HudText's.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixWavePhase. Mirror of studio/player/client/MixWavePhase.luau.
local HudLook = require("./HudLook")
local MixWaveArrow = require("./MixWaveArrow")
local HudText = require("./HudText")
local MixNames = require("../DalbitMix/MixNames")
local MixStripConfig = require("../DalbitMix/MixStripConfig")
local MixStripPhase = require("../DalbitMix/MixStripPhase")
local MixStripState = require("../DalbitMix/MixStripState")

local Name, Cfg = HudLook.Name, MixStripConfig.Phase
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
	arrows: { [string]: Frame }, -- by the deck that leads: its zone's arrow
	scale: number,
	readout: TextLabel?,
	counts: { [string]: Counted },
	arrowOn: string?, -- the deck whose arrow is shown, nil none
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
	meter.ClipsDescendants = false -- the arrows stand in the zones beside the cells
	local led = HudLook.color(Name.Led)
	local arrows = {
		[Deck.A] = MixWaveArrow.new(meter, true, led, make.created),
		[Deck.B] = MixWaveArrow.new(meter, false, led, make.created),
	}
	for _, arrow in arrows do
		arrow.Visible = false
	end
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
	return {
		cells = cells,
		inks = inks,
		arrows = arrows,
		scale = 0,
		readout = slots.readout,
		counts = counts,
		arrowOn = nil,
	}
end

function MixWavePhase.show(self: Phase, phase: MixStripPhase.Phase)
	for index, cell in self.cells do
		local ink = MixStripPhase.cellInk(phase, index)
		if ink ~= self.inks[index] then
			self.inks[index] = ink
			cell.BackgroundTransparency = CELL_ALPHA[ink]
		end
	end
	local arrowOn: string? = if phase.pegged then phase.lead else nil
	if arrowOn ~= self.arrowOn then
		self.arrowOn = arrowOn
		for id, arrow in self.arrows do
			arrow.Visible = id == arrowOn
		end
	end
	local readout = self.readout
	if readout ~= nil then
		setWords(readout, phase.text)
	end
end

-- Each arrow at the outer end of its deck's zone (the meter's side, Phase.Zone out), centred on the cells.
function MixWavePhase.style(self: Phase, scale: number)
	if scale == self.scale then
		return
	end
	self.scale = scale
	local zone = Cfg.Zone * scale
	for id, arrow in self.arrows do
		local atA = id == Deck.A
		arrow.Size = MixWaveArrow.size(scale)
		arrow.AnchorPoint = Vector2.new(if atA then 0 else 1, 0.5)
		arrow.Position = UDim2.new(if atA then 0 else 1, if atA then -zone else zone, 0.5, 0)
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
