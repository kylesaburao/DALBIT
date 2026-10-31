-- The lifts' constructor (phase 5o; docs/detail-notes/5o/lifts.md): the six cars, and on every floor the lifts serve
-- the banks' call panels and the landing displays, into Workspace.<Kit.Lifts.Folder>, outside Workspace.Dalbit.Building
-- (the cars move, so the Building's snapshot never sees them). Lifts.start builds it at server start, so it always
-- matches the live code and the floors whose lobbies are built; LiftBuild.build can also be called in Edit (the joints
-- and locks gates). Nothing here is structural: the cars move, the panels and displays are fittings.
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
--                  and a Button cap (below). Decorative: the HUD works the lift. Lifts lights a floor's ring while that
--                  floor is one of the car's calls, the open ring while the doors open and the close ring while they
--                  close
--   CarDisplay     the LED floor display over the doors on the front wall's inner face (below), a gap
--                  (Display.gap) over the door head
--   HeldStrip (3)  the held strip round the door on the front wall's inner face (below)
--   CarDoor (2)    the graphite leaves (Finish.LiftCarDoor) in the front wall's middle, LEAF_T thick, door high, on
--                  Lifts.shaft's leaves, the first stopping Seam.w short of the door's middle
--   LiftSeam       Kit.Lifts.Seam's strip in that gap (Seam.finish, Seam.d back from both of the leaves' faces): the
--                  dark reveal between the leaves, filling it, so the shut car is light-tight; it rides the first leaf.
--                  The leaves and the strip tagged LeafTag with LiftCar, LiftShut (their shut CFrame in the Cab's
--                  frame) and LiftSlide
--   Cab            invisible, no collision, touch, query or audio collision: the inside, door line to back wall,
--                  floor to ceiling; it carries the AudioEmitter (the lobby zone's roll-off) and the Hum and Chime
--                  AudioPlayers wired to it, and is a LiftHall interior zone (Kit.interior)
-- A landing (Model Landing_<floor>), against each bank's lobby wall (Lifts.doors' faces) at the floor's level:
--   CallPanel      per bank, the black glass faceplate centred between its first two doors at CallPanel.z, tagged
--                  CallTag, with a ProximityPrompt (PromptText, CallDistance) in an Attachment on its face, CallPrompt
--                  over its top edge; its brass bezel (CallPanelBezel, 4 members); an up button over a down button
--                  (Kit.Display.Arrow drawn in dots, up or turned down), the up one left off the top live floor and the
--                  down one off the bottom; Lifts
--                  lights both while the bank's hall call waits there (one call, no direction)
--   Display        per door, the LED floor display over the door (below)
--   Directory      once a landing, the hall's directory board (below), on the bank Kit.Lifts.Directory.Bank's wall
--                  between its door Between and the next: a black glass faceplate in a brass bezel and its screen
--   HeldStrip (3)  per door, the held strip round it (below), on its architrave on a framed floor
-- A held strip (Kit.Lifts.HeldStrip): an LED strip round a lift door, up each jamb from the floor and across the head
-- (Kit.trimRun, 3 members), HeldStrip.t proud of the face it sits on: on a framed floor (Kit.Lifts.Floors' framed)
-- along the middle of the architrave's face, else tight round the opening. Finish.LiftHeldOff (dark Neon), decor;
-- tagged HeldTag with LiftCar and, at a landing, LiftFloor: LiftClient pulses it amber while its car is held.
-- The look is Kit.Display's (the house UI kit: black glass, cool-white LED, the dot-drawn arrow), read directly.
-- A button (both panels; Kit.Lifts.Button): ButtonRing, a disc ring wider than the cap, COPLANAR_SET proud of the glass
-- (Finish.LiftButtonRing at rest, LiftButtonLit lit), and Button, the cap (Finish.LiftButton) COPLANAR_SET proud of
-- the ring, its mark in a self-lit SurfaceGui on its outer face: a floor key in Kit.Display's Led, or the arrow or a
-- door symbol drawn in Led dots; dimmed by LedDim until lit. The rings and caps are decor (no collision or touch).
-- An LED floor display (Kit.Lifts.Display; over every landing door and in every car): a black glass faceplate as wide
-- as the door in its brass bezel (DisplayGlass, DisplayGlassBezel), and Display, the screen (Finish.LiftScreen) inset
-- in it, COPLANAR_SET proud of the glass, tagged DisplayTag with LiftCar (the car it shows) and, over a landing door,
-- LiftFloor (that landing's floor), carrying a self-lit SurfaceGui that LiftClient fills: Field, behind the rest,
-- Kit.Display's InvertField, clear until LiftClient fades it in for the inverted look (Kit.Lifts.InvertStates);
-- ArrowBox, Kit.Display's arrow box (1 + ArrowTravel arrows tall) in the top band, holding Up and Down, the arrow
-- drawn in dots each way (LiftClient shows the car's way and steps it while the car rides); Number,
-- the floor, and Name, the floor's Korean and English names smaller below, both in Kit.Display's label face
-- (LabelFont). Cool white (the user's lit-sign exception for the lift displays, DECISIONS 5o-35).
-- A directory board (Kit.Lifts.Directory; one on every landing, in every lift hall): the displays' look, wider and
-- taller, on the wall between two doors of one bank, clear of their architraves, the call panels and the lobby's
-- console (the back wall), over the lobby's bench on that wall (its foot clear over the seat). The screen lists every
-- live floor, the highest first: Kit.Venues' title, then a row per floor, its key, the floor's Korean and English names
-- (Kit.Lifts.Floors) and its venues (Kit.Venues.line, none for the street and the garden), all in Kit.Display's label
-- face and Led; the hall's own floor's row is lit (a backing and a bar in Kit.Display's RingLit) and the other floors'
-- text dimmer (Directory.Rest). The venues are Kit.Venues', the one source the lobby signs also read.
-- Mirror of studio/lifts/LiftBuild.luau in the project folder (ServerScriptService.DalbitLifts.LiftBuild).
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local DalbitBuild = ServerStorage:WaitForChild("DalbitBuild")
local Kit = require(DalbitBuild:WaitForChild("Kit"))

local Plan, P, D, F = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish
local L = Kit.Lifts

local LiftBuild = {}

local UI = Kit.Display
-- Kit.Display's label face as a FontFace: every lift text (floor numbers, names, key labels), Hangul included
local FACE = Font.new(UI.LabelFont, Enum.FontWeight[UI.LabelFontWeight])
-- Kit.Display's dot bitmaps as rows, top to bottom: the arrow pointing up and turned down, and the door symbols
local ARROW = string.split(UI.Arrow, ",")
local ARROW_DOWN = table.create(#ARROW)
for k = #ARROW, 1, -1 do
	table.insert(ARROW_DOWN, ARROW[k])
end
local DOOR_OPEN, DOOR_CLOSE = string.split(UI.DoorOpen, ","), string.split(UI.DoorClose, ",")

-- the world offset that slides part (a leaf, or the seam strip riding one) fully open: width (the span its leaf
-- shuts, from its jamb to the door's middle mid) and COPLANAR_SET along axis, away from mid, so the open leaf's leading
-- edge parks inside its jamb, never in the jamb's face (z-fighting)
function LiftBuild.slide(part: BasePart, mid: Vector3, axis: Vector3, width: number): Vector3
	local side = if (part.Position - mid):Dot(axis) >= 0 then 1 else -1
	return axis * side * (width + D.COPLANAR_SET)
end

-- the plan rect {x0, y0, x1, y1} between two x and two y in any order
local function rect(xa: number, ya: number, xb: number, yb: number): { number }
	return { math.min(xa, xb), math.min(ya, yb), math.max(xa, xb), math.max(ya, yb) }
end

-- A black glass faceplate on the wall plane at plan x = face, standing out toward out (+1 or -1 along plan x), centred
-- at y along the wall and zc up, its outline w along the wall and h tall: the glass t proud inside a brass bezel
-- (Kit.trimFrame) Kit.Lifts.Bezel wide round the outline and COPLANAR_SET prouder. Returns the glass and its face's x.
local function faceplate(m: Instance, name: string, face: number, out: number, y: number, zc: number, w: number,
	h: number, t: number): (BasePart, number)
	local bz, d = L.Bezel, t + D.COPLANAR_SET
	local glass = Kit.box(m, name, face, y - w / 2 + bz, zc - h / 2 + bz, face + out * t, y + w / 2 - bz, zc + h / 2 - bz,
		F.LiftButtonPlate)
	Kit.trimFrame(m, name .. "Bezel", "y", y - w / 2, y + w / 2, face + out * d / 2, zc - h / 2, zc + h / 2, bz, d,
		F.LiftButtonBezel, { decor = true })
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

-- A flush round button on a faceplate whose glass face is the plane plan x = front, facing out, centred at (y, zc): its
-- ring and its cap with mark on the cap's outer face (a Kit.tube's local X runs from its first point to its second, so
-- its Right face looks out): a text in font, or a dot bitmap (Kit.Display's arrow or door symbols). The mark starts dim
-- (LedDim). Returns the button: { ring, marks (the GuiObjects Lifts lights) }.
local function button(m: Instance, front: number, out: number, y: number, zc: number, mark: string | { string },
	font: Font?)
	local b, set = L.Button, D.COPLANAR_SET
	local ring = Kit.tube(m, "ButtonRing", front, y, zc, front + out * set, y, zc, b.r + b.ring, F.LiftButtonRing,
		{ decor = true })
	local cap = Kit.tube(m, "Button", front, y, zc, front + out * 2 * set, y, zc, b.r, F.LiftButton, { decor = true })
	local gui = ledGui(cap, Enum.NormalId.Right, b.pps)
	local marks
	if type(mark) == "table" then
		-- the bitmap's box, its aspect the bitmap's, its diagonal the b.mark square's, so it stays inside the cap's
		-- circle as the square does
		local aspect = #mark[1] / #mark
		local h = b.mark * math.sqrt(2 / (1 + aspect * aspect))
		local w = aspect * h
		marks = dots(frame(gui, "Mark", (1 - w) / 2, (1 - h) / 2, w, h), mark)
		for _, dot in marks do
			dot.BackgroundTransparency = UI.LedDim
		end
	else
		local text = label(gui, "Mark", (1 - b.mark) / 2, b.mark, (1 - b.mark) / 2, b.mark, font :: Font, mark :: string)
		text.TextTransparency = UI.LedDim
		marks = { text }
	end
	return { ring = ring, marks = marks }
end

-- An LED floor display showing car carName on the wall plane at plan x = face, facing out (+1 or -1 along plan x), as
-- wide as span (a door's { a0, a1 }) and Display.h tall from z0, showing floor until LiftClient fills it. Returns the
-- screen.
local function display(m: Instance, prefix: string, face: number, out: number, span: { number }, z0: number,
	carName: string, floor: string): BasePart
	local dp = L.Display
	local y, w, zc = (span[1] + span[2]) / 2, span[2] - span[1], z0 + dp.h / 2
	local _, front = faceplate(m, prefix .. "Glass", face, out, y, zc, w, dp.h, dp.t)
	local e = L.Bezel + dp.inset
	local screen = Kit.box(m, prefix, front, span[1] + e, z0 + e, front + out * D.COPLANAR_SET, span[2] - e,
		z0 + dp.h - e, F.LiftScreen, { decor = true })
	screen:SetAttribute("LiftCar", carName)
	CollectionService:AddTag(screen, L.DisplayTag)
	local gui = ledGui(screen, if out > 0 then Enum.NormalId.Right else Enum.NormalId.Left, dp.pps)
	-- the inverted look's field, behind everything, clear until LiftClient fades it in
	local field = frame(gui, "Field", 0, 0, 1, 1)
	field.BackgroundColor3 = UI.InvertField
	field.ZIndex = 0
	local band, ar, nb, nm = dp.band, dp.arrow, dp.number, dp.name
	-- the arrow's box: the top band tall and the arrow's width (its columns over its rows of its own height, which is
	-- the box's over 1 + ArrowTravel), centred in the arrow's column; the arrows each way in it, one arrow tall, hidden
	-- until LiftClient shows the car's way
	local sw, sh = w - 2 * e, dp.h - 2 * e -- the screen's size, studs
	local tall = 1 + UI.ArrowTravel
	local bw = band * sh / tall * #ARROW[1] / #ARROW / sw
	local box = frame(gui, "ArrowBox", (ar[1] + ar[2] - bw) / 2, 0, bw, band)
	for _, way in { "Up", "Down" } do
		local a = frame(box, way, 0, (1 - 1 / tall) / 2, 1, 1 / tall)
		a.Visible = false
		dots(a, if way == "Up" then ARROW else ARROW_DOWN)
	end
	label(gui, "Number", nb[1], nb[2] - nb[1], 0, band, FACE, floor)
	local f = L.Floors[floor]
	label(gui, "Name", nm[1], nm[2] - nm[1], band, 1 - band, FACE, f.ko .. " " .. f.en)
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

-- The hall's directory board on floor's landing, on the wall of the doors a and b (Lifts.doors entries, the same bank:
-- a's south neighbour of b), listing floors (the live floor keys, lowest first), floor's row lit. Returns the screen.
local function directory(m: Instance, floor: string, a, b, floors: { string }): BasePart
	local dr = L.Directory
	local face, out = a.face + a.inward * Kit.LiftHall.CLAD_D, a.inward -- on the hall's wall cladding (Kit.LiftHall)
	local gap = D.LIFT_FRAME_W + dr.Margin
	local y0, y1 = a.a1 + gap, b.a0 - gap
	local w, h = y1 - y0, dr.title + #floors * dr.row + 2 * (L.Bezel + dr.inset)
	local zc = L.Floors[floor].z + dr.z
	local _, front = faceplate(m, "DirectoryGlass", face, out, (y0 + y1) / 2, zc, w, h, dr.t)
	local e = L.Bezel + dr.inset
	local screen = Kit.box(m, "Directory", front, y0 + e, zc - h / 2 + e, front + out * D.COPLANAR_SET, y1 - e,
		zc + h / 2 - e, F.LiftScreen, { decor = true })
	local gui = ledGui(screen, if out > 0 then Enum.NormalId.Right else Enum.NormalId.Left, dr.pps)
	local sh = h - 2 * e -- the screen's height, studs
	label(gui, "Title", 0, 1, 0, dr.title / sh, FACE, Kit.Venues.Title)
	for k = #floors, 1, -1 do
		local key = floors[k]
		local here = key == floor
		local f = L.Floors[key]
		local top = dr.title + (#floors - k) * dr.row
		local row = frame(gui, "Row_" .. key, 0, top / sh, 1, dr.row / sh)
		if here then
			row.BackgroundColor3 = UI.RingLit
			row.BackgroundTransparency = dr.HereTint
			local bar = frame(row, "Here", 0, 0, dr.HereBar, 1)
			bar.BackgroundColor3 = UI.RingLit
			bar.BackgroundTransparency = 0
		end
		local rest = if here then 0 else dr.Rest
		local number = label(row, "Key", dr.key[1], dr.key[2] - dr.key[1], 0.1, 0.8, FACE, key)
		local venues = Kit.Venues.line(key)
		-- the names on a line of a share of the row, on top over the venues, or centred where there are none
		local x, tw, share = dr.text[1], dr.text[2] - dr.text[1], dr.nameShare
		local name = label(row, "Name", x, tw, if venues then 0 else (1 - share) / 2, share, FACE, f.ko .. " " .. f.en)
		local lines = { number, name }
		if venues then
			table.insert(lines, label(row, "Venues", x, tw, share, 1 - share, FACE, venues))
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

-- Car i behind door (a Lifts.doors entry) in shaft s (Lifts.shaft), its floor at z, into folder, with a panel button
-- per floor in floors (the live floor keys, lowest first). Returns its record: { name, model, cab, leaves, hum, chime,
-- zone, zoneSize (the doorway, in the Cab's frame), buttons = { floors = { [key] = button }, open, close } }
-- (each button { ring, marks }, as button() returns).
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
	-- the operating panel on the front wall's inner face, centred on the jamb beside the door's upper (y) edge: the
	-- floor buttons in a grid of CarPanel.columns a pitch apart, the highest first, row by row from the rider's left,
	-- over the door row (open in the first column, close in the last). A rider faces the front wall, toward -s.out, so
	-- their right hand is +s.out along y
	local cp, pitch = L.CarPanel, L.Button.pitch
	local cols = cp.columns
	local rows = math.ceil(#floors / cols) -- floor rows; the door row is one more
	local w, h = (cols - 1) * pitch + 2 * cp.pad, rows * pitch + 2 * cp.pad
	local py = (door.a1 + s.yIn1) / 2
	local pz = z + cp.z
	local _, front = faceplate(m, "CarPanel", s.frontIn, s.out, py, pz, w, h, cp.t)
	local top = pz + h / 2 - cp.pad
	-- column c's centre along y (c from 0, the rider's left)
	local function column(c: number): number
		return py + s.out * (c - (cols - 1) / 2) * pitch
	end
	local buttons = { floors = {} }
	for k, key in floors do
		local slot = #floors - k -- from 0, the highest floor first (floors is lowest first)
		buttons.floors[key] = button(m, front, s.out, column(slot % cols), top - (slot // cols) * pitch, key, FACE)
	end
	local zDoors = top - rows * pitch
	buttons.open = button(m, front, s.out, column(0), zDoors, DOOR_OPEN)
	buttons.close = button(m, front, s.out, column(cols - 1), zDoors, DOOR_CLOSE)
	-- the floor display over the doors, a gap over the door head
	display(m, "CarDisplay", s.frontIn, s.out, { door.a0, door.a1 }, z + Plan.LIFT_DOOR_H + L.Display.gap, m.Name,
		L.MAIN)
	-- the held strip round the doorway, tight round it
	heldStrip(m, s.frontIn, s.out, { door.a0, door.a1 }, z, L.HeldStrip.w / 2, m.Name)
	-- the inside, and its sound
	local cab = Kit.box(m, "Cab", s.backIn, s.yIn0, z, s.frontIn, s.yIn1, zTop, P.Invisible, { decor = true })
	cab.CanQuery = false
	cab.AudioCanCollide = false
	-- the cab is an interior zone with the halls it opens onto, so a rider sees the hall as a guest in it does
	Kit.interior(cab, Kit.Atmosphere.Interiors.Entries.LiftHall)
	m.PrimaryPart = cab
	local emitter = Kit.Audio.emitter(cab, Kit.Sound.Zones[L.HumZone])
	-- the hum loops while Lifts plays it, through a ride
	local hum = Kit.Audio.player(cab, L.Hum, true, false, "Hum")
	Kit.Audio.wire(cab, hum, emitter)
	-- the arrival chime, a one-shot Lifts plays as the doors open
	local chime = Kit.Audio.player(cab, L.Chime, false, false, "Chime")
	Kit.Audio.wire(cab, chime, emitter)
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
		part:SetAttribute("LiftCar", m.Name)
		part:SetAttribute("LiftShut", cab.CFrame:ToObjectSpace(part.CFrame))
		part:SetAttribute("LiftSlide", LiftBuild.slide(part, mid, axis, span[2] - span[1]))
		CollectionService:AddTag(part, L.LeafTag)
	end
	-- the doorway, from the door line to the lobby face, door high: where someone holds the doors
	local d = rect(s.frontIn, door.a0, door.face, door.a1)
	local zoneCentre = Kit.world((d[1] + d[3]) / 2, (d[2] + d[4]) / 2, z + Plan.LIFT_DOOR_H / 2)
	local record = {
		name = m.Name,
		model = m,
		cab = cab,
		leaves = leaves,
		hum = hum,
		chime = chime,
		zone = cab.CFrame:ToObjectSpace(CFrame.new(zoneCentre)),
		zoneSize = Vector3.new(d[3] - d[1], Plan.LIFT_DOOR_H, d[4] - d[2]),
		buttons = buttons,
	}
	flush(folder)
	return record
end


-- The landing on floor (one of floors, the live floor keys, lowest first) for doors (Lifts.doors), into folder. Returns
-- { panels = { [bank] = { part, buttons (as button() returns), prompt } }, directory = the directory board's screen }.
function LiftBuild.landing(folder: Instance, floor: string, doors, floors: { string })
	local m, flush = Kit.chunk("Landing_" .. floor)
	local z = L.Floors[floor].z
	local out = { panels = {} }
	-- the ways this floor's panels offer, top to bottom (+1 up, -1 down): no up on the top floor, no down on the bottom
	local at = table.find(floors, floor)
	local ways = {}
	if at < #floors then
		table.insert(ways, 1)
	end
	if at > 1 then
		table.insert(ways, -1)
	end
	for b in L.Banks do
		local d1, d2 = doors[(b - 1) * Plan.LIFTS_PER_BANK + 1], doors[(b - 1) * Plan.LIFTS_PER_BANK + 2]
		local cp = L.CallPanel
		local face, inward = d1.face, d1.inward
		local y = (d1.a1 + d2.a0) / 2
		local zc = z + cp.z
		local panel, front = faceplate(m, "CallPanel", face, inward, y, zc, cp.w, cp.h, cp.t)
		-- the buttons a pitch apart, centred on the panel
		local buttons = {}
		for k, way in ways do
			local zb = zc + ((#ways + 1) / 2 - k) * L.Button.pitch
			table.insert(buttons, button(m, front, inward, y, zb, if way > 0 then ARROW else ARROW_DOWN))
		end
		local a = Instance.new("Attachment")
		a.Name = "Prompt"
		a.Position = panel.CFrame:PointToObjectSpace(Kit.world(front, y, zc + cp.h / 2 + L.CallPrompt))
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = L.PromptText
		prompt.MaxActivationDistance = L.CallDistance
		prompt.RequiresLineOfSight = false
		prompt.Parent = a
		a.Parent = panel
		CollectionService:AddTag(panel, L.CallTag)
		out.panels[b] = { part = panel, buttons = buttons, prompt = prompt }
	end
	for i, door in doors do
		local screen = display(m, "Display", door.face, door.inward, { door.a0, door.a1 }, z + L.Display.z0,
			L.CarName .. i, L.MAIN)
		screen:SetAttribute("LiftFloor", floor)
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

-- Builds Workspace.<Folder> (replacing it) under parent: the cars at Kit.Lifts.MAIN and a landing per floor in floors
-- (the live floor keys, lowest first, as Lifts.start sorts them).
-- doors: Lifts.doors(Plan); shafts[i]: Lifts.shaft for door i. Returns { folder, cars = { [i] = car record },
-- landings = { [floor] = landing record } }.
function LiftBuild.build(parent: Instance, floors: { string }, doors, shafts)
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
	return out
end

return LiftBuild
