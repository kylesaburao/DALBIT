--!strict
-- The entrance hall booth's gear as plain data (brief 61 item 118; docs/detail-notes/61/cdj-booth.md): the pieces
-- Build/HallGear makes into parts. Pure: no Roblox API; every size comes in (Gear, from Kit.HallGear), every place
-- in plan studs (x east, y north, z up), and the row runs along plan x (yaw 0).
-- Order of work: reserve(site, gear) fixes the keep-out volumes (the DJ's standing space at the DJ's spot, and the
-- console's front out to Plan.DJ_FRONT, where the DJ line's prompt and its players stand, each as tall as the
-- avatar); place(site, gear, keepOuts) then puts the pieces inside the console's top and asserts none enters a
-- volume, so a clearance holds by construction and the assertion never fires. Each unit is an element (a Model of its
-- own: PlayerA, PlayerB, Mixer, Cables, Phones) whose fingerprint (fingerprint) is a checksum over its pieces' lines,
-- the way Snapshot sums a Model.
-- A piece is a Box or a Disc (a vertical cylinder: sa and sb its diameter, sz its height) centred on x, y, z, its sides
-- sa along x, sb along y and sz up; `pitch` turns it about its x axis (degrees: its far, north, end rises, or a standing
-- piece's top leans south toward the DJ); `gui` names the self-lit screen it carries and the face it shows.
--   HallGearLayout.Shape, .Role, .Face                -- piece shapes, finish roles and screen faces
--   HallGearLayout.siteOf(plan) -> Site               -- the console, the DJ's spot and the hall's front point, from Plan
--   HallGearLayout.reserve(site, gear) -> {Volume}    -- the keep-out volumes, in plan studs
--   HallGearLayout.place(site, gear, keepOuts) -> {Element}
--   HallGearLayout.boundsOf(piece) -> Volume          -- a piece's axis-aligned box (a pitched one's turned extent)
--   HallGearLayout.fingerprint(element) -> number     -- the checksum of the element's sorted piece lines
-- Allocation: each call builds its tables. State: none. ModuleScript at ServerStorage.DalbitBuild.Build.HallGearLayout.
-- Mirror of studio/build/Build/HallGearLayout.luau. Test: studio/build/tests/hall_gear.luau.
local Snapshot = require("../Snapshot")

