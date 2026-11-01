--!strict
-- The food models' shared state and part helpers (FoodModels' split, brief 31 6b3-F): the one owner of the values every
-- food model builds with (Kit.Food.Models as `state.V`, the Palette as `state.P`, Kit.Detail as `state.D`, and the
-- cached tone ramp), the part and attribute names the models and their readers share, and the small builders the model
-- modules (FoodMeat, FoodDishes, FoodDrinks, FoodPot, FoodDevices) compose. FoodModels is the facade callers require.
--
--   FoodModelKit.state                      { V, P, D, tones }: read at call time, never captured, so use() reaches every
--                                           model module
--   FoodModelKit.use(values, palette)       swap V and P (the prototype in TestPlace2, whose Kit predates Kit.Food) and
--                                           drop the cached ramp
--   FoodModelKit.PART, FoodModelKit.ATTR    the part names and attributes the models write and setFill, setLevel and
--                                           their readers find them by
--   FoodModelKit.Kit, .Props, .FoodTone     the modules the models read
--   props(o), newModel, frame, seal, rot, disc, block, ball, boxIn, discIn, ring, coin, with, fin, keep, liquid, rides
--                                           the builders (each documented below)
-- Every part is decor (no collision, touch or shadow) and anchored.
-- ModuleScript at ReplicatedStorage.DalbitFood.FoodModelKit. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/FoodModelKit.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- ReplicatedStorage.DalbitShared and the children of it these models read (the clients' Kit and the Props constructor)
local SHARED = table.freeze({
	Folder = "DalbitShared",
	Kit = "Kit",
	Build = "Build",
	Props = "Props",
})
-- the two modules' types, from their fixed locations (a type only, never run)
type KitModule = typeof(require("../DalbitShared/Kit"))
type PropsModule = typeof(require("../DalbitShared/Build/Props"))

local DalbitShared = ReplicatedStorage:WaitForChild(SHARED.Folder)
local Kit = require(DalbitShared:WaitForChild(SHARED.Kit)) :: KitModule
local Props = require(DalbitShared:WaitForChild(SHARED.Build):WaitForChild(SHARED.Props)) :: PropsModule
local FoodTone = require("./FoodTone")

local FoodModelKit = {}

FoodModelKit.Kit = Kit
FoodModelKit.Props = Props
FoodModelKit.FoodTone = FoodTone

export type State = { V: any, P: any, D: any, tones: any? }

FoodModelKit.state = {
	V = if Kit.Food ~= nil then Kit.Food.Models else nil,
	P = Kit.Palette,
	D = Kit.Detail,
	tones = nil,
} :: State

function FoodModelKit.use(values: any, palette: any)
	local s = FoodModelKit.state
	s.V, s.P = values, palette
	s.tones = nil
end

-- the part names a model's readers find (setFill's liquid and what rides on it, a meat plate's pieces, the tablet's
-- faint rows)
FoodModelKit.PART = table.freeze({
	Liquid = "Liquid",
	Foam = "Foam",
	FoamCrown = "FoamCrown",
	Piece = "Piece", -- a meat plate's raw piece i is Piece .. i
	ScreenRow = "ScreenRow",
	Screen = "Screen",
	Tones = "Tones", -- the Configuration publishTones makes
})
-- the attributes the models write on their parts
FoodModelKit.ATTR = table.freeze({
	PivotYaw = "PivotYaw",
	PivotPlan = "PivotPlan",
	FullCF = "FullCF", -- a liquid's or foam's full pose, while building (seal turns it into RelCF)
	RelCF = "RelCF", -- that pose relative to the model's pivot (setFill)
	FullH = "FullH", -- a liquid's full height (setFill)
	Keep = "Keep", -- the last level index at which a part shows (setLevel)
	T0 = "T0", -- its own transparency, shown again by setLevel
	Level = "Level", -- the model's level (setLevel)
	BaseR = "BaseR", -- a stew bubble's radius, rise, period and phase (the client animates them)
	Rise = "Rise",
	Period = "Period",
	Phase = "Phase",
})
local ATTR = FoodModelKit.ATTR

