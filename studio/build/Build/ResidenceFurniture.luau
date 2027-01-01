--!strict
-- R031 loose furnishings in residence metres. The footprint centre stands on
-- G. Local +V is the front at yaw zero, yaw turns counterclockwise in degrees.
-- Heights are finished tops. Lamp height is measured from its supporting top.
-- fitted.withPlanterStock owns one detached spray while its callback builds
-- the rooms. fitted.canopy previews always use the caller's own stock.
local Form = require("./Residence93Form")
local N = require("./ResidenceNative")
local P, D, Plan, S = N.P, N.Kit.Detail, N.Kit.Plan, N.MetresPerStud
type Finish = N.Finish
local BOTH = table.freeze({ -1, 1 })
local SEAT = table.freeze({ className = "Seat" })
local DECOR = table.freeze({ decor = true })
local SEAT_TOP = Plan.SEAT_Z * S
local SEAM = D.SEAM_W * S
local BOARD = D.BOARD_T * S
local BRASS = D.BRASS_LINE_D * S
local INSET = D.BASE_INSET * S

local PLAN_RADIUS: { [string]: number } = table.freeze({
	SeatRail = 0.078,
	Crest = 0.034,
	Pan = 0.105,
	Cap = 0.09,
	Plinth = 0.055,
	Toe = 0.12,
	OakDeck = 0.115,
	Arm = 0.085,
	Underside = 0.117,
	Edge = 0.133,
	Worktop = 0.14,
	Counter = 0.055,
	Shelf = 0.018,
	Upright = 0.018,
	Sabot = 0.022,
	Leg = 0.022,
	Stile = 0.018,
	Footrest = 0.013,
	Cushion = 0.086,
	Piping = 0.09,
	Crown = 0.086,
})
local FRONT_RADIUS: { [string]: number } = table.freeze({
	BackPad = 0.085,
	Spine = 0.1,
	Bolster = 0.107,
	Veneer = 0.032,
	Pull = 0.012,
})
local TREE = table.freeze({
	planter = "Planter",
	pot = "Pot",
	moss = "Moss",
	trunk = "Trunk",
	leader = "Leader",
	branch = "Branch",
	leaf = "Leaf",
})
local BUD_DROP = 0.25 -- leader tip below the highest leaf, in pot radii
local GOLDEN_ANGLE = 137.5 -- degrees between successive shoots

-- A compound cut's pivot need not be at the centre of its bounds. Measure
-- both the joint and the pivot in the raw cut's extent axes before resizing.
export type Spray = { shape: UnionOperation, joint: Vector3, pivot: Vector3, scale: Vector3 }
local function measure(shape: UnionOperation, joint: Vector3): Spray
	local box, size = shape.ExtentsCFrame, shape.ExtentsSize
	local function fraction(v: Vector3): Vector3
		return Vector3.new(v.X / size.X, v.Y / size.Y, v.Z / size.Z)
	end
	local right = (box.RightVector - shape.CFrame.RightVector).Magnitude
	local up = (box.UpVector - shape.CFrame.UpVector).Magnitude
	if math.max(right, up) >= D.JOINT_TOL then
		shape:Destroy()
		error("Planter spray axes")
	end
	return table.freeze({
		shape = shape,
		joint = fraction(box:PointToObjectSpace(joint)),
		pivot = fraction(box:PointToObjectSpace(shape.Position)),
		scale = fraction(shape.Size),
	})
end

local function scaled(fraction: Vector3, size: Vector3): Vector3
	return Vector3.new(fraction.X * size.X, fraction.Y * size.Y, fraction.Z * size.Z)
end

local function mount(part: UnionOperation, spray: Spray, joint: CFrame, size: Vector3)
	part.Size = scaled(spray.scale, size)
	part.CFrame = joint * CFrame.new(scaled(spray.pivot - spray.joint, size))
end