export type Rect = { number }
export type Point = { number }
export type Site = {
	-- Plan.DJ_CONSOLE, Plan.DJ_SPOT and Plan.DJ_FRONT
	console: Rect,
	spot: Point,
	front: Point,
	-- the plinth's top and the console's top (Plan.Z_MAIN + Plan.DJ_PLINTH, and COUNTER_Z above it)
	zPlinth: number,
	zTop: number,
	-- Plan.AVATAR_H
	avatarH: number,
}
-- The Plan values the site is made from
export type PlanLike = {
	DJ_CONSOLE: Rect,
	DJ_SPOT: Point,
	DJ_FRONT: Point,
	Z_MAIN: number,
	DJ_PLINTH: number,
	COUNTER_Z: number,
	AVATAR_H: number,
}
export type Volume = { id: string, x0: number, y0: number, z0: number, x1: number, y1: number, z1: number }
export type Gui = { name: string, face: string }
export type Piece = {
	id: string,
	element: string,
	name: string,
	shape: string,
	role: string,
	x: number,
	y: number,
	z: number,
	sa: number,
	sb: number,
	sz: number,
	pitch: number,
	gui: Gui?,
}
export type Element = { name: string, pieces: { Piece } }
export type Names = {
	Model: { PlayerA: string, PlayerB: string, Mixer: string, Cables: string, Phones: string },
	Part: { [string]: string },
	Gui: { Screen: string, Jog: string, Plate: string, Display: string, Meter: string },
	Backing: string,
}
-- Kit.HallGear's fields this reads
export type Gear = {
	PlayerW: number,
	PlayerD: number,
	PlayerH: number,
	JogD: number,
	MixerW: number,
	MixerD: number,
	MixerH: number,
	RowGap: number,
	NearInset: number,
	FootS: number,
	LipDepth: number,
	PlateInset: number,
	PlateT: number,
	ScreenW: number,
	ScreenH: number,
	ScreenT: number,
	ScreenLean: number,
	RiserH: number,
	RiserD: number,
	JogBaseT: number,
	JogRimGrow: number,
	JogRimT: number,
	JogPlatterT: number,
	JogCentreD: number,
	JogCentreT: number,
	CapD: number,
	CapH: number,
	PadS: number,
	GridCols: number,
	GridRows: number,
	GridPitch: number,
	TempoSlotW: number,
	TempoSlotL: number,
	TempoSlotT: number,
	TempoCapW: number,
	TempoCapL: number,
	TempoCapH: number,
	TempoTickW: number,
	TempoTickL: number,
	TempoTickT: number,
	BrowseR: number,
	BrowseH: number,
	JackW: number,
	JackD: number,
	JackH: number,
	JackIn: number,
	CableT: number,
	CableRun: number,
	DisplayW: number,
	DisplayH: number,
	DisplayT: number,
	DisplayLean: number,
	Channels: number,
	KnobR: number,
	KnobH: number,
	PointerW: number,
	PointerL: number,
	PointerT: number,
	KnobCols: number,
	KnobPitch: number,
	KnobSlots: { string },
	FaderSlotW: number,
	FaderSlotL: number,
	FaderSlotT: number,
	FaderCapW: number,
	FaderCapL: number,
	FaderCapH: number,
	MeterW: number,
	MeterL: number,
	MeterT: number,
	MeterPitch: number,
	CrossSlotL: number,
	InlayT: number,
	Rows: { Cross: number, Fader: number, Cue: number, KnobNear: number, KnobFar: number },
	PhonesGap: number,
	BandL: number,
	BandW: number,
	BandT: number,
	CupR: number,
	CupH: number,
	PhonesCableL: number,
	StandHalf: number,
	FrontHalf: number,
	Names: Names,
}

local HallGearLayout = {}

HallGearLayout.Shape = table.freeze({ Box = "Box", Disc = "Disc" })
HallGearLayout.Role = table.freeze({
	Body = "Body",
	Plate = "Plate",
	Face = "Face",
	Cap = "Cap",
	Rim = "Rim",
	Platter = "Platter",
	Slot = "Slot",
	Pointer = "Pointer",
	Cable = "Cable",
})
-- the faces a piece's screen shows: Top up, Back toward the DJ (south)
HallGearLayout.Face = table.freeze({ Top = "Top", Back = "Back" })
local SHAPE, ROLE = HallGearLayout.Shape, HallGearLayout.Role
local FACE_TOP, FACE_BACK = HallGearLayout.Face.Top, HallGearLayout.Face.Back
-- float tolerance in studs
local EPS = 1e-6
local HALF = 0.5

-- the row's frame: its centre on x, its near edge on y, the console's top on z
type Frame = { x: number, y: number, z: number }

function HallGearLayout.siteOf(plan: PlanLike): Site
	local zPlinth = plan.Z_MAIN + plan.DJ_PLINTH
	return {
		console = plan.DJ_CONSOLE,
		spot = plan.DJ_SPOT,
		front = plan.DJ_FRONT,
		zPlinth = zPlinth,
		zTop = zPlinth + plan.COUNTER_Z,
		avatarH = plan.AVATAR_H,
	}
end

local function reserveVolumes(site: Site, g: Gear): { Volume }
	local c = site.console
	local top = site.zTop + site.avatarH
	local stand: Volume = {
		id = "DjStand",
		x0 = site.spot[1] - g.StandHalf,
		y0 = site.spot[2] - g.StandHalf,
		z0 = site.zPlinth,
		x1 = site.spot[1] + g.StandHalf,
		y1 = site.spot[2] + g.StandHalf,
		z1 = site.zPlinth + site.avatarH,
	}
	-- the console's north face out to Plan.DJ_FRONT (the line prompt stands in it, DalbitMix's MixLineSpot), over the whole
	-- console's width
	local front: Volume = {
		id = "ConsoleFront",
		x0 = math.min(c[1], site.front[1] - g.FrontHalf),
		y0 = c[4],
		z0 = site.zTop,
		x1 = math.max(c[3], site.front[1] + g.FrontHalf),
		y1 = site.front[2],
		z1 = top,
	}
	return { stand, front }
