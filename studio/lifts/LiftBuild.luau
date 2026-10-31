-- The lifts' constructor (phase 5o; docs/detail-notes/5o/lifts.md): the six passenger cars, and on every floor the lifts
-- serve the banks' call panels and the landing displays; the service car (brief 22 B1, LiftBuild.service) and its call
-- panels (LiftBuild.serviceLanding); into Workspace.<Kit.Lifts.Folder>, outside Workspace.Dalbit.Building
-- (the cars move, so the Building's snapshot never sees them). Lifts.start builds it at server start, so it always
-- matches the live code and the floors whose lobbies are built; LiftBuild.build can also be called in Edit (the joints
-- and locks gates; offline: studio/lifts/tests/liftbuild.py). Nothing here is structural: the cars move, the panels and
-- displays are fittings.
--
-- A car (Model CarName .. i, ModelStreamingMode Persistent, PrimaryPart its Cab) at its shaft behind door i (Lifts.shaft
-- s), its floor flush with the floor's lobby floor:
--   CarFloor       stone, behind the front wall, CarFloorT thick
--   CarSill        brass, in the doorway under the leaves, the front wall's depth
--   CarJamb (2)    the front wall beside the door, CarFront thick, floor slab to roof; stainless (Finish.LiftJamb)
--   CarHead        the front wall over the door (Plan.LIFT_DOOR_H high); stainless
--   CarWall (2)    the side walls, CarWall thick, from the back to the front wall, floor to ceiling; stainless
--   CarBack        the back wall between them; stainless
--   CarCeiling     stainless (Finish.LiftCarCeiling), CarCeilingT thick, CarH over the floor
--   CarDiffuser    a cool-white LED panel under the ceiling, DiffuserInset in from the walls, with the LiftCar light
--   DiffuserFrame  its brass ring (Kit.trimRect, 4 members)
--   Handrail       brass along the side and back walls (Kit.trimRun, 3 members, the free ends butting the front wall)
--   CarPanel       the operating panel on the front wall's inner face beside the door, centred on the jamb beside the
--                  door's upper (y) edge, clear of the leaves' path (they slide inside the front wall): a black glass
--                  faceplate (Finish.LiftButtonPlate) in its brass bezel (CarPanelBezel, Kit.trimFrame, 4 members),
--                  a button per live floor marked with its key in a grid of CarPanel.columns, the highest floor first,
--                  filled row by row from the rider's left (a part row at the bottom, from the left), over the door
--                  row (Kit.Display's DoorOpen in the first column, DoorClose in the last); each button a ButtonRing
--                  and a Button cap (below). Decorative: the HUD works the lift. Lifts lights (LiftBuild.light) a
--                  floor's button while that floor is one of the car's calls, open while the doors open and close
--                  while they close
--   CarDisplay     the LED floor display over the doors on the front wall's inner face (below), a gap
--                  (Display.gap) over the door head
--   HeldStrip (3)  the held strip round the door on the front wall's inner face (below)
--   CarDoor (2)    the graphite leaves (Finish.LiftCarDoor) in the front wall's middle, LEAF_T thick, door high, on
--                  Lifts.shaft's leaves, the first stopping Seam.w short of the door's middle (the leaves collide while
--                  shut: the record's doorway)
--   LiftSeam       Kit.Lifts.Seam's strip in that gap (Seam.finish, Seam.d back from both of the leaves' faces): the
--                  dark reveal between the leaves, filling it, so the shut car is light-tight; it rides the first leaf.
--                  The leaves and the strip tagged LeafTag with LiftCar, LiftShut (their shut CFrame in the Cab's
--                  frame) and LiftSlide
--   Cab            invisible, no collision, touch, query or audio collision: the inside, door line to back wall,
--                  floor to ceiling; it carries the AudioEmitter (the lobby zone's roll-off) and the Hum and Chime
--                  AudioPlayers wired to it, and is a LiftHall interior zone (Kit.interior)
-- A landing (Model Landing_<floor>), against each bank's lobby wall (Lifts.doors' faces) at the floor's level:
--   CallPanel      per bank, the black glass faceplate centred between its first two doors, its buttons at
--                  CallPanel.z (callPanel, below)
--   Display        per door, the LED floor display over the door (below)
--   Directory      once a landing, the hall's directory board (below), on the bank Kit.Lifts.Directory.Bank's wall
--                  between its door Between and the next: a black glass faceplate in a brass bezel and its screen
--   HeldStrip (3)  per door, the held strip round it (below), on its architrave on a framed floor
-- A held strip (Kit.Lifts.HeldStrip): an LED strip round a lift door, up each jamb from the floor and across the head
-- (Kit.trimRun, 3 members), HeldStrip.t proud of the face it sits on: on a framed floor (Kit.Lifts.Floors' framed)
-- along the middle of the architrave's face, else tight round the opening. Finish.LiftHeldOff (dark Neon), decor;
-- tagged HeldTag with LiftCar and, at a landing, LiftFloor: LiftClient pulses it amber while its car is held.
-- The look is Kit.Display's (the house UI kit: black glass, cool-white LED), read directly. Every arrow is the one lift
-- arrow, ReplicatedStorage.DalbitLifts.LiftGui's triangle (a solid triangle with softly rounded corners, drawn as GUI
-- frames by LiftGui.draw), the same shape as on the HUD.
-- A button (both panels; Kit.Lifts.Button): ButtonRing, a disc ring wider than the cap, COPLANAR_SET proud of the glass
-- (Finish.LiftButtonRing at rest, LiftButtonLit lit), and Button, the cap (Finish.LiftButton) COPLANAR_SET proud of
-- the ring, its mark in a self-lit SurfaceGui on its outer face: a floor key in Kit.Display's Led, a door symbol drawn
-- in Led dots, or a call button's arrow (Button.arrow of the cap's width); dimmed by LedDim until lit (LiftBuild.light:
-- text by its transparency, drawn marks by their colour toward the cap's, as the arrow's frames overlap). The rings and
-- caps are decor (no collision or touch).
-- A call panel (callPanel; Kit.Lifts.CallPanel): the black glass faceplate (CallPanel) in its brass bezel
-- (CallPanelBezel, 4 members), tagged CallTag, with LiftBank and LiftFloor; a button per way the floor offers, an up
-- button over a down one (the up one left off the top live floor and the down one off the bottom), each way's lit while
-- its hall call waits; a ProximityPrompt per way (PromptText, its way's word as ObjectText (WayWords), the way's CallKeys,
-- CallDistance) in an Attachment (Prompt_<way>) CallPrompt over the faceplate's top (up) or under its foot (down); and
-- over the buttons the LED window, CallLed: a screen (Finish.LiftScreen) inset in the faceplate, COPLANAR_SET proud of
-- the glass, tagged CallLedTag with LiftBank and LiftFloor, its self-lit SurfaceGui a line per way (a frame named the
-- way, with Hall: Kit.Lifts.hallName's attribute for that call), each one row (LiftGui.ledRows): the way's arrow
-- (Arrow, hidden) and the car's number after it (Number, empty), which LiftClient shows from
-- ReplicatedStorage.DalbitLifts' Halls.
-- An LED floor display (Kit.Lifts.Display; over every landing door and in every car): a black glass faceplate as wide
-- as the door in its brass bezel (DisplayGlass, DisplayGlassBezel), and Display, the screen (Finish.LiftScreen) inset
-- in it, COPLANAR_SET proud of the glass, tagged DisplayTag with LiftCar (the car it shows), FloorUnit (Display's,
-- for LiftGui.floor) and, over a landing door, LiftFloor (that landing's floor) and Halls (the Halls attributes of the
-- hall calls at that floor in its car's bank, comma-separated), carrying a self-lit SurfaceGui that LiftClient fills:
-- Field, behind the rest, Kit.Display's InvertField, clear until LiftClient fades it in for the inverted look
-- (Kit.Lifts.InvertStates); then one row, left to right (LiftGui.displayRow, from the texts' widths LiftBuild.measure
-- takes with TextService at server start): Car, the car's number (Kit.Lifts.Numbers), and CarUnit, Display.CarUnit
-- small after it; Rule, a thin Led line; ArrowBox, holding the arrow each way (frames named by Kit.Lifts.Ways with
-- Dir, 1 or -1; LiftClient shows the car's way and glides it while the car rides), its column kept while hidden;
-- Number, the floor's figure, and Unit, its FloorUnit small after a numeral; and Name, the floor's Korean and English
-- names, every text on the figure's baseline. Every text in Kit.Display's label face (LabelFont). Cool white (the
-- user's lit-sign exception for the lift displays, DECISIONS 5o-35).
-- A directory board (Kit.Lifts.Directory; one on every landing, in every lift hall): the displays' look, wider and
-- taller, on the wall between two doors of one bank, clear of their architraves, the call panels and the lobby's
-- console (the back wall), over the lobby's bench on that wall (its foot clear over the seat). The screen lists every
-- live floor, the highest first: Kit.Venues' title, then a row per floor, its key, the floor's Korean and English names
-- (Kit.Lifts.Floors) and its venues (Kit.Venues.line, none for the street and the garden), all in Kit.Display's label
-- face and Led; the hall's own floor's row is lit (a backing and a bar in Kit.Display's RingLit) and the other floors'
-- text dimmer (Directory.Rest). The venues are Kit.Venues', the one source the lobby signs also read.
-- Mirror of studio/lifts/LiftBuild.luau in the project folder (ServerScriptService.DalbitLifts.LiftBuild).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local DalbitBuild = ServerStorage:WaitForChild("DalbitBuild")
local Kit = require(DalbitBuild:WaitForChild("Kit"))
-- the one lift arrow's geometry and drawing, the clients' own (Rojo puts studio/lifts/client there)
local LiftGui = require(ReplicatedStorage:WaitForChild(Kit.Lifts.Folder):WaitForChild("LiftGui"))

local Plan, P, D, F = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish
local L = Kit.Lifts

local LiftBuild = {}

local UI = Kit.Display
-- Kit.Display's label face as a FontFace: every lift text (floor numbers, names, key labels), Hangul included
local FACE = Font.new(UI.LabelFont, Enum.FontWeight[UI.LabelFontWeight])
-- the call LED's car numbers: the same face at Kit.Lifts.CallPanel.led's numberWeight
local LED_FACE = Font.new(UI.LabelFont, Enum.FontWeight[L.CallPanel.led.numberWeight])
-- Kit.Display's dot bitmaps as rows, top to bottom: the door symbols
local DOOR_OPEN, DOOR_CLOSE = string.split(UI.DoorOpen, ","), string.split(UI.DoorClose, ",")
-- the ways a call panel may offer (Kit.Lifts.Ways' count): a panel's outline is the one with every way's button
local WAYS = 0
for _ in L.Ways do
	WAYS += 1
end

-- text's width per px of TextSize in font (a lift text's face): TextService's measure at Kit.Lifts.Display.textMax,
-- once per text and face; where TextService cannot measure (the offline build mock, or a failure, which warns once),
-- LiftGui.estimate's width model, wider than the face's own, so a row laid out from it still fits
local TextService = game:GetService("TextService")
local measured = {} -- font -> { [text] = width }
local measureFails = false
function LiftBuild.measure(text: string, font: Font): number
	local cache = measured[font]
	if not cache then
		cache = {}
		measured[font] = cache
	end
	if cache[text] == nil then
		local dp = L.Display
		local ok, size = false, nil
		if not measureFails then
			ok, size = pcall(function()
				local params = Instance.new("GetTextBoundsParams")
				params.Text = text
				params.Font = font
				params.Size = dp.textMax
				return TextService:GetTextBoundsAsync(params)
			end)
			if not ok then
				measureFails = true
				warn("LiftBuild: TextService cannot measure the lift texts (" .. tostring(size)
					.. "); the displays are laid out from the width model")
			end
		end
		cache[text] = if ok then size.X / dp.textMax else LiftGui.estimate(text, dp.estimate)
	end
	return cache[text]
end

-- the world offset that slides part (a leaf, or the seam strip riding one) fully open: width (the span its leaf
-- shuts, from its jamb to the door's middle mid) and COPLANAR_SET along axis, away from mid, so the open leaf's leading
-- edge parks inside its jamb, never in the jamb's face (z-fighting)
function LiftBuild.slide(part: BasePart, mid: Vector3, axis: Vector3, width: number): Vector3
	local side = if (part.Position - mid):Dot(axis) >= 0 then 1 else -1
	return axis * side * (width + D.COPLANAR_SET)
end

-- the world offset that raises part (a service lift leaf or gate, or a piece riding it) fully open: height (the door's)
-- and COPLANAR_SET straight up, so the open leaf's foot parks inside the wall over the door, never in its head's face
function LiftBuild.rise(height: number): Vector3
	return (Kit.world(0, 0, 1) - Kit.world(0, 0, 0)) * (height + D.COPLANAR_SET)
end

-- the plan rect {x0, y0, x1, y1} between two x and two y in any order
local function rect(xa: number, ya: number, xb: number, yb: number): { number }
	return { math.min(xa, xb), math.min(ya, yb), math.max(xa, xb), math.max(ya, yb) }
end

-- Walls across a plan axis (a lift door's axis, Lifts.at): "x", the wall's normal runs along plan x (u = x) and the wall
-- along y (v = y); "y", the normal along y (u = y) and the wall along x (v = x). The plan x and y of (u, v)
local function onAxis(axis: string, u: number, v: number): (number, number)
	if axis == "y" then
		return v, u
	end
	return u, v
end

-- a box from (u0, v0, z0) to (u1, v1, z1) on a wall across axis (Kit.box)
local function wallBox(m: Instance, name: string, axis: string, u0: number, v0: number, z0: number, u1: number,
	v1: number, z1: number, finish, opts): BasePart
	local x0, y0 = onAxis(axis, u0, v0)
	local x1, y1 = onAxis(axis, u1, v1)
	return Kit.box(m, name, x0, y0, z0, x1, y1, z1, finish, opts)
end

-- A faceplate on the wall plane u = face across axis (default "x"), standing out toward out (+1 or -1 along u), centred
-- at v = y along the wall and zc up, its outline w along the wall and h tall: the plate t proud inside a bezel
-- (Kit.trimFrame) Kit.Lifts.Bezel wide round the outline and COPLANAR_SET prouder; black glass in the lifts' brass
-- (Finish.LiftButtonPlate, LiftButtonBezel), or look's plate and bezel. Returns the plate and its face's u.
local function faceplate(m: Instance, name: string, face: number, out: number, y: number, zc: number, w: number,
	h: number, t: number, axis: string?, look: { plate: any, bezel: any }?): (BasePart, number)
	local a = axis or "x"
	local bz, d = L.Bezel, t + D.COPLANAR_SET
	local glass = wallBox(m, name, a, face, y - w / 2 + bz, zc - h / 2 + bz, face + out * t, y + w / 2 - bz,
		zc + h / 2 - bz, if look then look.plate else F.LiftButtonPlate)
	Kit.trimFrame(m, name .. "Bezel", if a == "y" then "x" else "y", y - w / 2, y + w / 2, face + out * d / 2,
		zc - h / 2, zc + h / 2, bz, d, if look then look.bezel else F.LiftButtonBezel, { decor = true })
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

-- a dot bitmap (rows top to bottom, "#" lit) drawn in Led dots filling parent, a frame of the bitmap's aspect (its
-- columns over its rows, as the dots are square): a frame per run of lit dots in a row. Returns the dots.
local function dots(parent: Instance, bitmap: { string }): { Frame }
	local rows, out = #bitmap, {}
	for k = 1, rows do
		local row = bitmap[k]
		local cols = #row
		local c = 1
		while c <= cols do
			local c0, c1 = string.find(row, "#+", c)
			if not c0 then
				break
			end
			local dot = frame(parent, "Dot", (c0 - 1) / cols, (k - 1) / rows, (c1 - c0 + 1) / cols, 1 / rows)
			dot.BackgroundColor3 = UI.Led
			dot.BackgroundTransparency = 0
			table.insert(out, dot)
			c = c1 + 1
		end
	end
	return out
end

-- a text label in parent: x and width, top and height as shares of the parent, in font, Led
local function label(parent: Instance, name: string, x: number, w: number, y: number, h: number, font: Font,
	text: string): TextLabel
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

-- A flush round button on a faceplate whose glass face is the plane u = front across axis (default "x"), facing out,
-- centred at (v = y, zc): its ring and its cap with mark on the cap's outer face (a Kit.tube's local X runs from its
-- first point to its second, so its Right face looks out): a text in font, a dot bitmap (Kit.Display's door symbols),
-- or a way (1 up, -1 down: LiftGui's arrow). The mark starts dim (LedDim). Returns the button: { ring, cap, marks
-- (the GuiObjects LiftBuild.light lights) }.
local function button(m: Instance, front: number, out: number, y: number, zc: number, mark: string | { string } | number,
	font: Font?, axis: string?)
	local b, set = L.Button, D.COPLANAR_SET
	local a = axis or "x"
	local x0, y0 = onAxis(a, front, y)
	local x1, y1 = onAxis(a, front + out * set, y)
	local x2, y2 = onAxis(a, front + out * 2 * set, y)
	local ring = Kit.tube(m, "ButtonRing", x0, y0, zc, x1, y1, zc, b.r + b.ring, F.LiftButtonRing, { decor = true })
	local cap = Kit.tube(m, "Button", x0, y0, zc, x2, y2, zc, b.r, F.LiftButton, { decor = true })
	local gui = ledGui(cap, Enum.NormalId.Right, b.pps)
	local dim = cap.Color:Lerp(UI.Led, markShare(false))
	local marks
	if type(mark) == "number" then
		-- the arrow, Button.arrow of the cap's width tall, centred (the cap's face is square: its width either way)
		local tri = LiftGui.triangle(b.arrow, mark, UI)
		marks = LiftGui.draw(frame(gui, "Mark", (1 - tri.w) / 2, (1 - tri.h) / 2, tri.w, tri.h), tri, dim)
	elseif type(mark) == "table" then
		-- the bitmap's box, its aspect the bitmap's, its diagonal the b.mark square's, so it stays inside the cap's
		-- circle as the square does
		local aspect = #mark[1] / #mark
		local h = b.mark * math.sqrt(2 / (1 + aspect * aspect))
		local w = aspect * h
		marks = dots(frame(gui, "Mark", (1 - w) / 2, (1 - h) / 2, w, h), mark)
		for _, dot in marks do
			dot.BackgroundColor3 = dim
		end
	else
		local text = label(gui, "Mark", (1 - b.mark) / 2, b.mark, (1 - b.mark) / 2, b.mark, font :: Font, mark :: string)
		text.TextTransparency = 1 - markShare(false)
		marks = { text }
	end
	return { ring = ring, cap = cap, marks = marks }
end

-- A button (button()'s { ring, cap, marks }, a call or car panel's) lit or at rest: its ring's finish
-- (Finish.LiftButtonLit or LiftButtonRing), and its marks full Led or dimmed by LedDim: a text by its transparency, a
-- drawn mark (the arrow's frames, which overlap, and the door symbols' dots) by its colour toward the cap's.
function LiftBuild.light(button, lit: boolean)
	Kit.finish(button.ring, if lit then F.LiftButtonLit else F.LiftButtonRing)
	local share = markShare(lit)
	local color = button.cap.Color:Lerp(UI.Led, share)
	for _, mark in button.marks do
		if mark:IsA("TextLabel") then
			mark.TextTransparency = 1 - share
		else
			mark.BackgroundColor3 = color
		end
	end
end

-- a text label of a row in parent (a frame W by H px): piece's box (LiftGui's, px) as shares of the parent, its
-- TextSize and alignment, bottom-aligned (so its baseline is the row's), in font, Led
local function rowText(parent: Instance, name: string, piece, W: number, H: number, font: Font, text: string): TextLabel
	local t = label(parent, name, piece.x / W, piece.w / W, piece.y / H, piece.h / H, font, text)
	t.TextScaled = false
	t.TextWrapped = false -- one line: TextBounds rounds up a px, and a wrapped remainder would be hidden
	t.TextSize = piece.size
	t.TextXAlignment = Enum.TextXAlignment[piece.align]
	t.TextYAlignment = Enum.TextYAlignment.Bottom
	return t
end

-- An LED floor display showing car carName on the wall plane at plan x = face, facing out (+1 or -1 along plan x), as
-- wide as span (a door's { a0, a1 }) and Display.h tall from z0, showing floor until LiftClient fills it; its row
-- (LiftGui.displayRow) laid out for floors (the live floor keys), so every display of a build is the same. Returns the
-- screen.
local function display(m: Instance, prefix: string, face: number, out: number, span: { number }, z0: number,
	carName: string, floor: string, floors: { string }): BasePart
	local dp = L.Display
	local y, w, zc = (span[1] + span[2]) / 2, span[2] - span[1], z0 + dp.h / 2
	local _, front = faceplate(m, prefix .. "Glass", face, out, y, zc, w, dp.h, dp.t)
	local e = L.Bezel + dp.inset
	local screen = Kit.box(m, prefix, front, span[1] + e, z0 + e, front + out * D.COPLANAR_SET, span[2] - e,
		z0 + dp.h - e, F.LiftScreen, { decor = true })
	screen:SetAttribute("LiftCar", carName)
	screen:SetAttribute("FloorUnit", dp.FloorUnit)
	CollectionService:AddTag(screen, L.DisplayTag)
	local gui = ledGui(screen, if out > 0 then Enum.NormalId.Right else Enum.NormalId.Left, dp.pps)
	-- the inverted look's field, behind everything, clear until LiftClient fades it in
	local field = frame(gui, "Field", 0, 0, 1, 1)
	field.BackgroundColor3 = UI.InvertField
	field.ZIndex = 0
	-- the screen in its SurfaceGui's px, and its row
	local W, H = (w - 2 * e) * dp.pps, (dp.h - 2 * e) * dp.pps
	local widths = LiftGui.rowWidths(floors, L.Floors, L.Numbers, dp, function(text)
		return LiftBuild.measure(text, FACE)
	end)
	local row = LiftGui.displayRow(widths, W, H, dp.ruleW * dp.pps, UI, dp)
	-- the car's section: its number, CarUnit after it
	rowText(gui, "Car", row.car, W, H, FACE, L.Numbers[carName])
	rowText(gui, "CarUnit", row.carUnit, W, H, FACE, dp.CarUnit)
	-- the rule between the car's section and the floor's
	local rb = row.rule
	local rule = frame(gui, "Rule", rb.x / W, rb.y / H, rb.w / W, rb.h / H)
	rule.BackgroundColor3 = UI.Led
	rule.BackgroundTransparency = 0
	-- the arrow's box, its column kept while the arrow is hidden; the arrow each way in it, 1 / (1 + ArrowGlide) of it
	-- tall at its middle, hidden until LiftClient shows the car's way
	local tall = 1 + UI.ArrowGlide
	local ab = row.arrowBox
	local box = frame(gui, "ArrowBox", ab.x / W, ab.y / H, ab.w / W, ab.h / H)
	for dir, way in L.Ways do
		local arrow = frame(box, way, 0, (1 - 1 / tall) / 2, 1, 1 / tall)
		arrow:SetAttribute("Dir", dir)
		arrow.Visible = false
		LiftGui.draw(arrow, LiftGui.triangle(row.arrow, dir, UI), UI.Led)
	end
	-- the floor's section: its figure, its unit after a numeral, its names, every text on the row's baseline
	local figure, unit = LiftGui.floor(floor, dp.FloorUnit)
	rowText(gui, "Number", row.number, W, H, FACE, figure)
	rowText(gui, "Unit", row.unit, W, H, FACE, unit)
	local f = L.Floors[floor]
	rowText(gui, "Name", row.name, W, H, FACE, LiftGui.names(f.ko, f.en))
	return screen
end

-- The held strip round a door's opening span (a door's { a0, a1 }) on the wall plane at plan x = face, facing out (+1
-- or -1 along plan x), from the floor z to the door head, its centreline set back from the opening's edges by set, for
-- car carName (and at a landing, floor). Returns its members.
local function heldStrip(m: Instance, face: number, out: number, span: { number }, z: number, set: number,
	carName: string, floor: string?): { BasePart }
	local hs = L.HeldStrip
	local x, zh = face + out * hs.t / 2, z + Plan.LIFT_DOOR_H + set
	local members = Kit.trimRun(m, "HeldStrip", {
		{ x, span[1] - set, z }, { x, span[1] - set, zh }, { x, span[2] + set, zh }, { x, span[2] + set, z },
	}, { 1, 0, 0 }, hs.w, hs.t, F.LiftHeldOff, { decor = true, CastShadow = false })
	for _, part in members do
		part:SetAttribute("LiftCar", carName)
		part:SetAttribute("LiftFloor", floor)
		CollectionService:AddTag(part, L.HeldTag)
	end
	return members
end

-- A directory board's layout (Kit.Lifts.Directory's spacing), px of its screen's SurfaceGui: W the screen's width and
-- venues a flag per row, the highest floor first (whether that floor has a venues line). Returns H (the screen's
-- height: the margin, the title's row, titleGap, the rows and the margin), title (its text's box in the screen, pad
-- inside its row) and rows, each { row (its box in the screen, the lit backing), then in the row: bar (the lit bar at
-- its left edge), key, name and venues (nil where the floor has none) }; a box is { x, y, w, h }. Every text stands
-- pad inside its row, the key and the names space apart and the name and the venues rowGap apart, so no text meets
-- an edge, the bar or another text.
function LiftBuild.directoryLayout(W: number, venues: { boolean })
	local dr = L.Directory
	local m, pad = dr.margin, dr.pad
	local titleH, rowH = dr.title * dr.pps, dr.row * dr.pps
	local inner = W - 2 * m -- a row's width, between the margins
	local tw = inner - 2 * pad -- its text's width, inside its pad
	local keyW = tw * dr.key
	local nameW = tw - keyW - dr.space
	local lines = rowH - 2 * pad - dr.rowGap -- a row's two lines' height
	local nameH = lines * dr.nameShare
	assert(keyW > 0 and nameW > 0 and lines > 0 and titleH > 2 * pad,
		"LiftBuild.directoryLayout: no room for the text inside the spacing")
	local out = { title = { x = m + pad, y = m + pad, w = tw, h = titleH - 2 * pad }, rows = {} }
	local y = m + titleH + dr.titleGap
	for _, hasVenues in venues do
		local nx = pad + keyW + dr.space
		table.insert(out.rows, {
			row = { x = m, y = y, w = inner, h = rowH },
			bar = { x = 0, y = 0, w = dr.HereBar, h = rowH },
			key = { x = pad, y = pad, w = keyW, h = rowH - 2 * pad },
			name = { x = nx, y = if hasVenues then pad else (rowH - nameH) / 2, w = nameW, h = nameH },
			venues = if hasVenues then { x = nx, y = pad + nameH + dr.rowGap, w = nameW, h = lines - nameH } else nil,
		})
		y += rowH
	end
	out.H = y + m
	return out
end

-- puts a GUI object at box { x, y, w, h }, px in its parent
local function place(g: GuiObject, box)
	g.Position = UDim2.fromOffset(box.x, box.y)
	g.Size = UDim2.fromOffset(box.w, box.h)
	return g
end

-- The hall's directory board on floor's landing, on the wall of the doors a and b (Lifts.doors entries, the same bank:
-- a's south neighbour of b), listing floors (the live floor keys, lowest first), floor's row lit, laid out by
-- LiftBuild.directoryLayout. Returns the screen.
local function directory(m: Instance, floor: string, a, b, floors: { string }): BasePart
	local dr = L.Directory
	local face, out = a.face + a.inward * Kit.LiftHall.CLAD_D, a.inward -- on the hall's wall cladding (Kit.LiftHall)
	local gap = D.LIFT_FRAME_W + dr.Margin
	local y0, y1 = a.a1 + gap, b.a0 - gap
	local e = L.Bezel + dr.inset
	local keys, venues = {}, {}
	for k = #floors, 1, -1 do
		table.insert(keys, floors[k])
		table.insert(venues, Kit.Venues.line(floors[k]) ~= nil)
	end
	local layout = LiftBuild.directoryLayout((y1 - y0 - 2 * e) * dr.pps, venues)
	local w, h = y1 - y0, layout.H / dr.pps + 2 * e
	local zc = L.Floors[floor].z + dr.z
	local _, front = faceplate(m, "DirectoryGlass", face, out, (y0 + y1) / 2, zc, w, h, dr.t)
	local screen = Kit.box(m, "Directory", front, y0 + e, zc - h / 2 + e, front + out * D.COPLANAR_SET, y1 - e,
		zc + h / 2 - e, F.LiftScreen, { decor = true })
	local gui = ledGui(screen, if out > 0 then Enum.NormalId.Right else Enum.NormalId.Left, dr.pps)
	place(label(gui, "Title", 0, 1, 0, 1, FACE, Kit.Venues.Title), layout.title)
	for i, key in keys do
		local here = key == floor
		local f, box = L.Floors[key], layout.rows[i]
		local row = place(frame(gui, "Row_" .. key, 0, 0, 1, 1), box.row)
		if here then
			row.BackgroundColor3 = UI.RingLit
			row.BackgroundTransparency = dr.HereTint
			local bar = place(frame(row, "Here", 0, 0, 1, 1), box.bar)
			bar.BackgroundColor3 = UI.RingLit
			bar.BackgroundTransparency = 0
		end
		local rest = if here then 0 else dr.Rest
		local number = place(label(row, "Key", 0, 1, 0, 1, FACE, key), box.key)
		-- the names over the venues, or centred in the row where there are none
		local lines = { number, place(label(row, "Name", 0, 1, 0, 1, FACE, f.ko .. " " .. f.en), box.name) }
		if box.venues then
			table.insert(lines, place(label(row, "Venues", 0, 1, 0, 1, FACE, Kit.Venues.line(key) :: string), box.venues))
		end
		for _, t in lines do
			t.TextTransparency = rest
			if t ~= number then
				t.TextXAlignment = Enum.TextXAlignment.Left
			end
		end
	end
	return screen
end

-- ---------------------------------------------------------------- a car's shared pieces (both kinds)

-- The car's operating panel on its door wall's inner face (the plane u = plane across axis, facing out into the cab),
-- centred at v = c along the wall and CarPanel.z over the floor z: a faceplate (look's plate and bezel, else the lifts'
-- black glass in brass) with a button per floor in floors (the bank's live floor keys, lowest first) in a grid of
-- CarPanel.columns a Button.pitch apart, the highest floor first, filled row by row from the rider's left (a part row at
-- the bottom, from the left), over the door row (open in the first column, close in the last). Returns the buttons:
-- { floors = { [key] = button }, open, close } (each button { ring, marks }, as button() returns).
local function carPanel(m: Instance, axis: string, plane: number, out: number, c: number, z: number,
	floors: { string }, look: { plate: any, bezel: any }?)
	local cp, pitch = L.CarPanel, L.Button.pitch
	local cols = cp.columns
	local rows = math.ceil(#floors / cols) -- floor rows; the door row is one more
	local w, h = (cols - 1) * pitch + 2 * cp.pad, rows * pitch + 2 * cp.pad
	local pz = z + cp.z
	local _, front = faceplate(m, "CarPanel", plane, out, c, pz, w, h, cp.t, axis, look)
	local top = pz + h / 2 - cp.pad
	-- a rider faces the wall, against out: their right hand is +out along plan y on a wall across x, and -out along plan
	-- x on a wall across y
	local right = if axis == "y" then -out else out
	-- column k's centre along the wall (k from 0, the rider's left)
	local function column(k: number): number
		return c + right * (k - (cols - 1) / 2) * pitch
	end
	local buttons = { floors = {} }
	for k, key in floors do
		local slot = #floors - k -- from 0, the highest floor first (floors is lowest first)
		buttons.floors[key] = button(m, front, out, column(slot % cols), top - (slot // cols) * pitch, key, FACE, axis)
	end
	local zDoors = top - rows * pitch
	buttons.open = button(m, front, out, column(0), zDoors, DOOR_OPEN, nil, axis)
	buttons.close = button(m, front, out, column(cols - 1), zDoors, DOOR_CLOSE, nil, axis)
	return buttons
end

-- The car's Cab in m: the inside, plan rect r from z to zTop, invisible, no collision, touch, query or audio collision,
-- a LiftHall interior zone (Kit.interior: a rider sees the hall as a guest in it does), m's PrimaryPart, carrying the
-- AudioEmitter (HumZone's roll-off) and the Hum and Chime AudioPlayers wired to it. Returns the cab, hum and chime.
local function cabin(m: Model, r: { number }, z: number, zTop: number): (BasePart, Instance, Instance)
	local cab = Kit.box(m, "Cab", r[1], r[2], z, r[3], r[4], zTop, P.Invisible, { decor = true })
	cab.CanQuery = false
	cab.AudioCanCollide = false
	Kit.interior(cab, Kit.Atmosphere.Interiors.Entries.LiftHall)
	m.PrimaryPart = cab
	local emitter = Kit.Audio.emitter(cab, Kit.Sound.Zones[L.HumZone])
	-- the hum loops while Lifts plays it, through a ride
	local hum = Kit.Audio.player(cab, L.Hum, true, false, "Hum")
	Kit.Audio.wire(cab, hum, emitter)
	-- the arrival chime, a one-shot Lifts plays as the doors open
	local chime = Kit.Audio.player(cab, L.Chime, false, false, "Chime")
	Kit.Audio.wire(cab, chime, emitter)
	return cab, hum, chime
end

-- A car's moving part (a leaf, its seam strip, a gate or a gate's stiffener) for the clients, tagged LeafTag: LiftCar
-- (carName), LiftShut (its shut CFrame in the cab's frame), LiftSlide (slide: the world offset fully open) and, on a car
-- with a door per floor, LiftServes (serves: the floors whose landing door it meets, comma-separated; LiftClient opens
-- it only there). A car's moving parts carry no LiftFloor: that marks a landing's.
local function tagLeaf(part: BasePart, carName: string, cab: BasePart, slide: Vector3, serves: string?)
	part:SetAttribute("LiftCar", carName)
	part:SetAttribute("LiftShut", cab.CFrame:ToObjectSpace(part.CFrame))
	part:SetAttribute("LiftSlide", slide)
	if serves then
		part:SetAttribute("LiftServes", serves)
	end
	CollectionService:AddTag(part, L.LeafTag)
end

-- A doorway where someone holds a car's doors: plan rect d (from the car's door line to the landing's face, the door's
-- span), from z h high, in the cab's frame: { zone (its centre), zoneSize }
local function doorway(cab: BasePart, d: { number }, z: number, h: number)
	local centre = Kit.world((d[1] + d[3]) / 2, (d[2] + d[4]) / 2, z + h / 2)
	return { zone = cab.CFrame:ToObjectSpace(CFrame.new(centre)), zoneSize = Vector3.new(d[3] - d[1], h, d[4] - d[2]) }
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
	if axis == "y" then
		return if out > 0 then Enum.NormalId.Front else Enum.NormalId.Back
	end
	return if out > 0 then Enum.NormalId.Right else Enum.NormalId.Left
end

-- Bank's call panel on floor (callPanel in the header; Kit.Lifts.CallPanel) on a landing wall's face (the plane u =
-- face across axis, facing out into the hall), centred at v = y, its buttons at CallPanel.z over the floor z, a button
-- per way in ways (top to bottom, waysAt's). Returns { part (the faceplate), buttons = { [way] = button }, prompts =
-- { [way] = ProximityPrompt }, led (the LED window's screen) }.
local function callPanel(m: Instance, axis: string, face: number, out: number, y: number, z: number, ways: { number },
	bank: string, floor: string)
	local cp, led, b = L.CallPanel, L.CallPanel.led, L.Button
	local zc = z + cp.z -- the buttons' centre
	local foot = zc - cp.h / 2
	-- the LED window over the buttons, led.gap clear of the upper ring's top as a panel with every way's button stands
	local ledFoot = zc + (WAYS - 1) / 2 * b.pitch + b.r + b.ring + led.gap
	local ledTop = ledFoot + led.h
	local top = ledTop + led.inset + L.Bezel
	local panel, front = faceplate(m, "CallPanel", face, out, y, (foot + top) / 2, cp.w, top - foot, cp.t, axis)
	panel:SetAttribute("LiftBank", bank)
	panel:SetAttribute("LiftFloor", floor)
	-- the buttons a pitch apart, centred on zc
	local buttons, prompts = {}, {}
	for k, way in ways do
		local zb = zc + ((#ways + 1) / 2 - k) * b.pitch
		buttons[way] = button(m, front, out, y, zb, way, nil, axis)
	end
	-- a prompt per way: the up one's over the faceplate's top, the down one's under its foot
	for _, way in ways do
		local a = Instance.new("Attachment")
		a.Name = "Prompt_" .. L.Ways[way]
		local px, py = onAxis(axis, front, y)
		local pz = if way > 0 then top + L.CallPrompt else foot - L.CallPrompt
		a.Position = panel.CFrame:PointToObjectSpace(Kit.world(px, py, pz))
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = L.PromptText
		prompt.ObjectText = L.WayWords[way]
		prompt.KeyboardKeyCode = Enum.KeyCode[L.CallKeys[way].key]
		prompt.GamepadKeyCode = Enum.KeyCode[L.CallKeys[way].pad]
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
	local screen = wallBox(m, "CallLed", axis, front, y - ledW / 2, ledFoot, front + out * D.COPLANAR_SET, y + ledW / 2,
		ledTop, F.LiftScreen, { decor = true })
	screen:SetAttribute("LiftBank", bank)
	screen:SetAttribute("LiftFloor", floor)
	CollectionService:AddTag(screen, L.CallLedTag)
	local gui = ledGui(screen, faceOut(axis, out), led.pps)
	-- a line per way the panel offers (LiftGui.ledRows: the arrow and the car's number, one row), each as tall as a
	-- two-way window's, so every LED's arrow and digit are one size; a one-way window's line stands centred. Each line
	-- carries its content's place for every car number and for none (LiftGui.ledAt: ledLine's, centred across), which
	-- LiftClient moves the arrow and the number to as it shows a number
	local W, H = ledW * led.pps, led.h * led.pps -- the window in its SurfaceGui's px
	local widths, numberW = { [""] = 0 }, 0
	for _, number in L.Numbers do
		widths[number] = LiftBuild.measure(number, LED_FACE)
		numberW = math.max(numberW, widths[number])
	end
	local l = LiftGui.ledRows(numberW, W, H, WAYS, led.pps / L.Display.pps, UI, led, L.Display)
	for k, way in ways do
		local row = frame(gui, L.Ways[way], 0, LiftGui.ledTop(l, k, #ways, H) / H, 1, l.rowH / H)
		row:SetAttribute("Hall", L.hallName(bank, floor, way))
		for text, w in widths do
			local ax, nx = LiftGui.ledLine(l, w, W)
			local arrowAt, numberAt = LiftGui.ledAt(text)
			row:SetAttribute(arrowAt, Vector2.new(ax / W, l.arrow.y / l.rowH))
			row:SetAttribute(numberAt, Vector2.new(nx / W, l.number.y / l.rowH))
		end
		local ax, nx = LiftGui.ledLine(l, 0, W)
		local ab = l.arrow
		local arrow = frame(row, "Arrow", ax / W, ab.y / l.rowH, ab.w / W, ab.h / l.rowH)
		arrow.Visible = false
		LiftGui.draw(arrow, LiftGui.triangle(l.rowH, way, UI), UI.Led)
		local number = table.clone(l.number)
		number.x = nx
		rowText(row, "Number", number, W, l.rowH, LED_FACE, "")
	end
	return { part = panel, buttons = buttons, prompts = prompts, led = screen }
end

-- ---------------------------------------------------------------- the passenger lifts

-- Car i behind door (a Lifts.doors entry) in shaft s (Lifts.shaft), its floor at z, into folder, with a panel button
-- per floor in floors (the live floor keys, lowest first). Returns its record: { name, model, cab, hum, chime,
-- buttons = { floors = { [key] = button }, open, close } (each button { ring, marks }, as button() returns),
-- doorways = { { leaves, zone, zoneSize } } } (its one doorway, at every floor: doorway()'s, and the leaves that
-- collide while shut).
function LiftBuild.car(folder: Instance, i: number, door, s, z: number, floors: { string })
	local m, flush = Kit.chunk(L.CarName .. i)
	-- Persistent: every client always has every car, so the cab a rider stands in is there wherever the server moves it,
	-- before the floor round it has streamed in
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local wall, ceiling, carDoor, brass = F.LiftCarWall, F.LiftCarCeiling, F.LiftCarDoor, F.LiftDoor
	local zBase = z - L.CarFloorT
	local zTop = z + L.CarH -- the ceiling's underside
	local zRoof = zTop + L.CarCeilingT
	-- the floor and the front wall: sill, jambs, head
	Kit.box(m, "CarFloor", s.back, s.y0, zBase, s.frontIn, s.y1, z, F.LobbyFloor)
	Kit.box(m, "CarSill", s.frontIn, door.a0, zBase, s.front, door.a1, z, brass)
	Kit.box(m, "CarJamb", s.frontIn, s.y0, zBase, s.front, door.a0, zRoof, F.LiftJamb)
	Kit.box(m, "CarJamb", s.frontIn, door.a1, zBase, s.front, s.y1, zRoof, F.LiftJamb)
	Kit.box(m, "CarHead", s.frontIn, door.a0, z + Plan.LIFT_DOOR_H, s.front, door.a1, zRoof, wall)
	-- the side and back walls on the floor, the ceiling on them
	Kit.box(m, "CarWall", s.back, s.y0, z, s.frontIn, s.yIn0, zTop, wall)
	Kit.box(m, "CarWall", s.back, s.yIn1, z, s.frontIn, s.y1, zTop, wall)
	Kit.box(m, "CarBack", s.back, s.yIn0, z, s.backIn, s.yIn1, zTop, wall)
	Kit.box(m, "CarCeiling", s.back, s.y0, zTop, s.frontIn, s.y1, zRoof, ceiling)
	-- the ceiling diffuser in its brass ring, with the cab's light
	local inner = rect(s.backIn, s.yIn0, s.frontIn, s.yIn1)
	local inset, ring = L.DiffuserInset, L.DiffuserRing
	local zDiff = zTop - D.DIFFUSER_T
	local diffuser = Kit.box(m, "CarDiffuser", inner[1] + inset, inner[2] + inset, zDiff, inner[3] - inset,
		inner[4] - inset, zTop, Kit.Finish.LiftCarDiffuser, { decor = true, CastShadow = false })
	Kit.light(diffuser, "LiftCar")
	Kit.trimRect(m, "DiffuserFrame", { inner[1] + inset - ring, inner[2] + inset - ring, inner[3] - inset + ring,
		inner[4] - inset + ring }, zDiff, zTop, ring, brass, { decor = true })
	-- the handrail round the side and back walls, its free ends on the front wall's inner face
	local c = L.RailSet + L.RailW / 2
	local zr = z + L.RailZ - L.RailW / 2
	local xb = s.backIn - s.out * c
	Kit.trimRun(m, "Handrail", {
		{ s.frontIn, s.yIn0 + c, zr }, { xb, s.yIn0 + c, zr }, { xb, s.yIn1 - c, zr }, { s.frontIn, s.yIn1 - c, zr },
	}, { 0, 0, 1 }, L.RailW, L.RailW, brass)
	-- the operating panel on the front wall's inner face, centred on the jamb beside the door's upper (y) edge
	local buttons = carPanel(m, "x", s.frontIn, s.out, (door.a1 + s.yIn1) / 2, z, floors)
	-- the floor display over the doors, a gap over the door head
	display(m, "CarDisplay", s.frontIn, s.out, { door.a0, door.a1 }, z + Plan.LIFT_DOOR_H + L.Display.gap, m.Name,
		L.MAIN, floors)
	-- the held strip round the doorway, tight round it
	heldStrip(m, s.frontIn, s.out, { door.a0, door.a1 }, z, L.HeldStrip.w / 2, m.Name)
	-- the inside, and its sound
	local cab, hum, chime = cabin(m, inner, z, zTop)
	-- the leaves, in the front wall's middle as the landing's are in theirs, and the seam strip filling the first
	-- one's end, as Walls.door's seam at the landing; each part slides its leaf's span
	local axis = Kit.world(0, 1, 0) - Kit.world(0, 0, 0)
	local cx, t, seam = (s.front + s.frontIn) / 2, D.LEAF_T, L.Seam
	local st = t / 2 - seam.d -- the strip's half thickness
	local zHead = z + Plan.LIFT_DOOR_H
	local mid = Kit.world(cx, door.mid, z)
	local leaves, sliding = {}, {}
	for k, span in s.leaves do
		local first = k < #s.leaves
		local leaf = Kit.box(m, "CarDoor", cx - t / 2, span[1], z, cx + t / 2,
			if first then span[2] - seam.w else span[2], zHead, carDoor)
		table.insert(leaves, leaf)
		table.insert(sliding, { leaf, span })
		if first then
			table.insert(sliding, { Kit.box(m, seam.name, cx - st, span[2] - seam.w, z, cx + st, span[2], zHead,
				seam.finish, { decor = true }), span })
		end
	end
	for _, p in sliding do
		local part, span = p[1], p[2]
		tagLeaf(part, m.Name, cab, LiftBuild.slide(part, mid, axis, span[2] - span[1]))
	end
	-- the doorway, from the door line to the lobby face, door high: where someone holds the doors
	local way = doorway(cab, rect(s.frontIn, door.a0, door.face, door.a1), z, Plan.LIFT_DOOR_H)
	way.leaves = leaves
	local record = { name = m.Name, model = m, cab = cab, hum = hum, chime = chime, buttons = buttons, doorways = { way } }
	flush(folder)
	return record
end

-- The landing on floor (one of floors, the live floor keys, lowest first) for doors (Lifts.doors), into folder. Returns
-- { panels = { [bank] = callPanel()'s }, directory = the directory board's screen }.
function LiftBuild.landing(folder: Instance, floor: string, doors, floors: { string })
	local m, flush = Kit.chunk("Landing_" .. floor)
	local z = L.Floors[floor].z
	local out = { panels = {} }
	local ways = waysAt(floors, floor)
	for b, bank in L.Banks do
		local d1, d2 = doors[(b - 1) * Plan.LIFTS_PER_BANK + 1], doors[(b - 1) * Plan.LIFTS_PER_BANK + 2]
		out.panels[b] = callPanel(m, "x", d1.face, d1.inward, (d1.a1 + d2.a0) / 2, z, ways, bank, floor)
	end
	for i, door in doors do
		local screen = display(m, "Display", door.face, door.inward, { door.a0, door.a1 }, z + L.Display.z0,
			L.CarName .. i, L.MAIN, floors)
		screen:SetAttribute("LiftFloor", floor)
		-- the hall calls its car may come to here: its bank's at this floor, each way
		local bank, halls = L.Banks[(i - 1) // Plan.LIFTS_PER_BANK + 1], {}
		for _, way in ways do
			table.insert(halls, L.hallName(bank, floor, way))
		end
		screen:SetAttribute("Halls", table.concat(halls, ","))
		-- the held strip: along the middle of the architrave's face on a framed floor, else tight round the opening
		local framed = L.Floors[floor].framed
		heldStrip(m, door.face + door.inward * (if framed then D.LIFT_FRAME_D else 0), door.inward,
			{ door.a0, door.a1 }, z, if framed then D.LIFT_FRAME_W / 2 else L.HeldStrip.w / 2, L.CarName .. i, floor)
	end
	local first = (L.Directory.Bank - 1) * Plan.LIFTS_PER_BANK + L.Directory.Between
	out.directory = directory(m, floor, doors[first], doors[first + 1], floors)
	flush(folder)
	return out
end

-- ---------------------------------------------------------------- the service lift

-- the plan rect's edge index of each car side (Lifts.serviceShaft's names: the core faces it stands against)
local SIDE = table.freeze({ west = 1, south = 2, east = 3, north = 4 })
-- each side's wall: the axis of its normal (a lift door's axis on it) and which way its outer face looks
local SIDE_AXIS = table.freeze({ west = "x", east = "x", south = "y", north = "y" })
local SIDE_OUT = table.freeze({ west = -1, south = -1, east = 1, north = 1 })

-- The service car (Kit.Lifts.Service; README section 22) in shaft s (Lifts.serviceShaft), its floor at z, into folder:
-- doors (floor key -> Lifts.serviceDoors' door, for each floor in floors: the bank's live floors, lowest first), a
-- panel button per floor. A stainless freight car (decision 60):
--   CarFloor       the dark plate, CarFloorT thick less Rib.h, under the cab and the plain walls
--   FloorRib       stainless ribs on it, west to east, Rib.pitch apart: their tops the floor level
--   CarJamb, CarHead, CarSill   each door wall (CarFront thick, floor slab to roof): the wall beside its door to the
--                  door head, the head over it the wall's whole length, and the stainless sill in the doorway
--   CarDoor        each door's gate: one stainless leaf (Service.Finish.Gate) in its wall's middle, LEAF_T thick, the
--                  door high; GateRib, its stiffeners across its cab face. Both tagged LeafTag with LiftCar, LiftShut,
--                  LiftSlide (LiftBuild.rise: up into the wall over the door) and LiftServes (the floors whose landing
--                  door that wall meets)
--   CarWall        the plain walls (CarWall thick) on the floor plate, to the ceiling
--   CarCeiling     stainless, CarCeilingT thick, CarH over the floor
--   Bumper         the stainless bumper rail round the plain walls (Kit.trimRun), its free ends on the door walls
--   Lamp           the caged light under the ceiling's middle (Kit.Light.LiftCar); LampCage, its bars (a ring under
--                  it, Kit.trimRect, two bars across, and a post at each corner up to the ceiling)
--   CarPanel       the operating panel (carPanel: a stainless plate in a stainless bezel) on the Panel.face door wall
--   Rack...        the trolley rack against the east wall: RackShelf (two, each with RackLip round it), RackPost (four
--                  tubes), RackCaster (four); an Attachment RackSlot on a shelf's top per slot, Service.RackSlots in all
--   Blanket...     the moving blankets on the south wall: BlanketHook (a peg), Blanket (the pad), BlanketFold (over the
--                  peg) and BlanketQuilt (the quilting lines)
--   Cab            as a passenger car's (cabin())
-- Nothing here is structural. Returns its record as LiftBuild.car's, with a doorway per door wall (each with serves:
-- floor key -> true for the floors whose landing door it meets), and slots = { [i] = { part (the shelf), at (the
-- RackSlot Attachment) } }.
function LiftBuild.service(folder: Instance, s, doors, z: number, floors: { string })
	local S = L.Service
	local SF = S.Finish
	local m, flush = Kit.chunk(S.CarName)
	-- Persistent, as the passenger cars
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local o, n = s.outer, s.inner
	local zBase = z - L.CarFloorT
	local zTop = z + L.CarH -- the ceiling's underside
	local zRoof = zTop + L.CarCeilingT
	local zHead = z + S.DoorH
	local zPlate = z - S.Rib.h -- the floor plate's top, under the ribs
	local front = s.fronts
	-- the floor plate and the ceiling: under and over the cab and the plain walls, between the door walls
	local x0 = if front.west then n[1] else o[1]
	local x1 = if front.east then n[3] else o[3]
	local y0 = if front.south then n[2] else o[2]
	local y1 = if front.north then n[4] else o[4]
	Kit.box(m, "CarFloor", x0, y0, zBase, x1, y1, zPlate, SF.Floor)
	Kit.box(m, "CarCeiling", x0, y0, zTop, x1, y1, zRoof, SF.Ceiling)
	-- the ribs, centred across the cab's floor
	local rib = S.Rib
	local count = math.floor((n[4] - n[2] - rib.w) / rib.pitch) + 1
	local first = (n[2] + n[4]) / 2 - (count - 1) * rib.pitch / 2
	for k = 0, count - 1 do
		local y = first + k * rib.pitch
		Kit.box(m, "FloorRib", n[1], y - rib.w / 2, zPlate, n[3], y + rib.w / 2, z, SF.Rib)
	end
	-- each side's wall: a door wall (on the doors' side of the core) from the slab to the roof, the x-walls the car's
	-- whole length and the y-walls between them; a plain wall on the plate to the ceiling, between the door walls
	-- (x-walls) or the x-walls (y-walls)
	local faces = {} -- side -> { door, serves (floor -> true), list (the floors, lowest first) }
	local order = {}
	for _, key in floors do
		local door = doors[key]
		local f = faces[door.core]
		if not f then
			f = { door = door, serves = {}, list = {} }
			faces[door.core] = f
			table.insert(order, door.core)
		end
		f.serves[key] = true
		table.insert(f.list, key)
	end
	-- the span (v0, v1) along a side's wall, and its foot and top
	local function extent(side: string): (number, number, number, number)
		if front[side] then
			if SIDE_AXIS[side] == "x" then
				return o[2], o[4], zBase, zRoof
			end
			return x0, x1, zBase, zRoof
		end
		if SIDE_AXIS[side] == "x" then
			return y0, y1, zPlate, zTop
		end
		return n[1], n[3], zPlate, zTop
	end
	for _, side in { "west", "south", "east", "north" } do
		if not front[side] then
			local e, axis = SIDE[side], SIDE_AXIS[side]
			local v0, v1, za, zb = extent(side)
			wallBox(m, "CarWall", axis, o[e], v0, za, n[e], v1, zb, SF.Wall)
		end
	end
	-- the cab (its sound), before the gates: their shut places are in its frame
	local cab, hum, chime = cabin(m, n, z, zTop)
	local slide = LiftBuild.rise(S.DoorH)
	local t, gr = D.LEAF_T, S.GateRib
	local doorways = {}
	for _, side in order do
		local f = faces[side]
		local door, e, axis = f.door, SIDE[side], SIDE_AXIS[side]
		assert(door.axis == axis, "LiftBuild.service: the " .. side .. " door is not across that wall")
		local v0, v1 = extent(side)
		local uo, ui = o[e], n[e]
		local into = -SIDE_OUT[side] -- along u, from the wall into the cab
		-- the jambs to the door head, the head the wall's whole length over them: a raised gate stands wholly inside it,
		-- its ends clear of the head's
		wallBox(m, "CarJamb", axis, uo, v0, zBase, ui, door.a0, zHead, SF.Wall)
		wallBox(m, "CarJamb", axis, uo, door.a1, zBase, ui, v1, zHead, SF.Wall)
		wallBox(m, "CarHead", axis, uo, v0, zHead, ui, v1, zRoof, SF.Wall)
		wallBox(m, "CarSill", axis, uo, door.a0, zBase, ui, door.a1, z, SF.Sill)
		-- the gate in the wall's middle, its stiffeners on its cab face
		local uc = (uo + ui) / 2
		local serves = table.concat(f.list, ",")
		local gate = wallBox(m, "CarDoor", axis, uc - t / 2, door.a0, z, uc + t / 2, door.a1, zHead, SF.Gate)
		tagLeaf(gate, m.Name, cab, slide, serves)
		local face = uc + into * t / 2
		for k = 1, gr.n do
			local zc = z + k * S.DoorH / (gr.n + 1)
			local bar = wallBox(m, "GateRib", axis, face, door.a0, zc - gr.h / 2, face + into * D.RECESS, door.a1,
				zc + gr.h / 2, SF.Rail, { decor = true })
			tagLeaf(bar, m.Name, cab, slide, serves)
		end
		-- the doorway, from the gate wall's inner face to the landing's face, door high
		local ax, ay = onAxis(axis, ui, door.a0)
		local bx, by = onAxis(axis, door.face, door.a1)
		local way = doorway(cab, rect(ax, ay, bx, by), z, S.DoorH)
		way.leaves = { gate }
		way.serves = f.serves
		table.insert(doorways, way)
	end
	-- the bumper rail round the plain walls (east, then south), its free ends on the door walls' inner faces
	local bu = S.Bumper
	assert(front.north and front.west and not front.east and not front.south,
		"LiftBuild.service: the fittings stand on the east and south walls, the doors on the north and west")
	local c = bu.d / 2
	local zb = z + bu.z
	Kit.trimRun(m, "Bumper", { { n[3] - c, n[4], zb }, { n[3] - c, n[2] + c, zb }, { n[1], n[2] + c, zb } },
		{ 0, 0, 1 }, bu.d, bu.w, SF.Rail)
	-- the caged light under the ceiling's middle
	local lp = S.Lamp
	local cx, cy = (n[1] + n[3]) / 2, (n[2] + n[4]) / 2
	local zLamp = zTop - lp.h
	local lamp = Kit.box(m, "Lamp", cx - lp.w / 2, cy - lp.w / 2, zLamp, cx + lp.w / 2, cy + lp.w / 2, zTop, SF.Lamp,
		{ decor = true, CastShadow = false })
	Kit.light(lamp, "LiftCar")
	local half = lp.w / 2 + lp.gap + lp.bar -- the cage ring's outer half width
	local zr1 = zLamp - lp.gap
	local zr0 = zr1 - lp.bar
	Kit.trimRect(m, "LampCage", { cx - half, cy - half, cx + half, cy + half }, zr0, zr1, lp.bar, SF.Cage,
		{ decor = true })
	local inside = half - lp.bar -- the ring's inner half width
	for _, k in { -1, 1 } do
		local y = cy + k * lp.w / 6
		Kit.box(m, "LampCage", cx - inside, y - lp.bar / 2, zr0, cx + inside, y + lp.bar / 2, zr1, SF.Cage,
			{ decor = true })
	end
	for _, corner in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		local px, py = cx + corner[1] * (half - lp.bar / 2), cy + corner[2] * (half - lp.bar / 2)
		Kit.box(m, "LampCage", px - lp.bar / 2, py - lp.bar / 2, zr1, px + lp.bar / 2, py + lp.bar / 2, zTop, SF.Cage,
			{ decor = true })
	end
	-- the operating panel on its door wall's inner face, centred on the jamb on its side of the door
	local pf = faces[S.Panel.face]
	assert(pf, "LiftBuild.service: the panel's wall has no door")
	local pe, paxis = SIDE[S.Panel.face], SIDE_AXIS[S.Panel.face]
	local lo, hi = if paxis == "x" then n[2] else n[1], if paxis == "x" then n[4] else n[3]
	local pc = if S.Panel.side > 0 then (pf.door.a1 + hi) / 2 else (lo + pf.door.a0) / 2
	local buttons = carPanel(m, paxis, n[pe], -SIDE_OUT[S.Panel.face], pc, z, floors,
		{ plate = SF.Panel, bezel = SF.Bezel })
	-- the trolley rack against the east wall's south end, clear of the bumper rail: its slots along the wall
	local rk = S.Rack
	local perShelf = S.RackSlots // #rk.z
	assert(perShelf * #rk.z == S.RackSlots, "LiftBuild.service: RackSlots does not fill the shelves evenly")
	local rx1 = n[3] - bu.d - rk.caster
	local rx0 = rx1 - rk.d
	local ry0 = n[2] + bu.d + rk.caster
	local ry1 = ry0 + perShelf * rk.w
	local zPost = z + 2 * rk.caster
	local zCap = z + rk.z[#rk.z] + rk.lip
	for _, corner in { { rx0, ry0 }, { rx1, ry0 }, { rx1, ry1 }, { rx0, ry1 } } do
		local px = corner[1] + (if corner[1] == rx0 then rk.post else -rk.post)
		local py = corner[2] + (if corner[2] == ry0 then rk.post else -rk.post)
		Kit.tube(m, "RackPost", px, py, zPost, px, py, zCap, rk.post, SF.Rack)
		Kit.tube(m, "RackCaster", px, py - rk.caster / 2, z + rk.caster, px, py + rk.caster / 2, z + rk.caster,
			rk.caster, SF.Caster)
	end
	local slots = {}
	for _, zs in rk.z do
		local top = z + zs
		local shelf = Kit.box(m, "RackShelf", rx0, ry0, top - rk.t, rx1, ry1, top, SF.Rack)
		Kit.trimRect(m, "RackLip", { rx0, ry0, rx1, ry1 }, top, top + rk.lip, rk.lipW, SF.Rack)
		for k = 1, perShelf do
			local at = Instance.new("Attachment")
			at.Name = "RackSlot"
			at.Position = shelf.CFrame:PointToObjectSpace(Kit.world((rx0 + rx1) / 2, ry0 + (k - 0.5) * rk.w, top))
			at.Parent = shelf
			table.insert(slots, { part = shelf, at = at })
		end
	end
	-- the moving blankets on the south wall, from its west end: each pad on a peg, folded over it, quilted
	local bl = S.Blanket
	local wy = n[2] -- the south wall's inner face
	local zHook = z + bl.z
	local yPad0 = wy + 2 * bl.hookR -- the pad's back: a peg's width off the wall
	local yPad1 = yPad0 + bl.t
	local yFold = yPad1 + bl.t
	local zPad1 = zHook + bl.hookR -- the pad drapes over the peg
	local zPad0 = zPad1 - bl.h
	for k = 0, bl.n - 1 do
		local bx0 = n[1] + bl.gap + k * (bl.w + bl.gap)
		local bxc = bx0 + bl.w / 2
		Kit.tube(m, "BlanketHook", bxc, wy, zHook, bxc, yFold + bl.hookR, zHook, bl.hookR, SF.Hook)
		Kit.box(m, "Blanket", bx0, yPad0, zPad0, bx0 + bl.w, yPad1, zPad1, SF.Blanket)
		Kit.box(m, "BlanketFold", bx0, yPad1, zPad1 - bl.fold, bx0 + bl.w, yFold, zPad1, SF.Blanket)
		-- the quilting lines across the pad's face under the fold, evenly spaced
		local zq1 = zPad1 - bl.fold
		for q = 1, bl.ridges do
			local zq = zq1 - q * (zq1 - zPad0) / (bl.ridges + 1)
			Kit.box(m, "BlanketQuilt", bx0, yPad1, zq - D.SEAM_W / 2, bx0 + bl.w, yPad1 + D.RECESS, zq + D.SEAM_W / 2,
				SF.Blanket, { decor = true })
		end
	end
	local record = { name = m.Name, model = m, cab = cab, hum = hum, chime = chime, buttons = buttons,
		doorways = doorways, slots = slots }
	flush(folder)
	return record
end

-- The service lift's landing on floor (one of floors, the service bank's live floors, lowest first) at door (its
-- Lifts.serviceDoors entry), into folder: its call panel on the landing wall beside the door (Service.Landings: on
-- side's side of it, CallGap clear of its trim, on the face of the wall's cladding clad deep). Returns { panel =
-- callPanel()'s }.
function LiftBuild.serviceLanding(folder: Instance, floor: string, door, floors: { string })
	local S = L.Service
	local m, flush = Kit.chunk(S.CarName .. "Landing_" .. floor)
	local spec = S.Landings[floor]
	local cp = L.CallPanel
	local edge = if spec.side > 0 then door.a1 else door.a0
	local y = edge + spec.side * (spec.trim + S.CallGap + cp.w / 2)
	local out = { panel = callPanel(m, door.axis, door.face + door.inward * spec.clad, door.inward, y,
		L.Floors[floor].z, waysAt(floors, floor), S.Bank, floor) }
	flush(folder)
	return out
end

-- Builds Workspace.<Folder> (replacing it) under parent: the passenger cars at Kit.Lifts.MAIN and a landing per floor in
-- floors (the live floor keys, lowest first, as Lifts.start sorts them); with service ({ floors (the service bank's
-- live floors, lowest first), doors (Lifts.serviceDoors), shaft (Lifts.serviceShaft) }), the service car at MAIN and
-- its landings too.
-- doors: Lifts.doors(Plan); shafts[i]: Lifts.shaft for door i. Returns { folder, cars = { [i] = car record },
-- landings = { [floor] = landing record }, service = { car, landings = { [floor] = service landing record } } }.
function LiftBuild.build(parent: Instance, floors: { string }, doors, shafts, service)
	local old = parent:FindFirstChild(L.Folder)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = L.Folder
	folder.Parent = parent
	local out = { folder = folder, cars = {}, landings = {} }
	local z = L.Floors[L.MAIN].z
	for i, door in doors do
		out.cars[i] = LiftBuild.car(folder, i, door, shafts[i], z, floors)
	end
	for _, floor in floors do
		out.landings[floor] = LiftBuild.landing(folder, floor, doors, floors)
	end
	if service then
		local landings = {}
		for _, floor in service.floors do
			landings[floor] = LiftBuild.serviceLanding(folder, floor, service.doors[floor], service.floors)
		end
		out.service = {
			car = LiftBuild.service(folder, service.shaft, service.doors, z, service.floors),
			landings = landings,
		}
	end
	return out
end

return LiftBuild
