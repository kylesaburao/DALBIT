--!strict
-- MixPanelMake: makes each piece of the hall DJ panel once, by its laid out kind (MixPanelLayout's Entry): a knob (its glass
-- dial, ring inside its edge, mark on its turning swing, centre-click mark and Secondary label), a fader (its rail, its glass
-- cap ringed Lit inside its edge, and its centre mark),
-- a meter's cells, a graphic (a lane in a track well, a hairline rule), a button (its ring inside its edge, HudChips.ring; a
-- hot cue pad with MixPanelPads' inside, the DECKS disc with its turntable, EdgeIcons.Decks), a jog (MixPanelJog), a text
-- row on its tone's tier (MixPanelMake.RowText) in its alignment, or a plate (the panel's glass; an overlay, the Opaque plate; the tab track's
-- well). Roblox glue; every look value is Kit.Display's through HudLook, every text
-- HudText's. MixPanelView places and paints what it returns, and fits each text row's words to its row.
--   MixPanelMake.piece(name, entry, deps) -> Piece   deps: scope (a jog's), shown() (the panel shows), warn(reason) (once)
--   MixPanelMake.radii() -> MixPanelPieces.Radii     the corner radii MixPanelPieces.corner reads (Kit.Display's, scale 1)
--   MixPanelMake.tintArrow(piece, scale)             a jump pad's arrow sized at the scale, in its button's text colour
--   MixPanelMake.align(label, entry)                 a text row's alignment for its entry, set again on each layout
--   MixPanelMake.Child                               the named parts a control piece keeps (Dial, Rail, Handle)
--   MixPanelMake.RowText                             the text rows' tiers and fit (MixPanelText over MixPanelNames.Tone)
-- Types: Piece, Deps. ModuleScript at ReplicatedStorage.DalbitPlayer.MixPanelMake. Mirror of
-- studio/player/client/MixPanelMake.luau.
local EdgeIcons = require("./EdgeIcons")
local HudChips = require("./HudChips")
local HudIcons = require("./HudIcons")
local HudLook = require("./HudLook")
local HudText = require("./HudText")
local MixPanelClientConfig = require("../DalbitMix/MixPanelClientConfig")
local MixPanelFocus = require("./MixPanelFocus")
local MixPanelInputRules = require("../DalbitMix/MixPanelInputRules")
local MixWaveArrow = require("./MixWaveArrow")
local MixPanelJog = require("./MixPanelJog")
local MixPanelLayout = require("../DalbitMix/MixPanelLayout")
local MixPanelNames = require("../DalbitMix/MixPanelNames")
local MixPanelPads = require("./MixPanelPads")
local MixPanelStack = require("./MixPanelStack")
local MixPanelPieces = require("../DalbitMix/MixPanelPieces")
local MixPanelText = require("./MixPanelText")
local Scope = require("../DalbitShared/Scope")

local Element, Kind, Role = MixPanelNames.Element, MixPanelNames.Kind, MixPanelNames.Role
local Tone, Align = MixPanelNames.Tone, MixPanelNames.Align
local Surface = MixPanelPieces.Surface
local Name = HudLook.Name
local ringRole = HudText.RingRole
local PIECE_CHILD = table.freeze({ Dial = "Dial", Rail = "Rail", Handle = "Handle" }) -- the named parts a control piece keeps
local CLEAR = 1
local HALF = 0.5
local HANDLE_LAYER = 2 -- a fader's handle over its rail and centre mark
local ALIGN: { [string]: Enum.TextXAlignment } = table.freeze({
	[Align.Left] = Enum.TextXAlignment.Left,
	[Align.Right] = Enum.TextXAlignment.Right,
	[Align.Center] = Enum.TextXAlignment.Center,
})

export type Piece = {
	frame: GuiObject,
	ring: UIStroke?,
	mark: Frame?,
	swing: Frame?, -- a knob's clear dial-sized Frame that turns, carrying its mark about the dial's centre
	ghostSwing: Frame?, -- a knob's second swing, carrying the ghost stem (hidden until MixPanelView.setGhost)
	ghost: Frame?, -- a knob's ghost stem: the mark's own look at Look.KnobGhostTransparency
	handle: Frame?,
	rail: Frame?,
	label: TextLabel?,
	corner: UICorner?, -- a plate's or handle's corners, sized again on each layout as the scale changes
	jog: MixPanelJog.Jog?,
	focus: MixPanelFocus.Outline?, -- the focus outline, made the first time the piece takes the focus
	centre: Frame?, -- a fader's centre mark
	click: Frame?, -- a knob's centre-click mark
	pad: MixPanelPads.Pad?, -- a hot cue pad's words and clear line
	arrow: Frame?, -- a jump pad's drawn arrow (MixWaveArrow), in place of its words
	stack: MixPanelStack.Stack?, -- a two-line button's hint over its value (SIZE, the BRAKE length)
	tone: string?, -- a text row's tone when it was made (its size and role follow it)
	handleRing: UIStroke?, -- a fader handle's ring (its Lit ring, Disabled while the fader is unavailable)
}
export type Deps = { scope: Scope.Scope, shown: () -> boolean, warn: (string) -> () }

local ROW_TEXT = MixPanelText.new(Tone) -- each text row's tier by its tone, and its words' fit

local MixPanelMake = { Child = PIECE_CHILD, RowText = ROW_TEXT }

local function glass(frame: GuiObject)
	frame.BackgroundColor3 = HudLook.color(Name.Button)
	frame.BackgroundTransparency = HudLook.number(Name.ButtonTransparency)
	frame.BorderSizePixel = 0
end

function MixPanelMake.radii(): MixPanelPieces.Radii
	return {
		CornerRadius = HudLook.number(Name.CornerRadius),
		TrackRadius = HudLook.number(Name.TrackRadius),
		ListRadius = HudLook.number(Name.ListRadius),
		Unit = HudLook.number(Name.Unit),
	}
end

local radii = MixPanelMake.radii

-- a text row's alignment for its entry (the same row is right-aligned on one mode's board and left on another's)
function MixPanelMake.align(label: TextLabel, entry: MixPanelLayout.Entry)
	label.TextXAlignment = ALIGN[entry.align or Align.Left]
end

local function makeKnob(entry: MixPanelLayout.Entry): Piece
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = CLEAR
	frame.Active = true
	local dial = Instance.new("Frame")
	glass(dial)
	HudLook.corner(dial)
	local ring = HudText.ring(dial, ringRole.Rest)
	ring.BorderStrokePosition = Enum.BorderStrokePosition.Inner -- inside the dial, as the boards draw it
	local mark = Instance.new("Frame")
	mark.BackgroundColor3 = HudLook.color(Name.Led)
	mark.BorderSizePixel = 0
	-- a GuiObject turns about its own centre, so the mark rides a clear Frame the dial's size that turns about the dial's centre
	local swing = Instance.new("Frame")
	swing.AnchorPoint = Vector2.new(HALF, HALF)
	swing.Position = UDim2.fromScale(HALF, HALF)
	swing.Size = UDim2.fromScale(1, 1)
	swing.BackgroundTransparency = CLEAR
	swing.Active = false
	swing.Parent = dial
	mark.Parent = swing
	local ghostSwing = Instance.new("Frame")
	ghostSwing.AnchorPoint, ghostSwing.Position, ghostSwing.Size = swing.AnchorPoint, swing.Position, swing.Size
	ghostSwing.BackgroundTransparency = CLEAR
	ghostSwing.Active = false
	ghostSwing.Visible = false
	ghostSwing.Parent = dial
	local ghost = Instance.new("Frame")
	ghost.BackgroundColor3 = HudLook.color(Name.Led)
	ghost.BackgroundTransparency = HudLook.number(MixPanelClientConfig.Look.KnobGhostTransparency)
	ghost.BorderSizePixel = 0
	ghost.Active = false
	ghost.Parent = ghostSwing
	-- the centre-click mark over the dial (an EQ or filter knob's; MixPanelInk.knob), shown by showValue
	local click = Instance.new("Frame")
	click.BackgroundColor3 = HudLook.color(Name.Led)
	click.BorderSizePixel = 0
	click.Visible = false
	click.Parent = dial
	dial.Name = PIECE_CHILD.Dial
	dial.Parent = frame
	local label =
		HudText.new("TextLabel", frame, { text = entry.text, size = HudText.Size.Label, role = HudText.Role.Secondary })
	label.TextXAlignment = Enum.TextXAlignment.Center
	return {
		frame = frame,
		ring = ring,
		mark = mark :: Frame,
		swing = swing,
		ghostSwing = ghostSwing,
		ghost = ghost,
		label = label,
		click = click,
	}
end

local function makeFader(): Piece
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = CLEAR
	frame.Active = true
	-- the Main board's fader: a slider rail (its fill and border) with a glass cap ringed in Led riding on it
	local rail = Instance.new("Frame")
	rail.BackgroundColor3 = HudLook.color(Name.Led)
	rail.BackgroundTransparency = HudLook.number(Name.RailFillTransparency)
	rail.BorderSizePixel = 0
	HudLook.corner(rail)
	HudLook.stroke(
		rail,
		HudLook.color(Name.Led),
		HudLook.number(Name.RailBorderTransparency),
		HudLook.number(Name.Hairline)
	)
	rail.Name = PIECE_CHILD.Rail
	rail.Parent = frame
	local handle = Instance.new("Frame")
	glass(handle)
	local corner = HudLook.corner(handle)
	local handleRing = HudText.ring(handle, ringRole.Lit)
	handleRing.BorderStrokePosition = Enum.BorderStrokePosition.Inner -- inside the cap, as the boards draw it
	handle.Name = PIECE_CHILD.Handle
	handle.Parent = frame
	handle.ZIndex = HANDLE_LAYER
	-- the centre mark across the rail (MixPanelPieces.centreMark), under the handle
	local centre = Instance.new("Frame")
	centre.BackgroundColor3 = HudLook.color(Name.Led)
	centre.BackgroundTransparency = HudLook.number(Name.RingTransparency)
	centre.BorderSizePixel = 0
	centre.AnchorPoint = Vector2.new(HALF, HALF)
	centre.Position = UDim2.fromScale(HALF, HALF)
	centre.Visible = false
	centre.Parent = frame
	return {
		frame = frame,
		handle = handle,
		rail = rail,
		corner = corner,
		centre = centre,
		handleRing = handleRing,
	}
end

local function makeMeter(entry: MixPanelLayout.Entry, warn: (string) -> ()): Piece
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = CLEAR
	local cells = entry.cells
	if cells == nil then
		warn("a meter was laid out with no cell count")
		cells = 0
	end
	for index = 1, cells :: number do
		local cell = Instance.new("Frame")
		cell.Name = tostring(index)
		cell.BorderSizePixel = 0
		cell.BackgroundColor3 = HudLook.color(Name.Led)
		cell.BackgroundTransparency = CLEAR
		cell.Parent = frame
	end
	return { frame = frame }
end

-- A track well: Led at TrackFillTransparency in a Hairline TrackBorder line (a lane, the phase meter, the tab track).
local function well(frame: Frame, name: string, kind: string): UICorner
	frame.BackgroundColor3 = HudLook.color(Name.Led)
	frame.BackgroundTransparency = HudLook.number(Name.TrackFillTransparency)
	HudLook.stroke(
		frame,
		HudLook.color(Name.Led),
		HudLook.number(Name.TrackBorderTransparency),
		HudLook.number(Name.Hairline)
	)
	return HudLook.corner(frame, MixPanelPieces.corner(name, kind, radii(), 1))
end

-- A waveform lane or the phase meter sits in a faint track well (the Main board); the overview has no plate. Their
-- contents are MixWave's.
local function makeGraphic(name: string, entry: MixPanelLayout.Entry): Piece
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = CLEAR
	frame.BorderSizePixel = 0
	frame.ClipsDescendants = true
	local look = MixPanelPieces.surface(name, entry.kind)
	if look == Surface.Well then
		return { frame = frame, corner = well(frame, name, entry.kind) }
	elseif look == Surface.Rule then
		frame.BackgroundColor3 = HudLook.color(Name.Led)
		frame.BackgroundTransparency = HudLook.number(Name.RuleTransparency)
	end
	return { frame = frame }
end

local function makeButton(name: string, entry: MixPanelLayout.Entry): Piece
	local target = MixPanelInputRules.target(name)
	local pointsLeft = if target ~= nil and target.part ~= nil then MixPanelNames.JumpArrow[target.part] else nil
	local button = HudText.new(
		"TextButton",
		nil,
		{ text = if pointsLeft ~= nil then "" else entry.text, size = HudText.Size.Label }
	)
	glass(button)
	HudLook.corner(button)
	-- the house button ring, inside the face's edge (HudChips.ring), so a pad's ring never reaches past its box
	local piece: Piece = { frame = button, ring = HudChips.ring(button) }
	if entry.role == Role.Pad then
		piece.pad = MixPanelPads.new(button)
	elseif entry.hint ~= nil then
		piece.stack = MixPanelStack.new(button, entry.hint, if entry.text ~= nil then entry.text else "")
	end
	if pointsLeft ~= nil then
		-- the jump pads' arrow is the strip's triangle (MixStripArrow), tinted with the button's words by tintArrow
		local arrow = MixWaveArrow.new(button, pointsLeft, HudLook.color(Name.Led), {})
		arrow.AnchorPoint = Vector2.new(HALF, HALF)
		arrow.Position = UDim2.fromScale(HALF, HALF)
		arrow.Size = MixWaveArrow.size(1)
		arrow.Active = false
		piece.arrow = arrow
	end
	if name == Element.DecksDisc then
		local icon = HudIcons.new(button, EdgeIcons.Decks)
		icon.AnchorPoint = Vector2.new(HALF, HALF)
		icon.Position = UDim2.fromScale(HALF, HALF)
	end
	return piece
end

-- A jump pad's arrow at the panel's scale, in the colour and transparency its button's words have now.
function MixPanelMake.tintArrow(piece: Piece, scale: number)
	local arrow = piece.arrow
	local button = piece.frame :: TextButton
	if arrow == nil then
		return
	end
	arrow.Size = MixWaveArrow.size(scale)
	for _, band in arrow:GetChildren() do
		if band:IsA("Frame") then
			band.BackgroundColor3 = button.TextColor3
			band.BackgroundTransparency = button.TextTransparency
		end
	end
end

function MixPanelMake.piece(name: string, entry: MixPanelLayout.Entry, deps: Deps): Piece
	local k = entry.kind
	if k == Kind.Knob then
		return makeKnob(entry)
	elseif k == Kind.Fader then
		return makeFader()
	elseif k == Kind.Meter then
		return makeMeter(entry, deps.warn)
	elseif k == Kind.Graphic then
		return makeGraphic(name, entry)
	elseif k == Kind.Button then
		return makeButton(name, entry)
	elseif k == Kind.Jog then
		local jog = MixPanelJog.new(deps.scope, deps.shown)
		return { frame = jog.frame, ring = jog.ring, jog = jog }
	elseif k == Kind.Text then
		-- one row on its tone's tier: MixPanelView fits its words to the row (a tier down, then cut to whole words)
		local look = HudLook.tier(ROW_TEXT.tier(entry.tone))
		local opts: HudText.Options = { text = entry.text, size = look.size, role = look.role }
		local label = HudText.new("TextLabel", nil, opts)
		label.TextXAlignment = ALIGN[entry.align or Align.Left]
		return { frame = label, label = label, tone = entry.tone }
	end
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = CLEAR
	frame.BorderSizePixel = 0
	local look = MixPanelPieces.surface(name, k)
	if look == Surface.Well then
		return { frame = frame, corner = well(frame, name, k) }
	end
	if look == Surface.Panel or look == Surface.Opaque then
		-- an overlay (a LOAD list, the MORE menu, a notice) is opened over the panel's controls: nothing under it shows
		HudText.plate(frame, if look == Surface.Panel then HudText.PlateRole.Panel else HudText.PlateRole.Opaque)
		local corner = HudLook.corner(frame, MixPanelPieces.corner(name, k, radii(), 1))
		if entry.text ~= nil then
			local label = HudText.new("TextLabel", frame, { text = entry.text, size = HudText.Size.Label })
			label.Size = UDim2.fromScale(1, 1)
			label.TextTruncate = Enum.TextTruncate.AtEnd
			return { frame = frame, label = label, corner = corner }
		end
		return { frame = frame, corner = corner }
	end
	return { frame = frame }
end

return table.freeze(MixPanelMake)