end

function HallGearLayout.reserve(site: Site, gear: Gear): { Volume }
	return reserveVolumes(site, gear)
end

-- One unit's pieces: `at` is the unit's centre along x, its near edge on y, its base on z.
type Builder = {
	pieces: { Piece },
	add: (
		name: string,
		shape: string,
		role: string,
		a: number,
		b: number,
		z: number,
		sa: number,
		sb: number,
		sz: number,
		pitch: number?,
		gui: Gui?
	) -> (),
}

local function builder(element: string, at: Frame): Builder
	local pieces: { Piece } = {}
	local counts: { [string]: number } = {}
	local function add(
		name: string,
		shape: string,
		role: string,
		a: number,
		b: number,
		z: number,
		sa: number,
		sb: number,
		sz: number,
		pitch: number?,
		gui: Gui?
	)
		local n = (counts[name] or 0) + 1
		counts[name] = n
		table.insert(pieces, {
			id = element .. "." .. name .. n,
			element = element,
			name = name,
			shape = shape,
			role = role,
			x = at.x + a,
			y = at.y + b,
			z = at.z + z,
			sa = sa,
			sb = sb,
			sz = sz,
			pitch = if pitch ~= nil then pitch else 0,
			gui = gui,
		})
	end
	return { pieces = pieces, add = add }
end

-- A unit's body: four feet, the body behind a lip's run, the low block and sloped lip at the near edge, and the top
-- plate. Returns the plate's top, the unit's height.
local function carcass(bd: Builder, g: Gear, w: number, d: number, h: number, plateGui: Gui?): number
	local P = g.Names.Part
	local f = g.FootS
	local bodyH = h - f - g.PlateT
	local zb = f + bodyH
	for _, sa in { -1, 1 } do
		for _, sb in { 1, -1 } do
			local b = if sb > 0 then 2 * f else d - 2 * f
			bd.add(P.Foot, SHAPE.Box, ROLE.Body, sa * (w / 2 - 2 * f), b, f / 2, f, f, f)
		end
	end
	local run = g.LipDepth
	bd.add(P.Body, SHAPE.Box, ROLE.Body, 0, (run + d) / 2, f + bodyH / 2, w, d - run, bodyH)
	bd.add(P.Front, SHAPE.Box, ROLE.Body, 0, run / 2, f + bodyH / 4, w, run, bodyH / 2)
	local rise = bodyH / 2
	bd.add(
		P.Lip,
		SHAPE.Box,
		ROLE.Body,
		0,
		run / 2,
		f + bodyH * 3 / 4,
		w,
		math.sqrt(run * run + rise * rise),
		g.PlateT,
		math.deg(math.atan2(rise, run))
	)
	local i = g.PlateInset
	bd.add(
		P.Plate,
		SHAPE.Box,
		ROLE.Plate,
		0,
		(run + i + d - i) / 2,
		zb + g.PlateT / 2,
		w - 2 * i,
		d - run - 2 * i,
		g.PlateT,
		nil,
		plateGui
	)
	return zb + g.PlateT
end

-- A knob: a cap on the plate and a pointer along it (north at rest).
local function knob(bd: Builder, g: Gear, capName: string, pointerName: string, a: number, b: number, zt: number)
	bd.add(capName, SHAPE.Disc, ROLE.Cap, a, b, zt + g.KnobH / 2, 2 * g.KnobR, 2 * g.KnobR, g.KnobH)
	bd.add(
		pointerName,
		SHAPE.Box,
		ROLE.Pointer,
		a,
		b + g.PointerL / 2,
		zt + g.KnobH + g.PointerT / 2,
		g.PointerW,
		g.PointerL,
		g.PointerT
	)
