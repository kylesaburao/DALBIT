--!strict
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
-- A tower bank (LiftBuild.tower; LiftTowers' data): its cars as the passenger cars (named and numbered by its data, its
-- doors' and cab's heights its own), and on each of its floors a landing (Landing_<floor>) with its one call panel, a
-- display and held strip per door and its directory plate (Kit.Lifts.Directory's look, titled with the tower's names)
-- when it has one: listing its own floors by their figures, or on a tower of several banks every stop of the tower,
-- each over the names of the bank that serves it (TowerDirectory.stops). Every bank's displays, panels and LEDs size
-- their text for that bank's floors and car numbers alone (LiftGeometry.Served). A bank is built from its frame's local
-- plan numbers (LiftFrame), each car and landing then turned into the world by its frame (LiftParts.turn) before it is
-- parented, a car leaf's LiftSlide turned with it; Moonlight's own banks pass LiftFrame.IDENTITY, built as laid out
-- at each floor's level and set on that floor's landing (FloorLanding: LiftParts.onLanding), the cars at the home floor's.
-- The pieces (faceplates, buttons, displays, held strips, call panels, a car's panel, cab, moving parts and doorways) are
-- LiftParts', the service car and its landings ServiceBuild's; LiftBuild re-exports measure, slide, rise, light,
-- facing, service and serviceLanding. Every part, attribute and GUI name is ReplicatedStorage.DalbitLifts.LiftNames'.
-- Mirror of studio/lifts/LiftBuild.luau in the project folder (ServerScriptService.DalbitLifts.LiftBuild).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- the lifts' names and the one lift arrow's geometry and drawing, the clients' own (Rojo puts studio/lifts/client in
-- ReplicatedStorage.DalbitLifts, there before any server script runs)
local N = require(ReplicatedStorage.DalbitLifts.LiftNames)
local LiftGui = require(ReplicatedStorage.DalbitLifts.LiftGui)
local LiftFrame = require("./LiftFrame")
local LiftGeometry = require("./LiftGeometry")
local LiftTowers = require("./LiftTowers")
-- Kit's type from its static path; the runtime require waits for it by name
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: KitApi

local Plan, D, F = Kit.Plan, Kit.Detail, Kit.Finish
local L = Kit.Lifts
local LiftParts = require("./LiftParts")
-- a lift floor's landing (Kit's sibling), waited for by name
type FloorLandingApi = typeof(require(ServerStorage.DalbitBuild.FloorLanding))
local FloorLanding =
	require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.FloorLanding)) :: FloorLandingApi
local ServiceBuild = require("./ServiceBuild")

local LiftBuild = {}

type Door = LiftGeometry.Door
type Shaft = LiftGeometry.Shaft
type ServiceShaft = LiftGeometry.ServiceShaft
type Box = LiftGui.Box
local Axis = LiftGeometry.Axis
local PART, ATTR = N.Part, N.Attr

export type Button = LiftParts.Button
export type CarButtons = LiftParts.CarButtons
export type Doorway = LiftParts.Doorway
export type Slot = LiftParts.Slot
export type CarRecord = LiftParts.CarRecord
export type CallPanel = LiftParts.CallPanel
export type ServiceLanding = ServiceBuild.ServiceLanding
export type Landing = { panels: { [number]: CallPanel }, directory: BasePart }
-- the service lift for build: its live floors, its doors and its shaft
export type ServiceBuild = { floors: { string }, doors: { [string]: Door }, shaft: ServiceShaft }
export type Built = {
	folder: Folder,
	cars: { [number]: CarRecord },
	landings: { [string]: Landing },
	service: { car: CarRecord, landings: { [string]: ServiceLanding } }?,
}
-- a directory board's wall: its plane face across plan x, facing out (+1 or -1), and its span y0 to y1 along it
type Plate = { face: number, out: number, y0: number, y1: number }
-- A tower bank for build (LiftBuild.tower): its bank's name, its cars' names and doors (car k behind door k) and
-- shafts, its live floors (lowest first), its floors and look (served), its call panel's centre along the wall (panel),
-- its directory plate (or none) and its frame (the doors' and the rest's numbers are its local ones)
export type TowerBuild = {
	bank: string,
	cars: { string },
	doors: { Door },
	shafts: { Shaft },
	floors: { string },
	served: LiftGeometry.Served,
	panel: number,
	directory: LiftTowers.TowerDirectory?,
	frame: LiftFrame.Frame,
}
-- a tower bank's landing: its call panel and its directory board's screen (or none)
export type TowerLanding = { panel: CallPanel, directory: BasePart? }
export type TowerBuilt = { cars: { CarRecord }, landings: { [string]: TowerLanding } }
-- a directory board's layout (directoryLayout)
export type DirectoryRow = { row: Box, bar: Box, key: Box, name: Box, venues: Box? }
export type DirectoryLayout = { H: number, title: Box, rows: { DirectoryRow } }

