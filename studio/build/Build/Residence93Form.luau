--!strict
-- Edit-only residence stock in upper GUST metres. The mould library owns
-- detached solids for this DalbitBuild clone. clear releases only the moulds.
-- rounded, rim and bowl take heights and yaw in degrees as in ResidenceNative.
-- place and rimAt use a centred CFrame with width on X and depth on Z.
-- Circles follow Kit.cylinder (height on X after turning the cylinder upright).
-- combine consumes detached operands in a common frame, leaving the CSG result
-- in that frame. Keep seats, movable controls and light sources separate.
local N = require("./ResidenceNative")
local Kit, SCALE = N.Kit, N.MetresPerStud
local Geometry = game:GetService("GeometryService")
local OPTIONS = table.freeze({
	SplitApart = false,
	CollisionFidelity = Enum.CollisionFidelity.Hull,
	RenderFidelity = Enum.RenderFidelity.Precise,
})
local TRIES = 2 -- one retry for transient GeometryService errors
local DECOR: N.Options = table.freeze({ decor = true })
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)
local Form = {}

local function destroy(parts: { BasePart })
	for _, part in parts do
		part:Destroy()
	end
end

local function operate(name: string, first: BasePart, others: { BasePart }, subtract: boolean): UnionOperation
	local failure = ""
	for _ = 1, TRIES do
		local ok, result = pcall(function()
			if subtract then
				return Geometry:SubtractAsync(first, others, OPTIONS)
			end
			return Geometry:UnionAsync(first, others, OPTIONS)
		end)
		if ok then
			local piece: BasePart? = result[1]
			if #result == 1 and piece ~= nil and piece:IsA("UnionOperation") and piece.Parent == nil then
				return piece
			end
			failure = `expected one detached UnionOperation, got {#result} results`
			destroy(result)
		else
			failure = tostring(result)
		end
	end
	error(`Residence93Form {name} {if subtract then "cut" else "union"}: {failure}`)
end