end

-- A slot with its cap a quarter of its length from the middle, on the plate at zt.
local function slot(
	bd: Builder,
	slotName: string,
	capName: string,
	a: number,
	b: number,
	zt: number,
	sa: number,
	sb: number,
	slotT: number,
	cap: { number }
)
	bd.add(slotName, SHAPE.Box, ROLE.Slot, a, b, zt + slotT / 2, sa, sb, slotT)
	local along = if sa > sb then sa else sb
	local cb, ca = b, a
	if sa > sb then
		ca = a + along / 4
	else
		cb = b + along / 4
	end
	bd.add(capName, SHAPE.Box, ROLE.Cap, ca, cb, zt + slotT + cap[3] / 2, cap[1], cap[2], cap[3])
end

-- the transport cells by column from the left, each from the near row outward: name and whether it is a round cap
local function gridCells(g: Gear): { { { string | boolean } } }
	local P = g.Names.Part
	return {
		{ { P.Play, true }, { P.Cue, true }, { P.Load, true } },
		{ { P.Loop8, false }, { P.Loop4, false }, { P.Sync, true } },
	}
end

local function player(frame: Frame, element: string, g: Gear): { Piece }
	local P, G = g.Names.Part, g.Names.Gui
	local w, d = g.PlayerW, g.PlayerD
	local bd = builder(element, frame)
	local zt = carcass(bd, g, w, d, g.PlayerH, { name = G.Plate, face = FACE_TOP })
	local usable = w - 2 * g.PlateInset
	assert(g.GridCols == 2 and g.GridRows == 3, "HallGearLayout: the transport grid is two columns by three rows")
	local left = g.GridCols * g.GridPitch
	local free = usable - left - g.TempoCapW - g.JogD
	assert(free >= 0, "HallGearLayout: the player's top is too narrow for its jog wheel and controls")
	local jogA = -usable / 2 + left + free / 2 + g.JogD / 2
	local jogB = g.LipDepth + g.PlateInset + g.JogD / 2 + free
	local r = g.JogD / 2
	-- the jog: a base, a brass rim wider than it, the platter and the centre display
	local z = zt
	bd.add(P.JogBase, SHAPE.Disc, ROLE.Body, jogA, jogB, z + g.JogBaseT / 2, g.JogD, g.JogD, g.JogBaseT)
	z += g.JogBaseT
	local rimD = g.JogD + 2 * g.JogRimGrow
	bd.add(P.JogRim, SHAPE.Disc, ROLE.Rim, jogA, jogB, z + g.JogRimT / 2, rimD, rimD, g.JogRimT)
	z += g.JogRimT
	bd.add(P.JogPlatter, SHAPE.Disc, ROLE.Platter, jogA, jogB, z + g.JogPlatterT / 2, g.JogD, g.JogD, g.JogPlatterT)
	z += g.JogPlatterT
	bd.add(
		P.JogCentre,
		SHAPE.Disc,
		ROLE.Face,
		jogA,
		jogB,
		z + g.JogCentreT / 2,
		g.JogCentreD,
		g.JogCentreD,
		g.JogCentreT,
		nil,
		{ name = G.Jog, face = FACE_TOP }
	)
	assert(r > g.JogCentreD / 2, "HallGearLayout: the jog's centre display is wider than the wheel")
	-- the transport and loop caps in two columns left of the jog, three rows about its middle
	for col, cells in gridCells(g) do
		local a = -usable / 2 + (col - HALF) * g.GridPitch
		for row, cell in cells do
			local b = jogB + (row - 2) * g.GridPitch
			local name, round = cell[1] :: string, cell[2] :: boolean
			if round then
				bd.add(name, SHAPE.Disc, ROLE.Cap, a, b, zt + g.CapH / 2, g.CapD, g.CapD, g.CapH)
			else
				bd.add(name, SHAPE.Box, ROLE.Cap, a, b, zt + g.CapH / 2, g.PadS, g.PadS, g.CapH)
			end
		end
	end
	-- the tempo fader right of the jog, its brass tick across the slot's middle
	local tempoA = usable / 2 - g.TempoCapW / 2
	slot(bd, P.TempoSlot, P.TempoCap, tempoA, jogB, zt, g.TempoSlotW, g.TempoSlotL, g.TempoSlotT, {
		g.TempoCapW,
		g.TempoCapL,
		g.TempoCapH,
	})
	bd.add(
		P.TempoTick,
		SHAPE.Box,
		ROLE.Pointer,
		tempoA,
		jogB,
		zt + g.TempoSlotT + g.TempoTickT / 2,
		g.TempoTickW,
		g.TempoTickL,
		g.TempoTickT
	)
	-- the screen on its riser at the far edge, leaning toward the DJ, and the browse knob beside it
	local screenB = d - g.PlateInset - g.RiserD
	bd.add(P.Riser, SHAPE.Box, ROLE.Body, 0, screenB, zt + g.RiserH / 2, g.ScreenW, g.RiserD, g.RiserH)
	local lean = math.rad(g.ScreenLean)
	bd.add(
		P.Screen,
		SHAPE.Box,
		ROLE.Face,
		0,
		screenB - g.ScreenH / 2 * math.sin(lean),
		zt + g.RiserH + g.ScreenH / 2 * math.cos(lean),
		g.ScreenW,
		g.ScreenT,
		g.ScreenH,
		g.ScreenLean,
		{ name = G.Screen, face = FACE_BACK }
	)
	bd.add(
		P.Browse,
		SHAPE.Disc,
		ROLE.Cap,
		g.ScreenW / 2 + g.BrowseR * 2,
		screenB,
		zt + g.BrowseH / 2,
		2 * g.BrowseR,
		2 * g.BrowseR,
		g.BrowseH
	)
	-- the rear jacks
	for _, s in { -1, 1 } do
		bd.add(
			P.Jack,
			SHAPE.Box,
			ROLE.Body,
			s * g.JackIn,
			d + g.JackD / 2,
			g.FootS + g.JackH / 2,
			g.JackW,
			g.JackD,
			g.JackH
		)
	end
	return bd.pieces
