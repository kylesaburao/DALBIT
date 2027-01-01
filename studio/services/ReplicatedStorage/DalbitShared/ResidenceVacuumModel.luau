--!strict
-- A client-local ceramic shell with a dark bumper, scanning turret and
-- exposed edge brush. The model pivot is on the slab, nose along +X.
local Kit = require("./Kit")
local Drive = require("./ResidenceVacuum")
local P = Kit.Palette
local M = Kit.DataCentre.MetresPerStud
local DECOR = table.freeze({ decor = true, CastShadow = false })
local R, H = Drive.Body, Drive.Height
local ARM = Drive.BrushOffset / math.sqrt(2)
local SPINDLE = CFrame.new(ARM / M, 0, -ARM / M)
local RPM = 90 -- visible, slow three-arm sweep
local SPOKES = 3
local TUFT_WIDTH = Drive.Brush / 6
local TUFT_LENGTH = math.sqrt(Drive.Brush ^ 2 - (TUFT_WIDTH / 2) ^ 2)
local N = table.freeze({ skirt = "Skirt", tread = "Tread", brush = "EdgeBrush", tuft = "Tuft" })

export type Cleaner = { body: Model, brush: Model }

local function build(route: Drive.Route): Cleaner
	local body, brush = Instance.new("Model"), Instance.new("Model")
	body.Name, brush.Name = "Vacuum_" .. route.name, N.brush
	local function disc(name: string, x: number, from: number, to: number, radius: number, finish: typeof(P.Hood))
		local p = Kit.cylinder(body, name, x / M, 0, from * H / M, to * H / M, radius / M, finish, DECOR)
		p.CanQuery = false
	end
	for _, side in { -1, 1 } do
		local p = Kit.boxAt(
			body,
			N.tread,
			-R * 0.26 / M,
			side * R * 0.55 / M,
			0.1 * H / M,
			R * 0.62 / M,
			R * 0.24 / M,
			0.2 * H / M,
			0,
			P.Hood,
			DECOR
		)
		p.CanQuery = false
	end
	disc(N.skirt, 0, Drive.Skirt / H, 0.31, R * 0.9, P.Grate)
	disc("Bumper", 0, 0.31, 0.5, R, P.Lacquer)
	disc("Reveal", 0, 0.5, 0.55, R * 0.98, P.Brass)
	disc("Shell", 0, 0.55, 0.72, R, P.Ceramic)
	disc("Lid", 0, 0.72, 0.77, R * 0.95, P.Ceramic)
	local mast = -R * 0.28
	disc("TurretFoot", mast, 0.77, 0.83, R * 0.32, P.Fin)
	disc("Scanner", mast, 0.83, 0.94, R * 0.28, P.Lacquer)
	disc("TurretCap", mast, 0.94, 1, R * 0.31, P.Ceramic)
	disc("Button", R * 0.56, 0.77, 0.81, R * 0.11, P.Fin)
	disc("Indicator", R * 0.56, 0.81, 0.84, R * 0.06, P.Glow)
	for i = 1, SPOKES do
		local angle = i * 360 / SPOKES
		local length = TUFT_LENGTH / M
		local p = Kit.boxAt(brush, N.tuft, 0, 0, 0, length, TUFT_WIDTH / M, H * 0.1 / M, 0, P.Hood, DECOR)
		p.CFrame = Kit.yaw(angle) * CFrame.new(length / 2, H * 0.12 / M, 0)
		p.CanQuery = false
	end
	local hub = Kit.cylinder(brush, "Hub", 0, 0, 0.04 * H / M, 0.2 * H / M, R * 0.12 / M, P.Fin, DECOR)
	hub.CanQuery = false
	brush.WorldPivot = CFrame.new()
	brush.Parent = body
	body.WorldPivot = CFrame.new()
	return { body = body, brush = brush }
end

local function pose(model: Cleaner, frame: CFrame, seconds: number)
	model.body:PivotTo(frame)
	model.brush:PivotTo(frame * SPINDLE * Kit.yaw(-seconds * RPM * 360 / 60))
end

return table.freeze({ build = build, pose = pose })
