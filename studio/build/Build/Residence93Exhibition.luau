--!strict
-- Finishing the mounted collection. preview reads the actual retained
-- surfaces and returns detached additions and the exact original parts
-- they supersede. build and fitout install only on detached assemblies.
local N = require("./ResidenceNative")
local Art = require("./ResidenceArt")
local Figures = require("./ResidenceArtFiguresPlan")
local Gallery = require("./ResidenceGallery")
local Prints = require("./ResidenceGalleryPlan")
local Survey = require("./Residence93FitoutSurvey")
local Relief = require("./Residence93Relief")
local Form = require("./Residence93Form")
local Furniture = require("./ResidenceFurniture")
local K, M, P = N.Kit, N.MetresPerStud, N.P
local LINE = K.Detail.SEAM_W * M
local WELT = K.Detail.WELT_D * M
local EDGE = K.Detail.ART_GAP * M
local DECOR: N.Options = table.freeze({ decor = true, CastShadow = false })
local BOTH = table.freeze({ -1, 1 })
local FRONT = CFrame.Angles(0, math.pi, 0)
local FACE = CFrame.Angles(math.pi / 2, 0, 0)
local NAME = table.freeze({
	trim = "Marquetry",
	cap = "Cap",
	foot = "Plinth",
	piping = "Piping",
	cushion = "Cushion",
	crown = "Crown",
	bench = "Bench",
	felt = "Brush",
	mat = "Mat",
	lens = "Shade",
	diffuser = "Lens",
	shelf = "Shelf",
	wallWash = "Pelmet",
	down = "NicheLamp",
	edge = "Baffle",
	bowl = "RootBowl",
	moss = "Moss",
	lamp = "GrowLens",
	ground = "Ground",
	paper = "Paper",
	han = "EveningOverHan",
	pass = "InkHills",
	light = "PictureBar",
	canopy = "Canopy",
	cover = "Fluting",
	brass = "Band",
	drop = "Prism",
	rose = "Rosette",
	stud = "Stud",
	petal = "Petal",
	needle = "Needles",
	bud = "Bud",
	vein = "Vein",
	feather = "Plume",
	sun = "Sunrise",
	planet = "Satellite",
	post = "Post",
	roundel = "Roundel",
	stone = "RiverStone",
	arm = "Hinge",
})
local Exhibition = {}
export type Change = { home: Model, insert: Model, cuts: { BasePart } }

local function model(parent: Instance, key: string): Model
	local child = parent:FindFirstChild(key)
	assert(child and child:IsA("Model"), "Residence collection: missing " .. key)
	return child
end
local function part(parent: Instance, key: string): BasePart
	local child = parent:FindFirstChild(key)
	assert(child and child:IsA("BasePart"), "Residence collection: missing " .. key)
	return child
end
local function begin(changes: { Change }, home: Model): Change
	assert(home:FindFirstChild(NAME.trim) == nil, "Residence collection: already dressed " .. home.Name)
	local insert = Instance.new("Model")
	insert.Name = NAME.trim
	local row: Change = { home = home, insert = insert, cuts = {} }
	table.insert(changes, row)
	return row
end

-- Front plane of a mounted sheet. +Z points to the viewer.
local function face(p: BasePart, reverse: boolean): CFrame
	return p.CFrame * (if reverse then FRONT else CFrame.new()) * CFrame.new(0, 0, p.Size.Z / 2)
end
local function offset(cf: CFrame, x: number, y: number, z: number): CFrame
	return cf * CFrame.new(x / M, y / M, z / M)
end

-- Two open profiles. The inner return follows the edge of the support.
-- An uninterrupted brass bead and a projecting dark bevel cast separate
-- outlines without covering the sheet, including its four corners.
local function moulding(m: Model, mat: BasePart, reverse: boolean, reveal: number)
	local plane = face(mat, reverse)
	local w, h, back = mat.Size.X * M, mat.Size.Y * M, mat.Size.Z * M
	local outer, lip = reveal * 0.74, reveal * 0.21
	local function rim(key: string, inset: number, width: number, depth: number, finish: N.Finish)
		Form.rimAt(
			m,
			key,
			offset(plane, 0, 0, (depth - back) / 2) * FACE,
			w + 2 * inset,
			h + 2 * inset,
			depth + back,
			inset,
			width,
			finish,
			DECOR
		)
	end
	rim("Slip", lip, lip, LINE / 2, P.Brass)
	rim("Bevel", outer, outer - lip, LINE, P.Lacquer)