local function carve(name: string, stock: { BasePart }, tools: { BasePart }): UnionOperation
	local first = assert(stock[1], "Residence93Form missing stock: " .. name)
	assert(#stock > 1 or #tools > 0, "Residence93Form requires a joint or cut: " .. name)
	local intermediate: UnionOperation? = nil
	local ok, piece = pcall(function()
		if #stock > 1 then
			local others = table.clone(stock)
			table.remove(others, 1)
			local blank = operate(name, first, others, false)
			if #tools == 0 then
				return blank
			end
			intermediate = blank
			return operate(name, blank, tools, true)
		end
		return operate(name, first, tools, true)
	end)
	destroy(stock)
	destroy(tools)
	if intermediate ~= nil then
		intermediate:Destroy()
	end
	if not ok then
		error(piece)
	end
	return piece
end

local function install(parent: Instance, name: string, part: BasePart, finish: N.Finish, opts: N.Options?): BasePart
	part.Name = name
	if part:IsA("UnionOperation") then
		part.UsePartColor = true
	end
	Kit.finish(part, finish, opts)
	part.Parent = parent
	return part
end

function Form.combine(
	parent: Instance,
	name: string,
	positives: { BasePart },
	negatives: { BasePart },
	finish: N.Finish,
	opts: N.Options?
): BasePart
	for _, group in { positives, negatives } do
		for _, piece in group do
			assert(not piece:IsDescendantOf(game), "Residence93Form requires detached operands: " .. name)
		end
	end
	return install(parent, name, carve(name, positives, negatives), finish, opts)
end

-- Normalise small hardware and large slabs to the same local working extent.
-- The web spans the distance between fillet centres. A capsule needs only
-- one web and two ends. A true circle has no web.
local EXTENT = 32 -- stud span of the longest side while cutting at the origin
local SIGNS = table.freeze({ -1, 1 })
local CENTRE = table.freeze({ 0 })
local function profile(w: number, d: number, r: number, bottom: number, top: number): { BasePart }
	local pieces: { BasePart } = {}
	local function add(x: number, z: number, width: number, depth: number, cylinder: boolean)
		local part = Instance.new("Part")
		part.Anchored = true
		local cf = CFrame.new(x, (bottom + top) / 2, z)
		if cylinder then
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(top - bottom, width, depth)
			part.CFrame = cf * UPRIGHT
		else
			part.Size = Vector3.new(width, top - bottom, depth)
			part.CFrame = cf
		end
		table.insert(pieces, part)
	end
	if r == 0 then
		add(0, 0, w, d, false)
		return pieces
	end
	local x, z = w / 2 - r, d / 2 - r
	if x > 0 then
		add(0, 0, 2 * x, d, false)
	end
	if z > 0 then
		add(0, 0, w, 2 * z, false)
	end
	local xs: { number } = if x > 0 then SIGNS else CENTRE
	local zs: { number } = if z > 0 then SIGNS else CENTRE
	for _, sx in xs do
		for _, sz in zs do
			add(sx * x, sz * z, 2 * r, 2 * r, true)
		end
	end
	return pieces
end

local function moulds()
	local dies: { [string]: UnionOperation } = {}
	local function clear()
		for _, die in dies do
			die:Destroy()
		end
		table.clear(dies)
	end
	local function stamp(
		name: string,
		w: number,
		d: number,
		r: number,
		wall: number,
		floorRatio: number
	): UnionOperation
		local scale = EXTENT / math.max(w, d)
		local a, b, c, t = w * scale, d * scale, r * scale, wall * scale
		local key = `{a}/{b}/{c}/{t}/{floorRatio}`
		local cached: UnionOperation? = dies[key]
		if cached ~= nil then
			return cached:Clone()
		end
		local tools: { BasePart } = {}
		if t > 0 then
			-- Pass both faces for an open rim, or leave a floor in a bowl.
			local bottom = if floorRatio == 0 then -EXTENT else EXTENT * (floorRatio - 0.5)
			tools = profile(a - 2 * t, b - 2 * t, math.max(0, c - t), bottom, EXTENT)
		end
		local die = carve(name, profile(a, b, c, -EXTENT / 2, EXTENT / 2), tools)
		local expected = if a == 2 * c and b == 2 * c then Vector3.new(EXTENT, a, b) else Vector3.new(a, EXTENT, b)
		if (die.Size - expected).Magnitude > Kit.Detail.JOINT_TOL or die.Position.Magnitude > Kit.Detail.JOINT_TOL then
			local message = `Residence93Form {name} expected {expected} at origin, got {die.Size} at {die.Position}`
			die:Destroy()
			error(message)
		end
		dies[key] = die
		return die:Clone()
	end
	return stamp, clear
end

local stamp, clear = moulds()
Form.clear = clear

local function build(
	parent: Instance,
	name: string,
	cf: CFrame,
	w: number,
	d: number,
	h: number,
	r: number,
	wall: number,
	floorRatio: number,
	finish: N.Finish,
	opts: N.Options?
): BasePart
	local span = math.min(w, d)
	assert(h > 0 and span > 0 and r >= 0 and 2 * r <= span, "Residence93Form invalid profile: " .. name)
	assert(wall >= 0 and 2 * wall < span and floorRatio < 1, "Residence93Form invalid cut: " .. name)
	local circle = w == 2 * r and d == 2 * r
	local piece: BasePart
	if wall == 0 and (circle or r == 0) then
		local primitive = Instance.new("Part")
		if circle then
			primitive.Shape = Enum.PartType.Cylinder
		end
		piece = primitive
	else
		piece = stamp(name, w, d, r, wall, floorRatio)
	end
	piece.Size = (if circle then Vector3.new(h, w, d) else Vector3.new(w, h, d)) / SCALE
	piece.CFrame = if circle then cf * UPRIGHT else cf
	return install(parent, name, piece, finish, opts)
end

function Form.place(
	parent: Instance,
	name: string,
	cf: CFrame,
	w: number,
	d: number,
	h: number,
	radius: number,
	finish: N.Finish,
	opts: N.Options?
): BasePart
	return build(parent, name, cf, w, d, h, radius, 0, 0, finish, opts)
end

function Form.rounded(
	parent: Instance,
	name: string,
	u: number,
	v: number,
	w: number,
	d: number,
	lo: number,
	hi: number,
	yaw: number,
	radius: number,
	finish: N.Finish,
	opts: N.Options?
): BasePart
	return Form.place(parent, name, N.cf(u, v, (lo + hi) / 2, yaw), w, d, hi - lo, radius, finish, opts)
end

function Form.rimAt(
	parent: Instance,
	name: string,
	cf: CFrame,
	w: number,
	d: number,
	h: number,
	radius: number,
	thickness: number,
	finish: N.Finish,
	opts: N.Options?
): BasePart
	assert(thickness > 0, "Residence93Form missing rim: " .. name)
	return build(parent, name, cf, w, d, h, radius, thickness, 0, finish, opts or DECOR)
end

function Form.rim(
	parent: Instance,
	name: string,
	u: number,
	v: number,
	w: number,
	d: number,
	lo: number,
	hi: number,
	yaw: number,
	radius: number,
	thickness: number,
	finish: N.Finish,
	opts: N.Options?
): BasePart
	return Form.rimAt(parent, name, N.cf(u, v, (lo + hi) / 2, yaw), w, d, hi - lo, radius, thickness, finish, opts)
end

function Form.bowl(
	parent: Instance,
	name: string,
	u: number,
	v: number,
	w: number,
	d: number,
	lo: number,
	hi: number,
	yaw: number,
	radius: number,
	thickness: number,
	finish: N.Finish,
	opts: N.Options?
): BasePart
	assert(thickness > 0, "Residence93Form missing bowl wall: " .. name)
	local cf, h = N.cf(u, v, (lo + hi) / 2, yaw), hi - lo
	return build(parent, name, cf, w, d, h, radius, thickness, thickness / h, finish, opts or DECOR)
end

return table.freeze(Form)
