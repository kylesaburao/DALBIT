--!strict
-- MixHudView: MIX's strip drawn in the DECKS plate's MixSlot, in the house look (HudText, HudChips and the shift HUDs'
-- MoonLook rows at Kit.Display's spacing). One row each, top down: the beat ring; TAP (a chip with its key cap); the
-- row's pips; the last tap's offset; the drop ring and its word; CROWD and its bar; SET n/N. It draws what it is told:
-- the rules are MixHudRules', the clock and the taps are MixHud's.
--   MixHudView.new(slot, ui, scope) -> View   the strip under slot (hidden), its connections and instances the scope's
--   view.tap                the TAP chip's button (MixHud connects its presses)
--   view.show(shown)        the strip parented into its slot or out of it (the slot's section shows only while it has a child)
--   view.beat(share)        the beat ring's growth on the beat, share 0 to 1 (MixHudRules.beatPulse)
--   view.cue(share)         the drop ring's closing: nil hides it, else it is open by that share (MixHudRules.cueShare)
--   view.pips(states)       the pips' looks (MixHudRules.PipState each)
--   view.offset(words)      the offset row's words ("" empties it)
--   view.crowd(share)       the crowd bar's fill, 0 to 1
--   view.set(words)         the set row's words
-- Types: View. ModuleScript at ReplicatedStorage.DalbitPlayer.MixHudView. Mirror of
-- studio/player/client/MixHudView.luau in the project folder.
local MixConfig = require("../DalbitMix/MixConfig")
local MixHudConfig = require("../DalbitMix/MixHudConfig")
local MixHudRules = require("../DalbitMix/MixHudRules")
local HudChips = require("./HudChips")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local MoonLook = require("./MoonLook")
local Scope = require("../DalbitShared/Scope")
local WorkUi = require("./WorkUi")

export type View = {
	tap: TextButton,
	show: (shown: boolean) -> (),
	beat: (share: number) -> (),
	cue: (share: number?) -> (),
	pips: (states: { MixHudRules.PipState }) -> (),
	offset: (words: string) -> (),
	crowd: (share: number) -> (),
	set: (words: string) -> (),
}

local N = HudLook.Name
local Pip = MixHudRules.Pip
local ROLE, RING = HudText.Role, HudText.RingRole
local LEFT = Enum.TextXAlignment.Left

local MixHudView = {}

-- a round frame of diameter px with a ring in a ring role
local function disc(parent: Instance, px: number, role: string): (Frame, UIStroke)
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.BackgroundColor3 = HudLook.color(N.Led)
	f.BorderSizePixel = 0
	f.Size = UDim2.fromOffset(px, px)
	HudLook.corner(f)
	local ring = HudText.ring(f, role)
	f.Parent = parent
	return f, ring
end

-- a row h tall with its contents centred across it
local function centred(look: MoonLook.Look, parent: Instance, h: number): Frame
	local row = look.row(parent, h)
	local list = look.list(row, look.rowGap, true)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	return row
end

local function pipLooks(pip: Frame, ring: UIStroke, state: MixHudRules.PipState)
	local fill = 1
	local role: string = RING.Rest
	if state == Pip.On then
		fill, role = HudLook.number(N.RingLitTransparency), RING.Lit
	elseif state == Pip.Close then
		fill, role = HudLook.number(N.AccentFillTransparency), RING.Lit
	elseif state == Pip.Miss then
		role = RING.Disabled
	end
	pip.BackgroundTransparency = fill
	HudText.ringRole(ring, role)
end

function MixHudView.new(slot: Frame, ui: WorkUi.Ui, scope: Scope.Scope): View
	local look = ui.look
	local unit = look.rowGap
	local ringPx = MixHudConfig.Size.RingUnits * unit
	local pipPx = MixHudConfig.Size.PipUnits * unit
	local box = look.box(slot, look.rowGap)
	box.Parent = nil

	local beatRow = centred(look, box, ringPx * (1 + MixHudConfig.Beat.Grow))
	local beatRing = disc(beatRow, ringPx, RING.Lit)

	local tap = HudChips.chip(nil, {
		text = MixHudConfig.Words.Tap,
		kind = HudNames.ChipKind.Footer,
		key = MixHudConfig.Key,
	})
	look.place(tap.root, box)

	local pipRow = centred(look, box, pipPx)
	local pipFrames: { Frame } = {}
	local pipRings: { UIStroke } = {}
	for i = 1, MixConfig.Tap.RowTaps do
		pipFrames[i], pipRings[i] = disc(pipRow, pipPx, RING.Rest)
	end

	local offsetLabel = look.label(look.row(box, look.labelH), LEFT, ROLE.Primary, "")
	local cueRow = centred(look, box, ringPx)
	local cueRing = disc(cueRow, ringPx, RING.Lit)
	local dropLabel = HudText.new("TextLabel", cueRow, { text = MixHudConfig.Words.Drop, role = ROLE.Secondary })
	dropLabel.AutomaticSize = Enum.AutomaticSize.XY

	local crowdRow = look.row(box, look.labelH)
	look.list(crowdRow, look.rowGap, true)
	local crowdWord = HudText.new("TextLabel", crowdRow, { text = MixHudConfig.Words.Crowd, role = ROLE.Secondary })
	crowdWord.AutomaticSize = Enum.AutomaticSize.XY
	local barH = MixHudConfig.Size.BarUnits * unit
	local track = Instance.new("Frame")
	track.BackgroundTransparency = 1
	track.BorderSizePixel = 0
	track.Size = UDim2.new(1, 0, 0, barH)
	HudLook.corner(track)
	HudText.ring(track, RING.Rest)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = HudLook.color(N.Led)
	fill.BackgroundTransparency = HudLook.number(N.RingLitTransparency)
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	HudLook.corner(fill)
	fill.Parent = track
	track.Parent = crowdRow

	local setLabel = look.label(look.row(box, look.labelH), LEFT, ROLE.Secondary, "")

	local view: View = {
		tap = tap.root,
		show = function(shown: boolean)
			box.Parent = if shown then slot else nil
		end,
		beat = function(share: number)
			local px = ringPx * (1 + MixHudConfig.Beat.Grow * share)
			beatRing.Size = UDim2.fromOffset(px, px)
		end,
		cue = function(share: number?)
			cueRing.Visible = share ~= nil
			if share ~= nil then
				local px = ringPx * (MixHudConfig.Cue.MinShare + (1 - MixHudConfig.Cue.MinShare) * share)
				cueRing.Size = UDim2.fromOffset(px, px)
			end
		end,
		pips = function(states: { MixHudRules.PipState })
			for i, frame in pipFrames do
				pipLooks(frame, pipRings[i], states[i])
			end
		end,
		offset = function(words: string)
			HudText.text(offsetLabel, words)
		end,
		crowd = function(share: number)
			fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
		end,
		set = function(words: string)
			HudText.text(setLabel, words)
		end,
	}
	view.pips(MixHudRules.pips({}, MixConfig.Tap.RowTaps))
	scope:add(function()
		box:Destroy()
	end)
	return view
end

return MixHudView
