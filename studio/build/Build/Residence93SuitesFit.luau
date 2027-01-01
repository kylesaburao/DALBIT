--!strict
-- Local work planes for fitted joinery. Width runs along U, depth toward
-- the user (+V), heights are absolute metres. Moves stay in construction space.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local DECOR: N.Options = table.freeze({ decor = true })
local SEAT: N.Options = table.freeze({ className = "Seat" })
local Fit = { decor = DECOR, sides = table.freeze({ -1, 1 }), seat = SEAT }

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
	return { point = point, panel = panel, post = post, move = move }
end
export type Plane = typeof(Fit.at(Instance.new("Model"), 0, 0, 0))
return table.freeze(Fit)
