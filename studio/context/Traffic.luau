-- The ground district's traffic (phase 5o): the 40 cars of DistrictPlan.CARS, six original 2100 EVs
-- (the user's Q7: no brands, no logos, no replicas) built from blocks, wedges and cylinders at
-- DistrictPlan.CAR_TYPES' sizes and TRAFFIC.shapes' proportions. The server's cars stay parked at
-- their t = 0 slots; the CarMotion Script (RunContext Client, cloned into the Traffic model with
-- copies of CarModel and DistrictPlan) moves them on each client from the server clock, as the air
-- taxis move (Context.taxis, TaxiMotion). Cars are decor: unlocked, not structural, no collision.
-- Mirror of studio/context/Traffic.luau in the project folder.
local DalbitBuild = require(script.Parent.BuildRoot)
local Kit = require(DalbitBuild.Kit)
local Context = require(script.Parent.Context)
local DP = require(script.Parent.DistrictPlan)
local CarModel = require(script.Parent.CarModel)
local CarMotion = script.Parent.CarMotion   -- Script template (RunContext Client), cloned by Traffic.build

local P = Kit.Palette
local D = Kit.Detail
local F = Context.Finish
local TR = DP.TRAFFIC
local K = TR.kit
local OV = DP.MOTION.overhang
local RIGHT = math.pi / 2

-- Out of reach of nothing, but moving on the clients while the server's stay parked: no collision
-- or touch (a client-moved part would push players without carrying them).
local OPT = { decor = true }
local GLASS = { decor = true, Transparency = K.glass_t }
local TAIL = { decor = true, Transparency = K.tail_dim }

local Traffic = {}

-- One car of type ty in the body finish, built in its own frame: x toward the nose, y up from the
-- road, z to the right (the curb side); the frame's origin is the road under the body's centre and
-- is the model's pivot. Spokes (one per wheel, across its hub) are the parts CarMotion turns.
function Traffic.car(name: string, ty: string, body)
	local T, S = DP.CAR_TYPES[ty], TR.shapes[ty]
	local m = Instance.new("Model")
	m.Name = name
	local L, hw, H = T.len, T.wid / 2, T.h
	local function finish(p, nm, size, cf, fin, opts)
		p.Name = nm
		p.Size = size
		p.CFrame = cf
		Kit.finish(p, fin, opts or OPT)
		p.Parent = m
		return p
	end
	local function box(nm, x0, x1, y0, y1, z0, z1, fin, opts)
		return finish(Instance.new("Part"), nm, Vector3.new(x1 - x0, y1 - y0, z1 - z0),
			CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), fin, opts)
	end
	-- A wedge over x0..x1 falling from y1 to y0 toward +x (dir 1) or -x (dir -1): the WedgePart's
	-- slope falls toward its -Z, turned onto the car's x.
	local function wedge(nm, x0, x1, y0, y1, z0, z1, dir, fin, opts)
		return finish(Instance.new("WedgePart"), nm, Vector3.new(z1 - z0, y1 - y0, x1 - x0),
			CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2) * CFrame.Angles(0, -dir * RIGHT, 0), fin, opts)
	end
	-- A cylinder `len` long across the car (its axis on z) centred at (x, y, z).
	local function across(nm, x, y, z, len, r, fin)
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		return finish(p, nm, Vector3.new(len, 2 * r, 2 * r), CFrame.new(x, y, z) * CFrame.Angles(0, RIGHT, 0), fin)
	end

	local xf, xr = L / 2 - OV[1] * L, -L / 2 + OV[2] * L   -- front and rear axles
	local r = S.r
	local a = r + K.arch_gap                                -- arch half length
	local archTop = 2 * r + K.arch_gap
	local belt, top = S.belt, H - K.roof
	local noseX, tailX = L / 2 - S.nose, -L / 2 + S.tail
	local g0, g1 = S.glass[1], S.glass[2]
	local ci = hw - K.glass_in                              -- canopy half width
	local si = ci - K.inset                                 -- seats, dash and board half width
	local sides = if S.side == 0 then { -1, 1 } else { S.side }

	-- body: three lower blocks round the wheel arches, the upper body, the sloped nose and tail
	box("Body", xf + a, L / 2, S.clear, archTop, -hw, hw, body)
	box("Body", xr + a, xf - a, S.clear, archTop, -hw, hw, body)
	local primary = box("Body", tailX, noseX, archTop, belt, -hw, hw, body)
	box("Body", -L / 2, xr - a, S.clear, archTop, -hw, hw, body)
	if S.nose > 0 then
		wedge("Nose", noseX, L / 2, archTop, belt, -hw, hw, 1, body)
	end
	if S.tail > 0 then
		wedge("Tail", -L / 2, tailX, archTop, belt, -hw, hw, -1, body)
	end

	-- wheels: tyre, hub and spoke, in a dark arch liner between the tyres
	local zl = hw - K.tyre_in - S.tw - K.arch_gap
	for _, x in { xf, xr } do
		box("Arch", x - a, x + a, S.clear, archTop, -zl, zl, P.Hood)
		for _, side in { -1, 1 } do
			local z = side * (hw - K.tyre_in - S.tw / 2)
			across("Tyre", x, r, z, S.tw, r, P.Hood)
			across("Hub", x, r, z, S.tw + 2 * K.proud, K.hub * r, P.Stainless)
			box("Spoke", x - K.hub * r, x + K.hub * r, r - K.spoke / 2, r + K.spoke / 2,
				z - S.tw / 2 - 2 * K.proud, z + S.tw / 2 + 2 * K.proud, P.Fin)
		end
	end

	-- glass canopy, windscreen, rear glass (or the opaque box to a square tail), roof
	box("Canopy", g0, g1, belt, top, -ci, ci, P.Water, GLASS)
	wedge("Windscreen", g1, g1 + S.ws, belt, top, -ci, ci, 1, P.Water, GLASS)
	if S.rs > 0 then
		wedge("RearGlass", g0 - S.rs, g0, belt, top, -ci, ci, -1, P.Water, GLASS)
	else
		box("Box", -L / 2, g0, belt, H, -hw, hw, body)
	end
	local rw = if S.roof_full then hw else ci
	box("Roof", g0, g1, top, H, -rw, rw, body)
	if S.mullions > 0 then
		local pitch = (g1 - g0) / (S.mullions + 1)
		for k = 1, S.mullions do
			local x = g0 + k * pitch
			for _, side in { -1, 1 } do
				box("Mullion", x - K.mull_w / 2, x + K.mull_w / 2, belt, top, math.min(side * ci, side * hw),
					math.max(side * ci, side * hw), body)
			end
		end
	end

	-- light bars at the top of the nose and tail faces: warm Glow front, Glow dimmed at the tail
	box("HeadLight", L / 2, L / 2 + K.light_d, archTop - K.light_h, archTop, -hw + K.light_in, hw - K.light_in, P.Glow)
	box("TailLight", -L / 2 - K.light_d, -L / 2, archTop - K.light_h, archTop, -hw + K.light_in, hw - K.light_in, P.Glow,
		TAIL)

	-- brass line along the belt, door seams up to it, camera pods on the shoulder at the windscreen
	for _, side in { -1, 1 } do
		local z0, z1 = side * hw, side * (hw + D.BRASS_LINE_D)
		box("BrassLine", tailX, noseX, belt - D.BRASS_LINE, belt, math.min(z0, z1), math.max(z0, z1), P.Brass)
		box("Camera", g1, g1 + K.cam_l, belt, belt + K.cam_h, math.min(side * ci, side * hw), math.max(side * ci, side * hw),
			P.Hood)
	end
	for _, side in sides do
		local z0, z1 = side * hw, side * (hw + K.proud)
		for _, x in S.seams do
			box("Seam", x - D.SEAM_W / 2, x + D.SEAM_W / 2, S.clear, belt - D.BRASS_LINE, math.min(z0, z1),
				math.max(z0, z1), P.Hood)
		end
	end

	-- the interior through the glass: seat rows (a bench, or pairs across the aisle), dash, board
	local spans = if S.pairs then { { -si, -K.aisle / 2 }, { K.aisle / 2, si } } else { { -si, si } }
	local yc = belt - K.seat_drop
	for _, row in S.rows do
		local x, facing = row[1], row[2]
		local x0, x1 = x - K.seat_d / 2, x + K.seat_d / 2
		local b0 = if facing > 0 then x0 else x1 - K.back_t
		for _, z in spans do
			box("Seat", x0, x1, yc - K.seat_t, yc, z[1], z[2], Kit.Finish.Upholstery)
			box("SeatBack", b0, b0 + K.back_t, yc, yc + K.back_h, z[1], z[2], Kit.Finish.Upholstery)
		end
	end
	if S.dash then
		box("Dash", g1 - K.inset - K.dash_d, g1 - K.inset, belt, belt + K.dash_h, -si, si, P.Walnut)
	end
	if S.board then
		box("Board", g1 - K.inset - K.board_d, g1 - K.inset, top - K.board_h, top, -si, si, P.Hood)
	end
	if S.sensor then
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		finish(p, "Sensor", Vector3.new(K.sensor_h, 2 * K.sensor_r, 2 * K.sensor_r),
			CFrame.new((g0 + g1) / 2, H + K.sensor_h / 2, 0) * CFrame.Angles(0, 0, RIGHT), P.Hood)
	end

	m.PrimaryPart = primary
	primary.PivotOffset = primary.CFrame:Inverse()
	return m
