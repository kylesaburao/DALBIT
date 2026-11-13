--!strict
-- The lifts' shared build pieces (phase 5o; brief 22 B1): the faceplates, buttons, LED displays, held strips, call
-- panels and a car's operating panel, cab, moving parts and doorways, which LiftBuild (the passenger cars and the
-- landings) and ServiceBuild (the service car and its landings) put together. LiftBuild's header describes each piece
-- (its parts, finishes, tags and attributes) and is the contract; LiftBuild re-exports measure, slide, rise and light.
-- A bank's frame (LiftFrame) meets the world here: every piece is built from its bank's local plan numbers, then
--   LiftParts.turnOf(frame) -> CFrame         the frame as a world CFrame: its yaw about its pivot (identity unturned)
--   LiftParts.turn(m, frame)                  a built model (a car or a landing) turned into the world by it
--   LiftParts.turnVector(frame, v) -> Vector3 a world offset worked out in the local layout (a leaf's slide) turned
--   LiftParts.onFloor(frame, landing, x, y) -> Vector3   a local plan point's world point on a floor's landing (its
--                                             frame's, at its level: BuildingFrame.toWorld of LiftFrame.toWorld)
--   LiftParts.facing(frame, p, o, landing) -> CFrame   standing at local plan point p on the landing's floor, facing
--                                             local direction o
-- A floor's landing (FloorLanding.Landing: the Building's floors on Kit.Building, G on Kit.GroundHall or the site, every
-- other floor on the site) meets the world through
--   LiftParts.onLanding(m, landing)           a model built in construction space at the landing's level (a car at its
--                                             home floor, a landing's fittings) set on the landing's frame
--                                             (BuildingFrame.setModel), every LiftSlide under it turned with it
--   LiftParts.turnSlides(m, cf)               every LiftSlide (a world offset) under m turned by cf's rotation: what a
--                                             model's move by cf does to them (a ride between floors of two turns)
-- An identity frame leaves every number as built.
-- ModuleScript at ServerScriptService.DalbitLifts.LiftParts. Mirror of studio/lifts/LiftParts.luau in the project
-- folder.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TextService = game:GetService("TextService")

-- the lifts' names and the one lift arrow's geometry and drawing, the clients' own (Rojo puts studio/lifts/client in
-- ReplicatedStorage.DalbitLifts, there before any server script runs)
local N = require(ReplicatedStorage.DalbitLifts.LiftNames)
local LiftGui = require(ReplicatedStorage.DalbitLifts.LiftGui)
local LiftFrame = require("./LiftFrame")
local LiftGeometry = require("./LiftGeometry")
local LiftTypes = require("./LiftTypes")
-- the building frame and a lift floor's landing (Kit's siblings), each waited for by name
type BuildingFrameApi = typeof(require(ServerStorage.DalbitBuild.BuildingFrame))
local BuildingFrame =
	require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.BuildingFrame)) :: BuildingFrameApi
type FloorLandingApi = typeof(require(ServerStorage.DalbitBuild.FloorLanding))
local FloorLanding =
	require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.FloorLanding)) :: FloorLandingApi
-- Kit's type from its static path; the runtime require waits for it by name
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: KitApi
-- a floor's landing (FloorLanding.Landing's shape)
type Landing = typeof(FloorLanding.site(Kit, 0))

local Plan, P, D, F = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish
local L = Kit.Lifts

local LiftParts = {}

type Door = LiftGeometry.Door
type Box = LiftGui.Box
local Axis = LiftGeometry.Axis
local PART, ATTR = N.Part, N.Attr

