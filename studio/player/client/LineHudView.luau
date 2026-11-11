--!strict
-- LineHudView: the cook's ring and bar over a station (brief 61 item 52), one BillboardGui in the player's PlayerGui,
-- adorned to the station part while a timed step is current and hidden otherwise. A hold's ring fills while its prompt is
-- held; a ring step's ring cycles with the server's clock; FLIP's bar runs from the FRY press through the grill's stages
-- (raw, browning, done, burnt) when the state carries the dish's cook seconds, else its elapsed seconds are shown. The
-- numbers are LineHudRules', the colours LineHudLook's, the sizes LineConfig.Hud's in Kit.Display.Unit steps, the spacing
-- Kit.Display's. Every word is HudText's (upper case). The frame updates on RenderStepped while a step shows, and no
-- longer; its connections and instances are the HUD's scope's.
--
--   LineHudView.new(playerGui, Kit, scope) -> View
--   View.show(state, station)    draw a State over station (a BasePart); a second show replaces the first
--   View.hide()                  hidden, the frame's updates off
--   View.holdBegan()             the player's hold began now (a Hold step's ring starts filling)
--   View.holdEnded()             the hold ended (the ring empties)
-- Types: View.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GrillPiece = require("../DalbitFood/GrillPiece")
local AwayRing = require("../DalbitFood/AwayRing")
local AwayRingGui = require("../DalbitFood/AwayRingGui")
local LineConfig = require("../DalbitLine/LineConfig")
local LineNames = require("../DalbitLine/LineNames")
local HudText = require("./HudText")
local LineHudLook = require("./LineHudLook")
local LineHudRules = require("../DalbitLine/LineHudRules")
local Scope = require("../DalbitShared/Scope")

type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))

export type View = {
	show: (state: LineNames.State, station: BasePart) -> (),
	hide: () -> (),
	holdBegan: () -> (),
	holdEnded: () -> (),
}

local NAME = table.freeze({
	Gui = "LineHud",
	Track = "Track",
	Tick = "Tick",
	Marker = "Marker",
	Head = "Head",
	Segment = "Segment",
})
local FULL = 360 -- degrees round
local CENTRE = 0.5
local TENTH = 10 -- the elapsed seconds change the text once a tenth

local LineHudView = {}

type Rings = { [string]: { ring: AwayRingGui.Ring, spin: CanvasGroup } }

local function frame(parent: Instance, name: string, size: UDim2): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = size
	f.Parent = parent
	return f
end

local function circle(parent: Instance, width: number, colour: Color3, transparency: number)
	local c = frame(parent, NAME.Track, UDim2.new(1, -2 * width, 1, -2 * width))
	c.Position = UDim2.fromOffset(width, width)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(CENTRE, 0)
	corner.Parent = c
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = width
	stroke.Color = colour
	stroke.Transparency = transparency
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = c
end