-- the pieces (LiftParts) and the service lift (ServiceBuild), under LiftBuild's names
LiftBuild.measure = LiftParts.measure
LiftBuild.slide = LiftParts.slide
LiftBuild.rise = LiftParts.rise
LiftBuild.light = LiftParts.light
LiftBuild.facing = LiftParts.facing
LiftBuild.service = ServiceBuild.service
LiftBuild.serviceLanding = ServiceBuild.serviceLanding
local UI, FACE = LiftParts.UI, LiftParts.FACE
local rect, faceplate, ledGui, frame, label =
	LiftParts.rect, LiftParts.faceplate, LiftParts.ledGui, LiftParts.frame, LiftParts.label
local display, heldStrip, carPanel, cabin = LiftParts.display, LiftParts.heldStrip, LiftParts.carPanel, LiftParts.cabin
local tagLeaf, doorway, callPanel, waysAt = LiftParts.tagLeaf, LiftParts.doorway, LiftParts.callPanel, LiftParts.waysAt
local MOONLIGHT = LiftParts.MOONLIGHT

-- A directory board's layout (Kit.Lifts.Directory's spacing), px of its screen's SurfaceGui: W the screen's width and
-- venues a flag per row, the highest floor first (whether that floor has a venues line). Returns H (the screen's
-- height: the margin, the title's row, titleGap, the rows and the margin), title (its text's box in the screen, pad
-- inside its row) and rows, each { row (its box in the screen, the lit backing), then in the row: bar (the lit bar at
-- its left edge), key, name and venues (nil where the floor has none) }; a box is { x, y, w, h }. Every text stands
-- pad inside its row, the key and the names space apart and the name and the venues rowGap apart, so no text meets
-- an edge, the bar or another text.
function LiftBuild.directoryLayout(W: number, venues: { boolean }): DirectoryLayout
	local dr = L.Directory
	local m, pad = dr.margin, dr.pad
	local titleH, rowH = dr.title * dr.pps, dr.row * dr.pps
	local inner = W - 2 * m -- a row's width, between the margins
	local tw = inner - 2 * pad -- its text's width, inside its pad
	local keyW = tw * dr.key
	local nameW = tw - keyW - dr.space
	local lines = rowH - 2 * pad - dr.rowGap -- a row's two lines' height
	local nameH = lines * dr.nameShare
	assert(
		keyW > 0 and nameW > 0 and lines > 0 and titleH > 2 * pad,
		"LiftBuild.directoryLayout: no room for the text inside the spacing"
	)
	local rows: { DirectoryRow } = {}
	local title = { x = m + pad, y = m + pad, w = tw, h = titleH - 2 * pad }
	local y = m + titleH + dr.titleGap
	for _, hasVenues in venues do
		local nx = pad + keyW + dr.space
		table.insert(rows, {
			row = { x = m, y = y, w = inner, h = rowH },
			bar = { x = 0, y = 0, w = dr.HereBar, h = rowH },
			key = { x = pad, y = pad, w = keyW, h = rowH - 2 * pad },
			name = { x = nx, y = if hasVenues then pad else (rowH - nameH) / 2, w = nameW, h = nameH },
			venues = if hasVenues then { x = nx, y = pad + nameH + dr.rowGap, w = nameW, h = lines - nameH } else nil,
		})
		y += rowH
	end
	return { H = y + m, title = title, rows = rows }