end

-- The 40 cars into a Traffic model in folder (ModelStreamingMode Atomic: every car arrives with the
-- script that moves it), built TRAFFIC.chunk cars to a Kit chunk, each car parked at its t = 0 pose
-- with attributes Loop, Slot (its place in its loop, in CARS order) and Type. Last, the copies of
-- CarModel and DistrictPlan and the enabled CarMotion. Returns the model.
function Traffic.build(folder)
	local model = Instance.new("Model")
	model.Name = "Traffic"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = folder
	local cm = CarModel.new(DP)
	local chunk, flush
	for i, c in DP.CARS do
		if (i - 1) % TR.chunk == 0 then
			chunk, flush = Kit.chunk("Cars" .. ((i - 1) // TR.chunk + 1))
		end
		local car = cm.cars[i]
		local m = Traffic.car(string.format("%s_%d", c.loop, car.slot), c.type, F[TR.colours[i]])
		m:SetAttribute("Loop", c.loop)
		m:SetAttribute("Slot", car.slot)
		m:SetAttribute("Type", c.type)
		local x, y, h = cm:pose(i, 0, true)
		m:PivotTo(CarModel.frame(DP, x, y, h, car.len))
		m.Parent = chunk
		if i % TR.chunk == 0 or i == #DP.CARS then
			flush(model)
		end
	end
	script.Parent.CarModel:Clone().Parent = model
	script.Parent.DistrictPlan:Clone().Parent = model
	local motion = CarMotion:Clone()
	motion.Enabled = true
	motion.Parent = model
	return model
end

return Traffic
