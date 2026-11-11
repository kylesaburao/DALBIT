--!strict
-- LineHudView: THE LINE's guide rim on the cook's dish (brief 61 items 52 and 88; mech-design.md section 3, "THE LINE's
-- timing in the world"), on this client only: one SurfaceGui in the player's PlayerGui on the top face of one invisible
-- anchored part of its own in Workspace (CanCollide, CanQuery and CanTouch off, so no aim takes it), laid on the dish's
-- top (LineRim: the box round the dish's parts, the pick box left out). A hold (SIMMER, STEAM, BREW) is a thin rim round
-- the pot that fills from the held use's begin (WorkTools' Holding, passed in by hold) through the bands, with the band
-- edges ticked and a lit head at the fill's end. A ring step (PLATE, ASSEMBLE, SCOOP) is the plate's rim, its green share
-- lit as an annulus, and a closing circle that shrinks from LineRim.Spread.Start rims across to the rim once per
-- LineConfig.Rings period on the server's clock, in its band's colour. FLIP has no rim: its piece browns on the griddle.
-- The numbers are LineHudRules' and LineRim's, the colours LineHudLook's, the rim's pixel size LineConfig.Hud's RingUnits
-- in Kit.Display.Unit steps, its thickness Kit.Display.GlyphWeight. The frame updates on RenderStepped while a rim shows,
-- and writes only what changed; its connections and instances are the HUD's scope's.
--
--   LineHudView.new(playerGui, Kit, scope) -> View
--   View.show(state, box)      draw a Hold or Ring State on the dish whose pick box is box; a second show replaces the
--                              first; a Gap State hides
--   View.hide()                hidden, the frame's updates off
--   View.hold(startedAt)       the player's held use on this dish began at os.clock() startedAt; nil: no hold
-- Types: View.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AwayRing = require("../DalbitFood/AwayRing")
local AwayRingGui = require("../DalbitFood/AwayRingGui")
local LineConfig = require("../DalbitLine/LineConfig")
local LineNames = require("../DalbitLine/LineNames")
local LineHudLook = require("./LineHudLook")
local LineHudRules = require("../DalbitLine/LineHudRules")
local LineRim = require("./LineRim")
local Scope = require("../DalbitShared/Scope")

type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))

export type View = {
	show: (state: LineNames.State, box: BasePart) -> (),
	hide: () -> (),
	hold: (startedAt: number?) -> (),
}

local NAME = table.freeze({
	Gui = "LineHud",
	Anchor = "LineRim",
	Hold = "Hold",
	Ring = "Ring",
	Track = "Track",
	Tick = "Tick",
	Head = "Head",
	Green = "Green",
	Closing = "Closing",
})
local MODULE = "LineHudView"
local FULL = 360 -- degrees round
local CENTRE = 0.5
local START = LineRim.Spread.Start

local LineHudView = {}

type Rings = { [string]: { ring: AwayRingGui.Ring, spin: CanvasGroup } }