end

-- puts a GUI object at box { x, y, w, h }, px in its parent
local function put(g: GuiObject, box: Box)
	g.Position = UDim2.fromOffset(box.x, box.y)
	g.Size = UDim2.fromOffset(box.w, box.h)
end
local function placeFrame(f: Frame, box: Box): Frame
	put(f, box)
	return f
end
local function placeLabel(t: TextLabel, box: Box): TextLabel
	put(t, box)
	return t
end

-- a directory board's row: its floor key, its figure, its names and its second line (a floor's venues, or the names
-- of the bank that serves a stop; nil: none)
type DirectoryLine = { key: string, figure: string, names: string, line: string? }

-- the board's rows for floors (its bank's live floor keys, lowest first) of served, the highest first: each floor's
-- figure and names over its venues (Kit.Venues.line)
local function floorLines(floors: { string }, served: LiftGeometry.Served): { DirectoryLine }
	local out: { DirectoryLine } = {}
	for k = #floors, 1, -1 do
		local key = floors[k]
		local f = served.floors[key]
		table.insert(out, {
			key = key,
			figure = LiftGui.figureOf(key, f.label),
			names = LiftGui.names(f.ko, f.en),
			line = Kit.Venues.line(key),
		})
	end
	return out
end

-- the board's rows for stops (a tower's every stop, lowest first: TowerDirectory.stops), the highest first: each
-- stop's figure and names over the names of the bank that serves it
local function stopLines(stops: { LiftTowers.DirectoryStop }): { DirectoryLine }
	local out: { DirectoryLine } = {}
	for k = #stops, 1, -1 do
		local s = stops[k]
		table.insert(out, {
			key = s.key,
			figure = s.label,
			names = LiftGui.names(s.ko, s.en),
			line = LiftGui.names(s.bankKo, s.bankEn),
		})
	end
	return out
end

-- The hall's directory board on floor's landing (its finished floor at z), on plate (its wall plane face across plan
-- x, facing out, from y0 to y1 along it), titled title, listing lines (the highest first: floorLines' or stopLines'),
-- floor's row lit, laid out by LiftBuild.directoryLayout. Returns the screen.
local function directory(
	m: Instance,
	floor: string,
	z: number,
	plate: Plate,
	lines: { DirectoryLine },
	title: string
): BasePart
	local dr = L.Directory
	local face, out, y0, y1 = plate.face, plate.out, plate.y0, plate.y1
	local e = L.Bezel + dr.inset
	local venues = {}
	for _, line in lines do
		table.insert(venues, line.line ~= nil)
	end
	local layout = LiftBuild.directoryLayout((y1 - y0 - 2 * e) * dr.pps, venues)
	local w, h = y1 - y0, layout.H / dr.pps + 2 * e
	local zc = z + dr.z
	local _, front = faceplate(m, PART.Directory .. N.Suffix.Glass, face, out, (y0 + y1) / 2, zc, w, h, dr.t)
	local screen = Kit.box(
		m,
		PART.Directory,
		front,
		y0 + e,
		zc - h / 2 + e,
		front + out * D.COPLANAR_SET,
		y1 - e,
		zc + h / 2 - e,
		F.LiftScreen,
		{ decor = true }
	)
	local gui = ledGui(screen, if out > 0 then Enum.NormalId.Right else Enum.NormalId.Left, dr.pps)
	placeLabel(label(gui, PART.Title, 0, 1, 0, 1, FACE, title), layout.title)
	for i, entry in lines do
		local key = entry.key
		local here = key == floor
		local box = layout.rows[i]
		local row = placeFrame(frame(gui, N.Prefix.Row .. key, 0, 0, 1, 1), box.row)
		if here then
			row.BackgroundColor3 = UI.RingLit
			row.BackgroundTransparency = dr.HereTint
			local bar = placeFrame(frame(row, PART.Here, 0, 0, 1, 1), box.bar)
			bar.BackgroundColor3 = UI.RingLit
			bar.BackgroundTransparency = 0
		end
		local rest = if here then 0 else dr.Rest
		local number = placeLabel(label(row, PART.Key, 0, 1, 0, 1, FACE, entry.figure), box.key)
		-- the names over the second line, or centred in the row where there is none
		local texts = { number, placeLabel(label(row, PART.Name, 0, 1, 0, 1, FACE, entry.names), box.name) }
		local venuesBox, second = box.venues, entry.line
		if venuesBox ~= nil and second ~= nil then
			table.insert(texts, placeLabel(label(row, PART.Venues, 0, 1, 0, 1, FACE, second), venuesBox))
		end
		for _, t in texts do
			t.TextTransparency = rest
			if t ~= number then
				t.TextXAlignment = Enum.TextXAlignment.Left
			end
		end
	end
	return screen