-- A single hollow die makes both tapering sides and the arched upper surface.
-- The concentric bore hollows the underside. Cut at a generous working scale
-- so the narrow ends retain thickness even on a small specimen.
local function blade(): Spray
	local half = 10 -- half chord in working studs
	local round = 1.35 * half
	local wall = half * 0.075
	local span = 2 * (round + half) + half / 2 -- enclose even the opposite corner of the sheet after offsetting
	local function blank(x: number, y: number, z: number): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.CFrame = CFrame.new()
		p.Size = Vector3.new(x, y, z)
		return p
	end
	local function drill(radius: number): Part
		local bore = blank(span * 1.2, 2 * radius, 2 * radius)
		bore.Shape = Enum.PartType.Cylinder
		return bore
	end
	local jig = Instance.new("Folder")
	local block = blank(span, span, span)
	local die = Form.combine(jig, TREE.leaf, { block }, { drill(round) }, P.Foliage, DECOR)
	local tools: { BasePart } = {}
	for _, side in BOTH do
		local edge = die:Clone()
		edge.CFrame = CFrame.new(0, 0, side * (round - half / 2)) * CFrame.Angles(0, 0, math.pi / 2)
		table.insert(tools, edge)
	end
	local bore = drill(round - wall)
	die.CFrame = CFrame.new(0, -round, 0) * CFrame.Angles(0, math.pi / 2, 0)
	bore.CFrame = die.CFrame
	table.insert(tools, die)
	table.insert(tools, bore)
	local sheet = blank(2 * half, 2 * half, 2 * half)
	local cut = Form.combine(jig, TREE.leaf, { sheet }, tools, P.Foliage, DECOR)
	assert(cut:IsA("UnionOperation"), "Planter blade")
	cut.Parent = nil
	jig:Destroy()
	-- Sink the petiole through the middle of the arched skin, just inside its end.
	local x = -0.98 * half
	local y = math.sqrt((round - wall / 2) ^ 2 - x ^ 2) - round
	return measure(cut, Vector3.new(x, y, 0))
end

-- A central blade and two shorter, drooping side blades meet at the
-- petiole. Keep that common point in the finished union's own size units
-- so the joint stays on the stem as a spray changes aspect and roll.
local function trifoliate(): Spray
	local centre = blade()
	local parts: { BasePart } = {}
	local unit = centre.shape.ExtentsSize.X
	local function add(p: UnionOperation, turn: CFrame, length: number)
		mount(p, centre, turn, Vector3.new(1, 0.17, 0.5) * (length * unit))
		table.insert(parts, p)
	end
	add(centre.shape, CFrame.new(), 1)
	for _, side in BOTH do
		local angle = CFrame.Angles(0, math.rad(side * 38), 0)
		add(
			centre.shape:Clone(),
			angle * CFrame.Angles(math.rad(side * 13), 0, math.rad(-12 + side * 3)),
			0.82 + side * 0.04
		)
	end
	local jig = Instance.new("Folder")
	local shape = Form.combine(jig, TREE.leaf, parts, {}, P.Foliage, DECOR)
	assert(shape:IsA("UnionOperation"), "Planter spray")
	shape.Parent = nil
	jig:Destroy()
	return measure(shape, Vector3.new())
end

-- Intersect each corner ray with the pot's upright cylinder and the upper
-- and lower limits of the crown. This bounds the whole blade before placement,
-- including its roll and camber, even on a branch near the rim.
local function reach(root: Vector3, turn: CFrame, size: Vector3, offset: Vector3, radius: number, top: number): number
	local room = radius ^ 2 - root.X ^ 2 - root.Z ^ 2
	assert(room > 0 and root.Y > 0 and root.Y < top, "Planter branch outside crown")
	local limit = math.huge
	for _, i in BOTH do
		for _, j in BOTH do
			for _, k in BOTH do
				local d = turn * (offset + Vector3.new(i * size.X, j * size.Y, k * size.Z) / 2)
				local a = d.X ^ 2 + d.Z ^ 2
				local b = root.X * d.X + root.Z * d.Z
				if a > 0 then
					limit = math.min(limit, (math.sqrt(b * b + a * room) - b) / a)
				end
				if d.Y > 0 then
					limit = math.min(limit, (top - root.Y) / d.Y)
				elseif d.Y < 0 then
					limit = math.min(limit, -root.Y / d.Y)
				end
			end
		end
	end
	return limit