local function frame(parent: Instance, name: string, side: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(CENTRE, CENTRE)
	f.Position = UDim2.fromScale(CENTRE, CENTRE)
	f.Size = UDim2.fromOffset(side, side)
	f.Parent = parent
	return f
end

-- a circle ringing its holder, `width` thick inside the holder's edge
local function circle(holder: Frame, width: number, colour: Color3, transparency: number): UIStroke
	local c = Instance.new("Frame")
	c.Name = NAME.Track
	c.BackgroundTransparency = 1
	c.BorderSizePixel = 0
	c.Size = UDim2.new(1, -2 * width, 1, -2 * width)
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
	c.Parent = holder
	return stroke
end

-- a lit tick at the top of a holder the size of the ring, which turns about the ring's centre
local function tick(parent: Instance, name: string, ringPx: number, tickPx: number, width: number, lit: Color3)
	local holder = frame(parent, name, ringPx)
	local t = Instance.new("Frame")
	t.Name = NAME.Tick
	t.BorderSizePixel = 0
	t.AnchorPoint = Vector2.new(CENTRE, 0)
	t.Position = UDim2.fromScale(CENTRE, 0)
	t.Size = UDim2.fromOffset(tickPx, width * 2)
	t.BackgroundColor3 = lit
	t.BackgroundTransparency = 0
	t.Parent = holder
	return holder, t
end

-- the rim's place on the dish: the box round the pick box's model's other parts, else the pick box itself
local function rimOf(box: BasePart): (LineRim.Rim, boolean)
	local boxes: { LineRim.Box } = {}
	local model = box.Parent
	local function add(p: BasePart)
		local cf, size = p.CFrame, p.Size
		local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
		table.insert(boxes, {
			centre = { cf.X, cf.Y, cf.Z },
			half = LineRim.halfExtent(
				{ r.X, r.Y, r.Z },
				{ u.X, u.Y, u.Z },
				{ l.X, l.Y, l.Z },
				{ size.X, size.Y, size.Z }
			),
		})
	end
	if model ~= nil and model:IsA("Model") then
		for _, d in model:GetDescendants() do
			if d ~= box and d:IsA("BasePart") then
				add(d)
			end
		end
	end
	local found = #boxes > 0
	if not found then
		add(box)
	end
	return LineRim.rim(LineRim.bounds(boxes) :: LineRim.Bounds), found
end

function LineHudView.new(playerGui: Instance, Kit: KitT, scope: Scope.Scope): View
	local D, H = Kit.Display, LineConfig.Hud
	local look = LineHudLook.new(Kit)
	local ringPx: number, width: number = H.RingUnits * D.Unit, D.GlyphWeight
	local tickPx = H.TickUnits * D.Unit
	local Band = LineHudRules.Band
	local warned: { [string]: boolean } = {}

	local anchor = Instance.new("Part")
	anchor.Name = NAME.Anchor
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
	anchor.CastShadow = false
	anchor.Transparency = 1
	scope:add(anchor)

	local gui = Instance.new("SurfaceGui")
	gui.Name = NAME.Gui
	gui.Face = Enum.NormalId.Top
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = H.MaxStuds
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.Adornee = anchor
	scope:add(gui)

	-- the hold's rim: its track, one fill ring per band (the active one shows), the band ticks and the head
	local holdBox = frame(gui, NAME.Hold, ringPx)
	circle(holdBox, width, look.track, look.trackTransparency)
	local rings: Rings = {}
	for _, band in LineHudRules.BAND_LIST do
		local spin = Instance.new("CanvasGroup")
		spin.Name = band
		spin.BackgroundTransparency = 1
		spin.BorderSizePixel = 0
		spin.AnchorPoint = Vector2.new(CENTRE, CENTRE)
		spin.Position = UDim2.fromScale(CENTRE, CENTRE)
		spin.Size = UDim2.fromOffset(ringPx, ringPx)
		spin.GroupTransparency = look.bandTransparency(band)
		spin.Visible = false
		spin.Parent = holdBox
		rings[band] = { ring = AwayRingGui.build(spin, ringPx, width, look.band(band)), spin = spin }
	end
	local ticks: { { holder: Frame, tick: Frame } } = {}
	for i = 1, #LineHudRules.holdTicks(LineNames.Step.Simmer) do
		local holder, t = tick(holdBox, NAME.Tick .. i, ringPx, tickPx, width, look.lit)
		ticks[i] = { holder = holder, tick = t }
	end
	local head = tick(holdBox, NAME.Head, ringPx, tickPx, width, look.lit)

	-- the ring step's rim: the plate's rim, the green annulus and the closing circle
	local ringBox = frame(gui, NAME.Ring, ringPx * START)
	circle(frame(ringBox, NAME.Track, ringPx), width, look.track, look.trackTransparency)
	local green = frame(ringBox, NAME.Green, ringPx)
	local greenStroke = circle(green, width, look.band(Band.Green), look.bandTransparency(Band.Green))
	local closing = frame(ringBox, NAME.Closing, ringPx * START)
	local closingStroke = circle(closing, width, look.band(Band.Neutral), look.bandTransparency(Band.Neutral))
	gui.Parent = playerGui

	local current: LineNames.State? = nil
	local layout: LineHudRules.Layout? = nil
	local heldAt: number? = nil
	local frameConnection: RBXScriptConnection? = nil
	local shownBand: string? = nil
	local shown = -1 -- the last drawn degrees (a hold) or closing pixels (a ring)

	local function drawHold(band: string, fill: number)
		local erased = FULL * (1 - fill)
		local degrees = math.floor(erased)
		if band ~= shownBand then
			for name, r in rings do
				r.spin.Visible = name == band
			end
			shownBand, shown = band, -1
		end
		if degrees ~= shown then
			shown = degrees
			head.Rotation = FULL - erased
			rings[band].spin.Rotation = -erased -- the arc grows clockwise from twelve
			rings[band].ring.apply(AwayRing.halves(erased))
		end
	end

	local function drawRing(band: string, phase: number)
		if band ~= shownBand then
			shownBand = band
			closingStroke.Color, closingStroke.Transparency = look.band(band), look.bandTransparency(band)
		end
		local px = LineRim.px(LineRim.closing(phase, START), ringPx * START)
		if px ~= shown then
			shown = px
			closing.Size = UDim2.fromOffset(px, px)
		end
	end

	local function drawFrame()
		local state, l = current, layout
		if state == nil or l == nil then
			return
		end
		local held = if heldAt ~= nil then os.clock() - heldAt else 0
		local band, fill = LineHudRules.reading(state, l, Workspace:GetServerTimeNow(), held)
		if state.kind == LineNames.Kind.Hold then
			drawHold(band, fill)
		else
			drawRing(band, fill)
		end
	end

	local function stop()
		if frameConnection ~= nil then
			frameConnection:Disconnect()
			frameConnection = nil
		end
	end
	scope:add(stop)

	-- the canvas laid on the dish: `rims` rims across, ringPx pixels to a rim
	local function lay(box: BasePart, rims: number, step: string)
		local rim, found = rimOf(box)
		if not found and not warned[step] then
			warned[step] = true
			warn(MODULE .. ": the " .. step .. " pick box has no dish beside it: the rim lies on the pick box")
		end
		local studs = rim.side * rims
		anchor.Size = Vector3.new(studs, 0, studs)
		anchor.CFrame = CFrame.new(rim.x, rim.top, rim.z)
		anchor.Parent = Workspace
		gui.PixelsPerStud = ringPx / rim.side
	end

	local function setLayout(state: LineNames.State, l: LineHudRules.Layout)
		local isHold = state.kind == LineNames.Kind.Hold
		holdBox.Visible, ringBox.Visible = isHold, not isHold
		for i, t in ticks do
			local share = if isHold then l.ticks[i] else nil
			t.tick.Visible = share ~= nil
			if share ~= nil then
				t.holder.Rotation = FULL * share
			end
		end
		if not isHold then
			local band = LineConfig.Rings[state.step]
			local outer, inner = LineRim.annulus(band.greenFrom, band.greenTo, START)
			local canvas = ringPx * START
			local outerPx, innerPx = LineRim.px(outer, canvas), LineRim.px(inner, canvas)
			local thick = math.max(width, (outerPx - innerPx) / 2)
			green.Size = UDim2.fromOffset(outerPx, outerPx)
			greenStroke.Thickness = thick
			local inside = greenStroke.Parent :: Frame -- circle's frame: the stroke lies outside its edge
			inside.Size = UDim2.new(1, -2 * thick, 1, -2 * thick)
			inside.Position = UDim2.fromOffset(thick, thick)
		end
		shownBand, shown = nil, -1
	end

	local view = {} :: View
	function view.hide()
		stop()
		current, layout = nil, nil
		gui.Enabled = false
		anchor.Parent = nil
	end
	function view.show(state: LineNames.State, box: BasePart)
		if state.kind == LineNames.Kind.Gap then
			view.hide()
			return
		end
		stop()
		local l = LineHudRules.layout(state)
		current, layout = state, l
		lay(box, if state.kind == LineNames.Kind.Hold then 1 else START, state.step)
		setLayout(state, l)
		drawFrame()
		gui.Enabled = true
		frameConnection = RunService.RenderStepped:Connect(drawFrame)
	end
	function view.hold(startedAt: number?)
		heldAt = startedAt
	end
	return view
end

return LineHudView