end

local function mixerDisplay(bd: Builder, g: Gear, zt: number)
	local G = g.Names.Gui
	local lean = math.rad(g.DisplayLean)
	local b = g.MixerD - g.PlateInset - g.RiserD - g.DisplayH / 2 * math.sin(lean)
	bd.add(
		g.Names.Part.Display,
		SHAPE.Box,
		ROLE.Face,
		0,
		b,
		zt + g.DisplayH / 2 * math.cos(lean),
		g.DisplayW,
		g.DisplayT,
		g.DisplayH,
		g.DisplayLean,
		{ name = G.Display, face = FACE_BACK }
	)
end

local function mixerChannel(bd: Builder, g: Gear, ch: number, zt: number)
	local P, G = g.Names.Part, g.Names.Gui
	local d = g.MixerD
	local chW = g.MixerW / g.Channels
	local a = -g.MixerW / 2 + (ch - HALF) * chW
	-- the knobs: two columns about the channel's middle, the far row then the near row
	local slotIndex = 0
	for _, rowShare in { g.Rows.KnobFar, g.Rows.KnobNear } do
		for col = 1, g.KnobCols do
			slotIndex += 1
			local slotName = g.KnobSlots[slotIndex]
			knob(
				bd,
				g,
				P.Knob .. ch .. slotName,
				P.Pointer .. ch .. slotName,
				a + (col - (g.KnobCols + 1) / 2) * g.KnobPitch,
				rowShare * d,
				zt
			)
		end
	end
	bd.add(P.MixCue .. ch, SHAPE.Disc, ROLE.Cap, a, g.Rows.Cue * d, zt + g.CapH / 2, g.CapD, g.CapD, g.CapH)
	slot(bd, P.FaderSlot .. ch, P.FaderCap .. ch, a, g.Rows.Fader * d, zt, g.FaderSlotW, g.FaderSlotL, g.FaderSlotT, {
		g.FaderCapW,
		g.FaderCapL,
		g.FaderCapH,
	})
	bd.add(
		P.Meter .. ch,
		SHAPE.Box,
		ROLE.Face,
		(ch - (g.Channels + 1) / 2) * g.MeterPitch,
		g.Rows.Fader * d,
		zt + g.MeterT / 2,
		g.MeterW,
		g.MeterL,
		g.MeterT,
		nil,
		{ name = G.Meter .. ch, face = FACE_TOP }
	)