end

local function button(m: Model, cf: CFrame, diameter: number)
	local height = diameter / 4
	Form.place(m, NAME.arm, offset(cf, 0, 0, height / 2) * FACE, diameter, diameter, height, diameter / 2, P.Fin, DECOR)
	local cap = diameter * 0.59
	Form.place(m, NAME.stud, offset(cf, 0, 0, height * 1.5) * FACE, cap, cap, height, cap / 2, P.Brass, DECOR)
end

local function lamp(m: Model, shade: BasePart)
	local size = shade.Size * M
	for _, side in BOTH do
		local endPlate = offset(shade.CFrame, side * size.X / 2, 0, 0) * CFrame.Angles(0, side * math.pi / 2, 0)
		button(m, endPlate, math.min(size.Y, size.Z))
	end
end

-- The deep return around a downlight is open over the entire emitting
-- face. Its gilt lip catches the wash without intruding into the aperture.
local function bezel(m: Model, lens: BasePart)
	local s = lens.Size * M
	local rim = math.min(WELT, s.Y)
	local function surround(key: string, y: number, height: number, finish: N.Finish)
		local cf = offset(lens.CFrame, 0, y, 0)
		Form.rimAt(m, key, cf, s.X + 2 * rim, s.Z + 2 * rim, height, rim, rim, finish, DECOR)
	end
	surround(NAME.edge, 0, s.Y, P.Fin)
	surround(NAME.brass, -(s.Y + rim) / 2, rim, P.Brass)
end

-- A Korean four-lobed knot in gilt, with an open central eye. It can be
-- fitted to a glass clamp or scaled down to the corner of a silk mount.
local function knot(m: Model, plane: CFrame, diameter: number)
	local r, depth = diameter / 2, diameter / 16
	for _, x in BOTH do
		for _, y in BOTH do
			local cf = offset(plane, x * r / 2, y * r / 2, depth / 2)
			Form.rimAt(m, NAME.rose, cf * FACE, r, r, depth, r / 2, depth, P.Brass, DECOR)
		end
	end
	Form.rimAt(m, NAME.rose, offset(plane, 0, 0, depth * 1.5) * FACE, r, r, depth, r / 2, depth, P.Fin, DECOR)
end

local function portrait(change: Change)
	local m = change.insert
	local glass = part(model(change.home, "Mount"), "ChampagneGlass")
	local pose = face(glass, true)
	local w, h = glass.Size.X * M, glass.Size.Y * M
	local bead = LINE * 1.5
	Form.rimAt(m, "GlassBead", offset(pose, 0, 0, LINE / 4) * FACE, w, h, LINE / 2, bead * 2, bead, P.Brass, DECOR)
	-- Offset the corner plates into the sky and water margins away from
	-- the face, clothing, city landmarks and the opened rear access hatch.
	for _, x in BOTH do
		for _, y in BOTH do
			local side = offset(pose, x * (w / 2 - bead), y * (h / 2 - bead), LINE / 2)
			local span = math.min(w, h) / 9
			local corner = Relief.drawing("Spandrel", offset(side, -x * span / 2, -y * span / 2, 0), span, span)
			local a, b = (x + 1) / 2, (y + 1) / 2
			corner.sheet(NAME.drop, 0, P.Fin, { { a, b }, { 1 - a, b }, { a, b - y * 0.42 } })
			corner.sheet(NAME.drop, 1, P.Brass, { { a, b }, { a - x * 0.24, b }, { a, 1 - b } })
			corner.model.Parent = m
			knot(m, offset(side, -x * span * 0.13, -y * span * 0.13, WELT), span * 0.19)
		end
	end
end

