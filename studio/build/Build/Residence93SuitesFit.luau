--!strict
-- Local work planes for fitted joinery. Width runs along U, depth toward
-- the user (+V), heights are absolute metres. Moves stay in construction space.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local Form = require("./Residence93Form")
local DECOR: N.Options = table.freeze({ decor = true })
local SEAT: N.Options = table.freeze({ className = "Seat" })
-- A shaped cushion supplies the visible surface, its seat supplies contact.
local SUPPORT: N.Options = table.freeze({ className = "Seat", Transparency = 1, CastShadow = false })
local Fit = { decor = DECOR, sides = table.freeze({ -1, 1 }), seat = SEAT, support = SUPPORT }

function Fit.at(parent: Instance, u: number, v: number, yaw: number)
	local function point(x: number, y: number): (number, number)
		return F.offset(u, v, yaw, x, y)
	end
	local function panel(
		name: string,
		x: number,
		y: number,
		w: number,
		d: number,
		bottom: number,
		top: number,
		finish: N.Finish,
		options: N.Options?
	): BasePart
		local a, b = point(x, y)
		return N.boxAt(parent, name, a, b, (bottom + top) / 2, w, d, top - bottom, yaw, finish, options)
	end
	local function post(
		name: string,
		x: number,
		y: number,
		bottom: number,
		top: number,
		radius: number,
		finish: N.Finish
	): Part
		local a, b = point(x, y)
		return N.cylinder(parent, name, a, b, bottom, top, radius, finish, DECOR)
	end
	local function move(x: number, y: number): Vector3
		local a, b = point(x, y)
		return N.cf(a, b, 0).Position - N.cf(u, v, 0).Position
	end
	return { model = parent, yaw = yaw, point = point, panel = panel, post = post, move = move }
end
export type Plane = typeof(Fit.at(Instance.new("Model"), 0, 0, 0))

-- Both fitted work planes and loose furnishings have the same local axes.
type Mount = { model: Instance, yaw: number, point: (number, number) -> (number, number) }

function Fit.pad(
	t: Mount,
	name: string,
	x: number,
	y: number,
	w: number,
	d: number,
	lo: number,
	hi: number,
	radius: number,
	finish: N.Finish,
	options: N.Options?
): BasePart
	local u, v = t.point(x, y)
	return Form.rounded(t.model, name, u, v, w, d, lo, hi, t.yaw, radius, finish, options)
end

-- Stand the work plane on edge. The cut then runs front to back, useful
-- for open picture frames, speaker surrounds and the side of a cabinet.
function Fit.face(
	t: Mount,
	name: string,
	x: number,
	y: number,
	w: number,
	depth: number,
	lo: number,
	hi: number,
	radius: number,
	finish: N.Finish,
	rim: number?
): BasePart
	local u, v = t.point(x, y)
	local cf = N.cf(u, v, (lo + hi) / 2, t.yaw) * CFrame.Angles(-math.pi / 2, 0, 0)
	if rim ~= nil then
		return Form.rimAt(t.model, name, cf, w, hi - lo, depth, radius, rim, finish, DECOR)
	end
	return Form.place(t.model, name, cf, w, hi - lo, depth, radius, finish, DECOR)
end
return table.freeze(Fit)
