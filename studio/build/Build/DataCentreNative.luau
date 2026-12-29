--!strict
-- Edit-only GUST constructors. Kit's argument order and finishes, with dimensions
-- and U,V,h in metres above the machine floor. xyz gives BBQ plan coordinates,
-- cf gives the corresponding construction frame. Build.onFrame places both last.
local Kit = require("../Kit")
local Frame = require("../BuildingFrame")
local Common = require("./Common")
local Layout = require("./DataCentreLayout")

export type Finish = Common.Finish
export type Options = {
	className: string?,
	decor: boolean?,
	color: Color3?,
	material: Enum.Material?,
	Transparency: number?,
	Reflectance: number?,
	CastShadow: boolean?,
	CanCollide: boolean?,
}

local D = Kit.DataCentre
local scale = D.MetresPerStud
local building = Kit.Building
local yaw = Frame.worldYawToPlate(building, Kit.GroundHall.yaw)
local Native = { Kit = Kit, P = Kit.Palette, Plan = Layout, MetresPerStud = scale }

function Native.xyz(u: number, v: number, h: number): (number, number, number)
	local dx, _, dz = Frame.plateVectorToWorld(Kit.GroundHall, u / scale, v / scale, 0)
	local x, y = Frame.worldVectorToPlate(building, dx, 0, dz)
	return building.plateX + x, building.plateY + y, D.MachineY - building.y0 + h / scale
end

function Native.cf(u: number, v: number, h: number, angle: number?): CFrame
	return CFrame.new(Kit.world(Native.xyz(u, v, h))) * Kit.yaw(yaw + (angle or 0))
end

function Native.boxAt(
	parent: Instance,
	name: string,
	u: number,
	v: number,
	h: number,
	du: number,
	dv: number,
	dh: number,
	angle: number?,
	finish: Finish,
	opts: Options?
): BasePart
	local x, y, z = Native.xyz(u, v, h)
	return Kit.boxAt(parent, name, x, y, z, du / scale, dv / scale, dh / scale, yaw + (angle or 0), finish, opts)
end

function Native.box(
	parent: Instance,
	name: string,
	u: number,
	v: number,
	h: number,
	u1: number,
	v1: number,
	h1: number,
	finish: Finish,
	opts: Options?
): BasePart
	return Native.boxAt(
		parent,
		name,
		(u + u1) / 2,
		(v + v1) / 2,
		(h + h1) / 2,
		math.abs(u1 - u),
		math.abs(v1 - v),
		math.abs(h1 - h),
		0,
		finish,
		opts
	)
end

function Native.cylinder(
	parent: Instance,
	name: string,
	u: number,
	v: number,
	h: number,
	h1: number,
	r: number,
	finish: Finish,
	opts: Options?
): Part
	local x, y, z = Native.xyz(u, v, h)
	return Kit.cylinder(parent, name, x, y, z, z + (h1 - h) / scale, r / scale, finish, opts)
end

function Native.segment(
	parent: Instance,
	name: string,
	u: number,
	v: number,
	h: number,
	u1: number,
	v1: number,
	h1: number,
	w: number,
	finish: Finish,
	opts: Options?
): BasePart
	local x, y, z = Native.xyz(u, v, h)
	local a, b, c = Native.xyz(u1, v1, h1)
	return Kit.segment(parent, name, x, y, z, a, b, c, w / scale, finish, opts)
end

function Native.tube(
	parent: Instance,
	name: string,
	u: number,
	v: number,
	h: number,
	u1: number,
	v1: number,
	h1: number,
	r: number,
	finish: Finish,
	opts: Options?
): Part
	local x, y, z = Native.xyz(u, v, h)
	local a, b, c = Native.xyz(u1, v1, h1)
	return Kit.tube(parent, name, x, y, z, a, b, c, r / scale, finish, opts)
end

function Native.model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

return table.freeze(Native)