-- Branchlets share the parent spray's pitch and remain inside its mature
-- spread. Two lighter sprays curl away from the central point of each fan.
local function branchlets(m: Model, spray: BasePart)
	local size = spray.Size * M
	for _, side in BOTH do
		local p = Instance.new("WedgePart")
		p.Name = NAME.bud
		p.Size = Vector3.new(size.X * 0.31, size.Y * 0.56, size.Z * 0.45) / M
		p.CFrame = offset(spray.CFrame, side * size.X * 0.45, -size.Y * 0.086, -size.Z * 0.017)
			* CFrame.Angles(-0.16, -side * 0.42, side * 0.21)
		K.finish(p, if side == 1 then P.Foliage else P.Lawn, DECOR)
		p.Parent = m
	end
end
local function specimen(change: Change)
	local tree, m = change.home, change.insert
	local moss = part(tree, NAME.moss)
	local bed = part(model(tree, NAME.bowl), "Coping")
	local mid = moss.CFrame * CFrame.Angles(0, 0, -math.pi / 2)
	local w = moss.Size.Y * M
	local rim = (bed.Size.Y * M - w) / 2
	local ring = offset(mid, 0, -moss.Size.X * M / 2 + rim / 6, 0)
	Form.rimAt(m, NAME.brass, ring, w + rim, w + rim, rim / 3, (w + rim) / 2, rim / 2, P.Brass, DECOR)
	for i, station in { 0.46, 0.87, 1.21, 2.13, 2.65, 3.73, 3.98, 5.14, 5.65 } do
		local length = w * (0.074 + i % 3 * 0.021)
		local radius = w * (0.365 + i % 2 * 0.035)
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Ball
		p.Name = NAME.stone
		p.Size = Vector3.new(length, length * 0.47, length * 0.63) / M
		p.CFrame = offset(mid, math.cos(station) * radius, moss.Size.X * M / 2, math.sin(station) * radius)
			* CFrame.Angles(0, -station, 0)
		K.finish(p, if i % 2 == 0 then P.Concrete else P.BlackStone, DECOR)
		p.Parent = m
	end
	for _, p in tree:GetChildren() do
		if p:IsA("WedgePart") and p.Name == NAME.needle then
			branchlets(m, p)
		end
	end
	local lens = part(tree, NAME.lamp)
	local size = lens.Size.Y * M
	local hood = lens.CFrame * CFrame.Angles(0, 0, -math.pi / 2)
	Form.rimAt(
		m,
		NAME.edge,
		offset(hood, 0, -LINE / 2, 0),
		size + 2 * LINE,
		size + 2 * LINE,
		lens.Size.X * M + LINE,
		size / 2 + LINE,
		LINE,
		P.Brass,
		DECOR
	)
end