local PROP = table.freeze({ decor = true, CastShadow = false })
FoodModelKit.PROP = PROP

-- opts merged over the decor options
function FoodModelKit.props(o: { [string]: any }?): { [string]: any }
	if o == nil then
		return PROP
	end
	local t = table.clone(PROP) :: { [string]: any }
	for k, v in o do
		t[k] = v
	end
	return t
end
local props = FoodModelKit.props

function FoodModelKit.newModel(parent: Instance, name: string, x: number, y: number, z: number, yaw: number): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	m:SetAttribute(ATTR.PivotYaw, yaw)
	m:SetAttribute(ATTR.PivotPlan, Vector3.new(x, y, z))
	return m
end

-- The world frame at plan (x, y, z) turned by plan yaw: a model's pivot, and the frame boxIn and discIn place in.
function FoodModelKit.frame(x: number, y: number, z: number, yaw: number)
	return CFrame.new(Kit.world(x, y, z)) * Kit.yaw(yaw)
end

-- The model's pivot is its foot at plan (x, y, z), turned by yaw: PivotTo moves it as a unit.
function FoodModelKit.seal(m: Model, x: number, y: number, z: number, yaw: number)
	m.WorldPivot = FoodModelKit.frame(x, y, z, yaw)
	-- a liquid's or foam's full-height pose, kept relative to the pivot so setFill still works after a PivotTo
	for _, p in m:GetDescendants() do
		local full = p:GetAttribute(ATTR.FullCF)
		if typeof(full) == "CFrame" then
			p:SetAttribute(ATTR.RelCF, m.WorldPivot:ToObjectSpace(full))
			p:SetAttribute(ATTR.FullCF, nil)
		end
	end
end

-- Plan offset (dx, dy) in a piece's frame (dx along its length) turned by plan yaw.
function FoodModelKit.rot(dx: number, dy: number, yaw: number): (number, number)
	local r = math.rad(yaw)
	return dx * math.cos(r) - dy * math.sin(r), dx * math.sin(r) + dy * math.cos(r)
end

-- Vertical cylinder of radius r and height h on z; returns its top z, and the part second.
function FoodModelKit.disc(
	m: Instance,
	name: string,
	x: number,
	y: number,
	z: number,
	r: number,
	h: number,
	finish: any,
	o: { [string]: any }?
): (number, BasePart)
	local p = Kit.cylinder(m, name, x, y, z, z + h, r, finish, props(o))
	return z + h, p
end

-- Block sx along its yaw, sy across, h high, standing on z.
function FoodModelKit.block(
	m: Instance,
	name: string,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	h: number,
	yaw: number,
	finish: any,
	o: { [string]: any }?
): (number, BasePart)
	local p = Kit.boxAt(m, name, x, y, z + h / 2, sx, sy, h, yaw, finish, props(o))
	return z + h, p
end

function FoodModelKit.ball(
	m: Instance,
	name: string,
	x: number,
	y: number,
	zc: number,
	r: number,
	finish: any,
	o: { [string]: any }?
): BasePart
	local p = Kit.boxAt(m, name, x, y, zc, 2 * r, 2 * r, 2 * r, 0, finish, props(o))
	p.Shape = Enum.PartType.Ball
	return p
end