-- A button (both panels): its ring, its cap and its marks (the GuiObjects LiftBuild.light lights)
export type Button = { ring: BasePart, cap: BasePart, marks: { GuiObject } }
-- a car's operating panel's buttons
export type CarButtons = { floors: { [string]: Button }, open: Button, close: Button }
-- a car's doorway onto a landing: where someone holds its doors (zone, its centre in the cab's frame, and zoneSize), the
-- leaves that collide while shut, and (a service car's) serves: the floors whose landing door it meets
export type Doorway = { zone: CFrame, zoneSize: Vector3, leaves: { BasePart }, serves: { [string]: boolean }? }
-- a rack slot on the service car: its shelf and its place (LiftTypes')
export type Slot = LiftTypes.Slot
export type CarRecord = {
	name: string,
	model: Model,
	cab: BasePart,
	hum: AudioPlayer,
	chime: AudioPlayer,
	buttons: CarButtons,
	doorways: { Doorway },
	slots: { Slot },
}
export type CallPanel = {
	part: BasePart,
	buttons: { [number]: Button },
	prompts: { [number]: ProximityPrompt },
	led: BasePart,
}

-- a part's finish as Kit.finish reads it: its material, its colour, and its Transparency and Reflectance if any
export type Finish = { [number]: Enum.Material | Color3, Transparency: number?, Reflectance: number? }
-- a faceplate's own look: its plate's finish and its bezel's
export type PanelLook = { plate: Finish, bezel: Finish }
-- Moonlight's banks' floors and look (the passenger banks' and the service lift's: LiftGeometry.Served): Kit.Lifts'
-- floors and every car's number, the lobbies' lift door height, the cab's height and the main floor
LiftParts.MOONLIGHT = table.freeze({
	floors = L.Floors,
	numbers = L.Numbers,
	doorH = Plan.LIFT_DOOR_H,
	carH = L.CarH,
	home = L.MAIN,
}) :: LiftGeometry.Served

-- the options Kit.box passes to Kit.finish that the lifts use
type BoxOpts = { decor: boolean? }

-- the Enum.FontWeight Kit names (a font's weight), an error naming it where Roblox has none
local function fontWeight(name: string): Enum.FontWeight
	local weight = Enum.FontWeight:FromName(name)
	if weight == nil then
		error("LiftParts: Kit names a font weight Roblox does not have: " .. name)
	end
	return weight
end
-- the Enum.KeyCode Kit names (a call prompt's key), an error naming it where Roblox has none
local function keyCode(name: string): Enum.KeyCode
	local key = Enum.KeyCode:FromName(name)
	if key == nil then
		error("LiftParts: Kit names a key Roblox does not have: " .. name)
	end
	return key
end

local UI = Kit.Display
-- Kit.Display's label face as a FontFace: every lift text (floor numbers, names, key labels), Hangul included
local FACE = Font.new(UI.LabelFont, fontWeight(UI.LabelFontWeight))
-- the call LED's car numbers: the same face at Kit.Lifts.CallPanel.led's numberWeight
local LED_FACE = Font.new(UI.LabelFont, fontWeight(L.CallPanel.led.numberWeight))
-- Kit.Display's dot bitmaps as rows, top to bottom: the door symbols
local DOOR_OPEN, DOOR_CLOSE = string.split(UI.DoorOpen, N.Separator), string.split(UI.DoorClose, N.Separator)
-- the ways a call panel may offer (Kit.Lifts.Ways' count): a panel's outline is the one with every way's button
local WAYS = 0
for _ in L.Ways do
	WAYS += 1
end

-- text's width per px of TextSize in font (a lift text's face): TextService's measure at Kit.Lifts.Display.textMax,
-- once per text and face; where TextService cannot measure (the offline build mock, or a failure, which warns once),
-- LiftGui.estimate's width model, wider than the face's own, so a row laid out from it still fits
local measured: { [Font]: { [string]: number } } = {} -- font -> { [text] = width }
local measureFails = false
function LiftParts.measure(text: string, font: Font): number
	local cache = measured[font]
	if cache == nil then
		cache = {}
		measured[font] = cache
	end
	if cache[text] == nil then
		local dp = L.Display
		local width: number? = nil
		if not measureFails then
			local ok, size = pcall(function(): Vector2
				local params = Instance.new("GetTextBoundsParams")
				params.Text = text
				params.Font = font
				params.Size = dp.textMax
				return TextService:GetTextBoundsAsync(params)
			end)
			if ok then
				width = size.X / dp.textMax
			else
				measureFails = true
				warn(
					"LiftBuild: TextService cannot measure the lift texts ("
						.. tostring(size)
						.. "); the displays are laid out from the width model"
				)
			end
		end
		cache[text] = if width ~= nil then width else LiftGui.estimate(text, dp.estimate)
	end
	return cache[text]
end

-- the world offset that slides part (a leaf, or the seam strip riding one) fully open: width (the span its leaf
-- shuts, from its jamb to the door's middle mid) and COPLANAR_SET along axis, away from mid, so the open leaf's leading
-- edge parks inside its jamb, never in the jamb's face (z-fighting)
function LiftParts.slide(part: BasePart, mid: Vector3, axis: Vector3, width: number): Vector3
	local side = if (part.Position - mid):Dot(axis) >= 0 then 1 else -1
	return axis * side * (width + D.COPLANAR_SET)
end

function LiftParts.turnOf(frame: LiftFrame.Frame): CFrame
	if LiftFrame.isIdentity(frame) then
		return CFrame.identity
	end
	local pivot = Kit.world(frame.pivot.x, frame.pivot.y, 0)
	return CFrame.new(pivot) * Kit.yaw(LiftFrame.yaw(frame, 0)) * CFrame.new(-pivot)
end

-- m's every part rigidly by the frame (its PivotTo), so what it carries in its own parts' frames (a leaf's LiftShut,
-- a doorway's zone, a prompt's attachment, a SurfaceGui) turns with it; an identity frame leaves m as built
function LiftParts.turn(m: Model, frame: LiftFrame.Frame)
	if not LiftFrame.isIdentity(frame) then
		m:PivotTo(LiftParts.turnOf(frame) * m:GetPivot())
	end
end

function LiftParts.turnVector(frame: LiftFrame.Frame, v: Vector3): Vector3
	if LiftFrame.isIdentity(frame) then
		return v
	end
	local t = LiftParts.turnOf(frame)
	return t * v - t.Position
end

function LiftParts.onFloor(frame: LiftFrame.Frame, landing: Landing, x: number, y: number): Vector3
	local p = LiftFrame.toWorld(frame, { x, y })
	return BuildingFrame.toWorld(landing.frame, p[1], p[2], landing.z)
end

function LiftParts.facing(
	frame: LiftFrame.Frame,
	p: LiftGeometry.Point,
	o: LiftGeometry.Point,
	landing: Landing
): CFrame
	local at = LiftParts.onFloor(frame, landing, p[1], p[2])
	return CFrame.lookAt(at, LiftParts.onFloor(frame, landing, p[1] + o[1], p[2] + o[2]))
end

function LiftParts.onLanding(m: Model, landing: Landing)
	if BuildingFrame.isIdentity(landing.frame) then
		return
	end
	BuildingFrame.setModel(landing.frame, Kit.Y0, m)
	LiftParts.turnSlides(m, BuildingFrame.cframe(landing.frame, Kit.Y0))
end

function LiftParts.turnSlides(m: Instance, cf: CFrame)
	for _, d in m:GetDescendants() do
		local slide = d:GetAttribute(ATTR.LiftSlide)
		if typeof(slide) == N.Type.Vector3 then
			d:SetAttribute(ATTR.LiftSlide, cf:VectorToWorldSpace(slide :: Vector3))
		end
	end
end

-- the world offset that raises part (a service lift leaf or gate, or a piece riding it) fully open: height (the door's)
-- and COPLANAR_SET straight up, so the open leaf's foot parks inside the wall over the door, never in its head's face
function LiftParts.rise(height: number): Vector3
	return (Kit.world(0, 0, 1) - Kit.world(0, 0, 0)) * (height + D.COPLANAR_SET)
end

-- the plan rect {x0, y0, x1, y1} between two x and two y in any order
local function rect(xa: number, ya: number, xb: number, yb: number): LiftGeometry.Rect
	return { math.min(xa, xb), math.min(ya, yb), math.max(xa, xb), math.max(ya, yb) }
end

-- Walls across a plan axis (a lift door's axis, Lifts.at): Axis.X, the wall's normal runs along plan x (u = x) and the
-- wall along y (v = y); Axis.Y, the normal along y (u = y) and the wall along x (v = x). The plan x and y of (u, v)
local function onAxis(axis: string, u: number, v: number): (number, number)
	if axis == Axis.Y then
		return v, u
	end
	return u, v
end

-- a box from (u0, v0, z0) to (u1, v1, z1) on a wall across axis (Kit.box)
local function wallBox(
	m: Instance,
	name: string,
	axis: string,
	u0: number,
	v0: number,
	z0: number,
	u1: number,
	v1: number,
	z1: number,
	finish: Finish,
	opts: BoxOpts?
): BasePart
	local x0, y0 = onAxis(axis, u0, v0)
	local x1, y1 = onAxis(axis, u1, v1)
	return Kit.box(m, name, x0, y0, z0, x1, y1, z1, finish, opts)
end

-- A faceplate on the wall plane u = face across axis (default Axis.X), standing out toward out (+1 or -1 along u), centred
-- at v = y along the wall and zc up, its outline w along the wall and h tall: the plate t proud inside a bezel
-- (Kit.trimFrame) Kit.Lifts.Bezel wide round the outline and COPLANAR_SET prouder; black glass in the lifts' brass
-- (Finish.LiftButtonPlate, LiftButtonBezel), or look's plate and bezel. Returns the plate and its face's u.
local function faceplate(
	m: Instance,
	name: string,
	face: number,
	out: number,
	y: number,
	zc: number,
	w: number,
	h: number,
	t: number,
	axis: string?,
	look: PanelLook?
): (BasePart, number)
	local a = axis or Axis.X
	local bz, d = L.Bezel, t + D.COPLANAR_SET
	local glass = wallBox(
		m,
		name,
		a,
		face,
		y - w / 2 + bz,
		zc - h / 2 + bz,
		face + out * t,
		y + w / 2 - bz,
		zc + h / 2 - bz,
		if look then look.plate else F.LiftButtonPlate
	)
	Kit.trimFrame(
		m,
		name .. N.Suffix.Bezel,
		if a == Axis.Y then Axis.X else Axis.Y,
		y - w / 2,
		y + w / 2,
		face + out * d / 2,
		zc - h / 2,
		zc + h / 2,
		bz,
		d,
		if look then look.bezel else F.LiftButtonBezel,
		{ decor = true }
	)
	return glass, face + out * t
end

-- a self-lit SurfaceGui on part's face, pps pixels per stud
local function ledGui(part: BasePart, face: Enum.NormalId, pps: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pps
	gui.LightInfluence = 0 -- self-lit: LEDs, not lettering lit by the room
	gui.Parent = part
	return gui
end

-- an empty frame in parent at x, y (shares of the parent), w by h
local function frame(parent: Instance, name: string, x: number, y: number, w: number, h: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	f.BackgroundTransparency = P.Invisible.Transparency
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

-- a run of lit dots in a dot bitmap's row (Kit.Display's door symbols: "#" lit), a string pattern
local LIT_RUN = "#+"
-- a dot bitmap (rows top to bottom, "#" lit) drawn in Led dots filling parent, a frame of the bitmap's aspect (its
-- columns over its rows, as the dots are square): a frame per run of lit dots in a row. Returns the dots.
local function dots(parent: Instance, bitmap: { string }): { Frame }
	local rows, out = #bitmap, {}
	for k = 1, rows do
		local row = bitmap[k]
		local cols = #row
		local c = 1
		while c <= cols do
			local c0, c1 = string.find(row, LIT_RUN, c)
			if c0 == nil or c1 == nil then
				break
			end
			local dot = frame(parent, PART.Dot, (c0 - 1) / cols, (k - 1) / rows, (c1 - c0 + 1) / cols, 1 / rows)
			dot.BackgroundColor3 = UI.Led
			dot.BackgroundTransparency = 0
			table.insert(out, dot)
			c = c1 + 1
		end
	end
	return out
end

-- a text label in parent: x and width, top and height as shares of the parent, in font, Led
local function label(
	parent: Instance,
	name: string,
	x: number,
	w: number,
	y: number,
	h: number,
	font: Font,
	text: string
): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.Position = UDim2.fromScale(x, y)
	t.Size = UDim2.fromScale(w, h)
	t.BackgroundTransparency = P.Invisible.Transparency
	t.FontFace = font
	t.TextScaled = true
	t.TextColor3 = UI.Led
	t.Text = text
	t.Parent = parent
	return t
end

-- the share of Led a button's mark shows at rest (dimmed by LedDim) or lit
local function markShare(lit: boolean): number
	return if lit then 1 else 1 - UI.LedDim
end

-- A flush round button on a faceplate whose glass face is the plane u = front across axis (default Axis.X), facing out,
-- centred at (v = y, zc): its ring and its cap with mark on the cap's outer face (a Kit.tube's local X runs from its
-- first point to its second, so its Right face looks out): a text in font, a dot bitmap (Kit.Display's door symbols),
-- or a way (1 up, -1 down: LiftGui's arrow). The mark starts dim (LedDim). Returns the button: { ring, cap, marks
-- (the GuiObjects LiftParts.light lights) }.
local function button(
	m: Instance,
	front: number,
	out: number,
	y: number,
	zc: number,
	mark: string | { string } | number,
	font: Font?,
	axis: string?
): Button
	local b, set = L.Button, D.COPLANAR_SET
	local a = axis or Axis.X
	local x0, y0 = onAxis(a, front, y)
	local x1, y1 = onAxis(a, front + out * set, y)
	local x2, y2 = onAxis(a, front + out * 2 * set, y)
	local ring = Kit.tube(m, PART.ButtonRing, x0, y0, zc, x1, y1, zc, b.r + b.ring, F.LiftButtonRing, { decor = true })
	local cap = Kit.tube(m, PART.Button, x0, y0, zc, x2, y2, zc, b.r, F.LiftButton, { decor = true })
	local gui = ledGui(cap, Enum.NormalId.Right, b.pps)
	local dim = cap.Color:Lerp(UI.Led, markShare(false))
	local marks: { GuiObject } = {}
	if type(mark) == "number" then
		-- the arrow, Button.arrow of the cap's width tall, centred (the cap's face is square: its width either way)
		local tri = LiftGui.triangle(b.arrow, mark, UI)
		for _, f in LiftGui.draw(frame(gui, PART.Mark, (1 - tri.w) / 2, (1 - tri.h) / 2, tri.w, tri.h), tri, dim) do
			table.insert(marks, f)
		end
	elseif type(mark) == "table" then
		-- the bitmap's box, its aspect the bitmap's, its diagonal the b.mark square's, so it stays inside the cap's
		-- circle as the square does
		local aspect = #mark[1] / #mark
		local h = b.mark * math.sqrt(2 / (1 + aspect * aspect))
		local w = aspect * h
		for _, dot in dots(frame(gui, PART.Mark, (1 - w) / 2, (1 - h) / 2, w, h), mark) do
			dot.BackgroundColor3 = dim
			table.insert(marks, dot)
		end
	else
		local text = label(gui, PART.Mark, (1 - b.mark) / 2, b.mark, (1 - b.mark) / 2, b.mark, font :: Font, mark)
		text.TextTransparency = 1 - markShare(false)
		table.insert(marks, text)
	end
	return { ring = ring, cap = cap, marks = marks }
end

-- A button (button()'s { ring, cap, marks }, a call or car panel's) lit or at rest: its ring's finish
-- (Finish.LiftButtonLit or LiftButtonRing), and its marks full Led or dimmed by LedDim: a text by its transparency, a
-- drawn mark (the arrow's frames, which overlap, and the door symbols' dots) by its colour toward the cap's.
function LiftParts.light(lamp: Button, lit: boolean)
	Kit.finish(lamp.ring, if lit then F.LiftButtonLit else F.LiftButtonRing)
	local share = markShare(lit)
	local color = lamp.cap.Color:Lerp(UI.Led, share)
	for _, mark in lamp.marks do
		if mark:IsA(N.Class.TextLabel) then
			(mark :: TextLabel).TextTransparency = 1 - share
		else
			mark.BackgroundColor3 = color
		end
	end
end

-- a text label of a row in parent (a frame W by H px): piece's box (LiftGui's, px) as shares of the parent, its
-- TextSize and alignment, bottom-aligned (so its baseline is the row's), in font, Led
-- a Piece's align (LiftGui.Align's names) as the label's TextXAlignment
local ALIGN = table.freeze({
	[LiftGui.Align.Left] = Enum.TextXAlignment.Left,
	[LiftGui.Align.Right] = Enum.TextXAlignment.Right,
})
local function rowText(
	parent: Instance,
	name: string,
	piece: LiftGui.Piece,
	W: number,
	H: number,
	font: Font,
	text: string
): TextLabel
	local t = label(parent, name, piece.x / W, piece.w / W, piece.y / H, piece.h / H, font, text)
	t.TextScaled = false
	t.TextWrapped = false -- one line: TextBounds rounds up a px, and a wrapped remainder would be hidden
	t.TextSize = piece.size
	t.TextXAlignment = ALIGN[piece.align]
	t.TextYAlignment = Enum.TextYAlignment.Bottom
	return t
end

-- served's floors as the display rows read them (LiftGui.FloorNames)
local function namesOf(served: LiftGeometry.Served): { [string]: LiftGui.FloorNames }
	local out: { [string]: LiftGui.FloorNames } = {}
	for key, f in served.floors do
		out[key] = { n = f.n, ko = f.ko, en = f.en, label = f.label }
	end
	return out
end

-- An LED floor display showing car carName on the wall plane at plan x = face, facing out (+1 or -1 along plan x), as
-- wide as span (a door's { a0, a1 }) and Display.h tall from z0, showing floor until LiftClient fills it; its row
-- (LiftGui.displayRow) laid out for floors (its bank's live floor keys) of served (its bank's floors and car numbers:
-- LiftGeometry.Served), so every display of a bank is the same. Returns the screen.
local function display(
	m: Instance,
	prefix: string,
	face: number,
	out: number,
	span: { number },
	z0: number,
	carName: string,
	floor: string,
	floors: { string },
	served: LiftGeometry.Served
): BasePart
	local dp = L.Display
	local y, w, zc = (span[1] + span[2]) / 2, span[2] - span[1], z0 + dp.h / 2
	local _, front = faceplate(m, prefix .. N.Suffix.Glass, face, out, y, zc, w, dp.h, dp.t)
	local e = L.Bezel + dp.inset
	local screen = Kit.box(
		m,
		prefix,
		front,
		span[1] + e,
		z0 + e,
		front + out * D.COPLANAR_SET,
		span[2] - e,
		z0 + dp.h - e,
		F.LiftScreen,
		{ decor = true }
	)
	screen:SetAttribute(ATTR.LiftCar, carName)
	screen:SetAttribute(ATTR.FloorUnit, dp.FloorUnit)
	CollectionService:AddTag(screen, L.DisplayTag)
	local gui = ledGui(screen, if out > 0 then Enum.NormalId.Right else Enum.NormalId.Left, dp.pps)
	-- the inverted look's field, behind everything, clear until LiftClient fades it in
	local field = frame(gui, PART.Field, 0, 0, 1, 1)
	field.BackgroundColor3 = UI.InvertField
	field.ZIndex = 0
	-- the screen in its SurfaceGui's px, and its row
	local W, H = (w - 2 * e) * dp.pps, (dp.h - 2 * e) * dp.pps
	local widths = LiftGui.rowWidths(floors, namesOf(served), served.numbers, dp, function(text)
		return LiftParts.measure(text, FACE)
	end)
	local row = LiftGui.displayRow(widths, W, H, dp.ruleW * dp.pps, UI, dp)
	-- the car's section: its number, CarUnit after it
	rowText(gui, PART.Car, row.car, W, H, FACE, served.numbers[carName])
	rowText(gui, PART.CarUnit, row.carUnit, W, H, FACE, dp.CarUnit)
	-- the rule between the car's section and the floor's
	local rb = row.rule
	local rule = frame(gui, PART.Rule, rb.x / W, rb.y / H, rb.w / W, rb.h / H)
	rule.BackgroundColor3 = UI.Led
	rule.BackgroundTransparency = 0
	-- the arrow's box, its column kept while the arrow is hidden; the arrow each way in it, 1 / (1 + ArrowGlide) of it
	-- tall at its middle, hidden until LiftClient shows the car's way
	local tall = 1 + UI.ArrowGlide
	local ab = row.arrowBox
	local box = frame(gui, PART.ArrowBox, ab.x / W, ab.y / H, ab.w / W, ab.h / H)
	for dir, way in L.Ways do
		local arrow = frame(box, way, 0, (1 - 1 / tall) / 2, 1, 1 / tall)
		arrow:SetAttribute(ATTR.Dir, dir)
		arrow.Visible = false
		LiftGui.draw(arrow, LiftGui.triangle(row.arrow, dir, UI), UI.Led)
	end
	-- the floor's section: its figure, its unit after a numeral, its names, every text on the row's baseline
	local f = served.floors[floor]
	local figure, unit = LiftGui.floor(LiftGui.figureOf(floor, f.label), dp.FloorUnit)
	rowText(gui, PART.Number, row.number, W, H, FACE, figure)
	rowText(gui, PART.Unit, row.unit, W, H, FACE, unit)
	rowText(gui, PART.Name, row.name, W, H, FACE, LiftGui.names(f.ko, f.en))
	return screen
end

-- The held strip round a door's opening span (a door's { a0, a1 }) on the wall plane at plan x = face, facing out (+1
-- or -1 along plan x), from the floor z to the door head (doorH over it), its centreline set back from the opening's
-- edges by set, for car carName (and at a landing, floor). Returns its members.
local function heldStrip(
	m: Instance,
	face: number,
	out: number,
	span: { number },
	z: number,
	set: number,
	doorH: number,
	carName: string,
	floor: string?
): { BasePart }
	local hs = L.HeldStrip
	local x, zh = face + out * hs.t / 2, z + doorH + set
	local members: { BasePart } = Kit.trimRun(m, PART.HeldStrip, {
		{ x, span[1] - set, z },
		{ x, span[1] - set, zh },
		{ x, span[2] + set, zh },
		{ x, span[2] + set, z },
	}, { 1, 0, 0 }, hs.w, hs.t, F.LiftHeldOff, { decor = true, CastShadow = false })
	for _, part in members do
		part:SetAttribute(ATTR.LiftCar, carName)
		part:SetAttribute(ATTR.LiftFloor, floor)
		CollectionService:AddTag(part, L.HeldTag)
	end
	return members
end

-- ---------------------------------------------------------------- a car's shared pieces (both kinds)

-- The car's operating panel on its door wall's inner face (the plane u = plane across axis, facing out into the cab),
-- centred at v = c along the wall and CarPanel.z over the floor z: a faceplate (look's plate and bezel, else the lifts'
-- black glass in brass) with a button per floor in floors (the bank's live floor keys, lowest first), marked with its
-- figure (served's: LiftGui.figureOf), in a grid of
-- CarPanel.columns a Button.pitch apart, the highest floor first, filled row by row from the rider's left (a part row at
-- the bottom, from the left), over the door row (open in the first column, close in the last). Returns the buttons:
-- { floors = { [key] = button }, open, close } (each button { ring, marks }, as button() returns).
local function carPanel(
	m: Instance,
	axis: string,
	plane: number,
	out: number,
	c: number,
	z: number,
	floors: { string },
	served: LiftGeometry.Served,
	look: PanelLook?
): CarButtons
	local cp, pitch = L.CarPanel, L.Button.pitch
	local cols = cp.columns
	local rows = math.ceil(#floors / cols) -- floor rows; the door row is one more
	local w, h = (cols - 1) * pitch + 2 * cp.pad, rows * pitch + 2 * cp.pad
	local pz = z + cp.z
	local _, front = faceplate(m, PART.CarPanel, plane, out, c, pz, w, h, cp.t, axis, look)
	local top = pz + h / 2 - cp.pad
	-- a rider faces the wall, against out: their right hand is +out along plan y on a wall across x, and -out along plan
	-- x on a wall across y
	local right = if axis == Axis.Y then -out else out
	-- column k's centre along the wall (k from 0, the rider's left)
	local function column(k: number): number
		return c + right * (k - (cols - 1) / 2) * pitch
	end
	local byFloor: { [string]: Button } = {}
	for k, key in floors do
		local slot = #floors - k -- from 0, the highest floor first (floors is lowest first)
		local mark = LiftGui.figureOf(key, served.floors[key].label)
		byFloor[key] = button(m, front, out, column(slot % cols), top - (slot // cols) * pitch, mark, FACE, axis)
	end
	local zDoors = top - rows * pitch
	return {
		floors = byFloor,
		open = button(m, front, out, column(0), zDoors, DOOR_OPEN, nil, axis),
		close = button(m, front, out, column(cols - 1), zDoors, DOOR_CLOSE, nil, axis),
	}
end

-- The car's Cab in m: the inside, plan rect r from z to zTop, invisible, no collision, touch, query or audio collision,
-- a LiftHall interior zone (Kit.interior: a rider sees the hall as a guest in it does), m's PrimaryPart, carrying the
-- AudioEmitter (HumZone's roll-off) and the Hum and Chime AudioPlayers wired to it. Returns the cab, hum and chime.
local function cabin(m: Model, r: LiftGeometry.Rect, z: number, zTop: number): (BasePart, AudioPlayer, AudioPlayer)
	local cab = Kit.box(m, PART.Cab, r[1], r[2], z, r[3], r[4], zTop, P.Invisible, { decor = true })
	cab.CanQuery = false
	cab.AudioCanCollide = false
	Kit.interior(cab, Kit.Atmosphere.Interiors.Entries.LiftHall)
	m.PrimaryPart = cab
	local emitter = Kit.Audio.emitter(cab, Kit.Sound.Zones[L.HumZone])
	-- the hum loops while Lifts plays it, through a ride
	local hum = Kit.Audio.player(cab, L.Hum, true, false, PART.Hum)
	Kit.Audio.wire(cab, hum, emitter)
	-- the arrival chime, a one-shot Lifts plays as the doors open
	local chime = Kit.Audio.player(cab, L.Chime, false, false, PART.Chime)
	Kit.Audio.wire(cab, chime, emitter)
	return cab, hum, chime
end

-- A car's moving part (a leaf, its seam strip, a gate or a gate's stiffener) for the clients, tagged LeafTag: LiftCar
-- (carName), LiftShut (its shut CFrame in the cab's frame), LiftSlide (slide: the world offset fully open) and, on a car
-- with a door per floor, LiftServes (serves: the floors whose landing door it meets, comma-separated; LiftClient opens
-- it only there). A car's moving parts carry no LiftFloor: that marks a landing's.
local function tagLeaf(part: BasePart, carName: string, cab: BasePart, slide: Vector3, serves: string?)
	part:SetAttribute(ATTR.LiftCar, carName)
	part:SetAttribute(ATTR.LiftShut, cab.CFrame:ToObjectSpace(part.CFrame))
	part:SetAttribute(ATTR.LiftSlide, slide)
	if serves ~= nil then
		part:SetAttribute(ATTR.LiftServes, serves)
	end
	CollectionService:AddTag(part, L.LeafTag)
end

-- A doorway where someone holds a car's doors: plan rect d (from the car's door line to the landing's face, the door's
-- span), from z h high, in the cab's frame (zone, its centre, and zoneSize), with the leaves that collide while shut
-- and (a service car's) serves
local function doorway(
	cab: BasePart,
	d: LiftGeometry.Rect,
	z: number,
	h: number,
	leaves: { BasePart },
	serves: { [string]: boolean }?
): Doorway
	local centre = Kit.world((d[1] + d[3]) / 2, (d[2] + d[4]) / 2, z + h / 2)
	return {
		zone = cab.CFrame:ToObjectSpace(CFrame.new(centre)),
		zoneSize = Vector3.new(d[3] - d[1], h, d[4] - d[2]),
		leaves = leaves,
		serves = serves,
	}
end

-- the ways floor's call panel offers among floors (a bank's live floor keys, lowest first), top to bottom (+1 up,
-- -1 down): no up on the top floor, no down on the bottom
local function waysAt(floors: { string }, floor: string): { number }
	local at = table.find(floors, floor) :: number
	local ways = {}
	if at < #floors then
		table.insert(ways, 1)
	end
	if at > 1 then
		table.insert(ways, -1)
	end
	return ways
end

-- the SurfaceGui face of a box on a wall across axis, looking out (+1 or -1 along u): Right or Left across plan x,
-- Front or Back across plan y (plan y is world -Z, which a part's Front faces)
local function faceOut(axis: string, out: number): Enum.NormalId
	if axis == Axis.Y then
		return if out > 0 then Enum.NormalId.Front else Enum.NormalId.Back
	end
	return if out > 0 then Enum.NormalId.Right else Enum.NormalId.Left
end

-- Bank's call panel on floor (callPanel in the header; Kit.Lifts.CallPanel) on a landing wall's face (the plane u =
-- face across axis, facing out into the hall), centred at v = y, its buttons at CallPanel.z over the floor z, a button
-- per way in ways (top to bottom, waysAt's), its LED sized for every car number of numbers (its bank's: the served
-- numbers). Returns { part (the faceplate), buttons = { [way] = button }, prompts =
-- { [way] = ProximityPrompt }, led (the LED window's screen) }.
local function callPanel(
	m: Instance,
	axis: string,
	face: number,
	out: number,
	y: number,
	z: number,
	ways: { number },
	bank: string,
	floor: string,
	numbers: { [string]: string }
): CallPanel
	local cp, led, b = L.CallPanel, L.CallPanel.led, L.Button
	local zc = z + cp.z -- the buttons' centre
	local foot = zc - cp.h / 2
	-- the LED window over the buttons, led.gap clear of the upper ring's top as a panel with every way's button stands
	local ledFoot = zc + (WAYS - 1) / 2 * b.pitch + b.r + b.ring + led.gap
	local ledTop = ledFoot + led.h
	local top = ledTop + led.inset + L.Bezel
	local panel, front = faceplate(m, PART.CallPanel, face, out, y, (foot + top) / 2, cp.w, top - foot, cp.t, axis)
	panel:SetAttribute(ATTR.LiftBank, bank)
	panel:SetAttribute(ATTR.LiftFloor, floor)
	-- the buttons a pitch apart, centred on zc
	local buttons: { [number]: Button }, prompts: { [number]: ProximityPrompt } = {}, {}
	for k, way in ways do
		local zb = zc + ((#ways + 1) / 2 - k) * b.pitch
		buttons[way] = button(m, front, out, y, zb, way, nil, axis)
	end
	-- a prompt per way: the up one's over the faceplate's top, the down one's under its foot
	for _, way in ways do
		local a = Instance.new("Attachment")
		a.Name = N.Prefix.Prompt .. L.Ways[way]
		local px, py = onAxis(axis, front, y)
		local pz = if way > 0 then top + L.CallPrompt else foot - L.CallPrompt
		a.Position = panel.CFrame:PointToObjectSpace(Kit.world(px, py, pz))
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = L.PromptText
		prompt.ObjectText = L.WayWords[way]
		prompt.KeyboardKeyCode = keyCode(L.CallKeys[way].key)
		prompt.GamepadKeyCode = keyCode(L.CallKeys[way].pad)
		prompt.MaxActivationDistance = L.CallDistance
		prompt.RequiresLineOfSight = false
		prompt.Parent = a
		a.Parent = panel
		prompts[way] = prompt
	end
	CollectionService:AddTag(panel, L.CallTag)
	-- the LED window: a screen inset in the faceplate over the buttons, a row per way, the up row over the down
	local e = L.Bezel + led.inset
	local ledW = cp.w - 2 * e
	local screen = wallBox(
		m,
		PART.CallLed,
		axis,
		front,
		y - ledW / 2,
		ledFoot,
		front + out * D.COPLANAR_SET,
		y + ledW / 2,
		ledTop,
		F.LiftScreen,
		{ decor = true }
	)
	screen:SetAttribute(ATTR.LiftBank, bank)
	screen:SetAttribute(ATTR.LiftFloor, floor)
	CollectionService:AddTag(screen, L.CallLedTag)
	local gui = ledGui(screen, faceOut(axis, out), led.pps)
	-- a line per way the panel offers (LiftGui.ledRows: the arrow and the car's number, one row), each as tall as a
	-- two-way window's, so every LED's arrow and digit are one size; a one-way window's line stands centred. Each line
	-- carries its content's place for every car number and for none (LiftGui.ledAt: ledLine's, centred across), which
	-- LiftClient moves the arrow and the number to as it shows a number
	local W, H = ledW * led.pps, led.h * led.pps -- the window in its SurfaceGui's px
	local widths: { [string]: number }, numberW = { [""] = 0 }, 0
	for _, number in numbers do
		widths[number] = LiftParts.measure(number, LED_FACE)
		numberW = math.max(numberW, widths[number])
	end
	local l = LiftGui.ledRows(numberW, W, H, WAYS, led.pps / L.Display.pps, UI, led, L.Display)
	for k, way in ways do
		local row = frame(gui, L.Ways[way], 0, LiftGui.ledTop(l, k, #ways, H) / H, 1, l.rowH / H)
		row:SetAttribute(ATTR.Hall, L.hallName(bank, floor, way))
		for text, w in widths do
			local ax, nx = LiftGui.ledLine(l, w, W)
			local arrowAt, numberAt = LiftGui.ledAt(text)
			row:SetAttribute(arrowAt, Vector2.new(ax / W, l.arrow.y / l.rowH))
			row:SetAttribute(numberAt, Vector2.new(nx / W, l.number.y / l.rowH))
		end
		local ax, nx = LiftGui.ledLine(l, 0, W)
		local ab = l.arrow
		local arrow = frame(row, PART.Arrow, ax / W, ab.y / l.rowH, ab.w / W, ab.h / l.rowH)
		arrow.Visible = false
		LiftGui.draw(arrow, LiftGui.triangle(l.rowH, way, UI), UI.Led)
		local number = table.clone(l.number)
		number.x = nx
		rowText(row, PART.Number, number, W, l.rowH, LED_FACE, "")
	end
	return { part = panel, buttons = buttons, prompts = prompts, led = screen }
end

LiftParts.UI = UI
LiftParts.FACE = FACE
LiftParts.rect = rect
LiftParts.onAxis = onAxis
LiftParts.wallBox = wallBox
LiftParts.faceplate = faceplate
LiftParts.ledGui = ledGui
LiftParts.frame = frame
LiftParts.label = label
LiftParts.display = display
LiftParts.heldStrip = heldStrip
LiftParts.carPanel = carPanel
LiftParts.cabin = cabin
LiftParts.tagLeaf = tagLeaf
LiftParts.doorway = doorway
LiftParts.waysAt = waysAt
LiftParts.callPanel = callPanel

return LiftParts
