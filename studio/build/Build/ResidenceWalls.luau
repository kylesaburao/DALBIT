--!strict
-- Edit-only joinery on the fixed R031 partitions. All depths are measured
-- from the shell face, behind the plumbing plates, mirrors and sign fronts.
-- The black skirting, jambs and the building envelope remain exposed.
local N = require("./ResidenceNative")
local Rooms = require("./ResidenceRooms")
local Plan = require("./ResidenceWallsPlan")
local Kit, P, S = N.Kit, N.P, N.MetresPerStud
local D = Kit.Detail
local BASE, JAMB = D.SKIRTING_H * S, D.BRASS_LINE * S
local BOARD = D.PANELLING_REVEAL * S
local RELIEF = BOARD / 2
local PROUD = BOARD + RELIEF
local CAP = D.PANELLING_CAP_H * S
local DADO = Kit.Plan.COUNTER_Z * S
local BAY = D.PANELLING_PITCH * S
local DECOR = table.freeze({ decor = true })
type Finish = N.Finish
type Face = Plan.Face
type Piece = (string, number, number, number, number, number, number, Finish) -> ()
type Elevation = { face: Face, width: number, top: number, box: Piece }
type Draw = (Elevation) -> ()

local function elevation(parent: Instance, face: Face): Elevation
	local yaw = math.deg(math.atan2(face.dv, face.du))
	local function box(
		name: string,
		a: number,
		b: number,
		bottom: number,
		top: number,
		back: number,
		front: number,
		finish: Finish
	)
		local x, y = (a + b) / 2, (back + front) / 2
		N.boxAt(
			parent,
			name,
			face.u + x * face.du - y * face.dv,
			face.v + x * face.dv + y * face.du,
			(bottom + top) / 2,
			b - a,
			front - back,
			top - bottom,
			yaw,
			finish,
			DECOR
		)
	end
	local ceiling = if face.room ~= nil then face.room.ceiling else Rooms.galleryCeiling
	return { face = face, width = face.width, top = math.min(ceiling, Rooms.galleryCeiling), box = box }
end

local function head(e: Elevation, finish: Finish)
	e.box("Transom", 0, e.width, Rooms.doorHead + JAMB, e.top, 0, BOARD, finish)
end

-- Match the cap to the working height. Set out an integral number of
-- equal upper panels between the two jambs, with raised dividing stiles.
local function joinery(lower: Finish, upper: Finish, metal: Finish, stile: Finish, pitch: number): Draw
	return function(e)
		if e.face.overdoor then
			head(e, upper)
			return
		end
		local w, box = e.width, e.box
		box("Dado", 0, w, BASE, DADO - CAP, 0, BOARD, lower)
		box("CapRail", 0, w, DADO - CAP, DADO, 0, PROUD, metal)
		box("Field", 0, w, DADO, e.top, 0, BOARD, upper)
		local count = math.max(1, math.round(w / pitch))
		for i = 1, count - 1 do
			local x = w * i / count
			box("Stile", x - CAP, x + CAP, DADO, e.top, BOARD, PROUD, stile)
		end
	end
end

local function padding(name: string, fabric: Finish, backing: Finish, pitch: number): Draw
	return function(e)
		if e.face.overdoor then
			head(e, fabric)
			return
		end
		local count = math.max(1, math.round(e.width / pitch))
		e.box("Recess", 0, e.width, BASE, e.top, 0, RELIEF, backing)
		for i = 1, count do
			local a, b = (i - 1) * e.width / count, i * e.width / count
			e.box(name, a + RELIEF, b - RELIEF, BASE, e.top, RELIEF, PROUD, fabric)
		end
	end
end

local function bar(e: Elevation)
	if e.face.overdoor then
		head(e, P.Walnut)
		return
	end
	e.box("Back", 0, e.width, BASE, e.top, 0, BOARD, P.Walnut)
	-- Leave the back bar smooth behind its bronze glazing and shelves.
	if e.face.dv ~= -1 then
		local pitch = BAY / 3
		local count = math.floor(e.width / pitch)
		for i = 1, count do
			local x = (i - 0.5) * e.width / count
			e.box("OakReed", x - CAP, x + CAP, BASE, e.top, BOARD, PROUD, P.Oak)
		end
	end
end