function LineHudView.new(playerGui: Instance, Kit: KitT, scope: Scope.Scope): View
	local D, H = Kit.Display, LineConfig.Hud
	local unit: number = D.Unit
	local look = LineHudLook.new(Kit)
	local ringPx, width = H.RingUnits * unit, D.GlyphWeight
	local barPx, tickPx = H.BarUnits * unit, H.TickUnits * unit
	local sideW = math.max(ringPx, barPx)

	local gui = Instance.new("BillboardGui")
	gui.Name = NAME.Gui
	gui.AlwaysOnTop = true
	gui.ResetOnSpawn = false
	gui.Active = false
	gui.MaxDistance = H.MaxStuds
	gui.StudsOffset = Vector3.new(0, H.LiftStuds, 0)
	gui.Enabled = false
	scope:add(gui)

	local pad = Instance.new("UIPadding")
	local inset = UDim.new(0, D.PanelPadding)
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = inset, inset, inset, inset
	pad.Parent = gui
	local stack = frame(gui, NAME.Gui, UDim2.fromScale(1, 1))
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, D.SectionGap)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = stack

	-- the ring: its rim, one fill ring per band (the active one shows), and the band ticks
	local ringBox = frame(stack, "Ring", UDim2.fromOffset(ringPx, ringPx))
	ringBox.LayoutOrder = 1
	circle(ringBox, width, look.track, look.trackTransparency)
	local rings: Rings = {}
	for _, band in LineHudRules.BAND_LIST do
		local spin = Instance.new("CanvasGroup")
		spin.Name = band
		spin.BackgroundTransparency = 1
		spin.BorderSizePixel = 0
		spin.Size = UDim2.fromOffset(ringPx, ringPx)
		spin.GroupTransparency = look.bandTransparency(band)
		spin.Parent = ringBox
		spin.AnchorPoint = Vector2.new(CENTRE, CENTRE)
		spin.Position = UDim2.fromScale(CENTRE, CENTRE)
		spin.Visible = false
		rings[band] = { ring = AwayRingGui.build(spin, ringPx, width, look.band(band)), spin = spin }
	end
	local ticks: { { holder: Frame, tick: Frame } } = {}
	for i = 1, 3 do -- a hold has three band edges, a ring two
		local holder = frame(ringBox, NAME.Tick .. i, UDim2.fromOffset(ringPx, ringPx))
		holder.AnchorPoint = Vector2.new(CENTRE, CENTRE)
		holder.Position = UDim2.fromScale(CENTRE, CENTRE)
		local tick = frame(holder, NAME.Tick, UDim2.fromOffset(tickPx, width * 2))
		tick.AnchorPoint = Vector2.new(CENTRE, 0)
		tick.Position = UDim2.fromScale(CENTRE, 0)
		tick.BackgroundColor3 = look.lit
		tick.BackgroundTransparency = 0
		tick.Visible = false
		ticks[i] = { holder = holder, tick = tick }
	end

	-- the ring's head: a lit tick at the fill's end, so a dim band still shows where the ring is
	local head = frame(ringBox, NAME.Head, UDim2.fromOffset(ringPx, ringPx))
	head.AnchorPoint = Vector2.new(CENTRE, CENTRE)
	head.Position = UDim2.fromScale(CENTRE, CENTRE)
	local headTick = frame(head, NAME.Tick, UDim2.fromOffset(tickPx, width * 2))
	headTick.AnchorPoint = Vector2.new(CENTRE, 0)
	headTick.Position = UDim2.fromScale(CENTRE, 0)
	headTick.BackgroundColor3 = look.lit
	headTick.BackgroundTransparency = 0

	-- FLIP's bar: four stage segments and the marker
	local barBox = frame(stack, "Bar", UDim2.fromOffset(barPx, D.RailHeight))
	barBox.LayoutOrder = 1
	local segments: { Frame } = {}
	for i = 1, #GrillPiece.STAGES do
		local seg = frame(barBox, NAME.Segment .. i, UDim2.fromScale(0, 1))
		seg.BackgroundTransparency = 0
		segments[i] = seg
	end
	local marker = frame(barBox, NAME.Marker, UDim2.fromOffset(width, D.RailHeight + 2 * width))
	marker.AnchorPoint = Vector2.new(CENTRE, CENTRE)
	marker.BackgroundColor3 = look.lit
	marker.BackgroundTransparency = 0
	marker.ZIndex = 2

	local word = HudText.new("TextLabel", stack, { text = "", size = HudText.Size.Label, role = HudText.Role.Primary })
	word.LayoutOrder = 2
	word.Size = UDim2.fromOffset(sideW, D.LabelHeight)
	gui.Size = UDim2.fromOffset(sideW + 2 * D.PanelPadding, ringPx + D.SectionGap + D.LabelHeight + 2 * D.PanelPadding)
	gui.Parent = playerGui

	local current: LineNames.State? = nil
	local layout: LineHudRules.Layout? = nil
	local heldAt: number? = nil
	local frameConnection: RBXScriptConnection? = nil
	local shownBand: string? = nil
	local shownDegrees = -1
	local shownTenths = -1

	local function drawBar(bar: { LineHudRules.Segment }?)
		barBox.Visible = bar ~= nil
		if bar == nil then
			return
		end
		for i, seg in segments do
			local s = bar[i]
			seg.Position = UDim2.fromScale(s.from, 0)
			seg.Size = UDim2.fromScale(s.to - s.from, 1)
			seg.BackgroundColor3 = look.stage(s.stage)
		end
	end

	local function drawLayout(state: LineNames.State, l: LineHudRules.Layout)
		local isGap = l.kind == LineNames.Kind.Gap
		ringBox.Visible = not isGap
		drawBar(l.bar)
		for i, t in ticks do
			local share = l.ticks[i]
			t.tick.Visible = share ~= nil
			if share ~= nil then
				t.holder.Rotation = FULL * share -- the holder turns about the ring's centre, its tick at the top
			end
		end
		HudText.text(word, state.step)
		shownBand, shownDegrees, shownTenths = nil, -1, -1
	end

	local function drawFrame()
		local state, l = current, layout
		if state == nil or l == nil then
			return
		end
		local now = Workspace:GetServerTimeNow()
		local held = if heldAt ~= nil then os.clock() - heldAt else 0
		local band, fill = LineHudRules.reading(state, l, now, held)
		if l.kind == LineNames.Kind.Gap then
			local seconds = math.max(0, now - state.since)
			local tenths = math.floor(seconds * TENTH)
			if l.bar ~= nil then
				marker.Position = UDim2.fromScale(fill, CENTRE)
			end
			if tenths ~= shownTenths then
				shownTenths = tenths
				HudText.text(word, string.format("%s %.1f", state.step, seconds))
			end
			return
		end
		local erased = FULL * (1 - fill)
		local degrees = math.floor(erased)
		if band ~= shownBand then
			for name, r in rings do
				r.spin.Visible = name == band
			end
			shownBand = band
			shownDegrees = -1
		end
		if degrees ~= shownDegrees then
			shownDegrees = degrees
			local r = rings[band]
			head.Rotation = FULL - erased
			r.spin.Rotation = -erased -- the arc grows clockwise from twelve
			r.ring.apply(AwayRing.halves(erased))
		end
	end

	local function stop()
		if frameConnection ~= nil then
			frameConnection:Disconnect()
			frameConnection = nil
		end
	end
	scope:add(stop)

	local view = {} :: View
	function view.show(state: LineNames.State, station: BasePart)
		stop()
		local l = LineHudRules.layout(state)
		current, layout, heldAt = state, l, nil
		gui.Adornee = station
		drawLayout(state, l)
		drawFrame()
		gui.Enabled = true
		frameConnection = RunService.RenderStepped:Connect(drawFrame)
	end
	function view.hide()
		stop()
		current, layout, heldAt = nil, nil, nil
		gui.Enabled = false
	end
	function view.holdBegan()
		if current ~= nil and current.kind == LineNames.Kind.Hold and heldAt == nil then
			heldAt = os.clock()
		end
	end
	function view.holdEnded()
		heldAt = nil
	end
	return view
end

return LineHudView