-- Each return uses the fitted bench's geometry and finishes. Keep the
-- original seat pads in place. The stitched insert sits on each pad.
local function bench(change: Change)
	local m, home = change.insert, change.home
	local cap = part(home, NAME.cap)
	local seats: { BasePart } = {}
	for _, p in home:GetChildren() do
		if p:IsA("Seat") then
			table.insert(seats, p)
		elseif p:IsA("BasePart") then
			assert(p.Name == NAME.cap or p.Name == NAME.foot or p.Name == NAME.piping or p.Name == NAME.cushion, p.Name)
			table.insert(change.cuts, p)
		end
	end
	local size = cap.Size * M
	local fresh = Furniture.fitted.bench(m, 0, 0, 0, size.X, size.Z, #seats, P.CharcoalWool)
	local transform = cap.CFrame * part(fresh, NAME.cap).CFrame:Inverse()
	for _, p in fresh:GetChildren() do
		assert(p:IsA("BasePart"), p.Name)
		if p:IsA("Seat") or p.Name == NAME.crown then
			p:Destroy()
		else
			p.CFrame = transform * p.CFrame
			p.Parent = m
		end
	end
	fresh:Destroy()
	for _, seat in seats do
		local s = seat.Size * M
		local w, d = s.X - LINE, s.Z - LINE
		local cf = offset(seat.CFrame, 0, s.Y / 2 + WELT / 4, 0)
		Form.place(m, NAME.crown, cf, w, d, WELT / 2, d / 6, P.CharcoalWool, DECOR)
		Form.rimAt(m, "Stitch", offset(cf, 0, WELT / 2, 0), w - LINE, d - LINE, WELT / 2, d / 6, WELT / 3, P.Fin, DECOR)
	end
end

local function promenade(change: Change)
	local m = change.insert
	for _, p in change.home:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		if p.Name == NAME.cover then
			local s = p.Size * M
			-- The undulating fin field is joined by turned bronze shoes.
			local cf = offset(p.CFrame, 0, (s.Z - s.Y) / 2, 0)
			Form.rimAt(m, NAME.brass, cf, s.X + WELT, s.Z + WELT, s.Z, WELT, WELT / 2, P.Brass, DECOR)
		elseif p.Name == NAME.wallWash then
			lamp(m, p)
		elseif p.Name == NAME.down then
			bezel(m, p)
		elseif p.Name == NAME.shelf then
			local s = p.Size * M
			local cf = offset(p.CFrame, 0, -(s.Y + WELT) / 2, 0)
			Form.rimAt(m, NAME.brass, cf, s.X, s.Z, WELT, s.Z / 4, WELT, P.Brass, DECOR)
		end
	end
end

-- Pick up the hand-placed centres of the flower heads and winter berries.
-- The broad paper Brush sets the orientation in all four mirrored niches.
local function season(change: Change)
	local backing: BasePart? = nil
	local highest = 0
	local m = change.insert
	for _, p in change.home:GetChildren() do
		if p.Name == NAME.roundel and p:IsA("BasePart") then
			highest = math.max(highest, p.Size.X)
		end
		if p.Name == NAME.felt and p:IsA("BasePart") and (backing == nil or p.Size.X > backing.Size.X) then
			backing = p
		end
	end
	assert(backing, "Residence collection: missing seasonal paper")
	local frame = face(backing, true)
	local size = backing.Size * M
	moulding(m, backing, true, K.Detail.FINISH_T * M)
	for _, p in change.home:GetChildren() do
		if p.Name ~= NAME.roundel or not p:IsA("BasePart") then
			continue
		end
		local centre = frame:PointToObjectSpace(p.Position)
		local diameter = p.Size.Y * M
		if diameter > size.Y / 5 then
			-- A narrow bronze border follows the rim of the sun.
			local cf = CFrame.new(centre.X, centre.Y, centre.Z + (p.Size.X + WELT / M) / 2) * FACE
			local d = diameter
			Form.rimAt(m, "Orbit", frame * cf, d, d, WELT, d / 2, WELT, P.Brass, DECOR)
		elseif p.Size.X == highest then
			local cf = frame * CFrame.new(centre.X, centre.Y, centre.Z + p.Size.X / 2)
			local r = diameter * 0.32
			for i = 1, 7 do
				local a = math.pi * 2 * i / 7
				local d = r * 0.41
				Form.place(
					m,
					"Pollen",
					offset(cf, math.cos(a) * r, math.sin(a) * r, WELT / 4) * FACE,
					d,
					d,
					WELT / 2,
					d / 2,
					P.Ceramic,
					DECOR
				)
			end
			button(m, cf, diameter / 3)
		end
	end
end

-- Pick up each plume from the actual engraving. Rolled tips and a fine
-- brass shaft follow the original orientation, including the diptychs.
local function feather(m: Model, p: BasePart)
	local size = p.Size * M
	local drawing = Relief.drawing("Pinion", face(p, false), size.X, size.Y)
	drawing.sheet(NAME.vein, 0, P.Brass, { { 0, 0.54 }, { 0.75, 0.6 }, { 1, 0.43 } })
	drawing.sheet(NAME.petal, 1, P.Ceramic, { { 0.56, 0.48 }, { 0.88, 1.9 }, { 1, 0.74 } })
	drawing.model.Parent = m
end

local function details(m: Model, marks: Model)
	for _, p in marks:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		if p.Name == NAME.feather then
			feather(m, p)
		elseif p.Name == NAME.sun or p.Name == NAME.planet then
			local diameter = p.Size.Y * M
			local cf = p.CFrame * CFrame.new(-(p.Size.X + WELT / M) / 2, 0, 0) * CFrame.Angles(0, 0, -math.pi / 2)
			Form.rimAt(m, "Corona", cf, diameter, diameter, WELT, diameter / 2, WELT, P.Brass, DECOR)
		elseif p.Name == NAME.post then
			local s = p.Size * M
			local cf = face(p, false)
			local w = s.X * 1.6
			for _, side in BOTH do
				Form.place(m, "Collar", offset(cf, 0, side * (s.Y - s.X) / 2, 0), w, w, s.X, w / 2, P.Brass, DECOR)
			end
		end
	end
end

local function edition(change: Change, saved: Model?)
	local m, home = change.insert, change.home
	for _, p in home:GetChildren() do
		if p.Name == NAME.mat and p:IsA("BasePart") then
			moulding(m, p, false, EDGE - LINE)
		end
	end
	lamp(m, part(home, NAME.lens))
	bezel(m, part(home, NAME.diffuser))
	details(m, saved or home)
end

-- The saved gallery stores paint in a parallel Edition tree. Detached new
-- hangs keep it on the mat model. The retained phase and stars do not move.
local function retained(changes: { Change }, gallery: Instance)
	local saved = gallery:FindFirstChild(Gallery.edition)
	for _, bay in Prints.bays do
		if Survey.prints[bay.name] then
			local mounted = model(gallery, bay.name)
			local leaf = if saved ~= nil then model(saved, bay.name) else nil
			local change = begin(changes, mounted)
			edition(change, leaf)
			if bay.medium == "moon" then
				local water, marks = Relief.banks(mounted, leaf)
				water.Parent = change.insert
				change.cuts = marks
			end
		end
	end
end

function Exhibition.preview(residence: Instance): { Change }
	local names = Survey.names
	local art = assert(residence:FindFirstChild(names.art), names.art)
	local hall = model(art, Art.promenade)
	local changes: { Change } = {}
	for _, title in Figures.titles do
		portrait(begin(changes, model(art, title)))
	end
	for _, tree in art:GetChildren() do
		if tree:IsA("Model") and tree:FindFirstChild(NAME.bowl) then
			specimen(begin(changes, tree))
		end
	end
	for _, title in Art.seasons do
		season(begin(changes, model(hall, title)))
	end
	promenade(begin(changes, hall))
	for _, seat in hall:GetChildren() do
		if seat:IsA("Model") and seat.Name == NAME.bench then
			bench(begin(changes, seat))
		end
	end
	local detail = assert(residence:FindFirstChild(names.detail), names.detail)
	local gallery = assert(detail:FindFirstChild(names.gallery), names.gallery)
	retained(changes, gallery)
	return changes
end

local function apply(changes: { Change })
	for _, row in changes do
		assert(not row.home:IsDescendantOf(game), "Residence collection: detached installation only")
		for _, p in row.cuts do
			p:Destroy()
		end
		row.insert.Parent = row.home
	end
end

function Exhibition.build(residence: Instance)
	assert(not residence:IsDescendantOf(game), "Residence collection: detached construction only")
	apply(Exhibition.preview(residence))
end

-- Can also run once per detached owner when rebuilding a single room.
function Exhibition.fitout(interior: Instance)
	assert(not interior:IsDescendantOf(game), "Residence collection: detached owner only")
	local changes: { Change } = {}
	for _, home in interior:GetDescendants() do
		if not home:IsA("Model") then
			continue
		end
		if home.Name == NAME.han or home.Name == NAME.pass then
			local han = home.Name == NAME.han
			local mat = part(home, if han then NAME.ground else NAME.paper)
			local m = begin(changes, home).insert
			moulding(m, mat, true, LINE)
			lamp(m, part(home, if han then NAME.light else NAME.canopy))
		elseif home:FindFirstChild(NAME.mat) and home:FindFirstChild(NAME.lens) then
			for _, bay in Prints.bays do
				if home.Name == bay.name then
					edition(begin(changes, home), nil)
					break
				end
			end
		end
	end
	apply(changes)
end
return table.freeze(Exhibition)