-- Warm textile pinboards along the outer side of the drawing studio.
-- Each board carries a different pairing of paper and material samples.
local SAMPLES = table.freeze({ P.TealVelvet, P.Walnut, P.Oxblood, P.Oak, P.CharcoalWool })
local function drawing(e: Elevation)
	local w, box = e.width, e.box
	if e.face.overdoor then
		head(e, P.Oak)
		return
	end
	box("OakBack", 0, w, BASE, e.top, 0, RELIEF, P.Oak)
	local count = math.floor(w / (4 * BAY))
	if e.face.dv == -1 then
		for i = 1, count do
			local mid = w * (i - 0.5) / count
			local inset = w / (2 * count) - JAMB
			local top = Rooms.doorHead
			box("Pinboard", mid - inset, mid + inset, DADO - CAP, top, RELIEF, BOARD, P.OatmealLinen)
			box("Study", mid - 1.5 * BAY, mid - BAY / 4, DADO + BAY, top - BAY / 2, BOARD, PROUD, P.Ceramic)
			for j = 1, 2 do
				local x = mid + (j - 1) * inset / 2
				local y = DADO + j * BAY / 2
				local sample = SAMPLES[(i + j - 2) % #SAMPLES + 1]
				box("Swatch", x, x + inset / 2 - CAP, y, y + BAY, BOARD, PROUD, sample)
			end
		end
	end
end

-- Large-format ceramic panels leave narrow, recessed joints at the shell
-- surface. A metal pencil course meets the dry rooms' cap rail.
local function tiled(e: Elevation)
	if e.face.overdoor then
		head(e, P.Ceramic)
		return
	end
	local w = e.width
	local columns = math.max(1, math.round(w / (3 * BAY)))
	local rows = math.max(1, math.round((e.top - DADO) / (2 * BAY)))
	e.box("Pencil", 0, w, DADO - CAP, DADO, 0, PROUD, P.Stainless)
	for i = 1, columns do
		local a, b = (i - 1) * w / columns + RELIEF, i * w / columns - RELIEF
		e.box("TileBase", a, b, BASE, DADO - CAP, 0, BOARD, P.Ceramic)
		for j = 1, rows do
			local y = DADO + (e.top - DADO) * (j - 1) / rows
			local top = DADO + (e.top - DADO) * j / rows
			e.box("Tile", a, b, y + RELIEF, top - RELIEF, 0, BOARD, P.Ceramic)
		end
	end
end

local daily = joinery(P.Oak, P.OatmealLinen, P.Brass, P.Oak, 4 * BAY)
local walnut = joinery(P.Walnut, P.Walnut, P.Brass, P.Fin, 3 * BAY)
local formal = joinery(P.Walnut, P.OatmealLinen, P.Brass, P.Walnut, 4 * BAY)
local bright = joinery(P.Oak, P.Ceramic, P.Stainless, P.Oak, 4 * BAY)
local work = joinery(P.Fin, P.Ceramic, P.Stainless, P.Stainless, 5 * BAY)
local service = joinery(P.Lacquer, P.Stainless, P.Fin, P.Fin, 6 * BAY)
local bedroom = padding("Upholstery", P.OatmealLinen, P.Walnut, 2 * BAY)
local passage = joinery(P.Oak, P.Ceramic, P.Brass, P.Oak, 6 * BAY)

local SCHEDULE: { [string]: Draw } = table.freeze({
	P01 = formal,
	P02 = daily,
	P03 = bright,
	P04 = bright,
	P05 = bedroom,
	P08 = daily,
	P09 = daily,
	P10 = tiled,
	P11 = walnut,
	P12 = bright,
	P13 = drawing,
	P14 = padding("Baffle", P.CharcoalWool, P.Oak, BAY),
	P15 = work,
	A06 = formal,
	A07 = tiled,
	A07B = walnut,
	S01 = walnut,
	S02 = formal,
	S03 = bar,
	S04 = padding("Absorber", P.CharcoalWool, P.Black, 2 * BAY),
	S05 = work,
	S06 = bright,
	S07 = work,
	Q01 = bedroom,
	Q02 = daily,
	Q03 = walnut,
	Q04 = bright,
	Q05 = formal,
	W01 = tiled,
	W02 = bright,
	W03 = tiled,
	W06 = daily,
	H01 = work,
	H02 = bright,
	H03 = bright,
	H04 = work,
	H05 = service,
	H06 = service,
	H06B = service,
	H07 = service,
	H08 = passage,
	H09 = work,
	H10 = work,
})

local function build(parent: Instance)
	local groups: { [string]: { Face } } = {}
	for _, face in Plan.make(JAMB, PROUD) do
		local id = if face.room ~= nil then face.room.id else "Passages"
		groups[id] = groups[id] or {}
		table.insert(groups[id], face)
	end
	for id, faces in groups do
		local m, flush = Kit.chunk(id)
		for _, face in faces do
			local draw: Draw = if face.guestBath == true
				then tiled
				elseif face.room == nil then passage
				else assert(SCHEDULE[id], `ResidenceWalls: no finish for {id}`)
			draw(elevation(m, face))
		end
		flush(parent)
	end
end

return table.freeze({ build = build })
