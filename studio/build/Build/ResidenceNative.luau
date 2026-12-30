--!strict
-- Edit constructors in residence metres. DataCentreNative owns the upper
-- GUST transform and Kit finishes. Translate heights before that transform.
local Upper = require("./DataCentreNative")
local Layout = require("./ResidenceLayout").make(Upper.Kit.Plan, Upper.MetresPerStud, Upper.Kit.Residence)

export type Finish = Upper.Finish
export type Options = Upper.Options

local OFFSET = (Layout.GroundY - Upper.Kit.DataCentre.MachineY) * Upper.MetresPerStud
local Native = {
	Kit = Upper.Kit,
	P = Upper.P,
	Plan = Layout,
	MetresPerStud = Upper.MetresPerStud,
	model = Upper.model,
}

function Native.xyz(u: number, v: number, h: number): (number, number, number)
	return Upper.xyz(u, v, h + OFFSET)
end

function Native.cf(u: number, v: number, h: number, angle: number?): CFrame
	return Upper.cf(u, v, h + OFFSET, angle)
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
	return Upper.boxAt(parent, name, u, v, h + OFFSET, du, dv, dh, angle, finish, opts)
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
	return Upper.box(parent, name, u, v, h + OFFSET, u1, v1, h1 + OFFSET, finish, opts)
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
	return Upper.cylinder(parent, name, u, v, h + OFFSET, h1 + OFFSET, r, finish, opts)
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
	return Upper.segment(parent, name, u, v, h + OFFSET, u1, v1, h1 + OFFSET, w, finish, opts)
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
	return Upper.tube(parent, name, u, v, h + OFFSET, u1, v1, h1 + OFFSET, r, finish, opts)
end

return table.freeze(Native)