end

-- ---------------------------------------------------------------- the passenger lifts

-- Car name behind door (a Lifts.doors entry, or a tower bank's) in shaft s (Lifts.shaft), its floor at z, into folder,
-- with a panel button per floor in floors (its bank's live floor keys, lowest first) of served (its bank's floors and
-- look: the doors' and the cab's heights, its home), laid out in bankFrame's local plan numbers and turned into the world
-- by it before it is parented. Returns its record: { name, model, cab, hum, chime,
-- buttons = { floors = { [key] = button }, open, close } (each button { ring, marks }, as button() returns),
-- doorways = { { leaves, zone, zoneSize } } } (its one doorway, at every floor: doorway()'s, and the leaves that
-- collide while shut).
function LiftBuild.car(
	folder: Instance,
	name: string,
	door: Door,
	s: Shaft,
	z: number,
	floors: { string },
	served: LiftGeometry.Served,
	bankFrame: LiftFrame.Frame
): CarRecord
	local m, flush = Kit.chunk(name)
	-- Persistent: every client always has every car, so the cab a rider stands in is there wherever the server moves it,
	-- before the floor round it has streamed in
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local wall, ceiling, carDoor, brass = F.LiftCarWall, F.LiftCarCeiling, F.LiftCarDoor, F.LiftDoor
	local zBase = z - L.CarFloorT
	local zTop = z + served.carH -- the ceiling's underside
	local zRoof = zTop + L.CarCeilingT
	-- the floor and the front wall: sill, jambs, head
	Kit.box(m, PART.CarFloor, s.back, s.y0, zBase, s.frontIn, s.y1, z, F.LobbyFloor)
	Kit.box(m, PART.CarSill, s.frontIn, door.a0, zBase, s.front, door.a1, z, brass)
	Kit.box(m, PART.CarJamb, s.frontIn, s.y0, zBase, s.front, door.a0, zRoof, F.LiftJamb)
	Kit.box(m, PART.CarJamb, s.frontIn, door.a1, zBase, s.front, s.y1, zRoof, F.LiftJamb)
	Kit.box(m, PART.CarHead, s.frontIn, door.a0, z + served.doorH, s.front, door.a1, zRoof, wall)
	-- the side and back walls on the floor, the ceiling on them
	Kit.box(m, PART.CarWall, s.back, s.y0, z, s.frontIn, s.yIn0, zTop, wall)
	Kit.box(m, PART.CarWall, s.back, s.yIn1, z, s.frontIn, s.y1, zTop, wall)
	Kit.box(m, PART.CarBack, s.back, s.yIn0, z, s.backIn, s.yIn1, zTop, wall)
	Kit.box(m, PART.CarCeiling, s.back, s.y0, zTop, s.frontIn, s.y1, zRoof, ceiling)
	-- the ceiling diffuser in its brass ring, with the cab's light
	local inner = rect(s.backIn, s.yIn0, s.frontIn, s.yIn1)
	local inset, ring = L.DiffuserInset, L.DiffuserRing
	local zDiff = zTop - D.DIFFUSER_T
	local diffuser = Kit.box(
		m,
		PART.CarDiffuser,
		inner[1] + inset,
		inner[2] + inset,
		zDiff,
		inner[3] - inset,
		inner[4] - inset,
		zTop,
		Kit.Finish.LiftCarDiffuser,
		{ decor = true, CastShadow = false }
	)
	Kit.light(diffuser, N.Kit.Light)
	Kit.trimRect(
		m,
		PART.DiffuserFrame,
		{ inner[1] + inset - ring, inner[2] + inset - ring, inner[3] - inset + ring, inner[4] - inset + ring },
		zDiff,
		zTop,
		ring,
		brass,
		{ decor = true }
	)
	-- the handrail round the side and back walls, its free ends on the front wall's inner face
	local c = L.RailSet + L.RailW / 2
	local zr = z + L.RailZ - L.RailW / 2
	local xb = s.backIn - s.out * c
	Kit.trimRun(m, PART.Handrail, {
		{ s.frontIn, s.yIn0 + c, zr },
		{ xb, s.yIn0 + c, zr },
		{ xb, s.yIn1 - c, zr },
		{ s.frontIn, s.yIn1 - c, zr },
	}, { 0, 0, 1 }, L.RailW, L.RailW, brass)
	-- the operating panel on the front wall's inner face, centred on the jamb beside the door's upper (y) edge
	local buttons = carPanel(m, Axis.X, s.frontIn, s.out, (door.a1 + s.yIn1) / 2, z, floors, served)
	-- the floor display over the doors, a gap over the door head
	display(
		m,
		PART.CarDisplay,
		s.frontIn,
		s.out,
		{ door.a0, door.a1 },
		z + served.doorH + L.Display.gap,
		m.Name,
		served.home,
		floors,
		served
	)
	-- the held strip round the doorway, tight round it
	heldStrip(m, s.frontIn, s.out, { door.a0, door.a1 }, z, L.HeldStrip.w / 2, served.doorH, m.Name)
	-- the inside, and its sound
	local cab, hum, chime = cabin(m, inner, z, zTop)
	-- the leaves, in the front wall's middle as the landing's are in theirs, and the seam strip filling the first
	-- one's end, as Walls.door's seam at the landing; each part slides its leaf's span
	local axis = Kit.world(0, 1, 0) - Kit.world(0, 0, 0)
	local cx, t, seam = (s.front + s.frontIn) / 2, D.LEAF_T, L.Seam
	local st = t / 2 - seam.d -- the strip's half thickness
	local zHead = z + served.doorH
	local mid = Kit.world(cx, door.mid, z)
	-- each moving part with the span its leaf shuts
	local leaves: { BasePart }, sliding: { { part: BasePart, span: { number } } } = {}, {}
	for k, span in s.leaves do
		local first = k < #s.leaves
		local leaf = Kit.box(
			m,
			PART.CarDoor,
			cx - t / 2,
			span[1],
			z,
			cx + t / 2,
			if first then span[2] - seam.w else span[2],
			zHead,
			carDoor
		)
		table.insert(leaves, leaf)
		table.insert(sliding, { part = leaf, span = span })
		if first then
			local strip = Kit.box(
				m,
				seam.name,
				cx - st,
				span[2] - seam.w,
				z,
				cx + st,
				span[2],
				zHead,
				seam.finish,
				{ decor = true }
			)
			table.insert(sliding, { part = strip, span = span })
		end
	end
	for _, p in sliding do
		local slide = LiftBuild.slide(p.part, mid, axis, p.span[2] - p.span[1])
		tagLeaf(p.part, m.Name, cab, LiftParts.turnVector(bankFrame, slide))
	end
	-- the doorway, from the door line to the lobby face, door high: where someone holds the doors
	local way = doorway(cab, rect(s.frontIn, door.a0, door.face, door.a1), z, served.doorH, leaves)
	local record: CarRecord = {
		name = m.Name,
		model = m,
		cab = cab,
		hum = hum,
		chime = chime,
		buttons = buttons,
		doorways = { way },
		slots = {},
	}
	LiftParts.turn(m, bankFrame)
	flush(folder)
	return record
end

-- A landing door's fittings on floor (at level z) of served: the LED display over it showing car carName, stamped with
-- the hall calls of bank its car may come to there (each way of ways), and its held strip: along the middle of the
-- architrave's face on a framed floor, else tight round the opening
local function doorFittings(
	m: Instance,
	floor: string,
	z: number,
	door: Door,
	carName: string,
	bank: string,
	ways: { number },
	floors: { string },
	served: LiftGeometry.Served
)
	local screen = display(
		m,
		PART.Display,
		door.face,
		door.inward,
		{ door.a0, door.a1 },
		z + L.Display.z0,
		carName,
		served.home,
		floors,
		served
	)
	screen:SetAttribute(ATTR.LiftFloor, floor)
	local halls = {}
	for _, way in ways do
		table.insert(halls, L.hallName(bank, floor, way))
	end
	screen:SetAttribute(ATTR.Halls, table.concat(halls, N.Separator))
	local framed = served.floors[floor].framed == true
	heldStrip(
		m,
		door.face + door.inward * (if framed then D.LIFT_FRAME_D else 0),
		door.inward,
		{ door.a0, door.a1 },
		z,
		if framed then D.LIFT_FRAME_W / 2 else L.HeldStrip.w / 2,
		served.doorH,
		carName,
		floor
	)
end

-- The landing on floor (one of floors, the live floor keys, lowest first) for doors (Lifts.doors), into folder. Returns
-- { panels = { [bank] = callPanel()'s }, directory = the directory board's screen }.
function LiftBuild.landing(folder: Instance, floor: string, doors: { Door }, floors: { string }): Landing
	local m, flush = Kit.chunk(N.Prefix.Landing .. floor)
	local at = FloorLanding.of(Kit, floor)
	local z = at.z
	local panels: { [number]: CallPanel } = {}
	local ways = waysAt(floors, floor)
	for b, bank in L.Banks do
		local d1, d2 = doors[(b - 1) * Plan.LIFTS_PER_BANK + 1], doors[(b - 1) * Plan.LIFTS_PER_BANK + 2]
		panels[b] = callPanel(m, Axis.X, d1.face, d1.inward, (d1.a1 + d2.a0) / 2, z, ways, bank, floor, L.Numbers)
	end
	for i, door in doors do
		local bank = L.Banks[(i - 1) // Plan.LIFTS_PER_BANK + 1]
		doorFittings(m, floor, z, door, L.CarName .. i, bank, ways, floors, MOONLIGHT)
	end
	-- the board on the hall's wall cladding (Kit.LiftHall), between its door Between and the next, clear of their
	-- architraves
	local first = (L.Directory.Bank - 1) * Plan.LIFTS_PER_BANK + L.Directory.Between
	local a, b = doors[first], doors[first + 1]
	local gap = D.LIFT_FRAME_W + L.Directory.Margin
	local plate = { face = a.face + a.inward * Kit.LiftHall.CLAD_D, out = a.inward, y0 = a.a1 + gap, y1 = b.a0 - gap }
	local board = directory(m, floor, z, plate, floorLines(floors, MOONLIGHT), Kit.Venues.Title)
	LiftParts.onLanding(m, at)
	flush(folder)
	return { panels = panels, directory = board }
end

-- A tower bank's landing on floor (one of t.floors) into folder: its call panel at t.panel along the wall, each door's
-- display and held strip, and its directory board on its plate (when it has one), titled with the tower's names; laid
-- out in t's local plan numbers and turned into the world by t.frame before it is parented
function LiftBuild.towerLanding(folder: Instance, floor: string, t: TowerBuild): TowerLanding
	local m, flush = Kit.chunk(N.Prefix.Landing .. floor)
	local z = t.served.floors[floor].z
	local ways = waysAt(t.floors, floor)
	local d1 = t.doors[1]
	local panel = callPanel(m, Axis.X, d1.face, d1.inward, t.panel, z, ways, t.bank, floor, t.served.numbers)
	for k, door in t.doors do
		doorFittings(m, floor, z, door, t.cars[k], t.bank, ways, t.floors, t.served)
	end
	local board: BasePart? = nil
	local dir = t.directory
	if dir ~= nil then
		local plate = { face = d1.face + d1.inward * dir.clad, out = d1.inward, y0 = dir.a0, y1 = dir.a1 }
		local stops = dir.stops
		local lines = if stops ~= nil then stopLines(stops) else floorLines(t.floors, t.served)
		board = directory(m, floor, z, plate, lines, LiftGui.names(dir.ko, dir.en))
	end
	LiftParts.turn(m, t.frame)
	flush(folder)
	return { panel = panel, directory = board }
end

-- A tower bank (t) into folder (Workspace.<Folder>): its cars at its home floor and a landing on each of its floors.
-- Returns { cars = { [k] = car k's record }, landings = { [floor] = its landing } }.
function LiftBuild.tower(folder: Instance, t: TowerBuild): TowerBuilt
	local out: TowerBuilt = { cars = {}, landings = {} }
	local z = t.served.floors[t.served.home].z
	for k, door in t.doors do
		out.cars[k] = LiftBuild.car(folder, t.cars[k], door, t.shafts[k], z, t.floors, t.served, t.frame)
	end
	for _, floor in t.floors do
		out.landings[floor] = LiftBuild.towerLanding(folder, floor, t)
	end
	return out
end

-- Workspace.<Folder> made afresh under parent (an old one destroyed): where every bank's cars and landings are built
function LiftBuild.folder(parent: Instance): Folder
	local old = parent:FindFirstChild(L.Folder)
	if old ~= nil then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = L.Folder
	folder.Parent = parent
	return folder
end

-- Builds Workspace.<Folder> (replacing it) under parent: the passenger cars at Kit.Lifts.MAIN and a landing per floor in
-- floors (the live floor keys, lowest first, as Lifts.start sorts them); with service ({ floors (the service bank's
-- live floors, lowest first), doors (Lifts.serviceDoors), shaft (Lifts.serviceShaft) }), the service car at MAIN and
-- its landings too.
-- doors: Lifts.doors(Plan); shafts[i]: Lifts.shaft for door i. Returns { folder, cars = { [i] = car record },
-- landings = { [floor] = landing record }, service = { car, landings = { [floor] = service landing record } } }.
function LiftBuild.build(
	parent: Instance,
	floors: { string },
	doors: { Door },
	shafts: { Shaft },
	service: ServiceBuild?
): Built
	local folder = LiftBuild.folder(parent)
	local out: Built = { folder = folder, cars = {}, landings = {} }
	-- every car built at the home floor's level in construction space, then set on that floor's landing
	local home = FloorLanding.of(Kit, L.MAIN)
	local z = home.z
	for i, door in doors do
		out.cars[i] = LiftBuild.car(folder, L.CarName .. i, door, shafts[i], z, floors, MOONLIGHT, LiftFrame.IDENTITY)
		LiftParts.onLanding(out.cars[i].model, home)
	end
	for _, floor in floors do
		out.landings[floor] = LiftBuild.landing(folder, floor, doors, floors)
	end
	if service ~= nil then
		local landings: { [string]: ServiceLanding } = {}
		for _, floor in service.floors do
			landings[floor] = LiftBuild.serviceLanding(folder, floor, service.doors[floor], service.floors)
		end
		local car = LiftBuild.service(folder, service.shaft, service.doors, z, service.floors)
		LiftParts.onLanding(car.model, home)
		out.service = { car = car, landings = landings }
	end
	return out
end

return LiftBuild