end

local function stockPart(plant: Model, name: string): Part
	local p = plant:FindFirstChild(name)
	assert(p ~= nil and p:IsA("Part") and p.Shape == Enum.PartType.Cylinder, "Planter missing " .. name)
	return p
end

-- Read the actual stock in the moss plane, in studs. Midpoints recover
-- the two ends of each tube without assuming a bearing or a floor level.
local function framework(plant: Model)
	local moss = stockPart(plant, TREE.moss)
	local plane = moss.CFrame * CFrame.new(moss.Size.X / 2, 0, 0) * CFrame.Angles(0, 0, -math.pi / 2)
	local radius = stockPart(plant, TREE.pot).Size.Z / 2
	local fork = plane:PointToObjectSpace(stockPart(plant, TREE.trunk).Position) * 2
	local bud = plane:PointToObjectSpace(stockPart(plant, TREE.leader).Position) * 2 - fork
	local branches: { Vector3 } = {}
	for _, p in plant:GetChildren() do
		if p.Name == TREE.branch then
			assert(p:IsA("Part") and p.Shape == Enum.PartType.Cylinder, "Planter branch")
			table.insert(branches, plane:PointToObjectSpace(p.Position))
		end
	end
	assert(#branches == D.PLANTER_TREE_STEMS, "Planter branch count")
	table.sort(branches, function(a, b)
		return a.Y < b.Y
	end)
	return plane, radius, fork, bud, branches
end

-- Append just the leaves to detached stock. For a series of planters, pass
-- back the returned spray to stamp every crown from the same carving.
local function canopy(destination: Instance, plant: Model, source: Spray?): Spray
	assert(not destination:IsDescendantOf(game), "Planter canopy requires a detached destination")
	local plane, radius, fork, bud, branches = framework(plant)
	local top = bud.Y + radius * BUD_DROP
	local axis = math.atan2(-fork.Z, fork.X)
	local phase = axis * 3 + bud.Y / radius
	local mould = if source ~= nil then source else trifoliate()
	local first = source == nil
	local function spray(start: Vector3, tip: Vector3, turn: number, count: number, lift: number)
		for i = 1, count do
			local t = (i - 1) / (count - 1)
			local root = tip + (start - tip) * t
			local bearing = turn + math.rad((i - 1) * GOLDEN_ANGLE)
			local wave = phase + bearing
			local yaw = bearing + math.sin(wave) * 0.23
			local pitch = math.rad(lift - 51 * t + 9 * math.cos(2 * wave))
			local roll = math.rad(22 * math.sin(3 * wave))
			local pose = CFrame.Angles(0, yaw, 0) * CFrame.Angles(0, 0, pitch) * CFrame.Angles(roll, 0, 0)
			local size = Vector3.new(1, 0.41 + math.sin(wave) * 0.08, 1.28 + math.cos(wave) * 0.17)
			local offset = scaled(mould.joint, size) * -1
			local span = reach(root, pose, size, offset, radius, top)
			local length = math.min(0.985 * span, radius * (0.98 + 0.16 * math.sin(2 * wave)))
			local leaf = if first then mould.shape else mould.shape:Clone()
			first = false
			leaf.Name = TREE.leaf
			leaf.UsePartColor = true
			mount(leaf, mould, plane * CFrame.new(root) * pose, size * length)
			local finish = if i == 1 then P.Greens elseif i % 3 == 0 then P.Foliage else P.Lawn
			N.Kit.finish(leaf, finish, DECOR)
			leaf.Parent = destination
		end
	end
	local rise = (bud - fork) / (#branches + 1)
	for i, centre in branches do
		local base = fork + rise * (i - 1)
		local tip = centre * 2 - base
		local turn = math.atan2(-tip.Z, tip.X)
		spray(base + (tip - base) * 0.48, tip, turn, 3, 28)
		spray(base, base + rise * 0.72, turn + math.pi, 2, 13)
	end
	spray(bud - rise, bud, axis, 5, 17)
	return mould
end

local function collection(fitted: boolean)
	local F = { canopy = canopy, tree = TREE }

	-- Kit.chunk keeps each room detached until flush. Follow the building
	-- thread across CSG yields so overlapping builds never borrow a spray.
	local sprays: { [thread]: Spray? } = {}
	function F.withPlanterStock<T>(build: () -> T): T
		local owner = coroutine.running()
		local previous = sprays[owner]
		local stock = trifoliate()
		sprays[owner] = stock
		local ok, result = pcall(build)
		sprays[owner] = previous
		stock.shape:Destroy()
		if not ok then
			error(result, 0)
		end
		return result
	end

	function F.offset(u: number, v: number, yaw: number, du: number, dv: number): (number, number)
		local c, s = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
		return u + du * c - dv * s, v + du * s + dv * c
	end

	function F.surface(
		parent: Instance,
		u: number,
		v: number,
		yaw: number,
		width: number,
		depth: number,
		h0: number,
		h1: number,
		finish: Finish
	): BasePart
		return N.boxAt(parent, "Surface", u, v, (h0 + h1) / 2, width, depth, h1 - h0, yaw, finish, DECOR)
	end

	-- Draw around a local origin without moving a completed model or converting
	-- metres to construction studs in individual fittings.
	local function piece(parent: Instance, name: string, u: number, v: number, yaw: number)
		local model = N.model(parent, name)
		local function panel(
			label: string,
			x: number,
			y: number,
			w: number,
			d: number,
			bottom: number,
			top: number,
			finish: Finish,
			opts: N.Options?
		): BasePart
			local a, b = F.offset(u, v, yaw, x, y)
			if fitted then
				local radius = PLAN_RADIUS[label]
				if radius then
					return Form.rounded(
						model,
						label,
						a,
						b,
						w,
						d,
						bottom,
						top,
						yaw,
						math.min(radius, w * 0.48, d * 0.48),
						finish,
						opts
					)
				end
				local curve = FRONT_RADIUS[label]
				if curve then
					local h = top - bottom
					local front = N.cf(a, b, (bottom + top) / 2, yaw) * CFrame.Angles(math.pi / 2, 0, 0)
					return Form.place(model, label, front, w, h, d, math.min(curve, w * 0.48, h * 0.48), finish, opts)
				end
			end
			return N.boxAt(model, label, a, b, (bottom + top) / 2, w, d, top - bottom, yaw, finish, opts)
		end
		return model, panel
	end
	type Panel = (string, number, number, number, number, number, number, Finish, N.Options?) -> BasePart

	-- Continuous rail below individually upholstered seat cushions. The projecting
	-- welt separates the cushion from its load-bearing Seat panel.
	local function pads(
		panel: Panel,
		width: number,
		depth: number,
		y: number,
		places: number,
		top: number,
		finish: Finish
	)
		local pitch = width / places
		local panelBase = top - D.PANEL_T * S
		local welt = panelBase - D.WELT_H * S
		local joint = D.WELT_D * S
		local bottom = top - D.CUSHION_T * S
		for i = 1, places do
			local x = (i - (places + 1) / 2) * pitch
			local w = pitch - SEAM
			panel("Cushion", x, y, w - 2 * joint, depth - 2 * joint, bottom, welt, finish, DECOR)
			panel("Piping", x, y, w, depth, welt, panelBase, finish, DECOR)
			local seat = panel("Seat", x, y, w - 2 * joint, depth - 2 * joint, panelBase, top, finish, SEAT)
			if fitted then
				-- Preserve each Seat’s rig, pose, bounds and selection order.
				seat.Transparency = 1
				seat.CastShadow = false
				panel("Crown", x, y, w - 2 * joint, depth - 2 * joint, panelBase, top, finish, DECOR)
			end
		end
		return bottom
	end

	-- A custom frame supplies its own back, arms and support. Use the same
	-- cushion stack and Seat coordinates as the indoor range.
	function F.padded(
		parent: Instance,
		name: string,
		u: number,
		v: number,
		yaw: number,
		clear: number,
		depth: number,
		back: number,
		places: number,
		finish: Finish
	): (Model, number)
		local model, panel = piece(parent, name, u, v, yaw)
		return model, pads(panel, clear, depth - back, back / 2, places, SEAT_TOP, finish)
	end

	local function legs(panel: Panel, width: number, depth: number, top: number, section: number)
		local x, y = (width - section) / 2 - INSET, (depth - section) / 2 - INSET
		local foot = D.SABOT_H * S
		for _, i in BOTH do
			for _, j in BOTH do
				panel("Sabot", x * i, y * j, section, section, 0, foot, P.Brass, DECOR)
				panel("Leg", x * i, y * j, section, section, foot, top, P.Walnut)
			end
		end
	end

	function F.chair(
		parent: Instance,
		u: number,
		v: number,
		yaw: number,
		width: number?,
		depth: number?,
		finish: Finish?
	): Model
		local model, panel = piece(parent, "Chair", u, v, yaw)
		local w, d = width or Plan.CHAIR_W * S, depth or Plan.CHAIR_DEPTH * S
		local cloth = finish or P.OatmealLinen
		local back = D.BACK_T * S
		local y = -d / 2
		local top = SEAT_TOP + D.STOOL_BACK_H * S
		local rail = pads(panel, w, d - back, back / 2, 1, SEAT_TOP, cloth)
		local base = rail - BOARD
		legs(panel, w, d, base, D.STOOL_LEG * S)
		panel("SeatRail", 0, 0, w, d, base, rail, P.Oak)
		for _, sign in BOTH do
			panel("Stile", sign * (w / 2 - INSET), y + BOARD / 2, BOARD, BOARD, rail, top - BOARD, P.Walnut)
		end
		panel("BackPad", 0, y + (back + BOARD) / 2, w - SEAM, back - BOARD, SEAT_TOP + SEAM, top - BOARD, cloth, DECOR)
		panel("Crest", 0, y + back / 2, w, back, top - BOARD, top, P.Oak)
		return model
	end

	function F.stool(
		parent: Instance,
		u: number,
		v: number,
		yaw: number,
		width: number,
		depth: number,
		top: number,
		finish: Finish?
	): Model
		local model, panel = piece(parent, "Stool", u, v, yaw)
		local seat = pads(panel, width, depth, 0, 1, top, finish or P.CharcoalWool)
		local rail = seat - BOARD
		panel("Pan", 0, 0, width - SEAM, depth - SEAM, rail, seat, P.Walnut)
		local section = D.STOOL_LEG * S
		legs(panel, width, depth, rail, section)
		local rest = D.STRETCHER * S
		panel(
			"Footrest",
			0,
			(depth - section) / 2 - INSET,
			width - 2 * (INSET + section),
			rest,
			rail / 2,
			rail / 2 + rest,
			P.Brass,
			DECOR
		)
		return model
	end

	function F.bench(
		parent: Instance,
		u: number,
		v: number,
		yaw: number,
		width: number,
		depth: number,
		places: number,
		finish: Finish?
	): Model
		local model, panel = piece(parent, "Bench", u, v, yaw)
		local rail = pads(panel, width, depth, 0, places, SEAT_TOP, finish or P.CharcoalWool)
		local base = rail - BOARD
		panel("Cap", 0, 0, width, depth, base, rail, P.Oak)
		local foot = math.min(width / 4, N.Kit.LiftHall.BENCH_PLINTH_W * S)
		for _, sign in BOTH do
			panel("Plinth", sign * (width / 2 - foot), 0, foot, depth - 2 * INSET, 0, base, P.BlackStone)
		end
		return model
	end

	function F.sofaArm(width: number, places: number): number
		return math.min(D.SOFA_ARM_W * S, width / (places + 2) / 2)
	end

	function F.sofa(
		parent: Instance,
		u: number,
		v: number,
		yaw: number,
		width: number,
		depth: number,
		places: number,
		finish: Finish?
	): Model
		local model, panel = piece(parent, "Sofa", u, v, yaw)
		local cloth = finish or P.OatmealLinen
		local arm = F.sofaArm(width, places)
		local clear = width - 2 * arm
		local back = D.SOFA_BACK_T * S
		local deck = pads(panel, clear, depth - back, back / 2, places, SEAT_TOP, cloth)
		local base = deck - BOARD
		panel("Toe", 0, 0, width - 2 * INSET, depth - 2 * INSET, 0, base, P.Fin)
		panel("OakDeck", 0, 0, width, depth, base, deck, P.Oak)
		local high = D.LOUNGE_BACK_H * S
		panel("Spine", 0, (BOARD - depth) / 2, width, BOARD, deck, high, P.Walnut)
		for i = 1, places do
			local pitch = clear / places
			panel(
				"Bolster",
				(i - (places + 1) / 2) * pitch,
				(back + BOARD - depth) / 2,
				pitch - SEAM,
				back - BOARD,
				deck,
				high - D.CUSHION_TOP_GAP * S,
				cloth
			)
		end
		for _, sign in BOTH do
			panel("Arm", sign * (width - arm) / 2, BOARD / 2, arm, depth - BOARD, deck, D.SOFA_ARM_H * S, cloth)
		end
		return model
	end

	function F.desk(
		parent: Instance,
		u: number,
		v: number,
		yaw: number,
		width: number,
		depth: number,
		height: number,
		finish: Finish?
	): Model
		local model, panel = piece(parent, "Table", u, v, yaw)
		local top = height - BOARD
		local trim = D.INLAY_W * S
		local rail = top - trim
		local base = rail - BOARD
		legs(panel, width, depth, base, D.TABLE_LEG * S)
		panel("Underside", 0, 0, width - INSET, depth - INSET, base, rail, P.Walnut)
		panel("Edge", 0, 0, width - SEAM, depth - SEAM, rail, top, P.Brass, DECOR)
		panel("Worktop", 0, 0, width, depth, top, height, finish or P.Oak)
		return model
	end

	-- The veneer and applied joinery share the door pitch, kick and top of the pull.
	function F.cabinetLayout(width: number, height: number): (number, number, number, number)
		local doors = math.max(1, math.round(width / (D.PANEL_W * S / 2)))
		local kick = math.min(D.KICK_H * S, height / 4)
		local grip = math.min(height - BOARD - INSET, Plan.COUNTER_Z * S)
		return doors, width / doors, kick, grip
	end

	function F.cabinet(
		parent: Instance,
		u: number,
		v: number,
		yaw: number,
		width: number,
		depth: number,
		height: number,
		finish: Finish?
	): Model
		local model, panel = piece(parent, "Cabinet", u, v, yaw)
		local doors, bay, kick, grip = F.cabinetLayout(width, height)
		local inset = math.min(D.KICK_D * S, depth / 4)
		local front = depth / 2 - BRASS
		local top = height - BOARD
		panel("Kick", 0, 0, width - 2 * inset, depth - 2 * inset, 0, kick, P.Fin)
		panel("Case", 0, -(BRASS + BOARD) / 2, width, depth - BRASS - BOARD, kick, top, P.Walnut)
		panel("Counter", 0, 0, width, depth, top, height, finish or P.Stone)
		local pull = math.min(D.LIFT_PULL_W * S, bay / 2)
		for i = 1, doors do
			local x = (i - (doors + 1) / 2) * bay
			panel("Veneer", x, front - BOARD / 2, bay - SEAM, BOARD, kick + SEAM, top - SEAM, finish or P.Oak)
			panel("Pull", x, front + BRASS / 2, pull, BRASS, grip - BRASS, grip, P.Brass, DECOR)
		end
		return model
	end

	-- Centres of uprights and shelf boards repeat on bay and rise. Books
	-- stand one board above the lower edge of each course.
	function F.shelfLayout(width: number, height: number): (number, number, number, number)
		local bays = math.max(1, math.round(width / (D.SHELF_BAY * S)))
		local rows = math.max(1, math.floor((height - BOARD) / ((D.BOOK_H + D.BOARD_T) * S)))
		return bays, rows, (width - BOARD) / bays, (height - BOARD) / rows
	end

	function F.shelf(
		parent: Instance,
		u: number,
		v: number,
		yaw: number,
		width: number,
		depth: number,
		height: number,
		finish: Finish?
	): Model
		local model, panel = piece(parent, "Shelving", u, v, yaw)
		local stock = finish or P.Oak
		local bays, rows, bay, rise = F.shelfLayout(width, height)
		panel("Backing", 0, (BOARD - depth) / 2, width, BOARD, 0, height, P.Walnut)
		for i = 0, bays do
			panel("Upright", (i - bays / 2) * bay, BOARD / 2, BOARD, depth - BOARD, 0, height, stock)
		end
		for i = 1, bays do
			local x = (i - (bays + 1) / 2) * bay
			for j = 0, rows do
				panel("Shelf", x, BOARD / 2, bay - BOARD, depth - BOARD, j * rise, j * rise + BOARD, stock)
			end
		end
		return model
	end

	function F.planter(parent: Instance, u: number, v: number, yaw: number, radius: number, height: number): Model
		local model = N.model(parent, TREE.planter)
		local rim = math.min(D.HEAD_RIM * S, radius / 4)
		local pot = math.min(D.HWA_PLANTER_H * S, height / 3)
		local soil = pot + rim / 2
		if fitted then
			local width = 2 * radius
			local mouth = pot - rim
			N.cylinder(model, "Foot", u, v, 0, rim, radius * 0.82, P.Fin)
			N.cylinder(model, TREE.pot, u, v, rim, mouth, radius, P.Stone)
			Form.rim(model, "Glaze", u, v, width, width, mouth, pot, yaw, radius, rim, P.Celadon)
			Form.rim(model, "Lip", u, v, width, width, pot, soil, yaw, radius, rim, P.Brass)
			N.cylinder(model, TREE.moss, u, v, mouth, pot, radius - rim, P.Lawn, DECOR)
			local kink = pot + 0.35 * (height - pot)
			local axe = yaw + math.floor(u * 17 + v * 23) % 360
			local a, b = F.offset(u, v, axe, radius * 0.12, 0)
			local bud = height - radius * BUD_DROP
			N.tube(model, TREE.trunk, u, v, pot, a, b, kink, rim * 0.62, P.Bark, DECOR)
			N.tube(model, TREE.leader, a, b, kink, u, v, bud, rim * 0.48, P.Bark, DECOR)
			local stems = D.PLANTER_TREE_STEMS
			for i = 1, stems do
				local turn = axe + i * GOLDEN_ANGLE
				local tip = kink + (bud - kink) * i / (stems + 1)
				local c, e = F.offset(u, v, turn, radius * (if i % 2 == 0 then 0.38 else 0.54), 0)
				local fraction = (i - 1) / (stems + 1)
				N.tube(
					model,
					TREE.branch,
					a + (u - a) * fraction,
					b + (v - b) * fraction,
					kink + (bud - kink) * fraction,
					c,
					e,
					tip,
					rim / 3,
					P.Bark,
					DECOR
				)
			end
			canopy(model, model, sprays[coroutine.running()])
			return model
		end
		N.cylinder(model, "Foot", u, v, 0, rim, radius - rim, P.Fin)
		N.cylinder(model, TREE.pot, u, v, rim, pot - rim / 2, radius, P.Stone)
		N.cylinder(model, "Lip", u, v, pot - rim / 2, pot, radius, P.Brass, DECOR)
		N.cylinder(model, TREE.moss, u, v, pot, soil, radius - rim, P.Lawn, DECOR)
		local crown = height - radius / 2
		N.cylinder(model, TREE.trunk, u, v, soil, crown, rim / 2, P.Bark, DECOR)
		local count = D.PLANTER_TREE_STEMS
		for i = 1, count do
			local angle = yaw + i * 360 / count
			local x, y = F.offset(u, v, angle, radius / 2, 0)
			local branch = soil + (crown - soil) * i / (count + 1)
			local tip = branch + (crown - branch) / 2
			N.tube(model, TREE.branch, u, v, branch, x, y, tip, rim / 3, P.Bark, DECOR)
			N.boxAt(model, "Spray", x, y, tip, radius, radius / 2, radius / 2, angle, P.Foliage, DECOR)
		end
		N.boxAt(model, "Crown", u, v, crown, radius, radius, radius, yaw, P.Foliage, DECOR)
		return model
	end

	function F.lamp(parent: Instance, u: number, v: number, _yaw: number, height: number, baseH: number?): Model
		local model = N.model(parent, "Lantern")
		local bottom = baseH or 0
		local top = bottom + height
		local stem = bottom + D.LAMP_FOOT_T * S
		local cap = D.LAMP_CAP_T * S
		local shade = top - D.LAMP_SHADE_H * S
		local r = D.LAMP_SHADE * S / 2
		N.cylinder(model, "LampFoot", u, v, bottom, stem, D.LAMP_BASE * S / 2, P.Fin, DECOR)
		N.cylinder(model, "Stem", u, v, stem, shade, D.LAMP_STEM * S / 2, P.Brass, DECOR)
		if fitted then
			local silk = N.Kit.Finish.Screen
			local wall = math.min(r / 8, cap)
			local shadeWall = Form.rim(
				model,
				"Shade",
				u,
				v,
				r * 2,
				r * 2,
				shade + cap,
				top - cap,
				0,
				r,
				wall,
				silk,
				{ decor = true, CastShadow = false }
			)
			for _, z in { shade, top - cap } do
				Form.rim(model, "BrassBezel", u, v, r * 2, r * 2, z, z + cap, 0, r, wall * 1.4, P.Brass)
			end
			N.cylinder(model, "Diffuser", u, v, shade + cap, shade + cap * 1.5, r - wall, P.Glow, DECOR)
			N.cylinder(model, "Socket", u, v, shade - cap * 2, shade, r * 0.22, P.Fin, DECOR)
			for i = 1, 3 do
				local a, b = F.offset(u, v, 120 * i, r - wall, 0)
				N.tube(model, "Spider", u, v, shade - cap, a, b, shade + cap / 2, wall * 0.32, P.Brass, DECOR)
			end
			N.Kit.light(shadeWall, "Lamp")
			return model
		end
		N.cylinder(model, "LowerRing", u, v, shade, shade + cap, r, P.Brass, DECOR)
		local silk = N.cylinder(
			model,
			"Shade",
			u,
			v,
			shade + cap,
			top - cap,
			r,
			N.Kit.Finish.Screen,
			{ decor = true, CastShadow = false }
		)
		N.cylinder(model, "UpperRing", u, v, top - cap, top, r, P.Brass, DECOR)
		N.Kit.light(silk, "Lamp")
		return model
	end
	return table.freeze(F)
end

-- R031 constructors preserve their original installation. The current fit-out
-- uses the same dimensions and seating contract with sculpted stock.
local original = collection(false)
return table.freeze({
	offset = original.offset,
	surface = original.surface,
	chair = original.chair,
	stool = original.stool,
	bench = original.bench,
	sofaArm = original.sofaArm,
	sofa = original.sofa,
	desk = original.desk,
	cabinetLayout = original.cabinetLayout,
	cabinet = original.cabinet,
	shelfLayout = original.shelfLayout,
	shelf = original.shelf,
	planter = original.planter,
	lamp = original.lamp,
	fitted = collection(true),
})