end

local function mixer(frame: Frame, element: string, g: Gear): { Piece }
	local P = g.Names.Part
	local w, d = g.MixerW, g.MixerD
	local bd = builder(element, frame)
	local zt = carcass(bd, g, w, d, g.MixerH, nil)
	mixerDisplay(bd, g, zt)
	for ch = 1, g.Channels do
		mixerChannel(bd, g, ch, zt)
	end
	slot(bd, P.CrossSlot, P.CrossCap, 0, g.Rows.Cross * d, zt, g.CrossSlotL, g.FaderSlotW, g.FaderSlotT, {
		g.FaderCapL,
		g.FaderCapW,
		g.FaderCapH,
	})
	knob(bd, g, P.PhonesKnob, P.PhonesPointer, 0, g.Rows.Cue * d, zt)
	bd.add(
		P.Inlay,
		SHAPE.Box,
		ROLE.Rim,
		0,
		-g.InlayT / 2,
		g.FootS + (g.MixerH - g.FootS - g.PlateT) / 4,
		w - 2 * g.PlateInset,
		g.InlayT,
		g.PlateT
	)
	for _, s in { -1, 1 } do
		bd.add(
			P.Jack,
			SHAPE.Box,
			ROLE.Body,
			s * w / 4,
			d + g.JackD / 2,
			g.FootS + g.JackH / 2,
			g.JackW,
			g.JackD,
			g.JackH
		)
	end
	return bd.pieces
end

-- The cables behind the row: one from each player's jack to the mixer's, and the mains behind the mixer.
local function cables(frame: Frame, element: string, g: Gear, playerA: number): { Piece }
	local P = g.Names.Part
	local bd = builder(element, frame)
	local zc = g.FootS + g.JackH / 2
	local shallow = math.min(g.PlayerD, g.MixerD) + g.JackD
	for _, s in { -1, 1 } do
		-- the player's jack nearer the mixer: at s * playerA less s * JackIn
		local from, to = s * playerA - s * g.JackIn, s * g.MixerW / 4
		bd.add(
			P.Cable,
			SHAPE.Box,
			ROLE.Cable,
			(from + to) / 2,
			shallow + g.CableT / 2,
			zc,
			math.abs(from - to),
			g.CableT,
			g.CableT
		)
	end
	bd.add(
		P.Mains,
		SHAPE.Box,
		ROLE.Cable,
		g.MixerW / 4,
		g.MixerD + g.JackD + g.CableRun / 2,
		zc,
		g.CableT,
		g.CableRun,
		g.CableT
	)
	return bd.pieces
end

-- The headphones lying on the console east of the row: the band between two cups, a cable from the east cup.
local function phones(frame: Frame, element: string, g: Gear): { Piece }
	local P = g.Names.Part
	local bd = builder(element, frame)
	bd.add(P.Band, SHAPE.Box, ROLE.Body, 0, 0, g.BandT / 2, g.BandL, g.BandW, g.BandT)
	for _, s in { -1, 1 } do
		bd.add(P.Cup, SHAPE.Disc, ROLE.Body, s * g.BandL / 2, 0, g.CupH / 2, 2 * g.CupR, 2 * g.CupR, g.CupH)
	end
	bd.add(
		P.PhonesCable,
		SHAPE.Box,
		ROLE.Cable,
		g.BandL / 2 + g.CupR + g.PhonesCableL / 2,
		0,
		g.CableT / 2,
		g.PhonesCableL,
		g.CableT,
		g.CableT
	)
	return bd.pieces
