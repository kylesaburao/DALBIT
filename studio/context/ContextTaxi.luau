--!strict
-- The air-taxi craft and the air taxis: one craft (a body, ends, brass bands, pods, a canopy, a fin and skids) built
-- at the world origin along +X with its pivot on the body's axis, and the Persistent "Taxis" model holding the craft,
-- the routes (world waypoints, speed and craft count as attributes, so clients read them without the server's
-- modules), the motion values (ContextPlan.TAXI, as attributes on the model), the hum's values (Kit.Sound.TaxiHum: per
-- hum i HumAsset<i> and HumVolume<i>, and HumMode by name, HumNear, HumFar; the names are StreetSoundNames') and a
-- clone of the TaxiMotion Script, which moves the craft and gives each its hum on each client. The server's craft stay
-- parked: craft k of a route at its k-th waypoint, nose toward the next. The craft's body takes Context.Finish's
-- TaxiBody, which Context hands in (ContextTaxi.new(F); a sibling can't require Context).
--
-- Contract:
--   ContextTaxi.new(F: Finishes) -> Taxi
--   Taxi.taxi(folder, name) -> Model   one craft into folder
--   Taxi.taxis(root) -> Model          the Taxis model into root
-- Names the TaxiMotion Script reads: the model's Routes folder and its Route<i> children (Speed and Craft attributes),
-- each craft's Route attribute and the street sound names' Slot.
-- ModuleScript at ServerStorage.DalbitContext.ContextTaxi. Mirror of studio/context/ContextTaxi.luau in the project
-- folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local CP = require("./ContextPlan")
local Geom = require("./ContextGeom")
local Types = require("./ContextTypes")
local N = require(game:GetService("ReplicatedStorage").DalbitSound.StreetSoundNames) -- the street sound names, one owner
local TaxiMotion = script.Parent.TaxiMotion -- Script template (RunContext Client), cloned by taxis

type Finishes = Types.Finishes

export type Taxi = {
	taxi: (folder: Instance, name: string) -> Model,
	taxis: (root: Instance) -> Model,
}

local P = Kit.Palette
local OPT, DT, persistent = Geom.OPT, Geom.DT, Geom.persistent

-- the route attributes and instance names TaxiMotion reads (the one place Context writes them)
local ATTR = { Speed = "Speed", Craft = "Craft", Route = "Route" }
local NAME = { Taxis = "Taxis", Routes = "Routes", Route = "Route" }

local ContextTaxi = {}

function ContextTaxi.new(F: Finishes): Taxi
	-- One air-taxi craft, built at the world origin along +X with its pivot on the body's axis.
	local function taxi(folder: Instance, name: string): Model
		local X, Dx = CP.TAXI, DT.taxi
		local m = persistent(name)
		local L, d = X.length, X.dia
		local function cyl(nm, len, dia, cf, finish)
			local p = Instance.new("Part")
			p.Name = nm
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(len, dia, dia)
			p.CFrame = cf
			Kit.finish(p, finish, OPT)
			p.Parent = m
			return p
		end
		local function block(nm, size, cf, finish)
			local p = Instance.new("Part")
			p.Name = nm
			p.Size = size
			p.CFrame = cf
			Kit.finish(p, finish, OPT)
			p.Parent = m
			return p
		end
		local body = cyl("Body", L - d, d, CFrame.new(), F.TaxiBody)
		for _, s in { -1, 1 } do
			local e = Instance.new("Part")
			e.Name = "End"
			e.Shape = Enum.PartType.Ball
			e.Size = Vector3.new(d, d, d)
			e.CFrame = CFrame.new(s * (L - d) / 2, 0, 0)
			Kit.finish(e, F.TaxiBody, OPT)
			e.Parent = m
			cyl("BrassBand", Dx.band, d + Dx.band_d, CFrame.new(s * (L - d) * Dx.band_at, 0, 0), P.Brass)
			local pz = s * (d / 2 + X.pod)
			block(
				"Pylon",
				Vector3.new(Dx.pylon[1], Dx.pylon[2], X.pod),
				CFrame.new(0, -Dx.drop, s * (d / 2 + X.pod / 2)),
				P.Fin
			)
			cyl("Pod", L * Dx.pod_l, X.pod * 2, CFrame.new(0, -Dx.drop, pz), P.Hood)
			cyl(
				"PodGlow",
				Dx.glow,
				X.pod * Dx.glow_dia,
				CFrame.new(-L * Dx.glow_at - Dx.glow_back, -Dx.drop, pz),
				P.Glow
			)
			block(
				"Light",
				Vector3.new(Dx.light[1], Dx.light[2], Dx.light[3]),
				CFrame.new(s * (L / 2 - Dx.light_in), Dx.light_z, 0),
				P.Glow
			)
		end
		local Fr, Fi, Sk = Dx.frame, Dx.fin, Dx.skid
		block(
			"Canopy",
			Vector3.new(X.canopy, Dx.canopy_h, d * Dx.canopy_w),
			CFrame.new(L * Dx.canopy_at, d / 2 - Dx.canopy_sink, 0),
			P.Water
		)
		block(
			"CanopyFrame",
			Vector3.new(Fr[1], Fr[2], d * Fr[3]),
			CFrame.new(L * Dx.canopy_at - X.canopy / 2, d / 2 - Dx.canopy_sink, 0),
			P.Brass
		)
		block("Fin", Vector3.new(Fi[1], Fi[2], Fi[3]), CFrame.new(-(L - d) / 2, d / 2 + Dx.fin_z, 0), F.TaxiBody)
		block("Skid", Vector3.new(L * Sk[1], Sk[2], Sk[3]), CFrame.new(0, -d / 2 - Sk[2] / 2, 0), P.Fin)
		m.PrimaryPart = body
		m.Parent = folder
		return m
	end

	-- The air taxis: one Persistent model with the craft, the routes (world waypoints, speed and
	-- craft count as attributes, so clients read them without the server's modules), the motion
	-- values (CP.TAXI, as attributes on the model), the hum's values (Kit.Sound.TaxiHum: per hum i
	-- HumAsset<i> and HumVolume<i>, and HumMode by name, HumNear, HumFar) and a clone of
	-- the TaxiMotion Script, which moves the craft and gives each its hum on each client. The server's
	-- craft stay parked: craft k of a route at its k-th waypoint, nose toward the next.
	local function taxis(root: Instance): Model
		local model = persistent(NAME.Taxis)
		for _, k in { "bank_max", "bank_gain", "bob", "bob_rate" } do
			model:SetAttribute(k, CP.TAXI[k])
		end
		local hum = Kit.Sound.TaxiHum
		for i, key in hum.sounds do
			local a = Kit.Sound.Assets[key]
			model:SetAttribute(N.Prefix.HumAsset .. i, N.AssetUri .. a.id)
			model:SetAttribute(N.Prefix.HumVolume .. i, a.volume)
		end
		model:SetAttribute(N.Attr.HumMode, hum.mode.Name)
		model:SetAttribute(N.Attr.HumNear, hum.near)
		model:SetAttribute(N.Attr.HumFar, hum.far)
		model.Parent = root
		local routes = Instance.new("Folder")
		routes.Name = NAME.Routes
		routes.Parent = model
		for i, r in CP.ROUTES do
			local f = Instance.new("Folder")
			f.Name = NAME.Route .. i
			f:SetAttribute(ATTR.Speed, r.speed)
			f:SetAttribute(ATTR.Craft, r.craft)
			for k, p in r.pts do
				f:SetAttribute(string.format("P%02d", k), Kit.world(p[1], p[2], p[3]))
			end
			f.Parent = routes
			for k = 1, r.craft do
				local a, b = r.pts[k], r.pts[k % #r.pts + 1]
				local pa, pb = Kit.world(a[1], a[2], a[3]), Kit.world(b[1], b[2], b[3])
				local craft = taxi(model, string.format("Taxi%d_%d", i, k))
				craft:SetAttribute(ATTR.Route, i)
				craft:SetAttribute(N.Attr.Slot, k)
				craft:PivotTo(CFrame.lookAt(pa, pb) * CFrame.Angles(0, math.pi / 2, 0))
			end
		end
		local motion = TaxiMotion:Clone()
		motion.Enabled = true
		motion.Parent = model
		return model
	end

	return { taxi = taxi, taxis = taxis }
end

return ContextTaxi