-- A box placed in a world frame (a piece's or a segment's, X along its length, Y up, Z the plan's -y): lx along it,
-- ly across (plan y), lz up, turned by `byaw` degrees about the up axis. Sizes: sx along, sy across, sz thick.
function FoodModelKit.boxIn(
	m: Instance,
	name: string,
	frame: CFrame,
	lx: number,
	ly: number,
	lz: number,
	sx: number,
	sy: number,
	sz: number,
	byaw: number?,
	finish: any,
	o: { [string]: any }?
): BasePart
	local p = Kit.boxAt(m, name, 0, 0, 0, sx, sy, sz, 0, finish, props(o))
	p.CFrame = frame * CFrame.new(lx, lz, -ly) * CFrame.Angles(0, math.rad(byaw or 0), 0)
	return p
end

-- A flat disc in a frame: radius r, h thick, its bottom at lz.
function FoodModelKit.discIn(
	m: Instance,
	name: string,
	frame: CFrame,
	lx: number,
	ly: number,
	lz: number,
	r: number,
	h: number,
	finish: any,
	o: { [string]: any }?
): BasePart
	local p = Kit.cylinder(m, name, 0, 0, 0, h, r, finish, props(o))
	p.CFrame = frame * CFrame.new(lx, lz + h / 2, -ly) * CFrame.Angles(0, 0, math.pi / 2)
	return p
end

-- A round wall of n chord blocks, outer radius r, `thick` thick, h high on z. Each block overlaps its neighbour by
-- half its thickness so the polygon's corners have no wedge gaps.
function FoodModelKit.ring(
	m: Instance,
	name: string,
	x: number,
	y: number,
	z: number,
	r: number,
	h: number,
	thick: number,
	n: number,
	finish: any,
	o: { [string]: any }?
): number
	local rc = r - thick / 2
	local len = 2 * rc * math.tan(math.pi / n) + thick / 2
	for k = 0, n - 1 do
		local a = 2 * math.pi * k / n
		FoodModelKit.block(
			m,
			name,
			x + rc * math.cos(a),
			y + rc * math.sin(a),
			z,
			thick,
			len,
			h,
			math.deg(a),
			finish,
			o
		)
	end
	return z + h
end

-- A part with its axis along the frame's X (a coin on its edge): len along the axis, radius r.
function FoodModelKit.coin(
	m: Instance,
	name: string,
	cf: CFrame,
	len: number,
	r: number,
	finish: any,
	o: { [string]: any }?
): BasePart
	local p = Kit.cylinder(m, name, 0, 0, 0, len, r, finish, props(o))
	p.CFrame = cf
	return p
end

-- A finish from a Palette entry or a composition of two ({ Base, Toward, Mix, Material }, see Kit.Food.Models), with
-- its colour replaced by `color` when given.
local resolved: { [any]: any } = {}
setmetatable(resolved, { __mode = "k" })
function FoodModelKit.with(finish: any, color: Color3?): any
	local f = finish
	if finish[1] == nil then
		f = resolved[finish]
		if f == nil then
			local base = finish.Base
			local c = if finish.Toward ~= nil then base[2]:Lerp(finish.Toward[2], finish.Mix) else base[2]
			f = {
				finish.Material or base[1],
				c,
				Transparency = if finish.Transparency ~= nil then finish.Transparency else base.Transparency,
				Reflectance = if finish.Reflectance ~= nil then finish.Reflectance else base.Reflectance,
			}
			resolved[finish] = f
		end
	end
	if color ~= nil then
		return { f[1], color, Transparency = f.Transparency, Reflectance = f.Reflectance }
	end
	return f
end

-- Kit.Food.Models.Finish's entry `name`, resolved.
function FoodModelKit.fin(name: string): any
	local f = FoodModelKit.state.V.Finish[name]
	assert(f ~= nil, "FoodModelKit.fin: no finish " .. name)
	return FoodModelKit.with(f)
end

-- Mark a part as shown or hidden by setLevel: visible while the level index is at most `k`.
function FoodModelKit.keep(p: BasePart, k: number): BasePart
	p:SetAttribute(ATTR.Keep, k)
	p:SetAttribute(ATTR.T0, p.Transparency)
	return p
end

-- A liquid: a vertical cylinder setFill scales (its full pose and height recorded).
function FoodModelKit.liquid(
	m: Instance,
	name: string,
	x: number,
	y: number,
	z: number,
	r: number,
	h: number,
	finish: any
): BasePart
	local p = Kit.cylinder(m, name, x, y, z, z + h, r, finish, props())
	p:SetAttribute(ATTR.FullCF, p.CFrame)
	p:SetAttribute(ATTR.FullH, h)
	return p
end

-- A part that rides on the liquid's top (the foam): setFill moves it with the level.
function FoodModelKit.rides(p: BasePart): BasePart
	p:SetAttribute(ATTR.FullCF, p.CFrame)
	return p
end

return FoodModelKit