end

function HallGearLayout.boundsOf(p: Piece): Volume
	local ex, ey, ez = p.sa / 2, p.sb / 2, p.sz / 2
	if p.shape == SHAPE.Disc then
		ex, ey = p.sa / 2, p.sb / 2
	elseif p.pitch ~= 0 then
		local t = math.rad(p.pitch)
		local c, s = math.abs(math.cos(t)), math.abs(math.sin(t))
		ey, ez = (p.sb * c + p.sz * s) / 2, (p.sb * s + p.sz * c) / 2
	end
	return {
		id = p.id,
		x0 = p.x - ex,
		y0 = p.y - ey,
		z0 = p.z - ez,
		x1 = p.x + ex,
		y1 = p.y + ey,
		z1 = p.z + ez,
	}
end

local function overlaps(a: Volume, b: Volume): boolean
	return a.x0 < b.x1 - EPS
		and b.x0 < a.x1 - EPS
		and a.y0 < b.y1 - EPS
		and b.y0 < a.y1 - EPS
		and a.z0 < b.z1 - EPS
		and b.z0 < a.z1 - EPS
end
HallGearLayout.overlaps = overlaps

function HallGearLayout.place(site: Site, g: Gear, keepOuts: { Volume }): { Element }
	local c = site.console
	local M = g.Names.Model
	local playerA = g.MixerW / 2 + g.RowGap + g.PlayerW / 2
	local cx = (c[1] + c[3]) / 2
	local yNear = c[2] + g.NearInset
	local rowEast = cx + playerA + g.PlayerW / 2
	local function frame(a: number, b: number): Frame
		return { x = cx + a, y = yNear + b, z = site.zTop }
	end
	local elements: { Element } = {
		{ name = M.PlayerA, pieces = player(frame(-playerA, 0), M.PlayerA, g) },
		{ name = M.Mixer, pieces = mixer(frame(0, 0), M.Mixer, g) },
		{ name = M.PlayerB, pieces = player(frame(playerA, 0), M.PlayerB, g) },
		{ name = M.Cables, pieces = cables(frame(0, 0), M.Cables, g, playerA) },
		{
			name = M.Phones,
			pieces = phones(
				{ x = rowEast + g.PhonesGap + g.BandL / 2 + g.CupR, y = yNear + g.PlayerD / 2, z = site.zTop },
				M.Phones,
				g
			),
		},
	}
	for _, e in elements do
		for _, p in e.pieces do
			local box = HallGearLayout.boundsOf(p)
			assert(
				box.x0 >= c[1] - EPS and box.x1 <= c[3] + EPS and box.y0 >= c[2] - EPS and box.y1 <= c[4] + EPS,
				"HallGearLayout: " .. p.id .. " is off the console's top"
			)
			for _, k in keepOuts do
				assert(not overlaps(box, k), "HallGearLayout: " .. p.id .. " is inside the keep-out " .. k.id)
			end
		end
	end
	return elements
end

local function num(v: number): string
	local s = string.format("%.3f", v)
	if s == "-0.000" then
		return "0.000"
	end
	return s
end

-- One piece's line: everything that makes its part, without its id.
local function lineOf(p: Piece): string
	local gui = if p.gui ~= nil then p.gui.name .. "/" .. p.gui.face else "-"
	return table.concat({
		p.name,
		p.shape,
		p.role,
		num(p.x),
		num(p.y),
		num(p.z),
		num(p.sa),
		num(p.sb),
		num(p.sz),
		num(p.pitch),
		gui,
	}, " ")
end

function HallGearLayout.fingerprint(e: Element): number
	local lines: { string } = {}
	for _, p in e.pieces do
		table.insert(lines, lineOf(p))
	end
	table.sort(lines)
	return Snapshot.sum(table.concat(lines, "\n") .. "\n")
end

return table.freeze(HallGearLayout)
