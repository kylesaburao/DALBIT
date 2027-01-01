--!strict
-- Low charging shoes under the four machines. Their rear wheels straddle
-- the tongue as the bumper backs between the side guides. The two brass
-- contacts meet the underside of the skirt. Local +X is the departing nose.
local N = require("./ResidenceNative")
local Form = require("./Residence93Form")
local Floor = require("./ResidenceFloorsPlan").top
local offset = require("./ResidenceFurniture").fitted.offset
type Api = typeof(require(game.ReplicatedStorage.DalbitShared.ResidenceVacuum))
local Drive = require(require("../KitForward").shared("ResidenceVacuum")) :: Api
local OPTIONS: N.Options = table.freeze({ decor = true, CastShadow = false })
local P = N.P
local CONTACT = "ChargingContact"
local BASE = Floor + (Drive.Skirt - Floor) / 2
local GUIDE = Drive.Body + 0.018

local function build(parent: Instance)
	local docks = N.model(parent, Drive.Docks)
	for _, path in Drive.Routes do
		local dock = path.dock
		local m = N.model(docks, path.name)
		local u, v = offset(path.u, path.v, math.deg(path.yaw), dock.x, dock.y)
		local yaw = math.deg(path.yaw + dock.yaw)
		local function pad(
			name: string,
			x: number,
			y: number,
			w: number,
			d: number,
			lo: number,
			hi: number,
			finish: N.Finish
		)
			local a, b = offset(u, v, yaw, x, y)
			local radius = math.min(w, d) / 3
			local p = Form.rounded(m, name, a, b, w, d, lo, hi, yaw, radius, finish, OPTIONS)
			p.CanQuery = false
		end
		pad("Tongue", -0.076, 0, 0.084, 0.124, Floor, BASE, P.Lacquer)
		pad("Bridge", -0.128, 0, 0.02, 2 * GUIDE, Floor, BASE, P.Fin)
		for _, sign in { -1, 1 } do
			pad(CONTACT, -0.09, sign * 0.032, 0.031, 0.016, BASE, Drive.Skirt, P.Brass)
			pad("Guide", -0.058, sign * GUIDE, 0.12, 0.018, Floor, Drive.Height / 2, P.Lacquer)
			pad("Inlay", -0.058, sign * GUIDE, 0.089, 0.008, Drive.Height / 2, Drive.Height / 2 + 0.004, P.Brass)
		end
	end
end

return table.freeze({ build = build, contact = CONTACT })
